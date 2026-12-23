import 'dart:async';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/domain/entities/ticket_type.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/domain/repositories/booking_repository.dart';
import 'package:eventhub_app/features/tickets/presentation/pages/checkout_page.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    appRouter.go('/discovery');
  });

  testWidgets('paid booking reaches confirmation, wallet, and QR ticket', (
    tester,
  ) async {
    final repository = DelayedBookingRepository();
    final event = sampleEvents.first;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bookingRepositoryProvider.overrideWithValue(repository),
          currentTimeProvider.overrideWithValue(
            () => event.startsAt.subtract(const Duration(days: 1)),
          ),
        ],
        child: const EventHubApp(),
      ),
    );
    await tester.pumpAndSettle();
    appRouter.go('/events/evt-saigon-tech-meetup');
    await tester.pumpAndSettle();
    final selectTicket = find.text('Chọn vé').first;
    await tester.ensureVisible(selectTicket);
    await tester.pumpAndSettle();
    await tester.tap(selectTicket);
    await tester.pumpAndSettle();
    expect(find.text('Thông tin đặt vé'), findsOneWidget);
    await tester.tap(find.byTooltip('Tăng số lượng'));
    await tester.pumpAndSettle();
    expect(find.text('360.000 ₫'), findsOneWidget);
    final confirmButton = find.byKey(const ValueKey('confirm-booking'));
    for (var i = 0; i < 4 && confirmButton.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(confirmButton);
    await tester.pumpAndSettle();
    await tester.tap(confirmButton);
    await tester.pump();
    expect(repository.createCount, 1);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Đang lưu...'), findsOneWidget);
    repository.allowCreate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Đã tạo vé mô phỏng'), findsOneWidget);
    expect(find.text('Mã đơn: booking'), findsOneWidget);
    await tester.tap(find.text('Xem vé của tôi'));
    await tester.pumpAndSettle();
    expect(find.text('Vé của tôi'), findsWidgets);
    expect(find.text('Saigon Tech Meetup: AI trong đời sống'), findsWidgets);
    expect(find.text('Vé tiêu chuẩn'), findsNWidgets(2));
    final ticketCard = find.byType(Card).first;
    await tester.tap(ticketCard);
    await tester.pumpAndSettle();
    expect(find.text('MÃ QR VÉ MINH HỌA'), findsOneWidget);
    expect(find.byKey(const ValueKey('qr-code')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wallet shows a real empty state with no bookings', (
    tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    appRouter.go('/tickets');
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa có vé'), findsOneWidget);
    await tester.tap(find.text('Khám phá sự kiện'));
    await tester.pumpAndSettle();
    expect(appRouter.routeInformationProvider.value.uri.path, '/discovery');
  });

  testWidgets('checkout retries inventory reads and wraps long ticket names', (
    tester,
  ) async {
    _narrowViewport(tester);
    final event = sampleEvents.first;
    final inventory = Completer<List<Ticket>>();
    var inventoryReads = 0;
    final ticketType = TicketType(
      id: event.ticketTypes.first.id,
      eventId: event.id,
      name: 'Vé trải nghiệm khu vực sân khấu và gặp gỡ khách mời đặc biệt',
      priceVnd: 180000000,
      capacity: 1,
      soldQuantity: 0,
    );
    appRouter.go(
      '/checkout',
      extra: CheckoutArgs(event: event, ticketType: ticketType),
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          myTicketsProvider.overrideWith((ref) async {
            inventoryReads++;
            if (inventoryReads == 1) return inventory.future;
            return const <Ticket>[];
          }),
        ],
        child: const EventHubApp(),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Loại vé hiện đã hết.'), findsNothing);
    inventory.completeError(StateError('Ticket store unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa tải được số vé còn lại'), findsOneWidget);
    expect(find.text('Loại vé hiện đã hết.'), findsNothing);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(inventoryReads, 2);
    final ticketName = find.text(ticketType.name);
    await tester.scrollUntilVisible(ticketName, 160);
    expect(ticketName, findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('confirm-booking')),
      200,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved QR remains available when event information fails', (
    tester,
  ) async {
    _narrowViewport(tester);
    final event = sampleEvents.first;
    final repository = DelayedBookingRepository();
    repository.tickets.add(
      Ticket(
        id: 'ticket-local',
        bookingId: 'booking-local',
        eventId: event.id,
        ticketTypeId: event.ticketTypes.first.id,
        qrPayload: 'eventhub-demo:v1:ticket-local',
        createdAt: event.startsAt,
      ),
    );
    var canReadEvent = false;
    appRouter.go('/tickets/ticket-local');
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          bookingRepositoryProvider.overrideWithValue(repository),
          eventByIdProvider.overrideWith((ref, id) async {
            if (!canReadEvent) throw StateError('Event store unavailable');
            return event;
          }),
        ],
        child: const EventHubApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa tải được thông tin sự kiện'), findsOneWidget);
    final qr = find.byKey(const ValueKey('qr-code'));
    await tester.scrollUntilVisible(qr, 160);
    expect(tester.getSize(qr).width, lessThan(320));
    expect(tester.takeException(), isNull);
    canReadEvent = true;
    final retry = find.text('Tải lại thông tin sự kiện');
    await tester.ensureVisible(retry);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    final eventTitle = find.text(event.title);
    await tester.scrollUntilVisible(eventTitle, -160);
    expect(eventTitle, findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(appRouter.routeInformationProvider.value.uri.path, '/tickets');
  });
}

void _narrowViewport(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 640);
  tester.platformDispatcher.textScaleFactorTestValue = 1.5;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

class DelayedBookingRepository implements BookingRepository {
  final allowCreate = Completer<void>();
  final List<Booking> bookings = [];
  final List<Ticket> tickets = [];
  var createCount = 0;

  @override
  Future<Booking> createBooking({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    String? requestId,
  }) async {
    createCount++;
    await allowCreate.future;
    final id = 'booking';
    final now = DateTime.now();
    final booking = Booking(
      id: id,
      eventId: eventId,
      ticketTypeId: ticketTypeId,
      quantity: quantity,
      unitPriceVnd: unitPriceVnd,
      totalVnd: unitPriceVnd * quantity,
      createdAt: now,
    );
    bookings.add(booking);
    tickets.addAll(
      List.generate(
        quantity,
        (index) => Ticket(
          id: 'ticket-$index',
          bookingId: id,
          eventId: eventId,
          ticketTypeId: ticketTypeId,
          qrPayload: 'eventhub-demo:v1:ticket-$index',
          createdAt: now,
        ),
      ),
    );
    return booking;
  }

  @override
  Future<List<Booking>> getBookings() async => [...bookings];
  @override
  Future<List<Ticket>> getTicketsForBooking(String bookingId) async =>
      tickets.where((ticket) => ticket.bookingId == bookingId).toList();
  @override
  Future<Ticket?> getTicketById(String id) async =>
      tickets.where((ticket) => ticket.id == id).firstOrNull;
  @override
  Future<List<Ticket>> getMyTickets() async => [...tickets];
}
