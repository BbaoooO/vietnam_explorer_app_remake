import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

import '../models/map_route.dart';
import 'map_exception.dart';

class MapRoutingService {
  static const _baseUrl = String.fromEnvironment(
    'VALHALLA_URL',
    defaultValue: 'https://valhalla1.openstreetmap.de/route',
  );

  static const _overpassUrls = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.private.coffee/api/interpreter',
  ];

  static const _stopRadius = 1000;

  // ==========================
  // AIRPORT DATA
  // ==========================

  static const airports = <FlightAirport>[
    FlightAirport(
      code: 'SGN',
      name: 'Tan Son Nhat',
      position: LatLng(10.8188, 106.6520),
    ),
    FlightAirport(
      code: 'HAN',
      name: 'Noi Bai',
      position: LatLng(21.2212, 105.8070),
    ),
    FlightAirport(
      code: 'DAD',
      name: 'Da Nang',
      position: LatLng(16.0439, 108.1994),
    ),
    FlightAirport(
      code: 'HUI',
      name: 'Phu Bai',
      position: LatLng(16.4015, 107.7026),
    ),
    FlightAirport(
      code: 'CXR',
      name: 'Cam Ranh',
      position: LatLng(11.9982, 109.2190),
    ),
    FlightAirport(
      code: 'DLI',
      name: 'Lien Khuong',
      position: LatLng(11.7506, 108.3670),
    ),
    FlightAirport(
      code: 'PQC',
      name: 'Phu Quoc',
      position: LatLng(10.1698, 103.9935),
    ),
    FlightAirport(
      code: 'VCA',
      name: 'Can Tho',
      position: LatLng(10.0834, 105.7094),
    ),
    FlightAirport(
      code: 'VCS',
      name: 'Con Dao',
      position: LatLng(8.7318, 106.6330),
    ),
    FlightAirport(
      code: 'UIH',
      name: 'Phu Cat',
      position: LatLng(13.9550, 109.0420),
    ),
    FlightAirport(
      code: 'HPH',
      name: 'Cat Bi',
      position: LatLng(20.8194, 106.7247),
    ),
    FlightAirport(
      code: 'VDO',
      name: 'Van Don',
      position: LatLng(21.1178, 107.4140),
    ),
    FlightAirport(
      code: 'VII',
      name: 'Vinh',
      position: LatLng(18.7376, 105.6710),
    ),
    FlightAirport(
      code: 'VDH',
      name: 'Dong Hoi',
      position: LatLng(17.5150, 106.5906),
    ),
    FlightAirport(
      code: 'THD',
      name: 'Tho Xuan',
      position: LatLng(19.9017, 105.4678),
    ),
    FlightAirport(
      code: 'DIN',
      name: 'Dien Bien Phu',
      position: LatLng(21.3975, 103.0080),
    ),
    FlightAirport(
      code: 'VCL',
      name: 'Chu Lai',
      position: LatLng(15.4033, 108.7059),
    ),
    FlightAirport(
      code: 'PXU',
      name: 'Pleiku',
      position: LatLng(14.0045, 108.0170),
    ),
    FlightAirport(
      code: 'BMV',
      name: 'Buon Ma Thuot',
      position: LatLng(12.6683, 108.1200),
    ),
    FlightAirport(
      code: 'TBB',
      name: 'Tuy Hoa',
      position: LatLng(13.0496, 109.3340),
    ),
    FlightAirport(
      code: 'VKG',
      name: 'Rach Gia',
      position: LatLng(9.9497, 105.1330),
    ),
    FlightAirport(
      code: 'CAH',
      name: 'Ca Mau',
      position: LatLng(9.1777, 105.1788),
    ),
  ];

  static const domesticFlights = <String, int>{
    'HAN-SGN': 130,
    'DAD-SGN': 90,
    'PQC-SGN': 60,
    'HPH-SGN': 130,
    'CXR-SGN': 65,
    'HUI-SGN': 85,
    'DLI-SGN': 55,
    'SGN-UIH': 70,
    'PXU-SGN': 75,
    'BMV-SGN': 60,
    'SGN-VII': 110,
    'SGN-THD': 120,
    'SGN-TBB': 70,
    'SGN-VCL': 90,
    'SGN-VDH': 100,
    'SGN-VCS': 60,
    'DAD-HAN': 85,
    'HAN-PQC': 130,
    'CXR-HAN': 110,
    'HAN-HUI': 75,
    'DLI-HAN': 110,
    'HAN-UIH': 100,
    'HAN-VCA': 130,
    'DIN-HAN': 60,
    'HAN-PXU': 100,
    'BMV-HAN': 105,
    'HAN-TBB': 105,
    'HAN-VCL': 90,
    'HAN-VDH': 70,
    'DAD-HPH': 80,
    'CXR-HPH': 110,
    'DLI-HPH': 105,
    'HPH-PQC': 130,
    'BMV-DAD': 60,
  };

  // ==========================
  // DISTANCE HELPERS
  // ==========================

  static double distanceBetween(LatLng a, LatLng b) {
    const radius = 6371000.0;

    double rad(double value) => value * math.pi / 180;

    final dLat = rad(b.latitude - a.latitude);
    final dLon = rad(b.longitude - a.longitude);

    final sinLat = math.sin(dLat / 2);
    final sinLon = math.sin(dLon / 2);

    final value =
        sinLat * sinLat +
        math.cos(rad(a.latitude)) * math.cos(rad(b.latitude)) * sinLon * sinLon;

    return 2 * radius * math.asin(math.sqrt(value.clamp(0.0, 1.0)));
  }

  static double _routeLength(List<LatLng> points) {
    double result = 0;

    for (int i = 1; i < points.length; i++) {
      result += distanceBetween(points[i - 1], points[i]);
    }

    return result;
  }

  static MapRoute _emptyRoute(LatLng point) {
    return MapRoute(points: [point], steps: const [], distance: 0, duration: 0);
  }

  static String flightKey(String from, String to) {
    final codes = [from, to]..sort();
    return codes.join('-');
  }

  static bool hasDirectFlight(String from, String to) {
    return domesticFlights.containsKey(flightKey(from, to));
  }

  static int? flightMinutes(String from, String to) {
    return domesticFlights[flightKey(from, to)];
  }

  static FlightAirport nearestAirport(LatLng point) {
    var nearest = airports.first;

    var minimum = distanceBetween(point, nearest.position);

    for (final airport in airports) {
      final distance = distanceBetween(point, airport.position);

      if (distance < minimum) {
        minimum = distance;
        nearest = airport;
      }
    }

    return nearest;
  }

  // ==========================
  // FLIGHT ROUTING
  // ==========================

  static Future<MapRoute> _getFlightRoute({
    required LatLng start,
    required LatLng end,
    required List<LatLng> waypoints,
  }) async {
    if (waypoints.isNotEmpty) {
      throw MapRoutesException(
        'Remove intermediate stops before selecting Flight.',
      );
    }

    if (distanceBetween(start, end) < 100000) {
      throw MapRoutesException('No flight recommended for this short journey.');
    }

    final departure = nearestAirport(start);
    final arrival = nearestAirport(end);

    if (departure.code == arrival.code) {
      throw MapRoutesException('No flight needed for this journey.');
    }

    const maxAirportDistance = 150000.0;

    if (distanceBetween(start, departure.position) > maxAirportDistance ||
        distanceBetween(end, arrival.position) > maxAirportDistance) {
      throw MapRoutesException(
        'No suitable airport near the selected locations.',
      );
    }

    final minutes = flightMinutes(departure.code, arrival.code);

    if (minutes == null) {
      throw MapRoutesException(
        'No known direct flight between '
        '${departure.code} and ${arrival.code}.',
      );
    }

    final distance = distanceBetween(departure.position, arrival.position);

    final duration = minutes * 60.0;

    final flight = FlightJourney(
      departure: departure,
      arrival: arrival,
      roadToAirport: _emptyRoute(departure.position),
      roadFromAirport: _emptyRoute(arrival.position),
      flightDistance: distance,
      flightDuration: duration,
      airportDuration: 0,
    );

    return MapRoute(
      points: flight.flightPoints,
      steps: [
        MapRouteStep(
          instruction:
              'Reference flight from ${departure.code} '
              'to ${arrival.code}',
          position: departure.position,
          distance: distance,
          duration: duration,
        ),
      ],
      distance: distance,
      duration: duration,
      flightJourney: flight,
    );
  }

  // ==========================
  // OVERPASS API
  // ==========================

  static Future<List<dynamic>> _overpassRequest(String query) async {
    final errors = <String>[];

    for (final endpoint in _overpassUrls) {
      final uri = Uri.parse(endpoint);

      try {
        final response = await http
            .post(
              uri,
              headers: {'Accept': 'application/json'},
              body: {'data': query},
            )
            .timeout(const Duration(seconds: 35));

        if (response.statusCode != 200) {
          final message = '${uri.host}: HTTP ${response.statusCode}';

          errors.add(message);

          if (response.statusCode == 400) {
            throw MapRoutesException('Invalid Overpass query (HTTP 400).');
          }

          continue;
        }

        final data = jsonDecode(response.body);

        if (data is! Map) {
          errors.add('${uri.host}: Invalid response');

          continue;
        }

        if (data['remark'] != null) {
          errors.add('${uri.host}: Incomplete response');

          continue;
        }

        final elements = data['elements'];

        if (elements is! List) {
          errors.add('${uri.host}: Missing elements');

          continue;
        }

        return elements;
      } on MapRoutesException {
        rethrow;
      } on TimeoutException {
        errors.add('${uri.host}: Request timed out');
      } catch (_) {
        errors.add('${uri.host}: Connection failed');
      }
    }

    throw MapRoutesException(
      'Public transport service unavailable.\n'
      '${errors.join('\n')}',
    );
  }

  // Search nearby public transport stops.
  //
  // Fetch route IDs separately, then intersect
  // the IDs in Dart instead of using an ambiguous
  // relation intersection query.

  static Future<Set<int>> _nearbyRouteIds(LatLng position) async {
    final lat = position.latitude;
    final lon = position.longitude;

    final query =
        '''
[out:json][timeout:20];

(
  node["public_transport"="stop_position"]
    (around:$_stopRadius,$lat,$lon);

  node["public_transport"="platform"]
    (around:$_stopRadius,$lat,$lon);

  node["highway"="bus_stop"]
    (around:$_stopRadius,$lat,$lon);

  node["railway"="station"]
    (around:$_stopRadius,$lat,$lon);

  node["railway"="halt"]
    (around:$_stopRadius,$lat,$lon);

  node["railway"="tram_stop"]
    (around:$_stopRadius,$lat,$lon);
)->.nearbyStops;

rel(bn.nearbyStops)
  ["type"="route"]
  ["route"~"^(bus|subway|train|tram|light_rail|trolleybus)\$"];

out ids;
''';

    final elements = await _overpassRequest(query);

    final ids = <int>{};

    for (final element in elements) {
      if (element is Map &&
          element['type'] == 'relation' &&
          element['id'] is int) {
        ids.add(element['id'] as int);
      }
    }

    return ids;
  }

  static Future<List<dynamic>> _searchTransit(LatLng start, LatLng end) async {
    final fromRoutes = await _nearbyRouteIds(start);

    if (fromRoutes.isEmpty) {
      throw MapRoutesException(
        'No mapped public transport routes near '
        'your starting point.',
      );
    }

    final toRoutes = await _nearbyRouteIds(end);

    if (toRoutes.isEmpty) {
      throw MapRoutesException(
        'No mapped public transport routes near '
        'your destination.',
      );
    }

    final matched = fromRoutes.intersection(toRoutes);

    if (matched.isEmpty) {
      throw MapRoutesException(
        'No direct public transport route found. '
        'A transfer may be required.',
      );
    }

    // Limit the request size to avoid overloading
    // public Overpass servers.

    final ids = matched.take(12).join(',');

    final query =
        '''
[out:json][timeout:25];

rel(id:$ids)->.routes;

.routes out geom;

node(r.routes);
out body;
''';

    return _overpassRequest(query);
  }

  // ==========================
  // TRANSIT HELPERS
  // ==========================

  static LatLng? _osmPoint(dynamic value) {
    if (value is! Map) return null;

    final lat = value['lat'];
    final lon = value['lon'];

    if (lat is! num || lon is! num) return null;

    return LatLng(lat.toDouble(), lon.toDouble());
  }

  static String _vehicleName(String type) {
    return switch (type) {
      'subway' => 'Metro',
      'train' => 'Train',
      'tram' => 'Tram',
      'light_rail' => 'Light rail',
      'trolleybus' => 'Trolleybus',
      _ => 'Bus',
    };
  }

  // Reference average speeds in km/h.
  // Not live public transport schedules.

  static double _vehicleSpeed(String type) {
    return switch (type) {
      'subway' => 35.0,
      'train' => 45.0,
      'tram' => 20.0,
      'light_rail' => 30.0,
      _ => 18.0,
    };
  }

  static List<List<LatLng>> _buildChains(
    List<dynamic> members,
    bool reverseFirst,
  ) {
    final chains = <List<LatLng>>[];

    List<LatLng> current = [];

    for (final member in members) {
      if (member is! Map || member['type'] != 'way') {
        continue;
      }

      final role = member['role']?.toString() ?? '';

      if (role.startsWith('platform') || role.startsWith('stop')) {
        continue;
      }

      final geometry = member['geometry'] as List? ?? [];

      final points = geometry.map(_osmPoint).whereType<LatLng>().toList();

      if (points.length < 2 || points.length != geometry.length) {
        if (current.isNotEmpty) {
          chains.add(current);
          current = [];
        }

        continue;
      }

      if (current.isEmpty) {
        current = reverseFirst ? points.reversed.toList() : List.of(points);

        continue;
      }

      final firstDistance = distanceBetween(current.last, points.first);

      final lastDistance = distanceBetween(current.last, points.last);

      if (firstDistance <= 1) {
        current.addAll(points.skip(1));
      } else if (lastDistance <= 1) {
        current.addAll(points.reversed.skip(1));
      } else {
        chains.add(current);

        current = reverseFirst ? points.reversed.toList() : List.of(points);
      }
    }

    if (current.isNotEmpty) {
      chains.add(current);
    }

    return chains;
  }

  static int _nearestIndex(LatLng position, List<LatLng> points) {
    int index = 0;

    double minimum = double.infinity;

    for (int i = 0; i < points.length; i++) {
      final distance = distanceBetween(position, points[i]);

      if (distance < minimum) {
        minimum = distance;
        index = i;
      }
    }

    return index;
  }

  static Future<MapRoute> _walk(LatLng start, LatLng end) {
    if (distanceBetween(start, end) < 5) {
      return Future.value(_emptyRoute(start));
    }

    return getRoute(start: start, end: end, mode: MapTravelMode.walking);
  }

  // ==========================
  // PUBLIC TRANSPORT ROUTING
  // ==========================

  static Future<MapRoute> _getTransitRoute({
    required LatLng start,
    required LatLng end,
    required List<LatLng> waypoints,
  }) async {
    if (waypoints.isNotEmpty) {
      throw MapRoutesException(
        'Remove intermediate stops before selecting Transit.',
      );
    }

    if (distanceBetween(start, end) > 100000) {
      throw MapRoutesException(
        'Long-distance public transport is not supported '
        'by the current search.',
      );
    }

    try {
      final elements = await _searchTransit(start, end);

      final nodes = <int, Map>{};

      for (final element in elements) {
        if (element is Map &&
            element['type'] == 'node' &&
            element['id'] is int) {
          nodes[element['id'] as int] = element;
        }
      }

      final candidates = <_TransitCandidate>[];

      for (final relation in elements) {
        if (relation is! Map || relation['type'] != 'relation') {
          continue;
        }

        final tags = relation['tags'] as Map? ?? {};

        // Only use route relations with explicitly
        // ordered public transport stops.
        if (tags['public_transport:version'] != '2') {
          continue;
        }

        final members = relation['members'] as List? ?? [];

        final type = tags['route']?.toString() ?? 'bus';

        final ref = tags['ref']?.toString() ?? '';

        final name = tags['name']?.toString() ?? '';

        if (ref.isEmpty && name.isEmpty) continue;

        final stops = <_TransitStop>[];

        for (final member in members) {
          if (member is! Map || member['type'] != 'node') {
            continue;
          }

          final role = member['role']?.toString() ?? '';

          if (!role.startsWith('stop')) continue;

          final node = nodes[member['ref']];

          final point = _osmPoint(member) ?? _osmPoint(node);

          if (point == null) continue;

          final nodeTags = node?['tags'] as Map? ?? {};

          stops.add(
            _TransitStop(
              name: nodeTags['name']?.toString() ?? 'Mapped stop',
              position: point,
              role: role,
            ),
          );
        }

        if (stops.length < 2) continue;

        final chains = [
          ..._buildChains(members, false),
          ..._buildChains(members, true),
        ];

        for (int i = 0; i < stops.length - 1; i++) {
          final boarding = stops[i];

          if (boarding.role == 'stop_exit_only') {
            continue;
          }

          final walkTo = distanceBetween(start, boarding.position);

          if (walkTo > _stopRadius) continue;

          for (int j = i + 1; j < stops.length; j++) {
            final alighting = stops[j];

            if (alighting.role == 'stop_entry_only') {
              continue;
            }

            final walkFrom = distanceBetween(alighting.position, end);

            if (walkFrom > _stopRadius) continue;

            for (final chain in chains) {
              if (chain.length < 2) continue;

              final fromIndex = _nearestIndex(boarding.position, chain);

              final toIndex = _nearestIndex(alighting.position, chain);

              if (fromIndex >= toIndex) continue;

              final fromGap = distanceBetween(
                boarding.position,
                chain[fromIndex],
              );

              final toGap = distanceBetween(alighting.position, chain[toIndex]);

              if (fromGap > 30 || toGap > 30) {
                continue;
              }

              final ridePoints = chain.sublist(fromIndex, toIndex + 1);

              final rideDistance = _routeLength(ridePoints);

              if (rideDistance < 100) continue;

              final rideDuration = rideDistance / (_vehicleSpeed(type) / 3.6);

              candidates.add(
                _TransitCandidate(
                  line: ref.isEmpty ? name : ref,
                  vehicle: _vehicleName(type),
                  boarding: boarding,
                  alighting: alighting,
                  points: ridePoints,
                  distance: rideDistance,
                  duration: rideDuration,
                  score: (walkTo + walkFrom) / 1.25 + rideDuration,
                ),
              );
            }
          }
        }
      }

      if (candidates.isEmpty) {
        throw MapRoutesException(
          'Public transport routes were found, but '
          'their stop or route geometry data is incomplete.',
        );
      }

      candidates.sort((a, b) => a.score.compareTo(b.score));

      final tried = <String>{};

      int attempts = 0;

      for (final candidate in candidates) {
        final key =
            '${candidate.line}:'
            '${candidate.boarding.position}:'
            '${candidate.alighting.position}';

        if (!tried.add(key)) continue;

        if (attempts >= 3) break;

        attempts++;

        try {
          final walking = await Future.wait([
            _walk(start, candidate.boarding.position),
            _walk(candidate.alighting.position, end),
          ]);

          final firstWalk = walking[0];
          final lastWalk = walking[1];

          if (firstWalk.distance > 2000 ||
              lastWalk.distance > 2000 ||
              firstWalk.points.isEmpty ||
              lastWalk.points.isEmpty) {
            continue;
          }

          final boardingGap = distanceBetween(
            firstWalk.points.last,
            candidate.points.first,
          );

          final alightingGap = distanceBetween(
            candidate.points.last,
            lastWalk.points.first,
          );

          if (boardingGap > 50 || alightingGap > 50) {
            continue;
          }

          return MapRoute(
            points: [
              ...firstWalk.points,
              ...candidate.points,
              ...lastWalk.points,
            ],
            steps: [
              MapRouteStep(
                instruction: 'Walk to ${candidate.boarding.name}',
                position: start,
                distance: firstWalk.distance,
                duration: firstWalk.duration,
              ),
              MapRouteStep(
                instruction:
                    'Take ${candidate.vehicle} '
                    '${candidate.line}\n'
                    'From: ${candidate.boarding.name}\n'
                    'To: ${candidate.alighting.name}',
                position: candidate.boarding.position,
                distance: candidate.distance,
                duration: candidate.duration,
              ),
              MapRouteStep(
                instruction:
                    'Get off at '
                    '${candidate.alighting.name}. '
                    'Walk to your destination.',
                position: candidate.alighting.position,
                distance: lastWalk.distance,
                duration: lastWalk.duration,
              ),
            ],
            distance:
                firstWalk.distance + candidate.distance + lastWalk.distance,
            duration:
                firstWalk.duration + candidate.duration + lastWalk.duration,
          );
        } catch (_) {
          // Try another route candidate.
        }
      }

      throw MapRoutesException(
        'Transit routes were found, but walking access '
        'could not be calculated.',
      );
    } on TimeoutException {
      throw MapRoutesException('Public transport search timed out.');
    } on MapRoutesException {
      rethrow;
    } catch (_) {
      throw MapRoutesException(
        'Could not process public transport route data.',
      );
    }
  }

  // ==========================
  // MAIN ROUTING
  // ==========================


  static Future<MapRoute> getRoute({
    required LatLng start,
    required LatLng end,
    MapTravelMode mode = MapTravelMode.driving,
    List<LatLng> waypoints = const [],
  }) async {
    if (mode == MapTravelMode.flight) {
      return _getFlightRoute(
        start: start,
        end: end,
        waypoints: waypoints,
      );
    }

    if (mode == MapTravelMode.transit) {
      return _getTransitRoute(
        start: start,
        end: end,
        waypoints: waypoints,
      );
    }

    if (distanceBetween(start, end) < 5 &&
        waypoints.isEmpty) {
      throw MapRoutesException(
        'Starting point and destination are too close.',
      );
    }

    final locations = [start, ...waypoints, end];

    final request = {
      'locations': [
        for (final point in locations)
          {
            'lat': point.latitude,
            'lon': point.longitude,
            'type': 'break',
          },
      ],
      'costing': mode.costing,
      'units': 'kilometers',
      'language': 'en-US',
      'shape_format': 'polyline6',
    };

    try {
      final uri = Uri.parse(_baseUrl);

      final response = await http.post(
        uri,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(request),
      ).timeout(
        const Duration(seconds: 45),
      );

      print('[Routing] Mode: ${mode.costing}');
      print('[Routing] HTTP: ${response.statusCode}');

      if (response.statusCode != 200) {
        String reason = '';

        try {
          final data = jsonDecode(response.body);

          if (data is Map) {
            reason = data['error']?.toString() ??
                data['message']?.toString() ??
                '';
          }
        } catch (_) {}

        throw MapRoutesException(
          'Routing failed (HTTP ${response.statusCode}).'
              '${reason.isEmpty ? '' : ' $reason'}',
        );
      }

      final data = jsonDecode(response.body);

      if (data is! Map) {
        throw MapRoutesException(
          'Invalid routing response.',
        );
      }

      final trip = data['trip'];

      if (trip is! Map) {
        throw MapRoutesException(
          data['error']?.toString() ??
              'No route found.',
        );
      }

      final legs = trip['legs'] as List? ?? [];

      final points = <LatLng>[];
      final steps = <MapRouteStep>[];

      for (final leg in legs) {
        if (leg is! Map) continue;

        final shape = leg['shape']?.toString() ?? '';

        if (shape.isEmpty) continue;

        final legPoints = decodePolyline(shape);

        if (legPoints.isEmpty) continue;

        final maneuvers =
            leg['maneuvers'] as List? ?? [];

        for (final maneuver in maneuvers) {
          if (maneuver is! Map) continue;

          final index =
              (maneuver['begin_shape_index'] as num?)
                  ?.toInt() ??
                  0;

          final safeIndex = index
              .clamp(0, legPoints.length - 1)
              .toInt();

          steps.add(
            MapRouteStep(
              instruction:
              maneuver['instruction']?.toString() ??
                  'Continue',
              position: legPoints[safeIndex],
              distance:
              ((maneuver['length'] as num?)
                  ?.toDouble() ??
                  0.0) *
                  1000,
              duration:
              (maneuver['time'] as num?)
                  ?.toDouble() ??
                  0.0,
            ),
          );
        }

        points.addAll(
          points.isNotEmpty &&
              points.last == legPoints.first
              ? legPoints.skip(1)
              : legPoints,
        );
      }

      if (points.isEmpty) {
        throw MapRoutesException(
          'The routing service returned no route geometry.',
        );
      }

      final summary = trip['summary'] as Map? ?? {};

      final distance =
          ((summary['length'] as num?)?.toDouble() ??
              0.0) *
              1000;

      final duration =
          (summary['time'] as num?)?.toDouble() ??
              0.0;

      return MapRoute(
        points: points,
        steps: steps,
        distance: distance,
        duration: duration,
      );
    } on TimeoutException {
      throw MapRoutesException(
        'Routing request timed out. Please try again.',
      );
    } on MapRoutesException {
      rethrow;
    } on http.ClientException catch (error) {
      print('[Routing] Connection error: $error');

      throw MapRoutesException(
        'Network error: ${error.message}',
      );
    } on FormatException catch (error) {
      print('[Routing] Format error: $error');

      throw MapRoutesException(
        'Invalid route data: ${error.message}',
      );
    } catch (error, stackTrace) {
      print('[Routing] Error: $error');
      print(stackTrace);

      throw MapRoutesException(
        'Routing error: $error',
      );
    }
  }


  // ==========================
  // POLYLINE6 DECODER
  // ==========================

  static List<LatLng> decodePolyline(String encoded) {
    final points = <LatLng>[];

    int index = 0;
    int latitude = 0;
    int longitude = 0;

    int decodeValue() {
      int result = 0;
      int shift = 0;
      int byte;

      do {
        if (index >= encoded.length || shift > 30) {
          throw const FormatException('Invalid polyline');
        }

        byte = encoded.codeUnitAt(index++) - 63;

        result |= (byte & 0x1f) << shift;

        shift += 5;
      } while (byte >= 0x20);

      return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
    }

    while (index < encoded.length) {
      latitude += decodeValue();
      longitude += decodeValue();

      points.add(LatLng(latitude / 1e6, longitude / 1e6));
    }

    return points;
  }
}

class _TransitStop {
  const _TransitStop({
    required this.name,
    required this.position,
    required this.role,
  });

  final String name;
  final LatLng position;
  final String role;
}

class _TransitCandidate {
  const _TransitCandidate({
    required this.line,
    required this.vehicle,
    required this.boarding,
    required this.alighting,
    required this.points,
    required this.distance,
    required this.duration,
    required this.score,
  });

  final String line;
  final String vehicle;

  final _TransitStop boarding;
  final _TransitStop alighting;

  final List<LatLng> points;

  final double distance;
  final double duration;
  final double score;
}
