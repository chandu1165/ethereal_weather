import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../models/location_model.dart';
import '../providers/location_provider.dart';
import '../services/weather_service.dart';
import '../widgets/editorial_loading.dart';

class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key});

  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen>
    with SingleTickerProviderStateMixin {
  final WeatherService _weatherService = WeatherService();

  bool _isLoading = true;
  String _errorMsg = '';
  double _zoom = 1;
  Offset _panOffset = Offset.zero;
  RadarLayer _layer = RadarLayer.precipitation;
  LocationModel? _location;
  LocationModel? _lastKnownLocation;
  Map<String, dynamic>? _weatherData;
  late final AnimationController _scanController;

  @override
  void initState() {
    super.initState();
    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..repeat();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchRadarData();
    });
  }

  @override
  void dispose() {
    _scanController.dispose();
    super.dispose();
  }

  Future<void> _fetchRadarData() async {
    final locationProvider = context.read<LocationProvider>();
    final targetLocation = locationProvider.selectedLocation;

    try {
      setState(() {
        _isLoading = true;
        _errorMsg = '';
      });

      final useDeviceLocation =
          targetLocation == null ||
          targetLocation.name == WeatherService.currentLocationName;
      final resolvedLocation = useDeviceLocation
          ? await _getDeviceLocationOrDefault()
          : targetLocation;

      final data = await _weatherService.getWeather(
        resolvedLocation.latitude,
        resolvedLocation.longitude,
      );

      if (!mounted) return;

      setState(() {
        _location = resolvedLocation;
        _lastKnownLocation = targetLocation ?? resolvedLocation;
        _weatherData = data;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _errorMsg =
            'Unable to load radar conditions. Check your connection and try again.';
        _isLoading = false;
      });
    }
  }

  Future<LocationModel> _getDeviceLocationOrDefault() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return await _weatherService.locationFromIp() ??
            WeatherService.defaultLocation;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return await _weatherService.locationFromIp() ??
            WeatherService.defaultLocation;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 8));

      return _weatherService.locationFromCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
    } catch (_) {
      return await _weatherService.locationFromIp() ??
          WeatherService.defaultLocation;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = context.watch<LocationProvider>();
    if (locationProvider.selectedLocation != null &&
        locationProvider.selectedLocation != _lastKnownLocation &&
        !_isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchRadarData();
      });
    }

    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const EditorialLoading(label: 'Calibrating radar field');
    }

    if (_errorMsg.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Error: $_errorMsg',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _fetchRadarData,
              child: Text(
                'Retry',
                style: TextStyle(color: colorScheme.primary),
              ),
            ),
          ],
        ),
      );
    }

    final location = _location ?? WeatherService.defaultLocation;
    final current = _weatherData?['current'] as Map<String, dynamic>? ?? {};
    final daily = _weatherData?['daily'] as Map<String, dynamic>? ?? {};
    final temp = ((current['temperature_2m'] as num?) ?? 0).round();
    final windSpeed = ((current['wind_speed_10m'] as num?) ?? 0).round();
    final windDirection = ((current['wind_direction_10m'] as num?) ?? 0)
        .round();
    final precipitation = ((current['precipitation'] as num?) ?? 0).toDouble();
    final weatherCode = (current['weather_code'] as num?)?.toInt() ?? 3;
    final rainChances = daily['precipitation_probability_max'] as List?;
    final rainChance = rainChances == null || rainChances.isEmpty
        ? 0
        : ((rainChances.first as num?) ?? 0).round();
    final description = _weatherService.getWeatherDescription(weatherCode);
    final weatherIcon = _weatherService.getWeatherIcon(weatherCode);
    final meta = _weatherData?['_meta'] as Map<String, dynamic>? ?? {};
    final isCached = meta['cached'] == true;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 760;

        final radarMap = _buildRadarMap(
          context,
          colorScheme,
          rainChance,
          precipitation,
          windDirection,
        );
        final sidePanel = _buildSidePanel(
          context,
          colorScheme,
          location,
          temp,
          description,
          weatherIcon,
          precipitation,
          rainChance,
          windSpeed,
          windDirection,
          isCached,
        );

        if (isWide) {
          return Row(
            children: [
              Expanded(child: radarMap),
              SizedBox(width: 400, child: sidePanel),
            ],
          );
        }

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            SizedBox(height: 440, child: radarMap),
            sidePanel,
          ],
        );
      },
    );
  }

  Widget _buildRadarMap(
    BuildContext context,
    ColorScheme colorScheme,
    int rainChance,
    double precipitation,
    int windDirection,
  ) {
    return Container(
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: colorScheme.primary, width: 0.5),
          bottom: BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                _panOffset += details.delta / _zoom;
              });
            },
            child: AnimatedBuilder(
              animation: _scanController,
              builder: (context, _) {
                return Transform.translate(
                  offset: _panOffset,
                  child: Transform.scale(
                    scale: _zoom,
                    child: CustomPaint(
                      painter: RadarPainter(
                        colorScheme: colorScheme,
                        layer: _layer,
                        rainChance: rainChance,
                        precipitation: precipitation,
                        windDirection: windDirection,
                        scanProgress: _scanController.value,
                        panOffset: _panOffset,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 16,
            bottom: 16,
            child: _buildMapReadout(context, colorScheme),
          ),
          Positioned(left: 16, top: 16, child: _buildZoomControls(colorScheme)),
          Positioned(
            right: 16,
            top: 16,
            child: _MapIconButtonBox(
              child: _MapIconButton(
                icon: Icons.center_focus_strong,
                tooltip: 'Reset radar view',
                onPressed: () {
                  setState(() {
                    _zoom = 1;
                    _panOffset = Offset.zero;
                  });
                },
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 16,
            child: _buildLayerControl(context, colorScheme),
          ),
          Center(
            child: IgnorePointer(
              child: SizedBox(
                width: 48,
                height: 48,
                child: CustomPaint(
                  painter: CrosshairPainter(color: colorScheme.primary),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildZoomControls(ColorScheme colorScheme) {
    return _MapIconButtonBox(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _MapIconButton(
            icon: Icons.add,
            tooltip: 'Zoom in',
            onPressed: () {
              setState(() {
                _zoom = (_zoom + 0.2).clamp(1.0, 1.8);
              });
            },
          ),
          Container(height: 0.5, width: 36, color: colorScheme.primary),
          _MapIconButton(
            icon: Icons.remove,
            tooltip: 'Zoom out',
            onPressed: () {
              setState(() {
                _zoom = (_zoom - 0.2).clamp(1.0, 1.8);
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMapReadout(BuildContext context, ColorScheme colorScheme) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.92),
        border: Border.all(color: colorScheme.primary, width: 0.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(
          'ZOOM ${_zoom.toStringAsFixed(1)} / PAN ${_panOffset.distance.round()}',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurface),
        ),
      ),
    );
  }

  Widget _buildLayerControl(BuildContext context, ColorScheme colorScheme) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.primary, width: 0.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Text(
              'RADAR: ${_layer.label}',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurface),
            ),
          ),
          Container(height: 36, width: 0.5, color: colorScheme.primary),
          PopupMenuButton<RadarLayer>(
            tooltip: 'Change radar layer',
            icon: Icon(Icons.layers_outlined, color: colorScheme.primary),
            color: colorScheme.surface,
            onSelected: (layer) {
              setState(() {
                _layer = layer;
              });
            },
            itemBuilder: (context) {
              return RadarLayer.values.map((layer) {
                return PopupMenuItem(value: layer, child: Text(layer.label));
              }).toList();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSidePanel(
    BuildContext context,
    ColorScheme colorScheme,
    LocationModel location,
    int temp,
    String description,
    String weatherIcon,
    double precipitation,
    int rainChance,
    int windSpeed,
    int windDirection,
    bool isCached,
  ) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: ListView(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        physics: const ClampingScrollPhysics(),
        children: [
          _PanelSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final narrow = constraints.maxWidth < 360;
                          return Text(
                            location.name.toUpperCase(),
                            maxLines: narrow ? 4 : 3,
                            overflow: TextOverflow.ellipsis,
                            style: narrow
                                ? Theme.of(context).textTheme.displaySmall
                                : Theme.of(context).textTheme.displayMedium,
                          );
                        },
                      ),
                    ),
                    Icon(
                      Icons.my_location,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                if (isCached) ...[
                  const SizedBox(height: 10),
                  Text(
                    'CACHED RADAR CONDITIONS',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.secondary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text(
                      _formatCoordinate(location.latitude, true),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      _formatCoordinate(location.longitude, false),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _PanelSection(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$temp',
                      style: Theme.of(context).textTheme.displayLarge,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        '°',
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                    ),
                  ],
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Icon(
                        _getIconData(weatherIcon),
                        color: colorScheme.primary,
                        size: 48,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description.toUpperCase(),
                        textAlign: TextAlign.end,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _PanelSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DataScale(
                  label: 'PRECIPITATION INTENSITY',
                  valueLabel: '${precipitation.toStringAsFixed(1)} MM',
                  value: (precipitation / 20).clamp(0, 1),
                  color: colorScheme.secondary,
                ),
                const SizedBox(height: 30),
                _DataScale(
                  label: 'RAIN PROBABILITY',
                  valueLabel: '$rainChance%',
                  value: rainChance / 100,
                  color: colorScheme.primary,
                ),
              ],
            ),
          ),
          _PanelSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'REGIONAL SIGNALS',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                _SignalRow(
                  icon: Icons.air,
                  label: 'WIND VECTOR',
                  value: '$windSpeed km/h / $windDirection°',
                ),
                _SignalRow(
                  icon: Icons.water_drop_outlined,
                  label: 'SURFACE RETURN',
                  value: _layer.label,
                ),
                _SignalRow(
                  icon: Icons.radar,
                  label: 'SCAN RANGE',
                  value: '${(_zoom * 80).round()} km',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatCoordinate(double value, bool latitude) {
    final suffix = latitude
        ? (value >= 0 ? 'N' : 'S')
        : (value >= 0 ? 'E' : 'W');
    return '${value.abs().toStringAsFixed(4)}° $suffix';
  }

  IconData _getIconData(String iconName) {
    switch (iconName) {
      case 'clear_day':
        return Icons.wb_sunny_outlined;
      case 'partly_cloudy_day':
        return Icons.cloud_queue;
      case 'foggy':
        return Icons.foggy;
      case 'rainy':
        return Icons.grain;
      case 'snowing':
        return Icons.ac_unit;
      case 'thunderstorm':
        return Icons.flash_on;
      case 'cloud':
      default:
        return Icons.cloud;
    }
  }
}

class _MapIconButtonBox extends StatelessWidget {
  const _MapIconButtonBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface.withValues(alpha: 0.94),
        border: Border.all(color: colorScheme.primary, width: 0.5),
      ),
      child: child,
    );
  }
}

enum RadarLayer {
  precipitation('PRECIPITATION'),
  cloud('CLOUD'),
  wind('WIND');

  const RadarLayer(this.label);

  final String label;
}

class RadarPainter extends CustomPainter {
  RadarPainter({
    required this.colorScheme,
    required this.layer,
    required this.rainChance,
    required this.precipitation,
    required this.windDirection,
    required this.scanProgress,
    required this.panOffset,
  });

  final ColorScheme colorScheme;
  final RadarLayer layer;
  final int rainChance;
  final double precipitation;
  final int windDirection;
  final double scanProgress;
  final Offset panOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final base = Paint()..color = colorScheme.surfaceContainerHighest;
    canvas.drawRect(Offset.zero & size, base);

    _drawMapGrid(canvas, size);
    _drawTerrainLines(canvas, size);
    _drawStationLabels(canvas, size);

    switch (layer) {
      case RadarLayer.precipitation:
        _drawPrecipitation(canvas, size);
      case RadarLayer.cloud:
        _drawCloudBands(canvas, size);
      case RadarLayer.wind:
        _drawWindField(canvas, size);
    }

    _drawScanSweep(canvas, size);
  }

  void _drawMapGrid(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = colorScheme.outline.withValues(alpha: 0.18)
      ..strokeWidth = 0.5;

    for (double x = 0; x <= size.width; x += 42) {
      final shiftedX = (x + panOffset.dx % 42);
      canvas.drawLine(
        Offset(shiftedX, 0),
        Offset(shiftedX, size.height),
        gridPaint,
      );
    }
    for (double y = 0; y <= size.height; y += 42) {
      final shiftedY = (y + panOffset.dy % 42);
      canvas.drawLine(
        Offset(0, shiftedY),
        Offset(size.width, shiftedY),
        gridPaint,
      );
    }
  }

  void _drawTerrainLines(Canvas canvas, Size size) {
    final roadPaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.28)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;

    for (var i = 0; i < 7; i++) {
      final path = Path();
      final startY = size.height * (0.12 + i * 0.12);
      path.moveTo(-20, startY);

      for (double x = 0; x <= size.width + 40; x += 44) {
        final y =
            startY +
            math.sin((x / 76) + i) * 18 +
            math.cos((x / 45) + i * 1.7) * 8;
        path.lineTo(x, y);
      }

      canvas.drawPath(path, roadPaint);
    }

    final ringPaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.22)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;
    final center = Offset(size.width * 0.53, size.height * 0.48);
    for (final radius in <double>[72, 136, 208, 286]) {
      canvas.drawCircle(center, radius, ringPaint);
    }
  }

  void _drawStationLabels(Canvas canvas, Size size) {
    final labels = <({String text, Offset offset})>[
      (text: 'NW CELL', offset: Offset(size.width * 0.18, size.height * 0.26)),
      (text: 'CORE', offset: Offset(size.width * 0.50, size.height * 0.50)),
      (text: 'SE BAND', offset: Offset(size.width * 0.70, size.height * 0.72)),
    ];

    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(
          text: label.text,
          style: TextStyle(
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.82),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, label.offset + panOffset * 0.08);
    }
  }

  void _drawPrecipitation(Canvas canvas, Size size) {
    final strength = (rainChance / 100).clamp(0.08, 0.95);
    final intensity = (precipitation / 18).clamp(0.12, 1.0);
    final accent = colorScheme.secondary;
    final centers = [
      Offset(size.width * 0.36, size.height * 0.48),
      Offset(size.width * 0.62, size.height * 0.32),
      Offset(size.width * 0.58, size.height * 0.67),
    ];

    for (var i = 0; i < centers.length; i++) {
      final radius = size.shortestSide * (0.22 + i * 0.06) * strength;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: 0.42 * intensity),
            accent.withValues(alpha: 0.18 * intensity),
            accent.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: centers[i], radius: radius));
      canvas.drawCircle(centers[i], radius, paint);
    }
  }

  void _drawCloudBands(Canvas canvas, Size size) {
    final cloudPaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    for (var i = 0; i < 5; i++) {
      final path = Path();
      final y = size.height * (0.18 + i * 0.16);
      path.moveTo(-40, y);
      path.cubicTo(
        size.width * 0.25,
        y - 80,
        size.width * 0.52,
        y + 80,
        size.width + 40,
        y - 20,
      );
      path.lineTo(size.width + 40, y + 70);
      path.cubicTo(
        size.width * 0.62,
        y + 120,
        size.width * 0.26,
        y + 12,
        -40,
        y + 74,
      );
      path.close();
      canvas.drawPath(path, cloudPaint);
    }
  }

  void _drawWindField(Canvas canvas, Size size) {
    final windPaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.55)
      ..strokeWidth = 1
      ..strokeCap = StrokeCap.square;
    final angle = (windDirection - 90) * math.pi / 180;
    final direction = Offset(math.cos(angle), math.sin(angle));

    for (double y = 42; y < size.height; y += 56) {
      for (double x = 34; x < size.width; x += 72) {
        final start = Offset(x, y);
        final end = start + direction * 24;
        canvas.drawLine(start, end, windPaint);
        canvas.drawLine(
          end,
          end - direction * 8 + Offset(-direction.dy, direction.dx) * 5,
          windPaint,
        );
      }
    }
  }

  void _drawScanSweep(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final radius = size.longestSide * 0.72;
    final angle = scanProgress * math.pi * 2;
    final sweepPaint = Paint()
      ..shader = SweepGradient(
        startAngle: angle - 0.36,
        endAngle: angle,
        colors: [
          colorScheme.primary.withValues(alpha: 0),
          colorScheme.primary.withValues(alpha: 0.16),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, radius, sweepPaint);

    final linePaint = Paint()
      ..color = colorScheme.primary.withValues(alpha: 0.36)
      ..strokeWidth = 0.8;
    final endpoint = center + Offset(math.cos(angle), math.sin(angle)) * radius;
    canvas.drawLine(center, endpoint, linePaint);
  }

  @override
  bool shouldRepaint(covariant RadarPainter oldDelegate) {
    return colorScheme != oldDelegate.colorScheme ||
        layer != oldDelegate.layer ||
        rainChance != oldDelegate.rainChance ||
        precipitation != oldDelegate.precipitation ||
        windDirection != oldDelegate.windDirection ||
        scanProgress != oldDelegate.scanProgress ||
        panOffset != oldDelegate.panOffset;
  }
}

class CrosshairPainter extends CustomPainter {
  CrosshairPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.5)
      ..strokeWidth = 0.8;

    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      paint,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CrosshairPainter oldDelegate) {
    return color != oldDelegate.color;
  }
}

class _MapIconButton extends StatelessWidget {
  const _MapIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        iconSize: 18,
        color: colorScheme.primary,
        onPressed: onPressed,
        icon: Icon(icon),
      ),
    );
  }
}

class _PanelSection extends StatelessWidget {
  const _PanelSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      padding: const EdgeInsets.all(32),
      child: child,
    );
  }
}

class _DataScale extends StatelessWidget {
  const _DataScale({
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.color,
  });

  final String label;
  final String valueLabel;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Text(valueLabel, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 18,
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topCenter,
                child: Container(height: 1, color: colorScheme.outlineVariant),
              ),
              Align(
                alignment: Alignment.topLeft,
                child: FractionallySizedBox(
                  widthFactor: value.clamp(0, 1),
                  child: Container(height: 2, color: color),
                ),
              ),
              Positioned(
                left: 0,
                bottom: 0,
                child: Text(
                  'LGT',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Center(
                  child: Text(
                    'MOD',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: 10,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Text(
                  'HVY',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colorScheme.outlineVariant, width: 0.5),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(letterSpacing: 1.6),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
