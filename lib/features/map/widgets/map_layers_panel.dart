import 'package:flutter/material.dart';

import '../services/map_tile_service.dart';

class MapLayersPanel extends StatefulWidget {
  const MapLayersPanel({
    super.key,
    required this.layer,
    required this.trafficEnabled,
    required this.buildingsEnabled,
    required this.onLayerChanged,
    required this.onTrafficChanged,
    required this.onBuildingsChanged,
  });

  final ExplorerMapLayer layer;
  final bool trafficEnabled;
  final bool buildingsEnabled;

  final ValueChanged<ExplorerMapLayer> onLayerChanged;
  final ValueChanged<bool> onTrafficChanged;
  final ValueChanged<bool> onBuildingsChanged;

  @override
  State<MapLayersPanel> createState() => _MapLayersPanelState();
}

class _MapLayersPanelState extends State<MapLayersPanel> {
  static const green = Color(0xFF0F4C3A);

  static const layers = [
    ExplorerMapLayer.normal,
    ExplorerMapLayer.satellite,
    ExplorerMapLayer.hybrid,
    ExplorerMapLayer.terrain,
  ];

  late ExplorerMapLayer _layer;
  late bool _traffic;
  late bool _buildings;

  @override
  void initState() {
    super.initState();

    _layer = widget.layer;
    _traffic = widget.trafficEnabled;
    _buildings = widget.buildingsEnabled;
  }

  IconData _icon(ExplorerMapLayer layer) {
    return switch (layer) {
      ExplorerMapLayer.normal => Icons.map_outlined,
      ExplorerMapLayer.satellite => Icons.satellite_alt,
      ExplorerMapLayer.hybrid => Icons.layers,
      ExplorerMapLayer.terrain => Icons.terrain,
      ExplorerMapLayer.openStreetMap => Icons.public,
    };
  }

  Widget _option(ExplorerMapLayer layer) {
    final selected = _layer == layer;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        setState(() => _layer = layer);
        widget.onLayerChanged(layer);
      },
      child: Container(
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFDDF1E8) : const Color(0xFFF3F5F4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? green : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(_icon(layer), size: 32, color: green),
            const SizedBox(height: 8),
            Text(
              layer.label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Map type',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),

            const SizedBox(height: 12),

            GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.5,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final layer in layers) _option(layer)],
            ),

            const SizedBox(height: 18),
            const Divider(),

            const Text(
              'Map details',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),

            SwitchListTile(
              secondary: const Icon(Icons.traffic),
              title: const Text('Traffic'),
              value: _traffic,
              onChanged: (value) {
                setState(() => _traffic = value);
                widget.onTrafficChanged(value);
              },
            ),

            SwitchListTile(
              secondary: const Icon(Icons.apartment),
              title: const Text('3D buildings'),
              value: _buildings,
              onChanged: (value) {
                setState(() => _buildings = value);
                widget.onBuildingsChanged(value);
              },
            ),

            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: green),
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
