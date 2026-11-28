import 'package:flutter/material.dart';

import '../../../core/models/tourism_place.dart';
import '../models/place_selection.dart';
import '../services/osm_search_service.dart';
import '../services/map_voice_service.dart';
import '../services/map_location_service.dart';

String normalizeMapSearch(String value) {
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };

  var result = value.toLowerCase();

  for (final entry in groups.entries) {
    for (final rune in entry.value.runes) {
      result = result.replaceAll(String.fromCharCode(rune), entry.key);
    }
  }

  return result
      .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

class MapPlacePicker extends StatefulWidget {
  const MapPlacePicker({
    super.key,
    required this.title,
    required this.places,
    this.recent = const [],
    this.saved = const [],
    this.allowCurrentLocation = false,
    this.initialQuery = '',
  });

  final String title;
  final List<TourismPlace> places;
  final List<TourismPlace> recent;
  final List<TourismPlace> saved;
  final bool allowCurrentLocation;
  final String initialQuery;

  @override
  State<MapPlacePicker> createState() => _MapPlacePickerState();
}

class _MapPlacePickerState extends State<MapPlacePicker> {
  static const green = Color(0xFF0F4C3A);

  final _controller = TextEditingController();
  final _voice = MapVoiceService();

  List<RouteLocation> _onlineResults = [];

  bool _loading = false;
  bool _listening = false;
  bool _locating = false;
  String? _error;

  @override
  void initState() {
    super.initState();

    _controller.text = widget.initialQuery;

    if (widget.initialQuery.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchOnline();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _voice.dispose();
    super.dispose();
  }

  void _select(RouteLocation location) {
    Navigator.pop(context, location);
  }

  Future<void> _searchOnline() async {
    final query = _controller.text.trim();

    if (query.isEmpty || _loading) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _error = null;
      _onlineResults = [];
    });

    try {
      final results = await OsmSearchService.search(query);

      if (!mounted) return;

      if (_controller.text.trim() == query) {
        setState(() => _onlineResults = results);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _listen() async {
    if (_listening) {
      await _voice.stopListening();

      if (mounted) {
        setState(() => _listening = false);
      }

      return;
    }

    try {
      setState(() => _listening = true);

      final available = await _voice.listen(
        vietnamese: true,
        onStatus: (status) {
          if (!mounted) return;

          setState(() {
            _listening = status == 'listening';
          });
        },
        onResult: (text) {
          if (!mounted) return;

          setState(() {
            _controller.text = text;
            _listening = false;
          });

          _searchOnline();
        },
      );

      if (!available && mounted) {
        setState(() {
          _listening = false;
          _error = 'Vietnamese speech recognition is unavailable.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _listening = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _currentLocation() async {
    if (_locating) return;

    setState(() => _locating = true);

    try {
      final position = await getMapLocation();

      if (!mounted) return;

      _select(RouteLocation.currentLocation(position));
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _locating = false);
      }
    }
  }

  Widget _place(TourismPlace place, {bool recent = false}) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: const Color(0xFFF0F4F3),
        child: Icon(
          recent ? Icons.history : Icons.place_outlined,
          color: green,
        ),
      ),
      title: Text(place.name),
      subtitle: Text(place.province),
      trailing: const Icon(Icons.north_west, size: 18),
      onTap: () => _select(RouteLocation.fromPlace(place)),
    );
  }

  Widget _onlinePlace(RouteLocation location) {
    return ListTile(
      leading: const CircleAvatar(
        backgroundColor: Color(0xFFE2F1EA),
        child: Icon(Icons.public, color: green),
      ),
      title: Text(location.displayName),
      subtitle: Text(
        location.displayAddress,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: const Icon(Icons.north_west, size: 18),
      onTap: () => _select(location),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.w700, color: green),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = normalizeMapSearch(_controller.text);

    final results = widget.places.where((place) {
      return normalizeMapSearch(
        '${place.name} ${place.province}',
      ).contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: Text(widget.title),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _controller,
              autofocus: widget.initialQuery.isEmpty,
              textInputAction: TextInputAction.search,
              onChanged: (_) {
                setState(() {
                  _onlineResults = [];
                  _error = null;
                });
              },
              onSubmitted: (_) => _searchOnline(),
              decoration: InputDecoration(
                hintText: 'Search places or addresses',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (query.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          setState(() {
                            _controller.clear();
                            _onlineResults = [];
                            _error = null;
                          });
                        },
                      ),
                    IconButton(
                      tooltip: 'Voice search',
                      icon: Icon(
                        _listening ? Icons.mic : Icons.mic_none,
                        color: _listening ? Colors.red : green,
                      ),
                      onPressed: _listen,
                    ),
                  ],
                ),
                filled: true,
                fillColor: const Color(0xFFF2F5F4),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          if (widget.allowCurrentLocation)
            ListTile(
              leading: const Icon(Icons.my_location, color: Colors.blue),
              title: const Text('Your location'),
              trailing: _locating
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : null,
              onTap: _currentLocation,
            ),

          if (query.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: green),
                  onPressed: _loading ? null : _searchOnline,
                  icon: const Icon(Icons.public),
                  label: const Text('Search OpenStreetMap'),
                ),
              ),
            ),

          if (_loading) const LinearProgressIndicator(),

          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_error!, style: const TextStyle(color: Colors.red)),
            ),

          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (_onlineResults.isNotEmpty) ...[
                  _label('Online results'),
                  for (final location in _onlineResults) _onlinePlace(location),

                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ),

                  const Divider(),
                ],

                if (query.isEmpty && widget.saved.isNotEmpty) ...[
                  _label('Saved places'),

                  for (final place in widget.saved) _place(place),
                ],

                if (query.isEmpty && widget.recent.isNotEmpty) ...[
                  _label('Recent'),

                  for (final place in widget.recent)
                    _place(place, recent: true),
                ],

                _label(
                  query.isEmpty
                      ? 'Suggested places'
                      : 'Vietnam Explorer results',
                ),

                if (results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No local results. Try searching OpenStreetMap.',
                      textAlign: TextAlign.center,
                    ),
                  ),

                for (final place in results) _place(place),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
