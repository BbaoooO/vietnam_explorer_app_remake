import 'dart:convert';

import 'package:android_project/core/data/place_seed.dart';
import 'package:android_project/features/passport/models/passport_stamp.dart';
import 'package:android_project/features/passport/widgets/stamp_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const asset = 'assets/places/ho_guom.webp';

  testWidgets('Each catalog place has its own bundled Passport photo', (
    tester,
  ) async {
    final photoPaths = placeSeed.map((place) => place.passportPhotoAsset);
    expect(photoPaths.toSet(), hasLength(placeSeed.length));
    await tester.runAsync(() async {
      final photos = <String>{};
      for (final photoPath in photoPaths) {
        final data = await rootBundle.load(photoPath);
        expect(data.lengthInBytes, greaterThan(0));
        photos.add(
          base64Encode(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          ),
        );
      }
      expect(photos, hasLength(placeSeed.length));
    });
  });

  for (final imageUrl in ['', 'https://example.invalid/ho-hoan-kiem.jpg']) {
    testWidgets(
      imageUrl.isEmpty
          ? 'Uses bundled photo when the stamp has no photo URL'
          : 'Prefers the bundled place photo over the network',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  height: 210,
                  child: StampCard(
                    stamp: PassportStamp(
                      placeName: 'Hồ Hoàn Kiếm',
                      province: 'Hà Nội',
                      imageUrl: imageUrl,
                      photoAsset: asset,
                      visitedDate: null,
                      isUnlocked: false,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName == asset,
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.lock_outline), findsOneWidget);
        expect(
          find.byWidgetPredicate(
            (widget) => widget is Image && widget.image is NetworkImage,
          ),
          findsNothing,
        );
        expect(find.byType(ColorFiltered), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
