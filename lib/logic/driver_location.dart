import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

class DriverLocationService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static StreamSubscription<Position>? _locationSubscription;

  // Get the signed-in driver's UID
  static String? get uid => _auth.currentUser?.uid;

  // Check location services and permissions
  static Future<bool> checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception('Please enable your device location services.');
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Location permission was denied.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
        'Enable it in your device settings.',
      );
    }

    return true;
  }

  // Get the driver's current location
  static Future<Map<String, double>> getCurrentLocation() async {
    await checkLocationPermission();

    Position position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );

    return {
      'longitude': position.longitude,
      'latitude': position.latitude,
    };
  }

  // Save the driver's location to Firestore
  static Future<void> updateLocation(Position position) async {
    final driverUid = uid;

    if (driverUid == null) {
      throw Exception('You must sign in to update your location.');
    }

    await _db.collection('driverProfiles').doc(driverUid).update({
      'location': {
        'longitude': position.longitude,
        'latitude': position.latitude,
      },
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  // Start automatically tracking and updating the driver's location
  static Future<void> startTracking() async {
    final driverUid = uid;

    if (driverUid == null) {
      throw Exception('You must sign in to start location tracking.');
    }

    await checkLocationPermission();

    // Stop an existing tracking session before starting another
    await stopTracking();

    // Get and save the driver's current location immediately
    Position currentPosition = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );

    await updateLocation(currentPosition);

    // Continue updating whenever the driver moves
    const LocationSettings settings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _locationSubscription = Geolocator.getPositionStream(
      locationSettings: settings,
    ).listen(
      (Position position) async {
        try {
          await updateLocation(position);
        } catch (e) {
          print('Could not update driver location: $e');
        }
      },
      onError: (error) {
        print('Driver location tracking error: $error');
      },
    );
  }

  // Stop receiving location updates
  static Future<void> stopTracking() async {
    await _locationSubscription?.cancel();
    _locationSubscription = null;
  }

  // Check whether tracking is currently active
  static bool get isTracking => _locationSubscription != null;
}