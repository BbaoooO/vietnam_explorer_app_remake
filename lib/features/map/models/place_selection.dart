import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../../core/models/tourism_place.dart';

class RouteLocation {
  const RouteLocation({
    required this.place,
    this.name,
    this.address,
    this.coordinates,
  });

  final TourismPlace? place;
  final String? name;
  final String? address;
  final LatLng? coordinates;

  LatLng? get position => place?.position ?? coordinates;

  String get displayName => place?.name ?? name ?? 'Selected location';

  String get displayAddress => address ?? place?.province ?? '';

  factory RouteLocation.fromPlace(TourismPlace place) {
    return RouteLocation(
      place: place,
      name: place.name,
      address: place.province,
      coordinates: place.position,
    );
  }

  factory RouteLocation.fromOsm(Map<String, dynamic> json) {
    final address = json['display_name']?.toString() ?? '';

    return RouteLocation(
      place: null,
      name: json['name']?.toString().isNotEmpty == true
          ? json['name'].toString()
          : address.split(',').first,
      address: address,
      coordinates: LatLng(
        double.parse(json['lat'].toString()),
        double.parse(json['lon'].toString()),
      ),
    );
  }

  factory RouteLocation.currentLocation(LatLng position) {
    return RouteLocation(
      place: null,
      name: 'Your location',
      coordinates: position,
    );
  }

  factory RouteLocation.fromCoordinates(
    LatLng position, {
    String name = 'Dropped pin',
    String address = '',
  }) {
    return RouteLocation(
      place: null,
      name: name,
      address: address,
      coordinates: position,
    );
  }
}
