import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

enum ExplorerMapLayer { normal, satellite, hybrid, terrain, openStreetMap }

extension ExplorerMapLayerExtension on ExplorerMapLayer {
  String get label => switch (this) {
    ExplorerMapLayer.normal => 'Default',
    ExplorerMapLayer.satellite => 'Satellite',
    ExplorerMapLayer.hybrid => 'Hybrid',
    ExplorerMapLayer.terrain => 'Terrain',
    ExplorerMapLayer.openStreetMap => 'OpenStreetMap',
  };

  MapType get mapType => switch (this) {
    ExplorerMapLayer.normal => MapType.normal,
    ExplorerMapLayer.satellite => MapType.satellite,
    ExplorerMapLayer.hybrid => MapType.hybrid,
    ExplorerMapLayer.terrain => MapType.terrain,
    ExplorerMapLayer.openStreetMap => MapType.none,
  };
}

class OsmTileProvider implements TileProvider {
  static const _template = String.fromEnvironment(
    'OSM_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  final http.Client _client = http.Client();

  final Map<String, Tile> _cache = {};

  final Map<String, Future<Tile>> _pending = {};

  bool _closed = false;

  @override
  Future<Tile> getTile(int x, int y, int? zoom) async {
    if (_closed || zoom == null || zoom < 0 || zoom > 19) {
      return TileProvider.noTile;
    }

    final count = 1 << zoom;

    if (y < 0 || y >= count) {
      return TileProvider.noTile;
    }

    final wrappedX = ((x % count) + count) % count;

    final key = '$zoom/$wrappedX/$y';

    final cached = _cache.remove(key);

    if (cached != null) {
      _cache[key] = cached;
      return cached;
    }

    final pending = _pending[key];

    if (pending != null) {
      return pending;
    }

    final request = _load(wrappedX, y, zoom, key);

    _pending[key] = request;

    try {
      return await request;
    } finally {
      _pending.remove(key);
    }
  }

  Future<Tile> _load(int x, int y, int zoom, String key) async {
    try {
      final url = _template
          .replaceAll('{z}', '$zoom')
          .replaceAll('{x}', '$x')
          .replaceAll('{y}', '$y');

      final response = await _client
          .get(
            Uri.parse(url),
            headers: {
              'User-Agent':
                  'VietnamExplorerApp/1.0 (Flutter educational project)',
            },
          )
          .timeout(const Duration(seconds: 15));

      if (_closed || response.statusCode != 200 || response.bodyBytes.isEmpty) {
        return TileProvider.noTile;
      }

      final tile = Tile(256, 256, response.bodyBytes);

      _cache[key] = tile;

      while (_cache.length > 180) {
        _cache.remove(_cache.keys.first);
      }

      return tile;
    } catch (_) {
      return TileProvider.noTile;
    }
  }

  TileOverlay get overlay => TileOverlay(
    tileOverlayId: const TileOverlayId('osm_street'),
    tileProvider: this,
    transparency: 0,
    fadeIn: true,
    zIndex: 0,
  );

  void dispose() {
    _closed = true;
    _client.close();
    _cache.clear();
    _pending.clear();
  }
}
