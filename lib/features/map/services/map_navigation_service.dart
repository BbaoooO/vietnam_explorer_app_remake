import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../models/map_route.dart';
import 'map_location_service.dart';
import 'map_routing_service.dart';

class MapNavigationService extends ChangeNotifier {
  StreamSubscription<Position>? _subscription;

  MapRoute? route;
  MapTravelMode mode = MapTravelMode.driving;

  LatLng? destination;
  LatLng? currentPosition;

  List<LatLng> _remainingStops = [];

  bool isNavigating = false;
  bool isRerouting = false;
  bool arrived = false;

  double heading = 0;
  double speed = 0;

  double remainingDistance = 0;
  double remainingDuration = 0;
  double distanceToNextTurn = 0;

  int currentStep = 0;
  int _offRouteCount = 0;
  int _session = 0;

  bool _disposed = false;

  DateTime? _lastReroute;

  String? error;

  List<double> _cumulative = [];
  List<double> _stepDistances = [];

  double _progress = 0;

  String get instruction {
    if (arrived) {
      return 'You have arrived';
    }

    final steps = route?.steps;

    if (steps == null || steps.isEmpty) {
      return 'Continue on the route';
    }

    return steps[currentStep].instruction;
  }

  String get nextInstruction {
    final steps = route?.steps;

    if (steps == null || currentStep + 1 >= steps.length) {
      return '';
    }

    return steps[currentStep + 1].instruction;
  }

  String get remainingDistanceText {
    return remainingDistance < 1000
        ? '${remainingDistance.round()} m'
        : '${(remainingDistance / 1000).toStringAsFixed(1)} km';
  }

  String get remainingDurationText {
    final minutes = (remainingDuration / 60).ceil();

    if (minutes < 60) {
      return '$minutes min';
    }

    return '${minutes ~/ 60} h ${minutes % 60} min';
  }

  String get turnDistanceText {
    return distanceToNextTurn < 1000
        ? '${distanceToNextTurn.round()} m'
        : '${(distanceToNextTurn / 1000).toStringAsFixed(1)} km';
  }

  String get arrivalTime {
    final time = DateTime.now().add(
      Duration(seconds: remainingDuration.round()),
    );

    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> start({
    required MapRoute initialRoute,
    required LatLng end,
    required MapTravelMode travelMode,
    List<LatLng> waypoints = const [],
  }) async {
    await stop();

    await ensureMapLocationPermission();

    if (_disposed) return;

    final session = ++_session;

    destination = end;
    mode = travelMode;

    _remainingStops = List.of(waypoints);

    arrived = false;
    error = null;
    currentPosition = null;

    _lastReroute = null;
    _offRouteCount = 0;

    _setRoute(initialRoute);

    isNavigating = true;

    _emit();

    _subscription = watchNavigationPosition().listen(
      (position) {
        if (_session != session || !isNavigating || _disposed) {
          return;
        }

        _updatePosition(position);
      },
      onError: (Object e) {
        if (_session != session || _disposed) return;

        error = e.toString();

        _emit();
      },
    );
  }

  void _setRoute(MapRoute value) {
    route = value;

    _progress = 0;
    currentStep = 0;

    remainingDistance = value.distance;
    remainingDuration = value.duration;

    _cumulative = [0];

    for (int i = 1; i < value.points.length; i++) {
      _cumulative.add(
        _cumulative.last +
            mapDistanceBetween(value.points[i - 1], value.points[i]),
      );
    }

    _stepDistances = [];

    double previous = 0;

    for (final step in value.steps) {
      final match = _matchRoute(step.position, minProgress: previous);

      previous = math.max(previous, match.along);

      _stepDistances.add(previous);
    }

    distanceToNextTurn = _stepDistances.length > 1
        ? _stepDistances[1]
        : value.distance;
  }

  ({double distance, double along}) _matchRoute(
    LatLng position, {
    double minProgress = 0,
  }) {
    final points = route?.points ?? [];

    if (points.length < 2) {
      return (distance: double.infinity, along: 0.0);
    }

    double bestDistance = double.infinity;
    double bestAlong = minProgress;

    final longitudeScale = 111320 * math.cos(position.latitude * math.pi / 180);

    for (int i = 0; i < points.length - 1; i++) {
      if (_cumulative[i + 1] < minProgress) {
        continue;
      }

      final a = points[i];
      final b = points[i + 1];

      final ax = (a.longitude - position.longitude) * longitudeScale;

      final ay = (a.latitude - position.latitude) * 111320;

      final bx = (b.longitude - position.longitude) * longitudeScale;

      final by = (b.latitude - position.latitude) * 111320;

      final dx = bx - ax;
      final dy = by - ay;

      final lengthSquared = dx * dx + dy * dy;

      final t = lengthSquared == 0
          ? 0.0
          : (-(ax * dx + ay * dy) / lengthSquared).clamp(0.0, 1.0).toDouble();

      final x = ax + t * dx;
      final y = ay + t * dy;

      final distance = math.sqrt(x * x + y * y);

      final along = _cumulative[i] + (_cumulative[i + 1] - _cumulative[i]) * t;

      if (along < minProgress) continue;

      if (distance < bestDistance) {
        bestDistance = distance;
        bestAlong = along;
      }
    }

    return (distance: bestDistance, along: bestAlong);
  }

  void _updatePosition(Position position) {
    if (!isNavigating || _disposed) return;

    // Ignore unreliable GPS fixes.
    if (position.accuracy > 60) return;

    final point = LatLng(position.latitude, position.longitude);

    final previous = currentPosition;

    currentPosition = point;

    speed = math.max(0.0, position.speed) * 3.6;

    if (position.speed > 1 &&
        position.heading >= 0 &&
        position.heading.isFinite) {
      heading = position.heading;
    } else if (previous != null && mapDistanceBetween(previous, point) > 8) {
      heading = Geolocator.bearingBetween(
        previous.latitude,
        previous.longitude,
        point.latitude,
        point.longitude,
      );
    }

    heading = (heading + 360) % 360;

    final active = route;
    final end = destination;

    if (active == null || end == null) return;

    while (_remainingStops.isNotEmpty &&
        mapDistanceBetween(point, _remainingStops.first) < 35) {
      _remainingStops.removeAt(0);
    }

    final match = _matchRoute(
      point,
      minProgress: math.max(0.0, _progress - 30),
    );

    final tolerance = math.max(45.0, position.accuracy * 1.5);

    if (match.distance > tolerance) {
      _offRouteCount++;

      if (_offRouteCount >= 3) {
        _reroute(point);
      }

      _emit();

      return;
    }

    _offRouteCount = 0;

    _progress = math.max(_progress, match.along);

    final totalLength = _cumulative.isEmpty ? 0.0 : _cumulative.last;

    final fraction = totalLength <= 0
        ? 1.0
        : (_progress / totalLength).clamp(0.0, 1.0).toDouble();

    remainingDistance = active.distance * (1 - fraction);

    remainingDuration = active.duration * (1 - fraction);

    if (_remainingStops.isEmpty &&
        mapDistanceBetween(point, end) < 25 &&
        remainingDistance < 60) {
      arrived = true;

      remainingDistance = 0;
      remainingDuration = 0;
      distanceToNextTurn = 0;

      _emit();

      stop();

      return;
    }

    if (_stepDistances.isNotEmpty) {
      int upcoming = _stepDistances.length - 1;

      for (int i = 1; i < _stepDistances.length; i++) {
        if (_stepDistances[i] > _progress + 12) {
          upcoming = i;

          break;
        }
      }

      currentStep = upcoming;

      distanceToNextTurn = math.max(0.0, _stepDistances[upcoming] - _progress);
    }

    _emit();
  }

  Future<void> _reroute(LatLng point) async {
    if (isRerouting || !isNavigating || destination == null) {
      return;
    }

    final now = DateTime.now();

    if (_lastReroute != null && now.difference(_lastReroute!).inSeconds < 20) {
      return;
    }

    final session = _session;

    _lastReroute = now;

    isRerouting = true;
    error = null;

    _emit();

    try {
      final newRoute = await MapRoutingService.getRoute(
        start: point,
        end: destination!,
        mode: mode,
        waypoints: List.of(_remainingStops),
      );

      if (_disposed || session != _session || !isNavigating) {
        return;
      }

      _setRoute(newRoute);

      _offRouteCount = 0;
    } catch (e) {
      if (session == _session) {
        error = 'Could not recalculate route.';
      }
    } finally {
      if (session == _session && !_disposed) {
        isRerouting = false;

        _emit();
      }
    }
  }

  Future<void> stop() async {
    _session++;

    isNavigating = false;
    isRerouting = false;

    final subscription = _subscription;
    _subscription = null;

    await subscription?.cancel();

    _emit();
  }

  @override
  void dispose() {
    _disposed = true;

    _session++;

    _subscription?.cancel();

    super.dispose();
  }
}
