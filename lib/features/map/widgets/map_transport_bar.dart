import 'package:flutter/material.dart';

import '../models/map_route.dart';

IconData mapTransportIcon(MapTravelMode mode) {
  return switch (mode) {
    MapTravelMode.driving => Icons.directions_car,
    MapTravelMode.motorcycle => Icons.two_wheeler,
    MapTravelMode.walking => Icons.directions_walk,
    MapTravelMode.transit => Icons.directions_transit,
    MapTravelMode.flight => Icons.flight,
  };
}

class MapTransportBar extends StatelessWidget {
  const MapTransportBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.durationText,
    this.loading = false,
  });

  final MapTravelMode selected;
  final ValueChanged<MapTravelMode> onChanged;
  final String? durationText;
  final bool loading;

  static const teal = Color(0xFF087F8C);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            for (final mode in MapTravelMode.values)
              Expanded(child: _item(mode)),
          ],
        ),

        if (loading) const LinearProgressIndicator(minHeight: 2, color: teal),
      ],
    );
  }

  Widget _item(MapTravelMode mode) {
    final active = mode == selected;

    final color = active ? teal : Colors.grey.shade700;

    return InkWell(
      onTap: loading ? null : () => onChanged(mode),

      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),

        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: active ? teal : Colors.transparent,

              width: 3,
            ),
          ),
        ),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(mapTransportIcon(mode), color: color, size: 25),

            const SizedBox(height: 6),

            Text(
              mode.label,

              textAlign: TextAlign.center,

              maxLines: 1,

              overflow: TextOverflow.ellipsis,

              style: TextStyle(
                fontSize: 11,

                fontWeight: active ? FontWeight.w700 : FontWeight.w400,

                color: color,
              ),
            ),

            if (active && durationText != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),

                child: Text(
                  durationText!,

                  style: const TextStyle(
                    color: teal,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
