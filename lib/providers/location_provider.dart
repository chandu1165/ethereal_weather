import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../models/location_model.dart';
import '../services/storage_service.dart';
import '../services/weather_service.dart';

class LocationProvider extends ChangeNotifier {
  LocationModel? _selectedLocation;
  final StorageService _storageService = StorageService();
  final WeatherService _weatherService = WeatherService();

  LocationModel? get selectedLocation => _selectedLocation;

  LocationProvider() {
    _loadInitialLocation();
  }

  Future<void> _loadInitialLocation() async {
    final deviceLocation = await useCurrentDeviceLocation(saveLocation: false);
    if (deviceLocation != null) return;

    final approximateLocation = await _weatherService.locationFromIp();
    if (approximateLocation != null) {
      _selectedLocation = approximateLocation;
      notifyListeners();
      return;
    }

    final locations = await _storageService.getSavedLocations();
    if (locations.isNotEmpty) {
      // Default to the most recently added location
      _selectedLocation = locations.last;
      notifyListeners();
      return;
    }

    _selectedLocation = WeatherService.defaultLocation;
    notifyListeners();
  }

  void setSelectedLocation(LocationModel location) {
    _selectedLocation = location;
    notifyListeners();
  }

  void clearSelectedLocationIfNamed(String name) {
    if (_selectedLocation?.name == name) {
      _selectedLocation = null;
      notifyListeners();
    }
  }

  Future<LocationModel?> searchAndSetCity(String cityName) async {
    if (cityName.trim().isEmpty) {
      return null;
    }

    final loc = await _weatherService.searchCity(cityName);
    if (loc != null) {
      await _storageService.saveLocation(loc);
      setSelectedLocation(loc);
      return loc;
    }
    return null;
  }

  Future<LocationModel?> useCurrentDeviceLocation({
    bool saveLocation = false,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      ).timeout(const Duration(seconds: 8));

      final loc = await _weatherService.locationFromCoordinates(
        latitude: position.latitude,
        longitude: position.longitude,
      );
      if (saveLocation) {
        await _storageService.saveLocation(loc);
      }
      setSelectedLocation(loc);
      return loc;
    } catch (_) {
      return null;
    }
  }
}
