import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/location_model.dart';

class StorageService {
  static const String _locationsKey = 'saved_locations';
  static const String _weatherCachePrefix = 'weather_cache_';

  Future<List<LocationModel>> getSavedLocations() async {
    final prefs = await SharedPreferences.getInstance();
    final String? locationsJson = prefs.getString(_locationsKey);

    if (locationsJson == null) {
      return [];
    }

    try {
      final List<dynamic> decodedList = json.decode(locationsJson);
      return decodedList.map((item) => LocationModel.fromMap(item)).toList();
    } catch (e) {
      return [];
    }
  }

  Future<void> saveLocation(LocationModel location) async {
    final prefs = await SharedPreferences.getInstance();
    final List<LocationModel> currentLocations = await getSavedLocations();

    currentLocations.removeWhere(
      (loc) =>
          loc.name.toLowerCase() == location.name.toLowerCase() ||
          (loc.latitude == location.latitude &&
              loc.longitude == location.longitude),
    );
    currentLocations.add(location);

    final String encodedList = json.encode(
      currentLocations.map((loc) => loc.toMap()).toList(),
    );
    await prefs.setString(_locationsKey, encodedList);
  }

  Future<void> removeLocation(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final List<LocationModel> currentLocations = await getSavedLocations();

    currentLocations.removeWhere((loc) => loc.name == name);

    final String encodedList = json.encode(
      currentLocations.map((loc) => loc.toMap()).toList(),
    );
    await prefs.setString(_locationsKey, encodedList);
  }

  Future<Map<String, dynamic>?> getCachedWeather({
    required double latitude,
    required double longitude,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedJson = prefs.getString(_weatherCacheKey(latitude, longitude));
    if (cachedJson == null) return null;

    try {
      final decoded = json.decode(cachedJson);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCachedWeather({
    required double latitude,
    required double longitude,
    required Map<String, dynamic> weather,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _weatherCacheKey(latitude, longitude),
      json.encode(weather),
    );
  }

  String _weatherCacheKey(double latitude, double longitude) {
    return '$_weatherCachePrefix${latitude.toStringAsFixed(3)}_${longitude.toStringAsFixed(3)}';
  }
}
