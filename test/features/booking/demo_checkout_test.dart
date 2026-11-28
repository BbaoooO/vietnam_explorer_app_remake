import 'package:android_project/core/models/experience_booking.dart';
import 'package:android_project/core/providers/travel_data.dart';
import 'package:android_project/core/repositories/travel_repository.dart';
import 'package:android_project/features/booking/experience_booking_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  for (final (offer, firstTime, totalLabel, total) in [
    (BookableExperience.haLongCruise, '11:30', '4.800.000 ₫', 4800000),
    (BookableExperience.lanternNightWalk, '18:00', '300.000 ₫', 300000),
    (BookableExperience.hanoiCityWalk, '08:00', '500.000 ₫', 500000),
  ]) {
    testWidgets('${offer.title} saves only after Check status', (tester) async {
      final data = _BookingData();
      addTearDown(data.dispose);
      await tester.pumpWidget(
        ChangeNotifierProvider<TravelData>.value(
          value: data,
          child: MaterialApp(home: ExperienceBookingScreen(offer: offer)),
        ),
      );

      await tester.tap(find.text(firstTime));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 guests').last);
      await tester.pumpAndSettle();
      final continueButton = find.text('Continue to payment');
      await tester.ensureVisible(continueButton);
      await tester.tap(continueButton);
      await tester.pumpAndSettle();

      expect(data.bookings, isEmpty);
      expect(find.byType(QrImageView), findsOneWidget);
      final reference = tester
          .widget<SelectableText>(find.byType(SelectableText))
          .data;
      expect(reference, matches(RegExp(r'^VE-[A-F0-9]{16}$')));
      expect(find.text(totalLabel), findsOneWidget);

      final checkStatus = find.text('Check status');
      await tester.ensureVisible(checkStatus);
      await tester.pumpAndSettle();
      await tester.tap(checkStatus);
      await tester.pumpAndSettle();

      expect(find.text('Booking successful'), findsOneWidget);
      final ticket = data.bookings.single;
      expect(ticket.id, reference);
      expect(ticket.experienceId, offer.id);
      expect(ticket.totalVnd, total);
      expect(ticket.checkoutConfirmed, isTrue);
    });
  }
}

class _BookingData extends TravelData {
  _BookingData() : super(_UnusedRepository(), 'test-user');

  @override
  final bookings = <ExperienceBooking>[];

  @override
  Future<ExperienceBooking> confirmExperienceCheckout({
    required String id,
    required String experienceId,
    required String day,
    required int minute,
    required int guests,
  }) async {
    final offer = BookableExperience.find(experienceId)!;
    final ticket = ExperienceBooking(
      id: id,
      experienceId: experienceId,
      title: offer.title,
      placeId: offer.placeId,
      day: day,
      minute: minute,
      guests: guests,
      unitPriceVnd: offer.priceVnd,
      tripId: null,
      checkoutConfirmed: true,
    );
    bookings.add(ticket);
    notifyListeners();
    return ticket;
  }
}

class _UnusedRepository extends Fake implements TravelRepository {}
