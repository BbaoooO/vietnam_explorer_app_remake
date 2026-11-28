import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/place_selection.dart';
import 'map_exception.dart';

class OsmSearchService {
  static const _host = String.fromEnvironment(
    'OSM_GEOCODING_HOST',
    defaultValue: 'nominatim.openstreetmap.org',
  );

  static const _headers = {
    'User-Agent': 'VietnamExplorerApp/1.0 (Flutter educational project)',
    'Accept': 'application/json',
    'Accept-Language': 'vi,en',
  };

  static final _cache = <String, List<RouteLocation>>{};
  static DateTime? _lastRequest;
  static bool _busy = false;

  static Future<T> _request<T>(Future<T> Function() action) async {
    if (_busy) {
      throw const MapRoutesException('Another search is in progress.');
    }

    _busy = true;

    try {
      final last = _lastRequest;

      if (last != null) {
        final elapsed = DateTime.now().difference(last).inMilliseconds;

        if (elapsed < 1100) {
          await Future.delayed(Duration(milliseconds: 1100 - elapsed));
        }
      }

      _lastRequest = DateTime.now();

      return await action();
    } finally {
      _busy = false;
    }
  }

  static Future<List<RouteLocation>> search(String query) async {
    final value = query.trim();

    if (value.isEmpty) return [];

    final key = value.toLowerCase();

    final cached = _cache[key];
    if (cached != null) return cached;

    return _request(() async {
      final uri = Uri.https(_host, '/search', {
        'q': value,
        'format': 'jsonv2',
        'countrycodes': 'vn',
        'addressdetails': '1',
        'limit': '10',
      });

      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw const MapRoutesException('Could not search OpenStreetMap.');
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes)) as List;

      final results = data
          .map((item) => RouteLocation.fromOsm(Map<String, dynamic>.from(item)))
          .toList();

      if (_cache.length >= 100) {
        _cache.remove(_cache.keys.first);
      }

      _cache[key] = results;

      return results;
    });
  }

  static Future<String> reverseGeocode(LatLng position) async {
    return _request(() async {
      final uri = Uri.https(_host, '/reverse', {
        'format': 'jsonv2',
        'lat': '${position.latitude}',
        'lon': '${position.longitude}',
        'zoom': '18',
        'addressdetails': '1',
      });

      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) {
        throw const MapRoutesException('Could not find the address.');
      }

      final data = jsonDecode(utf8.decode(response.bodyBytes));

      return data['display_name']?.toString() ??
          '${position.latitude}, ${position.longitude}';
    });
  }
}
