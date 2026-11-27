import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/app_nav.dart';
import '../../core/models/destination.dart';
import '../../core/models/travel_records.dart';
import '../../core/providers/travel_data.dart';
import '../../core/models/tourism_place.dart';
import 'models/place_selection.dart';
import 'services/map_location_service.dart';
import 'services/map_exception.dart';
import 'widgets/map_place_picker.dart';
import 'widgets/place_photo.dart';

class InteractiveMapScreen extends StatefulWidget {
  const InteractiveMapScreen({super.key});
  @override
  State<InteractiveMapScreen> createState() => _InteractiveMapScreenState();
}

class _InteractiveMapScreenState extends State<InteractiveMapScreen> {
  static const green = Color(0xFF0F4C3A);
  static const _teal = Color(0xFF087F8C);
  static const detailZoom = 12.0;
  static final vnBounds = LatLngBounds(
    southwest: const LatLng(8, 102),
    northeast: const LatLng(24, 118),
  );
  static const regions = {
    'All': 'All',
    'North': 'North',
    'Central': 'Central',
    'South': 'South',
  };

  final iconCache = <String, BitmapDescriptor>{};
  late final AppNav _nav;
  TravelData get _data => context.read<TravelData>();
  List<TourismPlace> get _catalog => _data.places;
  Destination? _destination;
  GoogleMapController? map;
  Set<Marker> markers = {};
  LatLng center = const LatLng(16, 106);
  double zoom = 5.2;
  String region = 'All';
  int markerVersion = 0;
  TourismPlace? _selectedPlace;
  LatLng? _userPosition;
  bool _locating = false;
  bool _saving = false;
  bool _recordingVisit = false;
  bool _openingSearch = false;
  double _sheetExtent = .48;

  List<TourismPlace> get _savedPlaces => _catalog
      .where((place) => _data.favorites.contains(placeRef(place.id))).toList();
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
    _nav.mapFocus.removeListener(_focusFromHome);
    super.dispose();
  }

  void message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }

  void hideKeyboard() => FocusScope.of(context).unfocus();

  Future<void> _remember(TourismPlace place) async {
    try {
      await _data.rememberPlace(place.id);
    } catch (_) {
      // The selected place remains available when history cannot be saved.
    }
  }

  Future<void> _toggleSaved(CatalogRef target) async {
    if (_saving) return;
    final saved = !_data.favorites.contains(target);
    setState(() => _saving = true);
    try {
      await _data.setFavorite(target, saved);
      message(saved ? 'Place saved.' : 'Place removed from saved places.');
    } catch (_) {
      message('Could not save this place. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _recordVisit(TourismPlace place) async {
    if (_recordingVisit || _data.visits.containsKey(place.id)) return;
    setState(() => _recordingVisit = true);
    try {
      await _data.recordVisit(place.id);
      message('Stamp added to your passport.');
    } catch (_) {
      message('Could not record your visit.');
    } finally {
      if (mounted) setState(() => _recordingVisit = false);
    }
  }

  void _focusFromHome() {
    final target = _nav.mapFocus.value;
    if (!mounted || map == null || target == null) return;
    _nav.mapFocus.value = null;

    switch (target.kind) {
      case CatalogKind.destination:
        final destination = _data.destination(target.id);
        if (destination == null) return;
        markerVersion++;
        setState(() {
          _destination = destination;
          _selectedPlace = null;
          region = destination.region;
          center = destination.center;
          zoom = detailZoom;
          markers = {};
        });
        _fitDestinationPlaces();
        refreshMarkers();
      case CatalogKind.place:
        final place = _data.place(target.id);
        if (place == null) return;
        showPlace(place);
    }
  }

  void _fitDestinationPlaces() {
    final places = filteredPlaces;
    if (places.length < 2) {
      final focus = places.isEmpty ? center : places.single.position;
      map?.animateCamera(CameraUpdate.newLatLngZoom(focus, detailZoom));
      return;
    }
    var south = places.first.position.latitude;
    var north = south;
    var west = places.first.position.longitude;
    var east = west;
    for (final place in places.skip(1)) {
      south = math.min(south, place.position.latitude);
      north = math.max(north, place.position.latitude);
      west = math.min(west, place.position.longitude);
      east = math.max(east, place.position.longitude);
    }
    map?.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(south - .001, west - .001),
          northeast: LatLng(north + .001, east + .001),
        ),
        32,
      ),
    );
  }

  bool _inScope(TourismPlace place) =>
      (region == 'All' || place.region == region) &&
      (_destination == null || place.destinationId == _destination!.id);

  List<TourismPlace> get filteredPlaces => _catalog.where(_inScope).toList();

  Future<void> showSearchResults() async {
    if (_openingSearch) return;
    _openingSearch = true;
    final result = await Navigator.push<RouteLocation>(context,
      MaterialPageRoute(builder: (_) => MapPlacePicker(
        title: 'Find a place',
        places: filteredPlaces,
        recent: _recentPlaces.where(_inScope).toList(),
        saved: _savedPlaces.where(_inScope).toList(),
      )),
    );
    _openingSearch = false;
    if (!mounted) return;
    if (result?.place case final place?) showPlace(place);
  }

  void selectRegion(String value) {
    hideKeyboard();
    final target = switch (value) {
      'North' => const LatLng(21, 105.8),
      'Central' => const LatLng(16, 108),
      'South' => const LatLng(10.8, 106),
      _ => const LatLng(16, 106),
    };
    markerVersion++;
    setState(() {
      _destination = null;
      region = value;
      center = target;
      zoom = value == 'All' ? 5.2 : 7;
      _selectedPlace = null;
      markers = {};
    });
    map?.animateCamera(CameraUpdate.newLatLngZoom(target, zoom));
    refreshMarkers();
  }

  void showPlace(TourismPlace place) {
    hideKeyboard();
    _remember(place);
    markerVersion++;
    setState(() {
      if (_destination != null && place.destinationId != _destination!.id) {
        _destination = null;
      }
      if (region != 'All' && region != place.region) region = 'All';
      _selectedPlace = place;
      _sheetExtent = .48;
      center = place.position;
      zoom = 15;
      markers = {};
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      map?.animateCamera(CameraUpdate.newLatLngZoom(place.position, 15));
      refreshMarkers();
    });
  }

  void _closePlace() {
    markerVersion++;
    setState(() {
      _selectedPlace = null;
      markers = {};
    });
    refreshMarkers();
  }

  void showPlacesList(List<TourismPlace> places, {required String title}) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: context.surfaceBg,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .6,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            Expanded(child: places.isEmpty
              ? const Center(child: Text('No places to show.'))
              : ListView.separated(
                itemCount: places.length,
                separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                itemBuilder: (_, index) {
                  final place = places[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: pinColor(place.category).withValues(alpha: .1),
                      child: Icon(pinIcon(place.category), color: pinColor(place.category)),
                    ),
                    title: Text(place.name),
                    subtitle: Text(place.province),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      showPlace(place);
                    },
                  );
                },
              )),
          ]),
        ),
      ),
    );
  }

  void _showSavedCatalog() {
    final data = _data;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListenableBuilder(
          listenable: data,
          builder: (_, _) => SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .5,
            child: data.favorites.isEmpty
                ? const Center(child: Text('You have no saved places yet.'))
                : ListView(
                    children: [
                      for (final target in data.favorites)
                        ListTile(
                          leading: Icon(target.kind == CatalogKind.place
                              ? Icons.place_outlined : Icons.map_outlined),
                          title: Text(data.title(target) ?? target.id),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            _nav.openMap(target);
                          },
                        ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _locate() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final point = await getMapLocation();
      if (!mounted) return;
      if (!vnBounds.contains(point)) {
        message('Your current location is outside the Vietnam map area.');
        return;
      }
      setState(() => _userPosition = point);
      await map?.animateCamera(CameraUpdate.newLatLngZoom(point, 15));
    } catch (error) {
      message(error is MapRoutesException ? error.message : 'Could not find your location. Please try again.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }
  Future<void> _openGoogleMaps(TourismPlace place) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination':
      '${place.position.latitude},${place.position.longitude}',
    });

    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!opened) message('Could not open Google Maps.');
    } catch (_) {
      message('Could not open Google Maps.');
    }
  }
  void changeZoom(double delta) => map?.animateCamera(
    CameraUpdate.newLatLngZoom(center, (zoom + delta).clamp(4.0, 19.0).toDouble()),
  );

  // custom pin

  Color pinColor(String type) {
    return switch (type) {
      'culture' => const Color(0xFF8957E5),
      'nature' => const Color(0xFF238636),
      'spiritual' => const Color(0xFFD97706),
      'beach' => const Color(0xFF0284C7),
      'food' => const Color(0xFFDC2626),
      _ => green,
    };
  }

  IconData pinIcon(String type) {
    return switch (type) {
      'culture' => Icons.museum,
      'nature' => Icons.park,
      'spiritual' => Icons.temple_buddhist,
      'beach' => Icons.beach_access,
      'food' => Icons.restaurant,
      _ => Icons.place,
    };
  }

  String categoryLabel(String value) {
    return switch (value) {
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
      canvas.drawCircle(
        const Offset(48, 48),
        42,
        paint,
      );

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

    final iconCenterY = isCluster ? 48.0 : 38.0;

    painter.paint(
      canvas,
      Offset(
        48 - painter.width / 2,
        iconCenterY - painter.height / 2,
      ),
    );

    final picture = recorder.endRecording();

    try {
      final image = await picture.toImage(96, 96);

      try {
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.png,
        );

        if (bytes == null) {
          throw StateError('Could not render the map pin.');
        }

        final descriptor = BitmapDescriptor.bytes(
          bytes.buffer.asUint8List(
            bytes.offsetInBytes,
            bytes.lengthInBytes,
          ),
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

  // xử lý gom cụm và zoom in / out

  Future<void> refreshMarkers() async {
    if (map == null || !mounted) return;

    final version = ++markerVersion;
    final currentZoom = zoom;
    final places = filteredPlaces;
    final next = <Marker>{};

    try {
      if (currentZoom < detailZoom) {
        // xu ly zoom out
        final groups = <String, List<TourismPlace>>{};

        for (final place in places) {
          groups
              .putIfAbsent(
            place.province,
                () => <TourismPlace>[],
          )
              .add(place);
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

          if (!mounted || version != markerVersion) return;

          next.add(
            Marker(
              markerId: MarkerId('cluster:${entry.key}'),
              position: point,
              anchor: const Offset(.5, .5),
              icon: icon,
              infoWindow: InfoWindow(
                title: entry.key,
                snippet: '${group.length} places',
              ),
              onTap: () {
                hideKeyboard();

                map?.animateCamera(
                  CameraUpdate.newLatLngZoom(
                    point,
                    detailZoom,
                  ),
                );
              },
            ),
          );
        }
      } else {
        // hàm xu ly zoom in
        for (final place in places) {
          final icon = await bitmap(
            key: 'pin:${place.category}',
            color: pinColor(place.category),
            icon: pinIcon(place.category),
          );

          if (!mounted || version != markerVersion) return;

          next.add(
            Marker(
              markerId: MarkerId(place.id),
              position: place.position,
              icon: icon,
              anchor: const Offset(.5, 1),
              onTap: () {
                hideKeyboard();
                showPlace(place);
              },
            ),
          );
        }
      }

      if (mounted && version == markerVersion) {
        setState(() => markers = next);
      }
    } catch (_) {
      if (mounted && version == markerVersion) {
        message('Could not show the map pins. Try changing the zoom.');
      }
    }
  }



  Widget _roundButton({required String tooltip, required IconData icon, required VoidCallback onPressed, bool primary = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        elevation: 3,
        shadowColor: Colors.black26,
        color: primary ? _teal : context.surfaceBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(primary ? 18 : 26)),
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          constraints: BoxConstraints.tightFor(width: primary ? 56 : 46, height: primary ? 56 : 46),
          icon: Icon(icon, color: primary ? Colors.white : context.brand, size: primary ? 28 : 23),
        ),
      ),
    );
  }

  Widget _topPanel() => SafeArea(
    bottom: false,
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Material(
        elevation: 4,
        shadowColor: Colors.black26,
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          onTap: showSearchResults,
          borderRadius: BorderRadius.circular(30),
          child: SizedBox(
            height: 56,
            child: Row(children: [
              const SizedBox(width: 18),
              Icon(_selectedPlace == null ? Icons.search : Icons.place, color: green, size: 27),
              const SizedBox(width: 12),
              Expanded(child: Text(
                _selectedPlace?.name ?? _destination?.title ?? 'Find places in Vietnam',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, color: _selectedPlace == null ? context.inkMuted : context.ink),
              )),
              if (_selectedPlace != null)
                IconButton(tooltip: 'Close place details', onPressed: _closePlace, icon: const Icon(Icons.close))
              else
                IconButton(
                  tooltip: 'Saved places',
                  onPressed: _showSavedCatalog,
                  icon: const Icon(Icons.bookmark_outline, color: green),
                ),
              const SizedBox(width: 6),
            ]),
          ),
        ),
      ),
      if (_selectedPlace == null && _destination != null)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            InputChip(
              label: Text(_destination!.title),
              onDeleted: () => selectRegion('All'),
            ),
            IconButton(
              tooltip: 'Save or remove destination',
              onPressed: _saving ? null : () => _toggleSaved(destinationRef(_destination!.id)),
              icon: Icon(_data.favorites.contains(destinationRef(_destination!.id))
                  ? Icons.bookmark : Icons.bookmark_outline),
            ),
          ],
        ),
      if (_selectedPlace == null) ...[
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final entry in regions.entries)
              Padding(
                padding: const EdgeInsets.only(right: 8, bottom: 6),
                child: Material(
                  elevation: 2,
                  shadowColor: Colors.black26,
                  color: entry.key == region ? (context.isDark ? const Color(0xFF244A3B) : const Color(0xFFDDF1E8)) : context.surfaceBg,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => selectRegion(entry.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(entry.value, style: const TextStyle(color: green, fontWeight: FontWeight.w600, fontSize: 13)),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ],
    ]),
  );

  Widget _placeDetails(TourismPlace place, ScrollController controller) {
    final saved = _data.favorites.contains(placeRef(place.id));
    final visited = _data.visits.containsKey(place.id);
    final nearby = _catalog.where((p) => p.id != place.id && p.province == place.province).take(5).toList();
    return Material(
      color: context.surfaceBg,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
        children: [
          Center(child: Container(
            width: 36, height: 4,
            decoration: BoxDecoration(color: const Color(0xFFCFD5D4), borderRadius: BorderRadius.circular(4)),
          )),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(place.name, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w700))),
            IconButton(
              tooltip: saved ? 'Remove from saved places' : 'Save place',
              onPressed: _saving ? null : () => _toggleSaved(placeRef(place.id)),
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: green),
            ),
            IconButton(tooltip: 'Close', onPressed: _closePlace, icon: const Icon(Icons.close)),
          ]),
          Text(place.province, style: TextStyle(color: context.inkMuted, fontSize: 14)),
          const SizedBox(height: 6),
          Row(children: [
            Icon(pinIcon(place.category), size: 16, color: pinColor(place.category)),
            const SizedBox(width: 6),
            Text(categoryLabel(place.category), style: TextStyle(fontSize: 13, color: context.inkMuted)),
          ]),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _teal, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12)),
              onPressed: () => _openGoogleMaps(place),
              icon: const Icon(Icons.directions, size: 20),
              label: const Text('Directions'),

            ),
            OutlinedButton.icon(
              onPressed: _saving ? null : () => _toggleSaved(placeRef(place.id)),
              icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline, size: 18),
              label: Text(saved ? 'Saved' : 'Save'),
            ),
            OutlinedButton.icon(
              onPressed: () => _nav.openPlanner((title: place.name, target: placeRef(place.id))),
              icon: const Icon(Icons.event_available_outlined, size: 18),
              label: const Text('Add to Planner'),
            ),
            OutlinedButton.icon(
              onPressed: visited || _recordingVisit ? null : () => _recordVisit(place),
              icon: Icon(visited ? Icons.check_circle : Icons.flag_outlined, size: 18),
              label: Text(visited ? 'Visited' : 'Mark as visited'),
            ),
          ]),
          const SizedBox(height: 18),
          if (place.description.isNotEmpty) ...[
            Text(place.description),
            const SizedBox(height: 12),
          ],
          PlacePhoto(place: place),
          if (nearby.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Text('More places in this area', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            SizedBox(height: 94, child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: nearby.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, index) {
                final other = nearby[index];
                return SizedBox(width: 220, child: Card(
                  color: context.softBg,
                  elevation: 0,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => showPlace(other),
                    child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [
                      Icon(pinIcon(other.category), color: green),
                      const SizedBox(width: 10),
                      Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(other.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 4),
                        Text(other.province, style: TextStyle(fontSize: 12, color: context.inkMuted)),
                      ])),
                    ])),
                  ),
                ));
              },
            )),
          ],
        ],
      ),
    );
  }

  Widget _discoveryPanel() => Material(
    color: context.surfaceBg,
    elevation: 8,
    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
    child: InkWell(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      onTap: () => showPlacesList(filteredPlaces, title: _destination?.title ?? (region == 'All' ? 'Explore Vietnam' : 'Explore ${regions[region]} Vietnam')),
      child: SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(child: Container(width: 34, height: 4, decoration: BoxDecoration(color: const Color(0xFFCFD5D4), borderRadius: BorderRadius.circular(4)))),
          const SizedBox(height: 14),
          Row(children: [
            const Icon(Icons.explore_outlined, color: green, size: 28),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Explore Vietnam', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                filteredPlaces.isEmpty && _destination != null
                    ? 'No places are listed for this destination yet.'
                    : '${filteredPlaces.length} places · ${_destination?.title ?? regions[region]}',
                style: TextStyle(color: context.inkMuted),
              ),
            ])),
            const Icon(Icons.keyboard_arrow_up, color: green),
          ]),
        ]),
      )),
    ),
  );

  @override
  Widget build(BuildContext context) {
    context.watch<TravelData>();
    return Scaffold(
    body: LayoutBuilder(builder: (context, constraints) {
      final place = _selectedPlace;
      final bottomPanel = place == null ? 124.0 : constraints.maxHeight * _sheetExtent;
      final showZoomButtons = constraints.maxHeight - bottomPanel > 400;
      return Stack(children: [
        GoogleMap(
          initialCameraPosition: const CameraPosition(target: LatLng(16, 106), zoom: 5.2),
          cameraTargetBounds: CameraTargetBounds(vnBounds),
          minMaxZoomPreference: const MinMaxZoomPreference(4, 19),
          mapType: MapType.normal,
          markers: {
            ...markers,
            if (_userPosition != null) Marker(
              markerId: const MarkerId('user:position'),
              position: _userPosition!,
              icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
              infoWindow: const InfoWindow(title: 'Your location'),
            ),
          },
          mapToolbarEnabled: false,
          zoomControlsEnabled: false,
          myLocationButtonEnabled: false,
          compassEnabled: true,
          padding: EdgeInsets.only(
            top: MediaQuery.paddingOf(context).top + (place == null ? 128 : 76),
            bottom: bottomPanel,
            right: 12,
          ),
          onMapCreated: (controller) {
            map = controller;
            refreshMarkers();
            _focusFromHome();
          },
          onCameraMove: (position) {
            center = position.target;
            zoom = position.zoom;
            markerVersion++;
          },
          onCameraIdle: refreshMarkers,
          onTap: (_) => hideKeyboard(),
        ),
        Positioned(top: 12, left: 14, right: 14, child: _topPanel()),
        if (place == null || _sheetExtent < .58)
          Positioned(
            right: 16,
            bottom: bottomPanel + 16,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (showZoomButtons) ...[
                _roundButton(tooltip: 'Zoom in', icon: Icons.add, onPressed: () => changeZoom(1)),
                _roundButton(tooltip: 'Zoom out', icon: Icons.remove, onPressed: () => changeZoom(-1)),
              ],
              _roundButton(tooltip: _locating ? 'Finding your location…' : 'Your location', icon: _locating ? Icons.hourglass_top : Icons.my_location, onPressed: _locate),
            ]),
          ),
        if (place == null)
          Positioned(left: 0, right: 0, bottom: 0, child: _discoveryPanel())
        else
          NotificationListener<DraggableScrollableNotification>(
            onNotification: (notification) {
              if ((_sheetExtent - notification.extent).abs() > .015) {
                setState(() => _sheetExtent = notification.extent);
              }
              return false;
            },
            child: DraggableScrollableSheet(
              key: ValueKey(place.id),
              initialChildSize: .48,
              minChildSize: .18,
              maxChildSize: .9,
              snap: true,
              snapSizes: const [.18, .48, .9],
              builder: (_, controller) => _placeDetails(place, controller),
            ),
          ),
      ]);
    }),
    );
  }
}
