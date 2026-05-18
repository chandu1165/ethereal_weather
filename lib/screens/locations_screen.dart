import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/location_model.dart';
import '../providers/location_provider.dart';
import '../services/storage_service.dart';
import '../services/weather_service.dart';
import '../widgets/editorial_loading.dart';

class LocationsScreen extends StatefulWidget {
  final Function(LocationModel) onLocationSelected;

  const LocationsScreen({super.key, required this.onLocationSelected});

  @override
  State<LocationsScreen> createState() => _LocationsScreenState();
}

class _LocationsScreenState extends State<LocationsScreen> {
  final StorageService _storageService = StorageService();
  final WeatherService _weatherService = WeatherService();

  List<LocationModel> _savedLocations = [];
  Map<String, Map<String, dynamic>> _locationWeather = {};
  bool _isLoading = true;
  String? _busyCity;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() {
      _isLoading = true;
    });
    final locations = await _storageService.getSavedLocations();

    final weatherData = <String, Map<String, dynamic>>{};
    for (final loc in locations) {
      try {
        final data = await _weatherService.getWeather(
          loc.latitude,
          loc.longitude,
        );
        final current = data['current'] as Map<String, dynamic>;
        final daily = data['daily'] as Map<String, dynamic>;
        final rainChances = daily['precipitation_probability_max'] as List?;
        final weatherCode = current['weather_code'] as int;
        final meta = data['_meta'] as Map<String, dynamic>? ?? {};

        weatherData[loc.name] = {
          'temp': (current['temperature_2m'] as num).round(),
          'icon': _weatherService.getWeatherIcon(weatherCode),
          'condition': _weatherService.getWeatherDescription(weatherCode),
          'high': (daily['temperature_2m_max'][0] as num).round(),
          'low': (daily['temperature_2m_min'][0] as num).round(),
          'rainChance': ((rainChances?.first ?? 0) as num).round(),
          'cached': meta['cached'] == true,
        };
      } catch (_) {
        weatherData[loc.name] = {
          'temp': '--',
          'icon': 'cloud',
          'condition': 'Unavailable',
          'high': '--',
          'low': '--',
          'rainChance': '--',
          'cached': false,
        };
      }
    }

    if (mounted) {
      setState(() {
        _savedLocations = locations;
        _locationWeather = weatherData;
        _isLoading = false;
      });
    }
  }

  Future<void> _selectQuickLocation(String city) async {
    setState(() {
      _busyCity = city;
    });

    final loc = await context.read<LocationProvider>().searchAndSetCity(city);

    if (!mounted) return;

    setState(() {
      _busyCity = null;
    });

    if (loc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$city weather is not available right now'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    widget.onLocationSelected(loc);
    await _loadLocations();
  }

  Future<void> _removeLocation(String name) async {
    await _storageService.removeLocation(name);
    if (mounted) {
      context.read<LocationProvider>().clearSelectedLocationIfNamed(name);
    }
    _loadLocations();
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
    final colorScheme = Theme.of(context).colorScheme;

    return RefreshIndicator(
      onRefresh: _loadLocations,
      color: colorScheme.primary,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        children: [
          _buildHeader(context, colorScheme),
          const SizedBox(height: 20),
          _buildQuickPicker(context, colorScheme),
          const SizedBox(height: 28),
          if (_isLoading)
            const SizedBox(
              height: 420,
              child: EditorialLoading(label: 'Refreshing saved places'),
            )
          else if (_savedLocations.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 36),
              child: Center(
                child: Text(
                  'No saved locations yet.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            ..._savedLocations.map((loc) {
              final weather = _locationWeather[loc.name] ?? {};
              final timeString = DateFormat('HH:mm').format(DateTime.now());

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () {
                    context.read<LocationProvider>().setSelectedLocation(loc);
                    widget.onLocationSelected(loc);
                  },
                  child: _buildLocationCard(
                    context,
                    loc,
                    timeString,
                    weather,
                    _getIconData(weather['icon'] ?? 'cloud'),
                    colorScheme,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme colorScheme) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colorScheme.outlineVariant)),
      ),
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            'GLOBAL LOCATIONS',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Icon(Icons.travel_explore, color: colorScheme.secondary),
        ],
      ),
    );
  }

  Widget _buildQuickPicker(BuildContext context, ColorScheme colorScheme) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QUICK PICK',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WeatherService.popularLocations.map((city) {
              final isBusy = _busyCity == city;
              return OutlinedButton(
                onPressed: isBusy ? null : () => _selectQuickLocation(city),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.primary,
                  side: BorderSide(color: colorScheme.outlineVariant),
                  shape: const RoundedRectangleBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                child: isBusy
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colorScheme.primary,
                        ),
                      )
                    : Text(city),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(String name) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: Text(
          'Remove Location',
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        content: Text(
          'Do you want to remove $name from your saved locations?',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _removeLocation(name);
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationCard(
    BuildContext context,
    LocationModel location,
    String time,
    Map<String, dynamic> weather,
    IconData icon,
    ColorScheme colorScheme,
  ) {
    final temp = weather['temp'] ?? '--';
    final condition = weather['condition'] ?? 'Unavailable';
    final high = weather['high'] ?? '--';
    final low = weather['low'] ?? '--';
    final rainChance = weather['rainChance'] ?? '--';
    final cached = weather['cached'] == true;

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;

        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: colorScheme.outlineVariant),
            color: colorScheme.surface,
          ),
          padding: const EdgeInsets.fromLTRB(18, 16, 10, 16),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _LocationCardTop(
                      location: location,
                      condition: condition,
                      cached: cached,
                      colorScheme: colorScheme,
                      onRemove: () => _showDeleteDialog(location.name),
                    ),
                    const SizedBox(height: 16),
                    _LocationWeatherLine(
                      temp: temp,
                      icon: icon,
                      high: high,
                      low: low,
                      rainChance: rainChance,
                    ),
                    const SizedBox(height: 10),
                    _LastUpdated(time: time),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LocationCardTop(
                            location: location,
                            condition: condition,
                            cached: cached,
                            colorScheme: colorScheme,
                            onRemove: () => _showDeleteDialog(location.name),
                          ),
                          const SizedBox(height: 10),
                          _LastUpdated(time: time),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    _LocationWeatherLine(
                      temp: temp,
                      icon: icon,
                      high: high,
                      low: low,
                      rainChance: rainChance,
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _LocationCardTop extends StatelessWidget {
  const _LocationCardTop({
    required this.location,
    required this.condition,
    required this.cached,
    required this.colorScheme,
    required this.onRemove,
  });

  final LocationModel location;
  final String condition;
  final bool cached;
  final ColorScheme colorScheme;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                location.name,
                style: Theme.of(context).textTheme.bodyLarge,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: [
                  Text(
                    condition.toUpperCase(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (cached)
                    Text(
                      'CACHED',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: colorScheme.secondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Remove',
          icon: Icon(
            Icons.close,
            size: 20,
            color: colorScheme.onSurfaceVariant,
          ),
          onPressed: onRemove,
        ),
      ],
    );
  }
}

class _LocationWeatherLine extends StatelessWidget {
  const _LocationWeatherLine({
    required this.temp,
    required this.icon,
    required this.high,
    required this.low,
    required this.rainChance,
  });

  final dynamic temp;
  final IconData icon;
  final dynamic high;
  final dynamic low;
  final dynamic rainChance;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Icon(icon, size: 30, color: colorScheme.primary),
        Text('$temp°', style: Theme.of(context).textTheme.displaySmall),
        _MiniMetric(label: 'H/L', value: '$high/$low°'),
        _MiniMetric(label: 'RAIN', value: '$rainChance%'),
      ],
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
            fontSize: 10,
          ),
        ),
        Text(value, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _LastUpdated extends StatelessWidget {
  const _LastUpdated({required this.time});

  final String time;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Text(
      'Last updated $time',
      style: Theme.of(
        context,
      ).textTheme.labelSmall?.copyWith(color: colorScheme.onSurfaceVariant),
    );
  }
}
