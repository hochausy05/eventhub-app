import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/presentation/pages/checkout_page.dart';
import 'package:eventhub_app/features/tickets/presentation/pages/my_tickets_page.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Polar extends Fake implements PolarGateway {}

class _VnPay extends Fake implements VnPayGateway {}

void main() {
  testWidgets('wallet shows simulation only for simulated tickets', (
    tester,
  ) async {
    final event = sampleEvents.first;
    Ticket ticket(String id, TicketPayment payment) => Ticket(
      id: id,
      bookingId: 'booking-$id',
      eventId: event.id,
      ticketTypeId: event.ticketTypes.first.id,
      qrPayload: 'qr-$id',
      createdAt: DateTime.utc(2026),
      payment: payment,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          myTicketsProvider.overrideWith(
            (ref) async => [
              ticket('paid', TicketPayment.paid),
              ticket('simulated', TicketPayment.simulated),
              ticket('unknown', TicketPayment.unknown),
            ],
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: MyTicketsPage())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Đã thanh toán'), findsOneWidget);
    expect(find.text('Vé mô phỏng'), findsOneWidget);
    expect(find.text('Chưa xác định thanh toán'), findsOneWidget);
  });

  testWidgets('each payment has its own adjacent pending-transactions action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final event = sampleEvents.first;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          polarGatewayProvider.overrideWithValue(_Polar()),
          vnPayGatewayProvider.overrideWithValue(_VnPay()),
          myTicketsProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          home: CheckoutPage(
            args: CheckoutArgs(
              event: event,
              ticketType: event.ticketTypes.first,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> verifyCard(
      String paymentKey,
      String pendingKey,
      String label,
    ) async {
      final payment = find.byKey(ValueKey(paymentKey));
      final pending = find.byKey(ValueKey(pendingKey));
      await tester.scrollUntilVisible(
        payment,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final card = find
          .ancestor(of: payment, matching: find.byType(Card))
          .first;
      expect(find.descendant(of: card, matching: pending), findsOneWidget);
      expect(
        find.descendant(of: card, matching: find.text(label)),
        findsOneWidget,
      );
      expect(
        tester.getTopLeft(pending).dy,
        greaterThan(tester.getTopLeft(payment).dy),
      );
    }

    await verifyCard(
      'polar-checkout',
      'polar-pending',
      'Xem giao dịch Polar đang chờ',
    );
    await verifyCard(
      'vnpay-checkout',
      'vnpay-pending',
      'Xem giao dịch VNPay đang chờ',
    );
  });
  testWidgets('both payment cards fit a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final event = sampleEvents.first;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          polarGatewayProvider.overrideWithValue(_Polar()),
          vnPayGatewayProvider.overrideWithValue(_VnPay()),
          myTicketsProvider.overrideWith((ref) async => []),
        ],
        child: MaterialApp(
          home: CheckoutPage(
            args: CheckoutArgs(
              event: event,
              ticketType: event.ticketTypes.first,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('polar-pending')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Xem giao dịch Polar đang chờ'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('vnpay-pending')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Xem giao dịch VNPay đang chờ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
