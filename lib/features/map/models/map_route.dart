import 'package:google_maps_flutter/google_maps_flutter.dart';

enum MapTravelMode { driving, motorcycle, walking, transit, flight }

extension MapTravelModeExtension on MapTravelMode {
  String get label => switch (this) {
    MapTravelMode.driving => 'Car',
    MapTravelMode.motorcycle => 'Motorcycle',
    MapTravelMode.walking => 'Walk',
    MapTravelMode.transit => 'Transit',
    MapTravelMode.flight => 'Flight',
  };

  String get costing => switch (this) {
    MapTravelMode.driving => 'auto',
    MapTravelMode.motorcycle => 'motorcycle',
    MapTravelMode.walking => 'pedestrian',
    MapTravelMode.transit => 'multimodal',
    MapTravelMode.flight => throw UnsupportedError(
      'Flight uses a separate routing calculation.',
    ),
  };

  bool get supportsNavigation =>
      this == MapTravelMode.driving ||
      this == MapTravelMode.motorcycle ||
      this == MapTravelMode.walking;
}

String formatRouteDistance(double meters) {
  if (meters < 1000) {
    return '${meters.round()} m';
  }

  return '${(meters / 1000).toStringAsFixed(1)} km';
}

String formatRouteDuration(double seconds) {
  final totalMinutes = (seconds / 60).ceil();

  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;

  if (hours == 0) return '$minutes min';
  if (minutes == 0) return '$hours hr';

  return '$hours hr $minutes min';
}

class MapRouteStep {
  const MapRouteStep({
    required this.instruction,
    required this.position,
    required this.distance,
    required this.duration,
  });

  final String instruction;
  final LatLng position;
  final double distance;
  final double duration;

  String get distanceText => formatRouteDistance(distance);

  String get durationText => formatRouteDuration(duration);
}

class FlightAirport {
  const FlightAirport({
    required this.code,
    required this.name,
    required this.position,
  });

  final String code;
  final String name;
  final LatLng position;
}

class FlightJourney {
  const FlightJourney({
    required this.departure,
    required this.arrival,
    required this.roadToAirport,
    required this.roadFromAirport,
    required this.flightDistance,
    required this.flightDuration,
    required this.airportDuration,
  });

  final FlightAirport departure;
  final FlightAirport arrival;

  final MapRoute roadToAirport;
  final MapRoute roadFromAirport;

  final double flightDistance;
  final double flightDuration;
  final double airportDuration;

  List<LatLng> get flightPoints => [departure.position, arrival.position];

  double get totalDistance =>
      roadToAirport.distance + flightDistance + roadFromAirport.distance;

  double get totalDuration =>
      roadToAirport.duration +
      flightDuration +
      airportDuration +
      roadFromAirport.duration;
}

class MapRoute {
  const MapRoute({
    required this.points,
    required this.steps,
    required this.distance,
    required this.duration,
    this.flightJourney,
  });

  final List<LatLng> points;
  final List<MapRouteStep> steps;

  final double distance;
  final double duration;

  final FlightJourney? flightJourney;

  bool get isFlight => flightJourney != null;

  String get distanceText => formatRouteDistance(distance);

  String get durationText => formatRouteDuration(duration);
}
