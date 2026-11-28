import 'package:android_project/core/app_nav.dart';
import 'package:android_project/core/models/experience_booking.dart';
import 'package:android_project/core/models/travel_records.dart';
import 'package:android_project/core/providers/app_settings.dart';
import 'package:android_project/core/providers/travel_data.dart';
import 'package:android_project/core/repositories/travel_repository.dart';
import 'package:android_project/features/planner/planner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('Planner adds an eligible ticket and shows it in the itinerary', (
    tester,
  ) async {
    final data = _PlannerData(
      trips: const [
        Trip(
          id: 7,
          title: 'Hội An trip',
          startDay: '2026-12-10',
          endDay: '2026-12-12',
        ),
      ],
      bookings: [
        _ticket('eligible', 'Lantern Night Walk', '2026-12-12'),
        _ticket('outside', 'Ha Long Cruise', '2026-12-13'),
        _ticket('linked', 'Hanoi City Walk', '2026-12-12', tripId: 9),
      ],
    );
    await _openPlanner(tester, data);

    expect(find.text('Available tickets'), findsOneWidget);
    expect(find.text('Dec 12, 2026 · 18:00'), findsOneWidget);
    expect(find.text('Hanoi City Walk'), findsNothing);
    final outside = find.text('Outside trip dates (1)');
    await tester.ensureVisible(outside);
    await tester.pumpAndSettle();
    await tester.tap(outside);
    await tester.pumpAndSettle();
    expect(find.text('Dec 13, 2026 · 18:00'), findsOneWidget);

    final buttons = tester.widgetList<FilledButton>(
      find.widgetWithText(FilledButton, 'Add'),
    );
    expect(buttons.where((button) => button.onPressed != null), hasLength(1));
    final eligible = find.widgetWithText(Card, 'Lantern Night Walk');
    final add = find.descendant(of: eligible, matching: find.text('Add'));
    await tester.ensureVisible(add);
    await tester.pumpAndSettle();
    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(data.added.single, ('eligible', 7));
    expect(data.activities.single.bookingId, 'eligible');
    await tester.scrollUntilVisible(
      find.text('Ticket reference: eligible'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ticket reference: eligible'), findsOneWidget);
  });

  testWidgets('Planner shows ticket dates before a trip exists', (
    tester,
  ) async {
    final data = _PlannerData(
      trips: const [],
      bookings: [_ticket('ready', 'Lantern Night Walk', '2026-12-12')],
    );
    await _openPlanner(tester, data);

    expect(
      find.text('Create a trip to add a ticket to your itinerary.'),
      findsOneWidget,
    );
    expect(find.text('Dec 12, 2026 · 18:00'), findsOneWidget);
    final add = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Add'),
    );
    expect(add.onPressed, isNull);
    expect(data.added, isEmpty);
  });
}

Future<void> _openPlanner(WidgetTester tester, _PlannerData data) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 860);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final navigation = AppNav();
  final settings = AppSettings();
  addTearDown(navigation.dispose);
  addTearDown(settings.dispose);
  addTearDown(data.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<AppNav>.value(value: navigation),
        ChangeNotifierProvider<TravelData>.value(value: data),
        ChangeNotifierProvider<AppSettings>.value(value: settings),
      ],
      child: const MaterialApp(home: PlannerScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

ExperienceBooking _ticket(String id, String title, String day, {int? tripId}) =>
    ExperienceBooking(
      id: id,
      experienceId: 'experience',
      title: title,
      placeId: 'hoi_an',
      day: day,
      minute: 1080,
      guests: 1,
      unitPriceVnd: 150000,
      tripId: tripId,
      checkoutConfirmed: true,
    );

class _PlannerData extends TravelData {
  _PlannerData({required this.trips, required this.bookings})
    : super(_UnusedRepository(), 'test-user');

  @override
  final List<Trip> trips;
  @override
  final List<ExperienceBooking> bookings;
  @override
  final activities = <TripActivity>[];
  final added = <(String, int)>[];

  @override
  Future<void> addBookingToTrip(String bookingId, int tripId) async {
    added.add((bookingId, tripId));
    final index = bookings.indexWhere((ticket) => ticket.id == bookingId);
    final ticket = bookings[index];
    bookings[index] = _ticket(
      ticket.id,
      ticket.title,
      ticket.day,
      tripId: tripId,
    );
    activities.add(
      TripActivity(
        id: 1,
        tripId: tripId,
        title: ticket.title,
        notes: 'Ticket reference: $bookingId',
        day: ticket.day,
        minute: ticket.minute,
        costVnd: ticket.totalVnd,
        completed: false,
        target: placeRef(ticket.placeId),
        bookingId: bookingId,
      ),
    );
    notifyListeners();
  }
}

class _UnusedRepository extends Fake implements TravelRepository {}
