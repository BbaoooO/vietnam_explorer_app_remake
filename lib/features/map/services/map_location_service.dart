import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_exception.dart';

Future<void> ensureMapLocationPermission() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const MapRoutesException('Please enable GPS.');
  }

  var permission = await Geolocator.checkPermission();

  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever ||
      permission == LocationPermission.unableToDetermine) {
    throw const MapRoutesException('Location permission is required.');
  }
}

Future<LatLng> getMapLocation() async {
  await ensureMapLocationPermission();

  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    return LatLng(position.latitude, position.longitude);
  } on TimeoutException {
    throw const MapRoutesException('Could not find your location.');
  }
}

Stream<Position> watchNavigationPosition() async* {
  await ensureMapLocationPermission();

  yield* Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 5,
    ),
  );
}

double mapDistanceBetween(LatLng start, LatLng end) {
  return Geolocator.distanceBetween(
    start.latitude,
    start.longitude,
    end.latitude,
    end.longitude,
  );
}
