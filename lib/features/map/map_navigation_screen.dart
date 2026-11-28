import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'models/map_route.dart';

import 'services/map_navigation_service.dart';
import 'services/map_voice_service.dart';
import 'services/map_tile_service.dart';

import 'widgets/map_navigation_panel.dart';
import 'widgets/map_layers_panel.dart';

class MapNavigationScreen extends StatefulWidget {
  const MapNavigationScreen({
    super.key,
    required this.route,
    required this.destination,
    required this.mode,
    this.waypoints = const [],
    this.mapType = MapType.normal,
    this.onGemini,
  });

  final MapRoute route;

  final LatLng destination;

  final MapTravelMode mode;

  final List<LatLng> waypoints;

  final MapType mapType;

  final VoidCallback? onGemini;

  @override
  State<MapNavigationScreen> createState() => _MapNavigationScreenState();
}

class _MapNavigationScreenState extends State<MapNavigationScreen> {
  final _navigation = MapNavigationService();

  final _voice = MapVoiceService();

  final _osmTiles = OsmTileProvider();

  GoogleMapController? _map;

  late ExplorerMapLayer _layer;

  BitmapDescriptor? _navigationArrow;

  MapRoute? _lastRoute;

  bool _muted = false;
  bool _followCamera = true;
  bool _starting = true;
  bool _arrivalShown = false;
  bool _trafficEnabled = false;
  bool _buildingsEnabled = true;

  String _lastAnnouncement = '';

  DateTime? _lastSpeech;

  @override
  void initState() {
    super.initState();

    _layer = switch (widget.mapType) {
      MapType.satellite => ExplorerMapLayer.satellite,
      MapType.hybrid => ExplorerMapLayer.hybrid,
      MapType.terrain => ExplorerMapLayer.terrain,
      MapType.none => ExplorerMapLayer.openStreetMap,
      _ => ExplorerMapLayer.normal,
    };

    _navigation.addListener(_onNavigationUpdate);

    _createNavigationArrow();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  // CUSTOM GPS ARROW

  Future<void> _createNavigationArrow() async {
    final recorder = ui.PictureRecorder();

    final canvas = Canvas(recorder);

    final shadow = Paint()..color = const Color(0x334285F4);

    canvas.drawCircle(const Offset(64, 64), 55, shadow);

    final arrow = Path()
      ..moveTo(64, 12)
      ..lineTo(104, 108)
      ..lineTo(64, 87)
      ..lineTo(24, 108)
      ..close();

    canvas.drawPath(
      arrow,

      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.drawPath(arrow, Paint()..color = const Color(0xFF4285F4));

    final picture = recorder.endRecording();

    try {
      final image = await picture.toImage(128, 128);

      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

        if (bytes == null || !mounted) return;

        final descriptor = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),

          width: 54,
          height: 54,
        );

        if (mounted) {
          setState(() {
            _navigationArrow = descriptor;
          });
        }
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  Future<void> _start() async {
    try {
      await _navigation.start(
        initialRoute: widget.route,

        end: widget.destination,

        travelMode: widget.mode,

        waypoints: widget.waypoints,
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));

      Navigator.pop(context);
    } finally {
      if (mounted) {
        setState(() => _starting = false);
      }
    }
  }

  void _onNavigationUpdate() {
    if (!mounted) return;

    if (!identical(_lastRoute, _navigation.route)) {
      _lastRoute = _navigation.route;

      _lastAnnouncement = '';
    }

    setState(() {});

    if (_navigation.arrived) {
      if (!_arrivalShown) {
        _arrivalShown = true;

        _showArrival();
      }

      return;
    }

    if (!_navigation.isNavigating) return;

    final point = _navigation.currentPosition;

    if (point != null && _followCamera) {
      _updateCamera(point);
    }

    _announceInstruction();
  }

  void _updateCamera(LatLng point) {
    final osm = _layer == ExplorerMapLayer.openStreetMap;

    final speed = _navigation.speed;

    final zoom = speed > 70
        ? 16.0
        : speed > 35
        ? 17.0
        : 18.0;

    _map?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: point,

          zoom: zoom,

          tilt: osm ? 0 : 35,

          bearing: _navigation.heading,
        ),
      ),
    );
  }

  Future<void> _announceInstruction() async {
    if (_muted ||
        !mounted ||
        _navigation.currentPosition == null ||
        _navigation.isRerouting) {
      return;
    }

    final distance = _navigation.distanceToNextTurn;

    final instruction = _navigation.instruction;

    String? text;
    String? key;

    if (distance <= 45) {
      text = instruction;

      key = '${_navigation.currentStep}:now';
    } else if (distance <= 250) {
      text = 'In ${distance.round()} meters. $instruction';

      key = '${_navigation.currentStep}:soon';
    }

    if (text == null || key == _lastAnnouncement) return;

    final now = DateTime.now();

    if (_lastSpeech != null && now.difference(_lastSpeech!).inSeconds < 6) {
      return;
    }

    _lastSpeech = now;
    _lastAnnouncement = key!;

    try {
      await _voice.speak(text, language: 'en-US');
    } catch (_) {}
  }

  Future<void> _showArrival() async {
    if (!_muted) {
      try {
        await _voice.speak('Bạn đã đến nơi.');
      } catch (_) {}
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,

      barrierDismissible: false,

      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 48),

        title: const Text('You have arrived!'),

        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),

            child: const Text('Done'),
          ),
        ],
      ),
    );

    if (mounted) {
      Navigator.pop(context);
    }
  }

  void _toggleSound() {
    setState(() => _muted = !_muted);

    if (_muted) {
      _voice.stopSpeaking();
    } else {
      _lastAnnouncement = '';

      _announceInstruction();
    }
  }

  void _recenter() {
    setState(() => _followCamera = true);

    final position = _navigation.currentPosition;

    if (position != null) {
      _updateCamera(position);
    }
  }

  void _overview() {
    final points = _navigation.route?.points ?? widget.route.points;

    if (points.isEmpty) return;

    setState(() => _followCamera = false);

    double south = points.first.latitude;
    double north = south;

    double west = points.first.longitude;
    double east = west;

    for (final point in points) {
      if (point.latitude < south) south = point.latitude;
      if (point.latitude > north) north = point.latitude;

      if (point.longitude < west) west = point.longitude;
      if (point.longitude > east) east = point.longitude;
    }

    _map?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south - .0001, west - .0001),

          northeast: LatLng(north + .0001, east + .0001),
        ),

        40,
      ),
    );
  }

  void _showLayers() {
    showModalBottomSheet<void>(
      context: context,

      showDragHandle: true,

      isScrollControlled: true,

      builder: (_) => FractionallySizedBox(
        heightFactor: .78,

        child: MapLayersPanel(
          layer: _layer,

          trafficEnabled: _trafficEnabled,

          buildingsEnabled: _buildingsEnabled,

          onLayerChanged: (value) {
            if (!mounted) return;

            setState(() => _layer = value);

            _recenter();
          },

          onTrafficChanged: (value) {
            if (mounted) {
              setState(() => _trafficEnabled = value);
            }
          },

          onBuildingsChanged: (value) {
            if (mounted) {
              setState(() => _buildingsEnabled = value);
            }
          },
        ),
      ),
    );
  }

  Future<void> _exit() async {
    await _navigation.stop();

    await _voice.stopSpeaking();

    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _navigation.removeListener(_onNavigationUpdate);

    _navigation.dispose();

    _voice.dispose();

    _osmTiles.dispose();

    super.dispose();
  }

  Widget _button({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),

      child: Material(
        color: const Color(0xFF171717),

        elevation: 4,

        shape: const CircleBorder(),

        child: IconButton(
          tooltip: tooltip,

          onPressed: onPressed,

          constraints: const BoxConstraints.tightFor(width: 48, height: 48),

          color: Colors.white,

          icon: Icon(icon),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = _navigation.route ?? widget.route;

    final point = _navigation.currentPosition;

    final initialPosition =
        point ??
        (route.points.isNotEmpty ? route.points.first : widget.destination);

    final useOsm = _layer == ExplorerMapLayer.openStreetMap;

    return Scaffold(
      backgroundColor: Colors.black,

      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: initialPosition,

              zoom: 17,

              tilt: useOsm ? 0 : 35,
            ),

            mapType: _layer.mapType,

            tileOverlays: {if (useOsm) _osmTiles.overlay},

            minMaxZoomPreference: MinMaxZoomPreference(4, useOsm ? 19 : 21),

            buildingsEnabled: !useOsm && _buildingsEnabled,

            trafficEnabled: !useOsm && _trafficEnabled,

            indoorViewEnabled: false,

            compassEnabled: true,

            rotateGesturesEnabled: true,

            tiltGesturesEnabled: !useOsm,

            zoomGesturesEnabled: true,

            scrollGesturesEnabled: true,

            myLocationEnabled: false,

            myLocationButtonEnabled: false,

            zoomControlsEnabled: false,

            mapToolbarEnabled: false,

            padding: EdgeInsets.only(
              top: MediaQuery.paddingOf(context).top + 145,

              bottom: 145,

              right: 10,
            ),

            onMapCreated: (controller) {
              _map = controller;

              _recenter();
            },

            onTap: (_) {
              setState(() => _followCamera = false);
            },

            polylines: {
              Polyline(
                polylineId: const PolylineId('route_border'),

                points: route.points,

                color: const Color(0xFF202080),

                width: 12,

                zIndex: 1,
              ),

              Polyline(
                polylineId: const PolylineId('route'),

                points: route.points,

                color: const Color(0xFF5040FF),

                width: 8,

                zIndex: 2,
              ),
            },

            markers: {
              Marker(
                markerId: const MarkerId('destination'),

                position: widget.destination,
              ),

              if (point != null)
                Marker(
                  markerId: const MarkerId('navigation_user'),

                  position: point,

                  flat: true,

                  rotation: _navigation.heading,

                  anchor: const Offset(.5, .5),

                  icon:
                      _navigationArrow ??
                      BitmapDescriptor.defaultMarkerWithHue(
                        BitmapDescriptor.hueAzure,
                      ),

                  zIndex: 10,
                ),
            },

            circles: {
              if (point != null)
                Circle(
                  circleId: const CircleId('gps_accuracy'),

                  center: point,

                  radius: 12,

                  fillColor: const Color(0x224285F4),

                  strokeColor: const Color(0x664285F4),

                  strokeWidth: 1,
                ),
            },
          ),

          Positioned(
            top: 12,
            left: 12,
            right: 12,

            child: SafeArea(
              bottom: false,

              child: NavigationInstructionPanel(
                navigation: _navigation,

                onGemini:
                    widget.onGemini ??
                    () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Exit navigation to ask Gemini.'),
                        ),
                      );
                    },
              ),
            ),
          ),

          Positioned(
            right: 12,

            bottom: 175,

            child: Column(
              children: [
                _button(
                  icon: Icons.layers,

                  tooltip: 'Map layers',

                  onPressed: _showLayers,
                ),

                _button(
                  icon: Icons.navigation,

                  tooltip: 'Recenter',

                  onPressed: _recenter,
                ),

                _button(
                  icon: _muted ? Icons.volume_off : Icons.volume_up,

                  tooltip: 'Sound',

                  onPressed: _toggleSound,
                ),
              ],
            ),
          ),

          if (useOsm)
            Positioned(
              left: 8,

              bottom: 175,

              child: const Material(
                color: Colors.white70,

                child: Padding(
                  padding: EdgeInsets.all(4),

                  child: Text(
                    '© OpenStreetMap contributors',

                    style: TextStyle(fontSize: 10),
                  ),
                ),
              ),
            ),

          Positioned(
            bottom: 0,
            left: 0,
            right: 0,

            child: MapNavigationPanel(
              navigation: _navigation,

              muted: _muted,

              onExit: _exit,

              onToggleSound: _toggleSound,

              onOverview: _overview,
            ),
          ),

          if (_starting) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
