import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../core/app_nav.dart';
import '../../core/models/destination.dart';
import '../../core/models/tourism_place.dart';
import '../../core/models/travel_records.dart';
import '../../core/providers/travel_data.dart';

import 'models/map_route.dart';
import 'models/place_selection.dart';

import 'services/map_exception.dart';
import 'services/map_location_service.dart';
import 'services/map_routing_service.dart';
import 'services/map_voice_service.dart';
import 'services/map_tile_service.dart';
import 'services/osm_search_service.dart';

import 'widgets/map_place_picker.dart';
import 'widgets/map_layers_panel.dart';
import 'widgets/map_directions_panel.dart';
import 'widgets/place_photo.dart';

import 'map_navigation_screen.dart';

class InteractiveMapScreen extends StatefulWidget {
  const InteractiveMapScreen({super.key});

  @override
  State<InteractiveMapScreen> createState() => _InteractiveMapScreenState();
}

class _InteractiveMapScreenState extends State<InteractiveMapScreen> {
  static const green = Color(0xFF0F4C3A);
  static const teal = Color(0xFF087F8C);
  static const detailZoom = 12.0;

  static final vnBounds = LatLngBounds(
    southwest: const LatLng(8, 102),
    northeast: const LatLng(24, 118),
  );

  static const regions = ['All', 'North', 'Central', 'South'];

  late final AppNav _nav;

  final _voice = MapVoiceService();
  final _osmTiles = OsmTileProvider();

  GoogleMapController? _map;

  TravelData get _data => context.read<TravelData>();

  List<TourismPlace> get _catalog => _data.places;

  final iconCache = <String, BitmapDescriptor>{};

  Set<Marker> _catalogMarkers = {};

  int markerVersion = 0;
  int _routeVersion = 0;

  Destination? _destination;
  TourismPlace? _selectedPlace;
  RouteLocation? _externalPlace;

  LatLng? _userPosition;
  LatLng _center = const LatLng(16, 106);

  double _zoom = 5.2;
  double _sheetExtent = .48;

  String _region = 'All';

  ExplorerMapLayer _layer = ExplorerMapLayer.normal;

  bool _trafficEnabled = false;
  bool _buildingsEnabled = true;

  bool _locating = false;
  bool _saving = false;
  bool _recordingVisit = false;
  bool _openingSearch = false;
  bool _voiceListening = false;

  // ==============================
  // DIRECTIONS STATE
  // ==============================

  bool _directionsVisible = false;
  bool _routeLoading = false;
  bool _startingNavigation = false;

  RouteLocation? _routeStart;
  RouteLocation? _routeEnd;

  MapTravelMode _travelMode = MapTravelMode.motorcycle;

  MapDirectionsResult? _activeRoute;

  final List<RouteLocation> _stops = [];

  String? _routeError;

  bool get _hasDetails =>
      _selectedPlace != null || _externalPlace != null || _directionsVisible;

  bool _inScope(TourismPlace place) {
    return (_region == 'All' || place.region == _region) &&
        (_destination == null || place.destinationId == _destination!.id);
  }

  List<TourismPlace> get _filteredPlaces => _catalog.where(_inScope).toList();

  List<TourismPlace> get _savedPlaces => _catalog
      .where((place) => _data.favorites.contains(placeRef(place.id)))
      .toList();

  List<TourismPlace> get _recentPlaces => [
    for (final id in _data.recent)
      if (_data.place(id) case final place?) place,
  ];

  @override
  void initState() {
    super.initState();

    _nav = context.read<AppNav>();
    _nav.mapFocus.addListener(_focusFromHome);
  }

  @override
  void dispose() {
    markerVersion++;
    _routeVersion++;

    _nav.mapFocus.removeListener(_focusFromHome);

    _voice.dispose();
    _osmTiles.dispose();

    iconCache.clear();
    _map = null;

    super.dispose();
  }

  // ==============================
  // COMMON HELPERS
  // ==============================

  void _message(String value) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  void _hideKeyboard() {
    FocusScope.of(context).unfocus();
  }

  void _resetDirections() {
    _routeVersion++;

    _directionsVisible = false;
    _routeLoading = false;

    _activeRoute = null;
    _routeStart = null;
    _routeEnd = null;
    _routeError = null;

    _stops.clear();
  }

  void _clearSelection() {
    _resetDirections();

    _selectedPlace = null;
    _externalPlace = null;

    _sheetExtent = .48;
  }

  void _closeDetails() {
    _voice.stopSpeaking();

    setState(_clearSelection);

    refreshMarkers();
  }

  Future<void> _speak(String text, {String language = 'vi-VN'}) async {
    try {
      await _voice.speak(text, language: language);
    } catch (_) {
      _message('Voice playback is unavailable.');
    }
  }

  // ==============================
  // CAMERA
  // ==============================

  Future<void> _moveCamera(LatLng position, double zoom) async {
    try {
      await _map?.animateCamera(CameraUpdate.newLatLngZoom(position, zoom));
    } catch (_) {}
  }

  Future<void> _fitPoints(List<LatLng> points) async {
    if (points.isEmpty) return;

    if (points.length == 1) {
      await _moveCamera(points.first, 16);
      return;
    }

    double south = points.first.latitude;
    double north = south;

    double west = points.first.longitude;
    double east = west;

    for (final point in points) {
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);

      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
    }

    try {
      await _map?.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(south - .0005, west - .0005),
            northeast: LatLng(north + .0005, east + .0005),
          ),
          38,
        ),
      );
    } catch (_) {
      await _moveCamera(points.first, 14);
    }
  }

  void _changeZoom(double delta) {
    final maximum = _layer == ExplorerMapLayer.openStreetMap ? 19.0 : 21.0;

    _moveCamera(_center, (_zoom + delta).clamp(4.0, maximum).toDouble());
  }

  void _show3D() {
    if (_layer == ExplorerMapLayer.openStreetMap) {
      return;
    }

    setState(() {
      _buildingsEnabled = true;
    });

    _map?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: _center,
          zoom: math.max(_zoom, 17.0),
          tilt: 40,
          bearing: 30,
        ),
      ),
    );
  }

  void _resetCompass() {
    _map?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _center, zoom: _zoom, bearing: 0, tilt: 0),
      ),
    );
  }

  // ==============================
  // HOME / DISCOVER
  // ==============================

  void _focusFromHome() {
    final target = _nav.mapFocus.value;

    if (!mounted || _map == null || target == null) {
      return;
    }

    _nav.mapFocus.value = null;

    switch (target.kind) {
      case CatalogKind.destination:
        final destination = _data.destination(target.id);

        if (destination == null) return;

        markerVersion++;

        setState(() {
          _clearSelection();

          _destination = destination;
          _region = destination.region;

          _center = destination.center;
          _zoom = detailZoom;

          _catalogMarkers = {};
        });

        final points = [for (final place in _filteredPlaces) place.position];

        if (points.isEmpty) {
          _moveCamera(destination.center, detailZoom);
        } else {
          _fitPoints(points);
        }

        refreshMarkers();
        break;

      case CatalogKind.place:
        final place = _data.place(target.id);

        if (place != null) {
          _showPlace(place);
        }

        break;
    }
  }

  // ==============================
  // FAVORITES / PASSPORT
  // ==============================

  Future<void> _remember(TourismPlace place) async {
    try {
      await _data.rememberPlace(place.id);
    } catch (_) {}
  }

  Future<void> _toggleSaved(CatalogRef target) async {
    if (_saving) return;

    final saved = !_data.favorites.contains(target);

    setState(() => _saving = true);

    try {
      await _data.setFavorite(target, saved);

      _message(saved ? 'Place saved.' : 'Place removed from saved places.');
    } catch (_) {
      _message('Could not save this place.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _recordVisit(TourismPlace place) async {
    if (_recordingVisit || _data.visits.containsKey(place.id)) {
      return;
    }

    setState(() => _recordingVisit = true);

    try {
      await _data.recordVisit(place.id);

      _message('Stamp added to your passport.');
    } catch (_) {
      _message('Could not record your visit.');
    } finally {
      if (mounted) {
        setState(() => _recordingVisit = false);
      }
    }
  }

  void _showSavedCatalog() {
    final data = _data;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .55,

          child: ListenableBuilder(
            listenable: data,
            builder: (_, _) {
              if (data.favorites.isEmpty) {
                return const Center(child: Text('No saved places yet.'));
              }

              return ListView(
                children: [
                  for (final target in data.favorites)
                    ListTile(
                      leading: const Icon(Icons.bookmark_outline, color: green),

                      title: Text(data.title(target) ?? target.id),

                      onTap: () {
                        Navigator.pop(sheetContext);
                        _nav.openMap(target);
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // ==============================
  // SEARCH
  // ==============================

  Future<RouteLocation?> _pickLocation({
    required String title,
    String initialQuery = '',
    bool allowCurrentLocation = false,
    bool useRegion = false,
  }) async {
    if (_openingSearch) return null;

    _openingSearch = true;

    try {
      await _voice.stopListening();

      if (!mounted) return null;

      return await Navigator.push<RouteLocation>(
        context,
        MaterialPageRoute(
          builder: (_) => MapPlacePicker(
            title: title,

            places: useRegion ? _filteredPlaces : _catalog,

            saved: useRegion
                ? _savedPlaces.where(_inScope).toList()
                : _savedPlaces,

            recent: useRegion
                ? _recentPlaces.where(_inScope).toList()
                : _recentPlaces,

            allowCurrentLocation: allowCurrentLocation,

            initialQuery: initialQuery,
          ),
        ),
      );
    } finally {
      _openingSearch = false;
    }
  }

  Future<void> _search({String initialQuery = ''}) async {
    final result = await _pickLocation(
      title: 'Find a place',
      initialQuery: initialQuery,
      useRegion: true,
    );

    if (!mounted || result == null) return;

    if (result.place != null) {
      _showPlace(result.place!);
    } else {
      _showExternalPlace(result);
    }
  }

  // ==============================
  // REGION FILTER
  // ==============================

  void _selectRegion(String value) {
    _hideKeyboard();
    _voice.stopSpeaking();

    final position = switch (value) {
      'North' => const LatLng(21, 105.8),
      'Central' => const LatLng(16, 108),
      'South' => const LatLng(10.8, 106),
      _ => const LatLng(16, 106),
    };

    markerVersion++;

    setState(() {
      _clearSelection();

      _destination = null;
      _region = value;

      _center = position;
      _zoom = value == 'All' ? 5.2 : 7;

      _catalogMarkers = {};
    });

    _moveCamera(position, _zoom);

    refreshMarkers();
  }

  void _showPlace(TourismPlace place) {
    _hideKeyboard();
    _voice.stopSpeaking();

    _remember(place);

    markerVersion++;

    setState(() {
      _clearSelection();

      if (_destination != null && place.destinationId != _destination!.id) {
        _destination = null;
      }

      if (_region != 'All' && place.region != _region) {
        _region = 'All';
      }

      _selectedPlace = place;
      _center = place.position;
      _zoom = 15;

      _catalogMarkers = {};
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _moveCamera(place.position, 15);
      refreshMarkers();
    });
  }

  void _showExternalPlace(RouteLocation location) {
    final point = location.position;

    if (point == null) return;

    if (!vnBounds.contains(point)) {
      _message('This place is outside the map area.');
      return;
    }

    _voice.stopSpeaking();

    markerVersion++;

    setState(() {
      _clearSelection();

      _destination = null;
      _region = 'All';

      _externalPlace = location;
      _center = point;
      _zoom = 17;

      _catalogMarkers = {};
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      _moveCamera(point, 17);
      refreshMarkers();
    });
  }

  Future<void> _dropPin(LatLng point) async {
    if (_directionsVisible || !vnBounds.contains(point)) {
      return;
    }

    final location = RouteLocation.fromCoordinates(point);

    _showExternalPlace(location);

    try {
      final address = await OsmSearchService.reverseGeocode(point);

      if (!mounted || !identical(_externalPlace, location)) {
        return;
      }

      setState(() {
        _externalPlace = RouteLocation.fromCoordinates(
          point,
          name: address.split(',').first,
          address: address,
        );
      });
    } catch (_) {}
  }

  // ==============================
  // VOICE SEARCH
  // ==============================

  Future<void> _startVoice() async {
    if (_voiceListening) {
      await _voice.stopListening();

      if (mounted) {
        setState(() => _voiceListening = false);
      }

      return;
    }

    setState(() => _voiceListening = true);

    try {
      final available = await _voice.listen(
        vietnamese: true,

        onStatus: (status) {
          if (!mounted) return;

          setState(() {
            _voiceListening = status == 'listening';
          });
        },

        onResult: (text) async {
          if (!mounted) return;

          setState(() => _voiceListening = false);

          await _voice.stopListening();

          if (!mounted) return;

          final query = text.trim();

          if (query.isEmpty) return;

          await _search(initialQuery: query);
        },
      );

      if (!available && mounted) {
        setState(() => _voiceListening = false);

        _showVoiceHelp();
      }
    } catch (_) {
      if (!mounted) return;

      setState(() => _voiceListening = false);

      _showVoiceHelp();
    }
  }

  void _showVoiceHelp() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.mic_off_outlined, color: green),

        title: const Text('Voice search unavailable'),

        content: const Text(
          'Please enable microphone permission '
          'and check the speech recognition '
          'service on your device.',
        ),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),

            child: const Text('Close'),
          ),

          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _search();
            },

            child: const Text('Type instead'),
          ),
        ],
      ),
    );
  }

  // ==============================
  // CURRENT LOCATION
  // ==============================

  Future<void> _locate() async {
    if (_locating) return;

    setState(() => _locating = true);

    try {
      final position = await getMapLocation();

      if (!mounted) return;

      if (!vnBounds.contains(position)) {
        _message('Your location is outside the map area.');
        return;
      }

      setState(() => _userPosition = position);

      await _moveCamera(position, 17);
    } catch (error) {
      _message(
        error is MapRoutesException
            ? error.message
            : 'Could not get your location.',
      );
    } finally {
      if (mounted) {
        setState(() => _locating = false);
      }
    }
  }

  // ==============================
  // MAP LAYERS
  // ==============================

  void _showMapLayers() {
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

            if (value == ExplorerMapLayer.openStreetMap) {
              _resetCompass();
            }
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

  // ==============================
  // INLINE DIRECTIONS
  // ==============================

  Future<void> _openDirections({RouteLocation? destination}) async {
    if (_startingNavigation) return;

    final version = ++_routeVersion;

    _voice.stopSpeaking();

    setState(() {
      _directionsVisible = true;

      _routeStart = null;
      _routeEnd = destination;

      _activeRoute = null;
      _routeError = null;

      _stops.clear();

      _sheetExtent = .44;
      _routeLoading = true;
    });

    try {
      final point = await getMapLocation();

      if (!mounted || version != _routeVersion) {
        return;
      }

      setState(() {
        _userPosition = point;

        _routeStart = RouteLocation.currentLocation(point);

        _routeLoading = false;
      });
    } catch (_) {
      if (!mounted || version != _routeVersion) {
        return;
      }

      setState(() {
        _routeLoading = false;

        _routeError = 'Choose a starting point or enable GPS.';
      });

      return;
    }

    if (_routeEnd != null) {
      await _calculateRoute();
    }
  }

  void _closeDirections() {
    setState(() {
      _resetDirections();
      _sheetExtent = .48;
    });

    final point = _selectedPlace?.position ?? _externalPlace?.position;

    if (point != null) {
      _moveCamera(point, 16);
    }

    refreshMarkers();
  }

  // ==============================
  // CALCULATE ROUTE
  // Supports all five transport modes.
  // ==============================

  Future<void> _calculateRoute() async {
    if (!_directionsVisible) return;

    final start = _routeStart;
    final end = _routeEnd;

    final version = ++_routeVersion;
    final mode = _travelMode;

    final stops = List<RouteLocation>.of(_stops);

    if (start == null ||
        end == null ||
        start.position == null ||
        end.position == null) {
      setState(() {
        _activeRoute = null;
        _routeLoading = false;

        _routeError = 'Choose a starting point and destination.';
      });

      return;
    }

    if (start.position == end.position && stops.isEmpty) {
      setState(() {
        _activeRoute = null;
        _routeLoading = false;

        _routeError = 'Starting point and destination are the same.';
      });

      return;
    }

    setState(() {
      _routeLoading = true;
      _routeError = null;
      _activeRoute = null;
    });

    try {
      final route = await MapRoutingService.getRoute(
        start: start.position!,
        end: end.position!,
        mode: mode,

        waypoints: [
          for (final stop in stops)
            if (stop.position != null) stop.position!,
        ],
      );

      if (!mounted || version != _routeVersion || !_directionsVisible) {
        return;
      }

      setState(() {
        _activeRoute = MapDirectionsResult(
          start: start,
          end: end,
          mode: mode,
          route: route,
          waypoints: stops,
        );

        _routeLoading = false;
      });

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || version != _routeVersion) {
          return;
        }

        _fitPoints(route.points);
      });
    } catch (error) {
      if (!mounted || version != _routeVersion) {
        return;
      }

      setState(() {
        _routeLoading = false;

        _routeError = error is MapRoutesException
            ? error.message
            : 'Could not calculate the route.';
      });
    }
  }

  Future<void> _changeTravelMode(MapTravelMode mode) async {
    if (_startingNavigation || _travelMode == mode) {
      return;
    }

    setState(() {
      _travelMode = mode;

      _activeRoute = null;
      _routeError = null;
    });

    await _calculateRoute();
  }

  Future<void> _editStart() async {
    if (_startingNavigation) return;

    final result = await _pickLocation(
      title: 'Choose starting point',
      allowCurrentLocation: true,
    );

    if (!mounted || !_directionsVisible || result == null) {
      return;
    }

    setState(() => _routeStart = result);

    await _calculateRoute();
  }

  Future<void> _editDestination() async {
    if (_startingNavigation) return;

    final result = await _pickLocation(title: 'Choose destination');

    if (!mounted || !_directionsVisible || result == null) {
      return;
    }

    setState(() {
      _routeEnd = result;
      _selectedPlace = result.place;

      _externalPlace = result.place == null ? result : null;
    });

    if (result.place != null) {
      _remember(result.place!);
    }

    await _calculateRoute();
  }

  Future<void> _swapLocations() async {
    if (_startingNavigation) return;

    setState(() {
      final previousStart = _routeStart;

      _routeStart = _routeEnd;
      _routeEnd = previousStart;

      _selectedPlace = _routeEnd?.place;

      _externalPlace = _routeEnd?.place == null ? _routeEnd : null;

      final reversed = _stops.reversed.toList();

      _stops
        ..clear()
        ..addAll(reversed);
    });

    await _calculateRoute();
  }

  Future<void> _addStop() async {
    if (_stops.length >= 4 ||
        _startingNavigation ||
        _travelMode == MapTravelMode.flight) {
      return;
    }

    final result = await _pickLocation(title: 'Add a stop');

    if (!mounted ||
        !_directionsVisible ||
        result == null ||
        result.position == null) {
      return;
    }

    setState(() => _stops.add(result));

    await _calculateRoute();
  }

  Future<void> _removeStop(int index) async {
    if (_startingNavigation || index < 0 || index >= _stops.length) {
      return;
    }

    setState(() => _stops.removeAt(index));

    await _calculateRoute();
  }

  // ==============================
  // START GPS NAVIGATION
  // Car, motorcycle and walking.
  // ==============================

  Future<void> _startNavigation() async {
    final result = _activeRoute;

    if (result == null ||
        _routeLoading ||
        _startingNavigation ||
        !result.mode.supportsNavigation) {
      return;
    }

    final end = result.end.position;

    if (end == null) return;

    final version = _routeVersion;

    setState(() => _startingNavigation = true);

    try {
      await _voice.stopListening();
      await _voice.stopSpeaking();

      final currentPosition = await getMapLocation();

      if (!mounted || !_directionsVisible || version != _routeVersion) {
        return;
      }

      final stops = [
        for (final stop in result.waypoints)
          if (stop.position != null) stop.position!,
      ];

      final route = await MapRoutingService.getRoute(
        start: currentPosition,
        end: end,
        mode: result.mode,
        waypoints: stops,
      );

      if (!mounted || !_directionsVisible || version != _routeVersion) {
        return;
      }

      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => MapNavigationScreen(
            route: route,
            destination: end,
            mode: result.mode,
            mapType: _layer.mapType,
            waypoints: stops,
          ),
        ),
      );
    } catch (error) {
      _message(
        error is MapRoutesException
            ? error.message
            : 'Could not start navigation.',
      );
    } finally {
      if (mounted) {
        setState(() => _startingNavigation = false);
      }
    }
  }

  // ==============================
  // CUSTOM MARKER DESIGN
  // ==============================

  Color pinColor(String category) {
    return switch (category) {
      'culture' => const Color(0xFF8957E5),
      'nature' => const Color(0xFF238636),
      'spiritual' => const Color(0xFFD97706),
      'beach' => const Color(0xFF0284C7),
      'food' => const Color(0xFFDC2626),
      _ => green,
    };
  }

  IconData pinIcon(String category) {
    return switch (category) {
      'culture' => Icons.museum,
      'nature' => Icons.park,
      'spiritual' => Icons.temple_buddhist,
      'beach' => Icons.beach_access,
      'food' => Icons.restaurant,
      _ => Icons.place,
    };
  }

  String categoryLabel(String category) {
    return switch (category) {
      'culture' => 'Culture',
      'nature' => 'Nature',
      'spiritual' => 'Spiritual sites',
      'beach' => 'Beaches and islands',
      'food' => 'Food',
      _ => 'Attractions',
    };
  }

  Future<BitmapDescriptor> bitmap({
    required String key,
    required Color color,
    IconData? icon,
    String? text,
  }) async {
    final cached = iconCache[key];

    if (cached != null) return cached;

    final isCluster = text != null;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    final paint = Paint()..color = color;

    if (isCluster) {
      canvas.drawCircle(const Offset(48, 48), 42, paint);

      canvas.drawCircle(
        const Offset(48, 48),
        42,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    } else {
      final path = Path()
        ..moveTo(48, 93)
        ..cubicTo(39, 80, 13, 59, 13, 38)
        ..cubicTo(13, 19, 28, 4, 48, 4)
        ..cubicTo(68, 4, 83, 19, 83, 38)
        ..cubicTo(83, 59, 57, 80, 48, 93)
        ..close();

      canvas.drawPath(path, paint);

      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }

    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text ?? String.fromCharCode(icon!.codePoint),

        style: TextStyle(
          color: Colors.white,
          fontSize: isCluster ? 30 : 34,
          fontWeight: FontWeight.bold,

          fontFamily: isCluster ? null : icon!.fontFamily,

          package: isCluster ? null : icon!.fontPackage,
        ),
      ),
    )..layout();

    final centerY = isCluster ? 48.0 : 38.0;

    painter.paint(
      canvas,
      Offset(48 - painter.width / 2, centerY - painter.height / 2),
    );

    painter.dispose();

    final picture = recorder.endRecording();

    try {
      final image = await picture.toImage(96, 96);

      try {
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);

        if (bytes == null) {
          throw StateError('Could not render map marker.');
        }

        final descriptor = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          width: 44,
          height: 44,
        );

        if (mounted) {
          iconCache[key] = descriptor;

          while (iconCache.length > 64) {
            iconCache.remove(iconCache.keys.first);
          }
        }

        return descriptor;
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  // ==============================
  // PROVINCE CLUSTERS
  // ==============================

  Future<void> refreshMarkers() async {
    if (!mounted || _map == null) return;

    final version = ++markerVersion;

    if (_directionsVisible) return;

    final currentZoom = _zoom;
    final places = _filteredPlaces;
    final next = <Marker>{};

    try {
      if (currentZoom < detailZoom) {
        final groups = <String, List<TourismPlace>>{};

        for (final place in places) {
          groups.putIfAbsent(place.province, () => <TourismPlace>[]).add(place);
        }

        for (final entry in groups.entries) {
          final group = entry.value;

          final point = LatLng(
            group.fold<double>(
                  0,
                  (sum, place) => sum + place.position.latitude,
                ) /
                group.length,

            group.fold<double>(
                  0,
                  (sum, place) => sum + place.position.longitude,
                ) /
                group.length,
          );

          final icon = await bitmap(
            key: 'cluster:${group.length}',
            color: green,
            text: '${group.length}',
          );

          if (!mounted || version != markerVersion) {
            return;
          }

          next.add(
            Marker(
              markerId: MarkerId('cluster:${entry.key}'),

              position: point,
              anchor: const Offset(.5, .5),
              icon: icon,
              consumeTapEvents: true,

              infoWindow: InfoWindow(
                title: entry.key,
                snippet: '${group.length} places',
              ),

              onTap: () {
                _hideKeyboard();
                _moveCamera(point, detailZoom);
              },
            ),
          );
        }
      } else {
        for (final place in places) {
          final icon = await bitmap(
            key: 'pin:${place.category}',
            color: pinColor(place.category),
            icon: pinIcon(place.category),
          );

          if (!mounted || version != markerVersion) {
            return;
          }

          next.add(
            Marker(
              markerId: MarkerId(place.id),
              position: place.position,
              icon: icon,
              anchor: const Offset(.5, 1),
              consumeTapEvents: true,
              onTap: () => _showPlace(place),
            ),
          );
        }
      }

      if (mounted && version == markerVersion && !_directionsVisible) {
        setState(() => _catalogMarkers = next);
      }
    } catch (_) {
      if (mounted && version == markerVersion) {
        _message('Could not show map pins.');
      }
    }
  }

  // ==============================
  // MAP MARKERS
  // Includes flight airport markers.
  // ==============================

  Set<Marker> get _markers {
    final start = _routeStart;
    final end = _routeEnd;
    final external = _externalPlace;

    final flight = _activeRoute?.route.flightJourney;

    return {
      if (!_directionsVisible) ..._catalogMarkers,

      if (!_directionsVisible && external != null && external.position != null)
        Marker(
          markerId: const MarkerId('external_place'),
          position: external.position!,

          infoWindow: InfoWindow(title: external.displayName),
        ),

      if (!_directionsVisible && _userPosition != null)
        Marker(
          markerId: const MarkerId('current_location'),
          position: _userPosition!,

          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),

          infoWindow: const InfoWindow(title: 'Your location'),
        ),

      if (_directionsVisible) ...[
        if (start != null && start.position != null)
          Marker(
            markerId: const MarkerId('route_start'),
            position: start.position!,

            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),

            infoWindow: InfoWindow(title: start.displayName),
          ),

        if (end != null && end.position != null)
          Marker(
            markerId: const MarkerId('route_end'),
            position: end.position!,

            infoWindow: InfoWindow(title: end.displayName),
          ),

        for (int i = 0; i < _stops.length; i++)
          if (_stops[i].position != null)
            Marker(
              markerId: MarkerId('stop_$i'),
              position: _stops[i].position!,

              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueOrange,
              ),

              infoWindow: InfoWindow(title: _stops[i].displayName),
            ),

        // Departure airport.
        if (flight != null)
          Marker(
            markerId: const MarkerId('departure_airport'),

            position: flight.departure.position,

            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueViolet,
            ),

            infoWindow: InfoWindow(
              title:
                  '${flight.departure.name} '
                  '(${flight.departure.code})',

              snippet: 'Departure airport',
            ),
          ),

        // Arrival airport.
        if (flight != null)
          Marker(
            markerId: const MarkerId('arrival_airport'),

            position: flight.arrival.position,

            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueViolet,
            ),

            infoWindow: InfoWindow(
              title:
                  '${flight.arrival.name} '
                  '(${flight.arrival.code})',

              snippet: 'Arrival airport',
            ),
          ),
      ],
    };
  }

  // ==============================
  // ROUTE POLYLINES
  // Road: solid line.
  // Flight: dashed geodesic line.
  // ==============================

  Set<Polyline> get _polylines {
    final route = _activeRoute?.route;

    if (route == null) return {};

    final flight = route.flightJourney;

    if (flight != null) {
      return {
        if (flight.roadToAirport.points.length > 1)
          Polyline(
            polylineId: const PolylineId('road_to_airport'),

            points: flight.roadToAirport.points,

            color: teal,
            width: 6,
            zIndex: 2,
          ),

        Polyline(
          polylineId: const PolylineId('flight_path'),

          points: flight.flightPoints,

          color: const Color(0xFF5040FF),
          width: 5,
          geodesic: true,

          patterns: [PatternItem.dash(20), PatternItem.gap(12)],

          zIndex: 3,
        ),

        if (flight.roadFromAirport.points.length > 1)
          Polyline(
            polylineId: const PolylineId('road_from_airport'),

            points: flight.roadFromAirport.points,

            color: teal,
            width: 6,
            zIndex: 2,
          ),
      };
    }

    return {
      Polyline(
        polylineId: const PolylineId('route_border'),

        points: route.points,

        color: const Color(0xFF202080),
        width: 10,
        zIndex: 1,
      ),

      Polyline(
        polylineId: const PolylineId('route_line'),

        points: route.points,

        color: const Color(0xFF5040FF),
        width: 7,
        zIndex: 2,
      ),
    };
  }

  // ==============================
  // COMMON UI
  // ==============================

  Widget _roundButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    bool primary = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),

      child: Material(
        color: primary ? teal : Colors.white,
        elevation: 3,

        borderRadius: BorderRadius.circular(primary ? 16 : 28),

        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,

          constraints: const BoxConstraints.tightFor(width: 44, height: 44),

          icon: Icon(icon, color: primary ? Colors.white : green),
        ),
      ),
    );
  }

  Widget _handle() {
    return Center(
      child: Container(
        width: 36,
        height: 4,

        decoration: BoxDecoration(
          color: const Color(0xFFCFD5D4),
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  // ==============================
  // SEARCH HEADER
  // ==============================

  Widget _topPanel() {
    if (_directionsVisible) {
      return _routeHeader();
    }

    final title =
        _externalPlace?.displayName ??
        _selectedPlace?.name ??
        _destination?.title ??
        'Search here';

    return SafeArea(
      bottom: false,

      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Material(
            color: Colors.white,
            elevation: 4,

            borderRadius: BorderRadius.circular(30),

            child: SizedBox(
              height: 54,

              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(30),

                      onTap: () => _search(),

                      child: Padding(
                        padding: const EdgeInsets.only(left: 16),

                        child: Row(
                          children: [
                            const Icon(Icons.search, color: green),

                            const SizedBox(width: 10),

                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,

                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  IconButton(
                    tooltip: 'Voice search',

                    onPressed: _startVoice,

                    icon: Icon(
                      _voiceListening ? Icons.mic : Icons.mic_none,

                      color: _voiceListening ? Colors.red : green,
                    ),
                  ),

                  IconButton(
                    tooltip: _hasDetails ? 'Close' : 'Saved places',

                    onPressed: _hasDetails ? _closeDetails : _showSavedCatalog,

                    icon: Icon(
                      _hasDetails ? Icons.close : Icons.bookmark_outline,

                      color: green,
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (!_hasDetails) ...[const SizedBox(height: 10), _regionBar()],

          if (_destination != null && !_hasDetails)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [
                Flexible(
                  child: InputChip(
                    label: Text(_destination!.title),

                    onDeleted: () => _selectRegion('All'),
                  ),
                ),

                IconButton(
                  onPressed: _saving
                      ? null
                      : () => _toggleSaved(destinationRef(_destination!.id)),

                  icon: Icon(
                    _data.favorites.contains(destinationRef(_destination!.id))
                        ? Icons.bookmark
                        : Icons.bookmark_outline,

                    color: green,
                  ),
                ),
              ],
            ),

          if (_voiceListening)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),

                child: Row(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    Icon(Icons.mic, color: Colors.red),

                    SizedBox(width: 8),

                    Text('Listening...'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==============================
  // REGION BAR
  // ==============================

  Widget _regionBar() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,

      child: Row(
        children: [
          for (final region in regions)
            Padding(
              padding: const EdgeInsets.only(right: 8),

              child: Material(
                elevation: 2,

                color: _region == region
                    ? const Color(0xFFDDF1E8)
                    : Colors.white,

                borderRadius: BorderRadius.circular(22),

                child: InkWell(
                  borderRadius: BorderRadius.circular(22),

                  onTap: () => _selectRegion(region),

                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),

                    child: Text(
                      region,

                      style: const TextStyle(
                        color: green,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==============================
  // INLINE DIRECTIONS HEADER
  // ==============================

  Widget _routeField({
    required IconData icon,
    required Color color,
    required String title,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: _startingNavigation ? null : onTap,

      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),

        child: Row(
          children: [
            Icon(icon, color: color, size: 20),

            const SizedBox(width: 10),

            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,

                style: TextStyle(
                  fontSize: 14,

                  color: color == Colors.blue ? Colors.blue : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _routeHeader() {
    return SafeArea(
      bottom: false,

      child: Material(
        color: Colors.white,
        elevation: 4,

        borderRadius: BorderRadius.circular(20),

        child: Padding(
          padding: const EdgeInsets.all(12),

          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,

                  children: [
                    _routeField(
                      icon: Icons.my_location,
                      color: Colors.blue,

                      title:
                          _routeStart?.displayName ?? 'Choose starting point',

                      onTap: _editStart,
                    ),

                    const Divider(height: 1, indent: 30),

                    _routeField(
                      icon: Icons.location_on,
                      color: Colors.red,

                      title: _routeEnd?.displayName ?? 'Choose destination',

                      onTap: _editDestination,
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: 'Swap locations',

                onPressed: _startingNavigation ? null : _swapLocations,

                icon: const Icon(Icons.swap_vert, color: green),
              ),

              IconButton(
                tooltip: 'Close directions',
                onPressed: _closeDirections,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================
  // DIRECTIONS BOTTOM PANEL
  // ==============================

  Widget _routePanel(ScrollController controller) {
    final result = _activeRoute;
    final target = _routeEnd?.place;

    return MapDirectionsPanel(
      controller: controller,
      start: _routeStart,
      end: _routeEnd,

      mode: _travelMode,
      route: result?.route,

      stops: List<RouteLocation>.unmodifiable(_stops),

      loading: _routeLoading,
      starting: _startingNavigation,
      error: _routeError,

      onModeChanged: _changeTravelMode,

      onClose: _closeDirections,
      onStart: _startNavigation,
      onAddStop: _addStop,
      onRetry: _calculateRoute,
      onRemoveStop: _removeStop,

      onOverview: () {
        if (result != null) {
          _fitPoints(result.route.points);
        }
      },

      saved: target != null && _data.favorites.contains(placeRef(target.id)),

      onSave: target == null || _saving
          ? null
          : () => _toggleSaved(placeRef(target.id)),
    );
  }

  // ==============================
  // EXTERNAL PLACE DETAILS
  // ==============================

  Widget _externalPanel(RouteLocation location, ScrollController controller) {
    return Material(
      color: Colors.white,
      elevation: 8,

      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),

      clipBehavior: Clip.antiAlias,

      child: ListView(
        controller: controller,
        padding: const EdgeInsets.all(16),

        children: [
          _handle(),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: Text(
                  location.displayName,

                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              IconButton(
                onPressed: _closeDetails,
                icon: const Icon(Icons.close),
              ),
            ],
          ),

          Text(
            location.displayAddress,

            style: const TextStyle(color: Colors.black54),
          ),

          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: teal),

                onPressed: () => _openDirections(destination: location),

                icon: const Icon(Icons.directions),
                label: const Text('Directions'),
              ),

              OutlinedButton.icon(
                onPressed: () => _speak(
                  '${location.displayName}. '
                  '${location.displayAddress}',
                ),

                icon: const Icon(Icons.volume_up_outlined),

                label: const Text('Listen'),
              ),
            ],
          ),

          const SizedBox(height: 14),

          const Text(
            '© OpenStreetMap contributors',

            style: TextStyle(color: Colors.grey, fontSize: 11),
          ),
        ],
      ),
    );
  }

  // ==============================
  // TOURISM PLACE DETAILS
  // ==============================

  Widget _placePanel(TourismPlace place, ScrollController controller) {
    final saved = _data.favorites.contains(placeRef(place.id));

    final visited = _data.visits.containsKey(place.id);

    final nearby = _catalog
        .where(
          (other) => other.id != place.id && other.province == place.province,
        )
        .take(5)
        .toList();

    return Material(
      color: Colors.white,
      elevation: 8,

      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),

      clipBehavior: Clip.antiAlias,

      child: ListView(
        controller: controller,

        padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),

        children: [
          _handle(),

          const SizedBox(height: 14),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Expanded(
                child: Text(
                  place.name,

                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              IconButton(
                tooltip: saved ? 'Remove from saved places' : 'Save place',

                onPressed: _saving
                    ? null
                    : () => _toggleSaved(placeRef(place.id)),

                icon: Icon(
                  saved ? Icons.bookmark : Icons.bookmark_border,

                  color: green,
                ),
              ),

              IconButton(
                tooltip: 'Close',
                onPressed: _closeDetails,
                icon: const Icon(Icons.close),
              ),
            ],
          ),

          Text(place.province, style: const TextStyle(color: Colors.black54)),

          const SizedBox(height: 6),

          Row(
            children: [
              Icon(
                pinIcon(place.category),
                color: pinColor(place.category),
                size: 16,
              ),

              const SizedBox(width: 6),

              Text(categoryLabel(place.category)),
            ],
          ),

          const SizedBox(height: 16),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: teal,

                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),

                onPressed: () => _openDirections(
                  destination: RouteLocation.fromPlace(place),
                ),

                icon: const Icon(Icons.directions),
                label: const Text('Directions'),
              ),

              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () => _toggleSaved(placeRef(place.id)),

                icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline),

                label: Text(saved ? 'Saved' : 'Save'),
              ),

              OutlinedButton.icon(
                onPressed: () {
                  _nav.openPlanner((
                    title: place.name,
                    target: placeRef(place.id),
                  ));
                },

                icon: const Icon(Icons.event_available_outlined),

                label: const Text('Add to Planner'),
              ),

              OutlinedButton.icon(
                onPressed: visited || _recordingVisit
                    ? null
                    : () => _recordVisit(place),

                icon: Icon(visited ? Icons.check_circle : Icons.flag_outlined),

                label: Text(visited ? 'Visited' : 'Mark as visited'),
              ),

              OutlinedButton.icon(
                onPressed: () => _speak(
                  '${place.name}. '
                  '${place.description}',

                  language: 'en-US',
                ),

                icon: const Icon(Icons.volume_up_outlined),

                label: const Text('Listen'),
              ),
            ],
          ),

          const SizedBox(height: 18),

          if (place.description.isNotEmpty) ...[
            Text(place.description, style: const TextStyle(height: 1.5)),

            const SizedBox(height: 14),
          ],

          PlacePhoto(place: place),

          if (nearby.isNotEmpty) ...[
            const SizedBox(height: 22),

            const Text(
              'More places in this area',

              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            SizedBox(
              height: 94,

              child: ListView.separated(
                scrollDirection: Axis.horizontal,

                itemCount: nearby.length,

                separatorBuilder: (_, _) => const SizedBox(width: 10),

                itemBuilder: (_, index) {
                  final other = nearby[index];

                  return SizedBox(
                    width: 220,

                    child: Card(
                      color: const Color(0xFFF1F6F3),
                      elevation: 0,

                      child: InkWell(
                        onTap: () => _showPlace(other),

                        child: Padding(
                          padding: const EdgeInsets.all(12),

                          child: Row(
                            children: [
                              Icon(
                                pinIcon(other.category),

                                color: pinColor(other.category),
                              ),

                              const SizedBox(width: 10),

                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,

                                  crossAxisAlignment: CrossAxisAlignment.start,

                                  children: [
                                    Text(
                                      other.name,
                                      maxLines: 2,

                                      overflow: TextOverflow.ellipsis,

                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),

                                    const SizedBox(height: 4),

                                    Text(
                                      other.province,

                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.black54,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==============================
  // DISCOVERY
  // ==============================

  void _showPlacesList() {
    final places = _filteredPlaces;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,

      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .60,

          child: Column(
            children: [
              Text(
                _destination?.title ?? 'Explore Vietnam',

                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 12),

              Expanded(
                child: ListView.builder(
                  itemCount: places.length,

                  itemBuilder: (_, index) {
                    final place = places[index];

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: pinColor(
                          place.category,
                        ).withValues(alpha: .1),

                        child: Icon(
                          pinIcon(place.category),
                          color: pinColor(place.category),
                        ),
                      ),

                      title: Text(place.name),
                      subtitle: Text(place.province),

                      onTap: () {
                        Navigator.pop(sheetContext);
                        _showPlace(place);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _discoveryPanel() {
    return Material(
      color: Colors.white,
      elevation: 8,

      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),

      child: InkWell(
        onTap: _showPlacesList,

        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              _handle(),

              const SizedBox(height: 12),

              Row(
                children: [
                  const Icon(Icons.explore_outlined, size: 28, color: green),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        const Text(
                          'Explore Vietnam',

                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          '${_filteredPlaces.length} places'
                          ' · ${_destination?.title ?? _region}',

                          style: const TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                  ),

                  const Icon(Icons.keyboard_arrow_up, color: green),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==============================
  // MAIN MAP
  // ==============================

  @override
  Widget build(BuildContext context) {
    context.watch<TravelData>();

    final useOsm = _layer == ExplorerMapLayer.openStreetMap;

    final external = _externalPlace;
    final place = _selectedPlace;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final bottomHeight = _hasDetails
              ? constraints.maxHeight * _sheetExtent
              : 100.0;

          final topPadding =
              MediaQuery.paddingOf(context).top +
              (_directionsVisible
                  ? 120.0
                  : _hasDetails
                  ? 75.0
                  : _destination == null
                  ? 120.0
                  : 170.0);

          final availableHeight =
              constraints.maxHeight - bottomHeight - topPadding - 20;

          return Stack(
            children: [
              GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _center,
                  zoom: _zoom,
                ),

                cameraTargetBounds: CameraTargetBounds(vnBounds),

                minMaxZoomPreference: MinMaxZoomPreference(4, useOsm ? 19 : 21),

                mapType: _layer.mapType,

                tileOverlays: {if (useOsm) _osmTiles.overlay},

                trafficEnabled: !useOsm && _trafficEnabled,

                buildingsEnabled: !useOsm && _buildingsEnabled,

                indoorViewEnabled: false,
                compassEnabled: true,
                rotateGesturesEnabled: true,
                tiltGesturesEnabled: !useOsm,
                zoomGesturesEnabled: true,
                scrollGesturesEnabled: true,
                mapToolbarEnabled: false,
                zoomControlsEnabled: false,
                myLocationEnabled: false,
                myLocationButtonEnabled: false,

                markers: _markers,
                polylines: _polylines,

                padding: EdgeInsets.only(
                  top: topPadding,

                  bottom: bottomHeight
                      .clamp(
                        0.0,
                        math.max(0.0, constraints.maxHeight - topPadding - 30),
                      )
                      .toDouble(),

                  right: 10,
                ),

                onMapCreated: (controller) {
                  _map = controller;

                  refreshMarkers();
                  _focusFromHome();
                },

                onCameraMove: (position) {
                  _center = position.target;

                  if ((_zoom < detailZoom) != (position.zoom < detailZoom)) {
                    markerVersion++;
                  }

                  _zoom = position.zoom;
                },

                onCameraIdle: refreshMarkers,
                onLongPress: _dropPin,
                onTap: (_) => _hideKeyboard(),
              ),

              // Search / route header.
              Positioned(top: 8, left: 12, right: 12, child: _topPanel()),

              // Floating map controls.
              if (availableHeight > 55)
                Positioned(
                  right: 12,
                  bottom: bottomHeight + 12,

                  child: Column(
                    mainAxisSize: MainAxisSize.min,

                    children: [
                      _roundButton(
                        icon: Icons.layers_outlined,
                        tooltip: 'Map layers',
                        onPressed: _showMapLayers,
                      ),

                      if (availableHeight > 250 &&
                          !_directionsVisible &&
                          !useOsm)
                        _roundButton(
                          icon: Icons.threed_rotation,
                          tooltip: '3D view',
                          onPressed: _show3D,
                        ),

                      if (availableHeight > 300 && !_directionsVisible)
                        _roundButton(
                          icon: Icons.explore_outlined,
                          tooltip: 'Reset compass',
                          onPressed: _resetCompass,
                        ),

                      if (availableHeight > 410 && !_directionsVisible) ...[
                        _roundButton(
                          icon: Icons.add,
                          tooltip: 'Zoom in',
                          onPressed: () => _changeZoom(1),
                        ),

                        _roundButton(
                          icon: Icons.remove,
                          tooltip: 'Zoom out',
                          onPressed: () => _changeZoom(-1),
                        ),
                      ],

                      if (availableHeight > 110)
                        _roundButton(
                          icon: _locating
                              ? Icons.hourglass_top
                              : Icons.my_location,

                          tooltip: 'Your location',
                          onPressed: _locate,
                        ),

                      if (!_hasDetails && availableHeight > 175)
                        _roundButton(
                          icon: Icons.directions,
                          tooltip: 'Directions',
                          primary: true,
                          onPressed: () => _openDirections(),
                        ),
                    ],
                  ),
                ),

              // Map attribution.
              if (useOsm && availableHeight > 30)
                Positioned(
                  left: 8,
                  bottom: bottomHeight + 8,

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

              // Place details / Directions.
              if (_hasDetails)
                NotificationListener<DraggableScrollableNotification>(
                  onNotification: (notification) {
                    final extent = notification.extent;

                    if ((_sheetExtent - extent).abs() > .015) {
                      setState(() => _sheetExtent = extent);
                    }

                    return false;
                  },

                  child: DraggableScrollableSheet(
                    key: ValueKey(
                      _directionsVisible
                          ? 'directions'
                          : external != null
                          ? 'external'
                          : place!.id,
                    ),

                    initialChildSize: _directionsVisible ? .44 : .48,

                    minChildSize: .18,
                    maxChildSize: .85,

                    snap: true,

                    snapSizes: const [.18, .48, .85],

                    builder: (_, controller) {
                      if (_directionsVisible) {
                        return _routePanel(controller);
                      }

                      if (external != null) {
                        return _externalPanel(external, controller);
                      }

                      return _placePanel(place!, controller);
                    },
                  ),
                )
              else
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _discoveryPanel(),
                ),
            ],
          );
        },
      ),
    );
  }
}
