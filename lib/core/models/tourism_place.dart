import 'package:google_maps_flutter/google_maps_flutter.dart';

class TourismPlace {
  final String id;
  final String? destinationId;
  final String name;
  final String province;
  final String region;
  final String category;
  final String description;
  final LatLng position;
  final String imageFile;
  final String imageAuthor;
  final String imageLicense;
  final String imageLicenseUrl;
  final String sourceUrl;
  final String coordinateNote;

  const TourismPlace({
    required this.id,
    required this.name,
    this.destinationId,
    required this.province,
    required this.region,
    required this.category,
    required this.description,
    required this.position,
    this.imageFile = '',
    this.imageAuthor = '',
    this.imageLicense = '',
    this.imageLicenseUrl = '',
    this.sourceUrl = '',
    this.coordinateNote = '',
  });

  bool get hasImage => imageFile.trim().isNotEmpty;

  String get passportPhotoAsset => 'assets/places/$id.webp';

  String get normalizedImageFile {
    return imageFile
        .trim()
        .replaceFirst(RegExp(r'^File:', caseSensitive: false), '')
        .replaceAll(' ', '_');
  }

  String imageUrlForWidth(int width) {
    if (!hasImage) return '';

    return Uri.https(
      'commons.wikimedia.org',
      '/wiki/Special:FilePath/$normalizedImageFile',
      {'width': width.toString()},
    ).toString();
  }

  String get imageUrl => imageUrlForWidth(800);

  String get smallImageUrl => imageUrlForWidth(400);

  String get imageSourceUrl {
    if (!hasImage) return '';

    return Uri.https(
      'commons.wikimedia.org',
      '/wiki/File:$normalizedImageFile',
    ).toString();
  }

  String get imageCredit {
    return [
      imageAuthor.trim(),
      imageLicense.trim(),
    ].where((value) => value.isNotEmpty).join(' · ');
  }
}
