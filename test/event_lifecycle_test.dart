import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/admin/presentation/admin_actions.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/data/repositories/mock_event_repository.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/tickets/data/repositories/local_booking_repository.dart';
import 'package:eventhub_app/features/tickets/domain/services/booking_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  test(
    'stopping and hiding preserve ticket data and block new bookings',
    () async {
      final event = sampleEvents.last;
      final events = MockEventRepository(seedEvents: [event]);
      final bookings = LocalBookingRepository(SharedPreferencesAsync());
      final bookingService = BookingService(bookings);
      await bookingService.book(
        event: event,
        ticketType: event.ticketTypes.first,
        quantity: 1,
        now: event.startsAt.subtract(const Duration(days: 1)),
      );
      final before = AdminReport(
        [event],
        await bookings.getBookings(),
        event.startsAt.subtract(const Duration(days: 1)),
      );
      await events.changeLifecycle(event, EventStatus.stopped);
      final stopped = (await events.getEventById(event.id))!;
      expect(
        (await events.getPublishedEvents()).single.status,
        EventStatus.stopped,
      );
      await expectLater(
        bookingService.book(
          event: stopped,
          ticketType: stopped.ticketTypes.first,
          quantity: 1,
          now: event.startsAt.subtract(const Duration(days: 1)),
        ),
        throwsA(isA<BookingException>()),
      );
      final after = AdminReport(
        [stopped],
        await bookings.getBookings(),
        event.startsAt.subtract(const Duration(days: 1)),
      );
      expect(after.sold, before.sold);
      expect(after.revenue, before.revenue);
      expect(after.rows.single.status, SaleStatus.stopped);
      await events.changeLifecycle(stopped, EventStatus.hidden);
      expect(await events.getPublishedEvents(), isEmpty);
      expect((await events.getEventById(event.id))!.status, EventStatus.hidden);
      expect((await bookings.getMyTickets()).length, 1);
      expect(
        AdminReport(
          [(await events.getEventById(event.id))!],
          await bookings.getBookings(),
          event.endsAt.add(const Duration(hours: 1)),
        ).rows.single.status,
        SaleStatus.hidden,
      );
      final restored = (await events.getEventById(event.id))!;
      await events.changeLifecycle(restored, EventStatus.stopped);
      expect(
        (await events.getPublishedEvents()).single.status,
        EventStatus.stopped,
      );
    },
  );

  testWidgets(
    'hide requires confirmation and cancelling does not change the event',
    (tester) async {
      final event = sampleEvents.last;
      final events = MockEventRepository(seedEvents: [event]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [eventRepositoryProvider.overrideWithValue(events)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => changeEventLifecycle(
                    context,
                    ref,
                    event,
                    EventStatus.hidden,
                  ),
                  child: const Text('Xóa'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      expect(find.text('Ẩn sự kiện?'), findsOneWidget);
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(
        (await events.getEventById(event.id))!.status,
        EventStatus.published,
      );
      await tester.tap(find.text('Xóa'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ẩn sự kiện'));
      await tester.pumpAndSettle();
      expect((await events.getEventById(event.id))!.status, EventStatus.hidden);
    },
  );
}
