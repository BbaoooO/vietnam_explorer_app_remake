import 'package:android_project/features/passport/models/passport_stamp.dart';
import 'package:android_project/features/passport/widgets/stamp_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const asset = 'assets/images/hanoi.jpg';

  for (final imageUrl in ['', 'https://example.invalid/ho-hoan-kiem.jpg']) {
    testWidgets(
      imageUrl.isEmpty
          ? 'Uses bundled photo when the stamp has no photo URL'
          : 'Keeps bundled photo when the network photo fails',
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
                      fallbackAsset: asset,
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
        expect(find.byType(ColorFiltered), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
