import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'api_service.dart';

/// Service for handling location tracking
class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();
  
  StreamSubscription<Position>? _positionStream;
  Timer? _updateTimer;
  bool _isTracking = false;
  double? _currentLatitude;
  double? _currentLongitude;
  
  /// Check and request location permissions
  static Future<bool> checkAndRequestPermission() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('Location services are disabled');
        return false;
      }
      
      // Check permission
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          debugPrint('Location permission denied');
          return false;
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        debugPrint('Location permission permanently denied');
        return false;
      }
      
      return true;
    } catch (e) {
      debugPrint('Error checking location permission: $e');
      return false;
    }
  }
  
  /// Get current position
  static Future<Position?> getCurrentPosition() async {
    try {
      final hasPermission = await checkAndRequestPermission();
      if (!hasPermission) return null;
      
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
    } catch (e) {
      debugPrint('Error getting current position: $e');
      return null;
    }
  }
  
  /// Start tracking location and updating to database every 5 seconds
  static Future<void> startLocationTracking() async {
    final instance = LocationService._internal();
    if (instance._isTracking) {
      debugPrint('Location tracking already started');
      return;
    }
    
    final hasPermission = await checkAndRequestPermission();
    if (!hasPermission) {
      debugPrint('Cannot start location tracking - permission denied');
      return;
    }
    
    instance._isTracking = true;
    
    // Get initial position
    final position = await getCurrentPosition();
    if (position != null) {
      instance._currentLatitude = position.latitude;
      instance._currentLongitude = position.longitude;
      await _updateLocationToServer(position.latitude, position.longitude);
    }
    
    // Start listening to position updates
    // For geolocator 11.x, use LocationSettings with 'accuracy' not 'desiredAccuracy'
    instance._positionStream = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) {
      instance._currentLatitude = position.latitude;
      instance._currentLongitude = position.longitude;
      debugPrint('Location updated: ${position.latitude}, ${position.longitude}');
    });
    
    // Start timer to update location every 5 seconds
    instance._updateTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (instance._currentLatitude != null && instance._currentLongitude != null) {
        await _updateLocationToServer(instance._currentLatitude!, instance._currentLongitude!);
      }
    });
    
    debugPrint('Location tracking started');
  }
  
  /// Stop tracking location
  static void stopLocationTracking() {
    final instance = LocationService._internal();
    instance._positionStream?.cancel();
    instance._updateTimer?.cancel();
    instance._isTracking = false;
    instance._currentLatitude = null;
    instance._currentLongitude = null;
    debugPrint('Location tracking stopped');
  }
  
  /// Update location to server
  static Future<void> _updateLocationToServer(double latitude, double longitude) async {
    try {
      final response = await ApiService.updateLocation(
        latitude: latitude,
        longitude: longitude,
      );
      if (response.success) {
        debugPrint('Location updated to server: $latitude, $longitude');
      } else {
        debugPrint('Failed to update location: ${response.message}');
      }
    } catch (e) {
      debugPrint('Error updating location to server: $e');
    }
  }
  
  /// Get current location
  static double? get currentLatitude => LocationService._internal()._currentLatitude;
  static double? get currentLongitude => LocationService._internal()._currentLongitude;
  
  /// Check if tracking is active
  static bool get isTracking => LocationService._internal()._isTracking;
}
