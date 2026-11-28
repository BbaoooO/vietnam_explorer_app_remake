import 'package:flutter/material.dart';

import '../services/map_navigation_service.dart';

class NavigationInstructionPanel extends StatelessWidget {
  const NavigationInstructionPanel({
    super.key,
    required this.navigation,
    required this.onGemini,
  });

  final MapNavigationService navigation;

  final VoidCallback onGemini;

  IconData instructionIcon(String instruction) {
    final text = instruction.toLowerCase();

    if (text.contains('arrive')) {
      return Icons.flag;
    }

    if (text.contains('u-turn')) {
      return Icons.u_turn_left;
    }

    if (text.contains('roundabout')) {
      return Icons.roundabout_right;
    }

    if (text.contains('right')) {
      return Icons.turn_right;
    }

    if (text.contains('left')) {
      return Icons.turn_left;
    }

    return Icons.straight;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,

      children: [
        Material(
          elevation: 4,

          color: const Color(0xFF005B60),

          borderRadius: BorderRadius.circular(20),

          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Row(
              children: [
                Icon(
                  instructionIcon(navigation.instruction),

                  color: Colors.white,

                  size: 42,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Text(
                        navigation.isRerouting
                            ? 'Recalculating...'
                            : navigation.turnDistanceText,

                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 18,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        navigation.instruction,

                        maxLines: 4,

                        overflow: TextOverflow.ellipsis,

                        style: const TextStyle(
                          color: Colors.white,

                          fontSize: 21,

                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      if (navigation.error != null)
                        Text(
                          navigation.error!,
                          style: const TextStyle(
                            color: Colors.amber,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Material(
                  color: Colors.white,

                  shape: const CircleBorder(),

                  child: IconButton(
                    tooltip: 'Gemini',

                    onPressed: onGemini,

                    icon: const Icon(
                      Icons.auto_awesome,

                      color: Color(0xFF4285F4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (navigation.nextInstruction.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 4),

            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),

            decoration: BoxDecoration(
              color: const Color(0xFF005B60),

              borderRadius: BorderRadius.circular(12),
            ),

            child: Row(
              mainAxisSize: MainAxisSize.min,

              children: [
                const Text('Then', style: TextStyle(color: Colors.white)),

                const SizedBox(width: 12),

                Icon(
                  instructionIcon(navigation.nextInstruction),

                  color: Colors.white,

                  size: 26,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class MapNavigationPanel extends StatelessWidget {
  const MapNavigationPanel({
    super.key,
    required this.navigation,
    required this.muted,
    required this.onExit,
    required this.onToggleSound,
    required this.onOverview,
  });

  final MapNavigationService navigation;

  final bool muted;

  final VoidCallback onExit;
  final VoidCallback onToggleSound;
  final VoidCallback onOverview;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF171717),

      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),

      elevation: 8,

      child: SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Container(
                width: 40,

                height: 4,

                decoration: BoxDecoration(
                  color: Colors.white38,

                  borderRadius: BorderRadius.circular(8),
                ),
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          navigation.remainingDurationText,

                          style: const TextStyle(
                            fontSize: 27,

                            fontWeight: FontWeight.bold,

                            color: Colors.white,
                          ),
                        ),

                        Text(
                          '${navigation.remainingDistanceText}'
                          ' · ${navigation.arrivalTime}',

                          style: const TextStyle(
                            fontSize: 14,

                            color: Colors.white60,
                          ),
                        ),
                      ],
                    ),
                  ),

                  IconButton(
                    tooltip: 'Sound',

                    onPressed: onToggleSound,

                    color: Colors.white,

                    icon: Icon(muted ? Icons.volume_off : Icons.volume_up),
                  ),

                  IconButton(
                    tooltip: 'Route overview',

                    onPressed: onOverview,

                    color: Colors.white,

                    icon: const Icon(Icons.alt_route),
                  ),

                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC342B),

                      foregroundColor: Colors.white,
                    ),

                    onPressed: onExit,

                    child: const Text('Exit'),
                  ),
                ],
              ),

              const SizedBox(height: 8),

              Align(
                alignment: Alignment.centerLeft,

                child: Text(
                  '${navigation.speed.round()} km/h'
                  ' · Estimated arrival',

                  style: const TextStyle(color: Colors.white54, fontSize: 12),
                ),
              ),

              const SizedBox(height: 4),

              const Text(
                'Routing by Valhalla · © OpenStreetMap contributors',

                style: TextStyle(color: Colors.white54, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
