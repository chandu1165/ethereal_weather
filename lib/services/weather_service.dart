import 'dart:convert';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import '../models/location_model.dart';
import 'storage_service.dart';

class WeatherService {
  final StorageService _storageService = StorageService();

  static const String currentLocationName = 'Current Location';

  static const List<String> popularLocations = [
    'New Delhi',
    'London',
    'New York',
    'Tokyo',
    'Dubai',
    'Singapore',
    'Paris',
    'Sydney',
    'Mumbai',
    'Toronto',
    'Cape Town',
    'São Paulo',
  ];

  static final LocationModel defaultLocation = LocationModel(
    name: 'Fallback Location',
    latitude: 0,
    longitude: 0,
  );

  static const Duration _requestTimeout = Duration(seconds: 12);

  Future<LocationModel?> searchCity(String cityName) async {
    final query = cityName.trim();
    if (query.isEmpty) return null;

    final url = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': query,
      'count': '5',
      'language': 'en',
      'format': 'json',
    });

    try {
      final response = await http.get(url).timeout(_requestTimeout);
      if (response.statusCode != 200) return null;

      final body = json.decode(response.body) as Map<String, dynamic>;
      final results = body['results'] as List<dynamic>?;
      if (results == null || results.isEmpty) return null;

      final result = results.first as Map<String, dynamic>;
      final nameParts = <String>[
        if (result['name'] != null) result['name'].toString(),
        if (result['admin1'] != null) result['admin1'].toString(),
        if (result['country'] != null) result['country'].toString(),
      ];

      return LocationModel(
        name: nameParts.toSet().join(', '),
        latitude: (result['latitude'] as num).toDouble(),
        longitude: (result['longitude'] as num).toDouble(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<LocationModel> locationFromCoordinates({
    required double latitude,
    required double longitude,
  }) async {
    final name = await resolvePlaceName(latitude, longitude);
    return LocationModel(name: name, latitude: latitude, longitude: longitude);
  }

  Future<LocationModel?> locationFromIp() async {
    final url = Uri.https('ipapi.co', '/json/');

    try {
      final response = await http.get(url).timeout(_requestTimeout);
      if (response.statusCode != 200) return null;

      final body = json.decode(response.body) as Map<String, dynamic>;
      final latitude = (body['latitude'] as num?)?.toDouble();
      final longitude = (body['longitude'] as num?)?.toDouble();
      if (latitude == null || longitude == null) return null;

      final name = _compactName([
        body['city']?.toString(),
        body['region']?.toString(),
        body['country_name']?.toString(),
      ]);

      return LocationModel(
        name: name ?? 'Approximate Location',
        latitude: latitude,
        longitude: longitude,
      );
    } catch (_) {
      return null;
    }
  }

  Future<String> resolvePlaceName(double latitude, double longitude) async {
    final nativeName = await _resolveNativePlaceName(latitude, longitude);
    if (nativeName != null) return nativeName;

    final webName = await _resolveWebPlaceName(latitude, longitude);
    if (webName != null) return webName;

    return 'Current Location (${latitude.toStringAsFixed(2)}, ${longitude.toStringAsFixed(2)})';
  }

  Future<String?> _resolveNativePlaceName(
    double latitude,
    double longitude,
  ) async {
    try {
      final placemarks = await placemarkFromCoordinates(
        latitude,
        longitude,
      ).timeout(_requestTimeout);
      if (placemarks.isEmpty) return null;

      final place = placemarks.first;
      return _compactName([
        place.locality,
        place.subAdministrativeArea,
        place.administrativeArea,
        place.country,
      ]);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _resolveWebPlaceName(
    double latitude,
    double longitude,
  ) async {
    final url =
        Uri.https('api.bigdatacloud.net', '/data/reverse-geocode-client', {
          'latitude': latitude.toString(),
          'longitude': longitude.toString(),
          'localityLanguage': 'en',
        });

    try {
      final response = await http.get(url).timeout(_requestTimeout);
      if (response.statusCode != 200) return null;

      final body = json.decode(response.body) as Map<String, dynamic>;
      return _compactName([
        body['city']?.toString(),
        body['locality']?.toString(),
        body['principalSubdivision']?.toString(),
        body['countryName']?.toString(),
      ]);
    } catch (_) {
      return null;
    }
  }

  String? _compactName(List<String?> parts) {
    final cleaned = <String>[];
    for (final part in parts) {
      final value = part?.trim();
      if (value == null || value.isEmpty) continue;
      if (cleaned.any(
        (existing) => existing.toLowerCase() == value.toLowerCase(),
      )) {
        continue;
      }
      cleaned.add(value);
    }

    return cleaned.isEmpty ? null : cleaned.join(', ');
  }

  Future<Map<String, dynamic>> getWeather(
    double latitude,
    double longitude,
  ) async {
    final url = Uri.parse(
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=$latitude'
      '&longitude=$longitude'
      '&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m,wind_direction_10m'
      '&hourly=temperature_2m,weather_code,precipitation_probability'
      '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max'
      '&timezone=auto',
    );

    try {
      final response = await http.get(url).timeout(_requestTimeout);
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        data['_meta'] = {
          'cached': false,
          'fetchedAt': DateTime.now().toIso8601String(),
        };
        await _storageService.saveCachedWeather(
          latitude: latitude,
          longitude: longitude,
          weather: data,
        );
        return data;
      } else {
        throw Exception('Failed to load weather data');
      }
    } catch (e) {
      final cached = await _storageService.getCachedWeather(
        latitude: latitude,
        longitude: longitude,
      );
      if (cached != null) {
        cached['_meta'] = {
          ...(cached['_meta'] as Map<String, dynamic>? ?? {}),
          'cached': true,
        };
        return cached;
      }
      throw Exception('Error fetching weather: $e');
    }
  }

  String getWeatherDescription(int code) {
    // Basic mapping of WMO Weather interpretation codes
    switch (code) {
      case 0:
        return 'Clear Sky';
      case 1:
        return 'Mainly Clear';
      case 2:
        return 'Partly Cloudy';
      case 3:
        return 'Overcast';
      case 45:
      case 48:
        return 'Foggy';
      case 51:
      case 53:
      case 55:
        return 'Drizzle';
      case 56:
      case 57:
        return 'Freezing Drizzle';
      case 61:
      case 63:
      case 65:
        return 'Rain';
      case 66:
      case 67:
        return 'Freezing Rain';
      case 71:
      case 73:
      case 75:
        return 'Snow';
      case 77:
        return 'Snow Grains';
      case 80:
      case 81:
      case 82:
        return 'Rain Showers';
      case 85:
      case 86:
        return 'Snow Showers';
      case 95:
      case 96:
      case 99:
        return 'Thunderstorm';
      default:
        return 'Unknown';
    }
  }

  String getWeatherIcon(int code) {
    switch (code) {
      case 0:
        return 'clear_day';
      case 1:
      case 2:
      case 3:
        return 'partly_cloudy_day';
      case 45:
      case 48:
        return 'foggy';
      case 51:
      case 53:
      case 55:
      case 56:
      case 57:
      case 61:
      case 63:
      case 65:
      case 66:
      case 67:
      case 80:
      case 81:
      case 82:
        return 'rainy';
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return 'snowing';
      case 95:
      case 96:
      case 99:
        return 'thunderstorm';
      default:
        return 'cloud';
    }
  }
}
