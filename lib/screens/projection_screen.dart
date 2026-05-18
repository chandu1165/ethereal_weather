import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../services/weather_service.dart';
import '../models/location_model.dart';
import '../providers/location_provider.dart';
import '../widgets/editorial_loading.dart';

class ProjectionScreen extends StatefulWidget {
  const ProjectionScreen({super.key});

  @override
  State<ProjectionScreen> createState() => _ProjectionScreenState();
}

class _ProjectionScreenState extends State<ProjectionScreen> {
  final WeatherService _weatherService = WeatherService();
  bool _isLoading = true;
  String _errorMsg = '';
  List<Map<String, dynamic>> _forecast = [];
  LocationModel? _lastKnownLocation;
  bool _isCached = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchForecastData();
    });
  }

  Future<void> _fetchForecastData() async {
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
      _lastKnownLocation = targetLocation ?? resolvedLocation;

      final data = await _weatherService.getWeather(
        resolvedLocation.latitude,
        resolvedLocation.longitude,
      );
      final meta = data['_meta'] as Map<String, dynamic>? ?? {};
      final daily = data['daily'];
      final rainChances = daily['precipitation_probability_max'] as List?;

      List<Map<String, dynamic>> parsedForecast = [];
      for (int i = 0; i < (daily['time'] as List).length; i++) {
        DateTime date = DateTime.parse(daily['time'][i]);
        String dayName = (i == 0) ? 'Today' : DateFormat('EEEE').format(date);

        parsedForecast.add({
          'day': dayName,
          'icon': _getIconData(
            _weatherService.getWeatherIcon(daily['weather_code'][i]),
          ),
          'high': (daily['temperature_2m_max'][i] as num).round(),
          'low': (daily['temperature_2m_min'][i] as num).round(),
          'rainChance': ((rainChances?[i] ?? 0) as num).round(),
        });
      }

      if (mounted) {
        setState(() {
          _forecast = parsedForecast;
          _isCached = meta['cached'] == true;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMsg =
              'Unable to load forecast. Check your connection and try again.';
          _isLoading = false;
        });
      }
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

  @override
  Widget build(BuildContext context) {
    final locationProvider = context.watch<LocationProvider>();
    if (locationProvider.selectedLocation != null &&
        locationProvider.selectedLocation != _lastKnownLocation &&
        !_isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchForecastData();
      });
    }

    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const EditorialLoading(label: 'Loading 7-day projection');
    }

    if (_errorMsg.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Error: $_errorMsg',
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _fetchForecastData,
              child: Text(
                'Retry',
                style: TextStyle(color: colorScheme.primary),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 560;

        return ListView(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 18.0 : 32.0,
            vertical: 24.0,
          ),
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: colorScheme.primary, width: 0.5),
                ),
              ),
              padding: const EdgeInsets.only(bottom: 16),
              margin: EdgeInsets.only(bottom: compact ? 28 : 48),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        '7-DAY PROJECTION',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (_isCached)
                        Text(
                          'CACHED',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: colorScheme.secondary),
                        ),
                    ],
                  ),
                  Icon(
                    Icons.calendar_month,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),

            ..._forecast.map((day) {
              return _ForecastRow(day: day, compact: compact);
            }),
          ],
        );
      },
    );
  }
}

class _ForecastRow extends StatelessWidget {
  const _ForecastRow({required this.day, required this.compact});

  final Map<String, dynamic> day;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (compact) {
      return Container(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colorScheme.primary, width: 0.5),
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    day['day'].toString().toUpperCase(),
                    style: Theme.of(
                      context,
                    ).textTheme.bodyMedium?.copyWith(letterSpacing: 2),
                  ),
                ),
                Icon(day['icon'], color: colorScheme.primary, size: 28),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${day['high']}',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${day['low']}',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                _RainChance(value: day['rainChance']),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              day['day'].toString().toUpperCase(),
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(letterSpacing: 2),
            ),
          ),
          Expanded(
            child: Icon(day['icon'], color: colorScheme.primary, size: 28),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '${day['high']}',
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${day['low']}',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                _RainChance(value: day['rainChance']),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RainChance extends StatelessWidget {
  const _RainChance({required this.value});

  final dynamic value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.water_drop_outlined,
          size: 14,
          color: colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(
          '$value%',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
