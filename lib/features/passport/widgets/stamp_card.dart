import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
import '../models/passport_stamp.dart';

class StampCard extends StatelessWidget {
  final PassportStamp stamp;

  const StampCard({super.key, required this.stamp});

  Widget _background() {
    const placeholder = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF547B6A), Color(0xFF254C3F)],
        ),
      ),
    );
    Widget networkPhoto() {
      if (stamp.imageUrl.isEmpty) return placeholder;
      return Image.network(
        stamp.imageUrl,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, _) =>
            frame == null ? placeholder : child,
        errorBuilder: (_, _, _) => placeholder,
      );
    }

    final asset = stamp.photoAsset;
    if (asset == null || asset.isEmpty) return networkPhoto();
    return Image.asset(
      asset,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => networkPhoto(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locked = !stamp.isUnlocked;
    final background = _background();
    final date = stamp.visitedDate;
    final formattedDate = date == null
        ? ''
        : '${date.day}/${date.month}/${date.year}';

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      // --- Thêm tương tác OnTap ---
      onTap: () {
        if (locked) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Visit ${stamp.placeName} to unlock this stamp.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        } else {
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(stamp.placeName),
              content: Text('You visited ${stamp.province} on $formattedDate.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: context.surfaceBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: locked ? context.hairline : AppTheme.secondaryColor,
            width: locked ? 1 : 2,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (locked)
                ColorFiltered(
                  colorFilter: const ColorFilter.mode(
                    Colors.grey,
                    BlendMode.saturation,
                  ),
                  child: background,
                )
              else
                background,
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.75),
                    ],
                    stops: const [0.4, 1.0],
                  ),
                ),
              ),
              if (locked)
                const Center(
                  child: Icon(
                    Icons.lock_outline,
                    color: Colors.white70,
                    size: 32,
                  ),
                ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stamp.placeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      stamp.province,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.8),
                        fontSize: 11,
                      ),
                    ),
                    if (!locked && date != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.check_circle,
                            color: AppTheme.secondaryColor,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            formattedDate,
                            style: const TextStyle(
                              color: Color(0xFFFCE9A8),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
