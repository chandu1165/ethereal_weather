import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/location_model.dart';
import '../providers/location_provider.dart';
import '../services/weather_service.dart';
import '../widgets/editorial_loading.dart';

class ObserveScreen extends StatefulWidget {
  const ObserveScreen({super.key});

  @override
  State<ObserveScreen> createState() => _ObserveScreenState();
}

class _ObserveScreenState extends State<ObserveScreen> {
  final WeatherService _weatherService = WeatherService();

  bool _isLoading = true;
  String _locationName = 'Detecting...';
  String _errorMsg = '';

  Map<String, dynamic>? _weatherData;
  LocationModel? _lastKnownLocation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchWeatherData();
    });
  }

  Future<void> _fetchWeatherData() async {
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
      _locationName = resolvedLocation.name;
      _lastKnownLocation = targetLocation ?? resolvedLocation;

      _weatherData = await _weatherService.getWeather(
        resolvedLocation.latitude,
        resolvedLocation.longitude,
      );
    } catch (_) {
      _errorMsg =
          'Unable to load weather. Check your connection and try again.';
    } finally {
      if (mounted) {
        setState(() {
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

  @override
  Widget build(BuildContext context) {
    final locationProvider = context.watch<LocationProvider>();
    if (locationProvider.selectedLocation != null &&
        locationProvider.selectedLocation != _lastKnownLocation &&
        !_isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fetchWeatherData();
      });
    }

    final colorScheme = Theme.of(context).colorScheme;

    if (_isLoading) {
      return const EditorialLoading(label: 'Resolving current weather');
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
              onPressed: _fetchWeatherData,
              child: Text(
                'Retry',
                style: TextStyle(color: colorScheme.primary),
              ),
            ),
          ],
        ),
      );
    }

    if (_weatherData == null) {
      return const Center(child: Text('No data available'));
    }

    final current = _weatherData!['current'] as Map<String, dynamic>;
    final temp = (current['temperature_2m'] as num).round();
    final feelsLike = (current['apparent_temperature'] as num).round();
    final humidity = (current['relative_humidity_2m'] as num).round();
    final windSpeed = current['wind_speed_10m'];
    final weatherCode = current['weather_code'] as int;
    final meta = _weatherData!['_meta'] as Map<String, dynamic>? ?? {};
    final isCached = meta['cached'] == true;

    final weatherDesc = _weatherService.getWeatherDescription(weatherCode);
    final weatherIcon = _weatherService.getWeatherIcon(weatherCode);
    final timeString = DateFormat('HH:mm z').format(DateTime.now());

    return RefreshIndicator(
      onRefresh: _fetchWeatherData,
      color: colorScheme.primary,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 560;
          final pagePadding = compact ? 18.0 : 24.0;

          return ListView(
            padding: EdgeInsets.symmetric(
              horizontal: pagePadding,
              vertical: 24,
            ),
            children: [
              _ObservationHeader(
                compact: compact,
                locationName: _locationName,
                observedAt: timeString,
                isCached: isCached,
              ),
              SizedBox(height: compact ? 24 : 40),
              _ObservationHero(
                compact: compact,
                temp: temp,
                weatherDesc: weatherDesc,
                icon: _getIconData(weatherIcon),
              ),
              SizedBox(height: compact ? 36 : 48),
              _MetricGrid(
                compact: compact,
                feelsLike: feelsLike,
                humidity: humidity,
                windSpeed: windSpeed,
              ),
            ],
          );
        },
      ),
    );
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

class _ObservationHeader extends StatelessWidget {
  const _ObservationHeader({
    required this.compact,
    required this.locationName,
    required this.observedAt,
    required this.isCached,
  });

  final bool compact;
  final String locationName;
  final String observedAt;
  final bool isCached;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      padding: const EdgeInsets.only(bottom: 16),
      margin: EdgeInsets.only(bottom: compact ? 28 : 40),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HeaderLocation(locationName: locationName, isCached: isCached),
                const SizedBox(height: 16),
                _ObservedAt(timeString: observedAt, alignEnd: false),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _HeaderLocation(
                    locationName: locationName,
                    isCached: isCached,
                  ),
                ),
                _ObservedAt(timeString: observedAt),
              ],
            ),
    );
  }
}

class _HeaderLocation extends StatelessWidget {
  const _HeaderLocation({required this.locationName, required this.isCached});

  final String locationName;
  final bool isCached;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            Text(
              'CURRENT LOCATION',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (isCached)
              Text(
                'CACHED',
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: colorScheme.secondary),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(locationName, style: Theme.of(context).textTheme.displaySmall),
      ],
    );
  }
}

class _ObservedAt extends StatelessWidget {
  const _ObservedAt({required this.timeString, this.alignEnd = true});

  final String timeString;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          'OBSERVED AT',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
        ),
        Text(timeString, style: Theme.of(context).textTheme.displaySmall),
      ],
    );
  }
}

class _ObservationHero extends StatelessWidget {
  const _ObservationHero({
    required this.compact,
    required this.temp,
    required this.weatherDesc,
    required this.icon,
  });

  final bool compact;
  final int temp;
  final String weatherDesc;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$temp',
                        style: Theme.of(context).textTheme.displayLarge,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          '°',
                          style: Theme.of(context).textTheme.displayMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.only(left: 16),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: colorScheme.primary, width: 0.5),
                  ),
                ),
                child: Icon(
                  icon,
                  size: 58,
                  color: colorScheme.primary.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              weatherDesc,
              style: Theme.of(context).textTheme.displayMedium,
            ),
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: compact ? 3 : 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$temp',
                      style: Theme.of(context).textTheme.displayLarge,
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '°',
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: compact ? 20 : 32),
              Text(
                weatherDesc,
                style: Theme.of(context).textTheme.displayMedium,
              ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            padding: const EdgeInsets.only(left: 16),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: colorScheme.primary, width: 0.5),
              ),
            ),
            child: Align(
              alignment: Alignment.topRight,
              child: Icon(
                icon,
                size: compact ? 58 : 84,
                color: colorScheme.primary.withValues(alpha: 0.9),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({
    required this.compact,
    required this.feelsLike,
    required this.humidity,
    required this.windSpeed,
  });

  final bool compact;
  final int feelsLike;
  final int humidity;
  final dynamic windSpeed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (compact) {
      return Column(
        children: [
          _MetricTile(
            label: 'FEELS LIKE',
            value: '$feelsLike',
            unit: '°C',
            showRightBorder: false,
          ),
          _MetricTile(
            label: 'HUMIDITY',
            value: '$humidity',
            unit: '%',
            icon: Icons.water_drop,
            progress: humidity / 100,
            showRightBorder: false,
          ),
          _MetricTile(
            label: 'WIND',
            value: '$windSpeed',
            unit: 'km/h',
            icon: Icons.air,
            showRightBorder: false,
          ),
        ],
      );
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colorScheme.primary, width: 0.5),
          bottom: BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _MetricTile(
                label: 'FEELS LIKE',
                value: '$feelsLike',
                unit: '°C',
              ),
            ),
            Expanded(
              child: _MetricTile(
                label: 'HUMIDITY',
                value: '$humidity',
                unit: '%',
                icon: Icons.water_drop,
                progress: humidity / 100,
              ),
            ),
            Expanded(
              child: _MetricTile(
                label: 'WIND',
                value: '$windSpeed',
                unit: 'km/h',
                icon: Icons.air,
                showRightBorder: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.unit,
    this.icon,
    this.progress,
    this.showRightBorder = true,
  });

  final String label;
  final String value;
  final String unit;
  final IconData? icon;
  final double? progress;
  final bool showRightBorder;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border(
          right: showRightBorder
              ? BorderSide(color: colorScheme.primary, width: 0.5)
              : BorderSide.none,
          top: showRightBorder
              ? BorderSide.none
              : BorderSide(color: colorScheme.primary, width: 0.5),
          bottom: showRightBorder
              ? BorderSide.none
              : BorderSide(color: colorScheme.primary, width: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (icon != null)
                Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
            ],
          ),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: Theme.of(context).textTheme.bodyLarge),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: progress!.clamp(0, 1),
              backgroundColor: colorScheme.outlineVariant,
              valueColor: AlwaysStoppedAnimation<Color>(colorScheme.primary),
              minHeight: 1.5,
            ),
          ],
        ],
      ),
    );
  }
}
