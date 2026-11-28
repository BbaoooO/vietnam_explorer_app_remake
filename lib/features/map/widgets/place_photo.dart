import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/tourism_place.dart';

class PlacePhoto extends StatefulWidget {
  const PlacePhoto({super.key, required this.place});

  final TourismPlace place;

  @override
  State<PlacePhoto> createState() => _PlacePhotoState();
}

class _PlacePhotoState extends State<PlacePhoto> {
  static const green = Color(0xFF0F4C3A);
  static const photoHeight = 210.0;

  int _retryCount = 0;

  TourismPlace get place => widget.place;

  static const headers = <String, String>{
    'User-Agent': 'VietnamExplorer/1.0 Flutter tourism app',
    'Accept': 'image/*',
  };

  @override
  void didUpdateWidget(covariant PlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.place.id != place.id ||
        oldWidget.place.imageFile != place.imageFile) {
      _retryCount = 0;
    }
  }

  Future<void> _retry() async {
    final urls = [place.imageUrl, place.smallImageUrl];

    for (final url in urls) {
      if (url.isEmpty) continue;

      await NetworkImage(url, headers: headers).evict();

      await ResizeImage.resizeIfNeeded(
        900,
        null,
        NetworkImage(url, headers: headers),
      ).evict();
    }

    if (!mounted) return;

    setState(() {
      _retryCount++;
    });
  }

  Future<void> _openSource(String url) async {
    if (url.isEmpty) return;

    try {
      final opened = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );

      if (opened) return;
    } catch (_) {}

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open image source')),
    );
  }

  Widget _fallback({required bool canRetry}) {
    return SizedBox(
      height: photoHeight,
      width: double.infinity,
      child: ColoredBox(
        color: const Color(0xFFF0F4F2),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              canRetry ? Icons.broken_image_outlined : Icons.landscape_outlined,
              size: 46,
              color: green.withOpacity(.45),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                place.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: green,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              canRetry ? 'Could not load photo' : 'Photo not available yet',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            if (canRetry)
              TextButton.icon(
                onPressed: _retry,
                icon: const Icon(Icons.refresh, size: 18, color: green),
                label: const Text('Retry', style: TextStyle(color: green)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _loading() {
    return const SizedBox(
      height: photoHeight,
      width: double.infinity,
      child: ColoredBox(
        color: Color(0xFFF0F4F2),
        child: Center(
          child: CircularProgressIndicator(color: green, strokeWidth: 2),
        ),
      ),
    );
  }

  Widget _networkPhoto({required String url, bool isFallback = false}) {
    return Image.network(
      url,
      key: ValueKey('${place.id}-$url-$_retryCount'),
      headers: headers,
      height: photoHeight,
      width: double.infinity,
      fit: BoxFit.cover,
      cacheWidth: 900,
      gaplessPlayback: true,
      semanticLabel: 'Photo of ${place.name}',
      loadingBuilder: (context, child, progress) {
        if (progress == null) {
          return GestureDetector(
            onTap: () => _showFullImage(url),
            child: child,
          );
        }

        return _loading();
      },
      errorBuilder: (context, error, stackTrace) {
        if (!isFallback &&
            place.smallImageUrl.isNotEmpty &&
            place.smallImageUrl != url) {
          return _networkPhoto(url: place.smallImageUrl, isFallback: true);
        }

        return _fallback(canRetry: true);
      },
    );
  }

  void _showFullImage(String url) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          place.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: 4,
                      child: Image.network(
                        url,
                        headers: headers,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const Text(
                            'Could not load photo',
                            style: TextStyle(color: Colors.white70),
                          );
                        },
                      ),
                    ),
                  ),
                ),
                if (place.imageCredit.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      place.imageCredit,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                      ),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => _openSource(place.imageSourceUrl),
                  icon: const Icon(
                    Icons.open_in_new,
                    color: Colors.white,
                    size: 16,
                  ),
                  label: const Text(
                    'View original source',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _credit() {
    if (!place.hasImage) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Icon(Icons.photo_camera_outlined, size: 12, color: Colors.grey),
          Text(
            place.imageCredit.isEmpty ? 'Wikimedia Commons' : place.imageCredit,
            style: const TextStyle(fontSize: 10, color: Colors.grey),
          ),
          GestureDetector(
            onTap: () => _openSource(place.imageSourceUrl),
            child: const Text(
              'Source',
              style: TextStyle(
                fontSize: 10,
                color: green,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          if (place.imageLicenseUrl.isNotEmpty)
            GestureDetector(
              onTap: () => _openSource(place.imageLicenseUrl),
              child: const Text(
                'License',
                style: TextStyle(
                  fontSize: 10,
                  color: green,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: place.hasImage
              ? _networkPhoto(url: place.imageUrl)
              : _fallback(canRetry: false),
        ),
        _credit(),
      ],
    );
  }
}
