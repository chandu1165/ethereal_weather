import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:intl/intl.dart';
import '../services/weather_service.dart';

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

  @override
  void initState() {
    super.initState();
    _fetchWeatherData();
  }

  Future<void> _fetchWeatherData() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMsg = '';
      });

      // Request location permissions
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled.');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied');
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied');
      } 

      // Get location
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high
      );

      // Get city name
      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        _locationName = '${place.locality}, ${place.country}';
      }

      // Fetch weather
      _weatherData = await _weatherService.getWeather(position.latitude, position.longitude);

    } catch (e) {
      _errorMsg = e.toString();
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.black));
    }

    if (_errorMsg.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Error: $_errorMsg', style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: _fetchWeatherData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_weatherData == null) {
      return const Center(child: Text('No data available'));
    }

    final current = _weatherData!['current'];
    final temp = current['temperature_2m'].round();
    final feelsLike = current['apparent_temperature'].round();
    final humidity = current['relative_humidity_2m'];
    final windSpeed = current['wind_speed_10m'];
    final weatherCode = current['weather_code'];
    
    final weatherDesc = _weatherService.getWeatherDescription(weatherCode);
    final weatherIcon = _weatherService.getWeatherIcon(weatherCode);
    
    final timeString = DateFormat('HH:mm z').format(DateTime.now());

    return RefreshIndicator(
      onRefresh: _fetchWeatherData,
      color: Colors.black,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        children: [
          // Location & Meta - Asymmetrical Header
          Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.black, width: 0.5)),
            ),
            padding: const EdgeInsets.only(bottom: 16),
            margin: const EdgeInsets.bottom(64),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CURRENT LOCATION', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 4),
                      Text(_locationName, style: Theme.of(context).textTheme.displaySmall),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('OBSERVED AT', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    Text(timeString, style: Theme.of(context).textTheme.displaySmall),
                  ],
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 64),

          // Hero Observation
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$temp', style: Theme.of(context).textTheme.displayLarge),
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text('°', style: Theme.of(context).textTheme.displayMedium),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Text(weatherDesc, style: Theme.of(context).textTheme.displayMedium),
                  ],
                ),
              ),
              Expanded(
                flex: 1,
                child: Container(
                  padding: const EdgeInsets.only(left: 16),
                  decoration: const BoxDecoration(
                    border: Border(left: BorderSide(color: Colors.black, width: 0.5)),
                  ),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: Icon(
                      _getIconData(weatherIcon),
                      size: 100,
                      color: Colors.black.withOpacity(0.9),
                    ),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 64),

          // Data Grid
          Container(
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.black, width: 0.5),
                bottom: BorderSide(color: Colors.black, width: 0.5),
              ),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  // Feels Like
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(right: BorderSide(color: Colors.black, width: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('FEELS LIKE', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text('$feelsLike', style: Theme.of(context).textTheme.bodyLarge),
                              const SizedBox(width: 4),
                              Text('°C', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Humidity
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(right: BorderSide(color: Colors.black, width: 0.5)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('HUMIDITY', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                              Icon(Icons.water_drop, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text('$humidity', style: Theme.of(context).textTheme.bodyLarge),
                                  const SizedBox(width: 4),
                                  Text('%', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(
                                value: humidity / 100,
                                backgroundColor: Theme.of(context).colorScheme.outlineVariant,
                                valueColor: const AlwaysStoppedAnimation<Color>(Colors.black),
                                minHeight: 1.5,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Wind
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('WIND', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                              Icon(Icons.air, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text('$windSpeed', style: Theme.of(context).textTheme.bodyLarge),
                                  const SizedBox(width: 4),
                                  Text('km/h', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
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
