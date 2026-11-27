import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

class LocalSnapshot {
  const LocalSnapshot({
    required this.place,
    required this.temperatureC,
    required this.weatherCode,
  });

  final String place;
  final double temperatureC;
  final int weatherCode;

  String get tempLabel => '${temperatureC.round()}°C';

  /// Mã thời tiết WMO của Open-Meteo -> icon.
  IconData get icon {
    final c = weatherCode;
    if (c == 0) return Icons.wb_sunny_rounded;
    if (c <= 2) return Icons.wb_cloudy_outlined;
    if (c == 3) return Icons.cloud_rounded;
    if (c == 45 || c == 48) return Icons.foggy;
    if (c >= 51 && c <= 67) return Icons.grain_rounded;
    if (c >= 71 && c <= 77) return Icons.ac_unit_rounded;
    if (c >= 80 && c <= 82) return Icons.umbrella_rounded;
    if (c >= 95) return Icons.thunderstorm_rounded;
    return Icons.cloud_queue_rounded;
  }
}

enum LocationFailure { serviceOff, denied, deniedForever, network }

class LocationException implements Exception {
  const LocationException(this.reason);
  final LocationFailure reason;
}

class LocationWeatherService {
  /// Xin quyền (nếu chưa có), lấy vị trí, tên nơi chốn và thời tiết.
  Future<LocalSnapshot> load() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationFailure.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException(LocationFailure.denied);
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(LocationFailure.deniedForever);
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    );

    try {
      final results = await Future.wait([
        _weather(position.latitude, position.longitude),
        _placeName(position.latitude, position.longitude),
      ]);
      final weather = results[0] as Map<String, dynamic>;
      return LocalSnapshot(
        place: results[1] as String,
        temperatureC: (weather['temperature_2m'] as num).toDouble(),
        weatherCode: (weather['weather_code'] as num).toInt(),
      );
    } catch (_) {
      throw const LocationException(LocationFailure.network);
    }
  }

  // Open-Meteo: miễn phí, không cần API key.
  Future<Map<String, dynamic>> _weather(double lat, double lon) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': '$lat',
      'longitude': '$lon',
      'current': 'temperature_2m,weather_code',
    });
    final res = await http.get(uri).timeout(const Duration(seconds: 12));
    if (res.statusCode != 200) throw Exception('weather ${res.statusCode}');
    return (jsonDecode(res.body)['current'] as Map).cast<String, dynamic>();
  }

  // Nominatim (OpenStreetMap): bắt buộc có User-Agent.
  Future<String> _placeName(double lat, double lon) async {
    try {
      final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
        'format': 'jsonv2',
        'lat': '$lat',
        'lon': '$lon',
        'zoom': '10',
        'accept-language': 'en',
      });
      final res = await http
          .get(uri, headers: {'User-Agent': 'vietnam_explorer_app/1.0'})
          .timeout(const Duration(seconds: 10));
      final address =
          (jsonDecode(res.body)['address'] as Map?)?.cast<String, dynamic>() ??
              {};
      final city = address['city'] ??
          address['town'] ??
          address['county'] ??
          address['state'];
      final country = address['country'];
      if (city != null && country != null) return '$city, $country';
      if (city != null) return '$city';
    } catch (_) {}
    return 'Your location';
  }
}
