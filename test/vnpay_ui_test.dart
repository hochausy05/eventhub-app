import 'package:eventhub_app/features/payments/vnpay_pending_page.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';
import 'package:eventhub_app/features/payments/vnpay_status_page.dart';
import 'package:eventhub_app/features/tickets/presentation/pages/checkout_page.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeVnPay implements VnPayGateway {
  int creates = 0;
  String state = 'pending';
  String? requestId;
  int cancellations = 0;
  final waiting = <VnPayPending>[];
  @override
  Future<VnPayIntent> create({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    required String requestId,
  }) async {
    creates++;
    this.requestId = requestId;
    return VnPayIntent(
      id: 'test-id',
      paymentUrl: Uri.parse(
        'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html',
      ),
      expiresAt: DateTime.now().add(const Duration(minutes: 15)),
    );
  }

  @override
  Future<List<VnPayPending>> pending() async => List.of(waiting);
  @override
  Future<VnPayState> cancel(String id) async {
    cancellations++;
    waiting.removeWhere((item) => item.id == id);
    return const VnPayState(status: 'expired');
  }

  @override
  Future<VnPayState> status(String id) async => VnPayState(
    status: state,
    bookingId: state == 'paid' ? 'booking-id' : null,
  );
}

void main() {
  testWidgets(
    'checkout creates a pending VNPay intent without displaying success',
    (tester) async {
      final gateway = FakeVnPay();
      final event = sampleEvents.first;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            vnPayGatewayProvider.overrideWithValue(gateway),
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
      final button = find.byKey(const ValueKey('vnpay-checkout'));
      for (var i = 0; i < 5 && button.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(gateway.creates, 1);
      expect(gateway.requestId, isNotEmpty);
      expect(find.text('Đang chờ xác nhận'), findsOneWidget);
      expect(find.text('Thanh toán Sandbox thành công'), findsNothing);
      expect(find.text('Mở VNPay Sandbox'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('pending payments require confirmation before cancellation', (
    tester,
  ) async {
    final event = sampleEvents.first;
    final gateway = FakeVnPay()
      ..waiting.add(
        VnPayPending(
          id: 'pending-id',
          eventId: event.id,
          quantity: 1,
          amountVnd: 10000,
          createdAt: DateTime(2026, 12, 23),
        ),
      );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vnPayGatewayProvider.overrideWithValue(gateway)],
        child: const MaterialApp(home: VnPayPendingPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hủy giao dịch chờ'), findsOneWidget);
    await tester.tap(find.text('Hủy giao dịch chờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(gateway.cancellations, 0);
    await tester.tap(find.text('Hủy giao dịch chờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hủy giao dịch'));
    await tester.pumpAndSettle();
    expect(gateway.cancellations, 1);
    expect(find.text('Bạn không có giao dịch VNPay đang chờ.'), findsOneWidget);
  });
  testWidgets('status changes only after gateway confirms payment', (
    tester,
  ) async {
    final gateway = FakeVnPay();
    final intent = VnPayIntent(
      id: 'test-id',
      paymentUrl: Uri.parse(
        'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html',
      ),
      expiresAt: DateTime.now(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [vnPayGatewayProvider.overrideWithValue(gateway)],
        child: MaterialApp(home: VnPayStatusPage(intent: intent)),
      ),
    );
    await tester.pump();
    expect(find.text('Đang chờ xác nhận'), findsOneWidget);
    gateway.state = 'paid';
    await tester.tap(find.text('Kiểm tra trạng thái'));
    await tester.pump();
    expect(find.text('Thanh toán Sandbox thành công'), findsOneWidget);
    expect(find.text('Xem vé của tôi'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  for (final (state, label) in [
    ('failed', 'Thanh toán chưa thành công'),
    ('expired', 'Giao dịch hết hạn hoặc đã hủy'),
    ('needs_review', 'Cần kiểm tra giao dịch'),
  ]) {
    testWidgets('$state is not shown as a successful payment', (tester) async {
      final gateway = FakeVnPay()..state = state;
      final intent = VnPayIntent(
        id: 'test-id',
        paymentUrl: Uri.parse(
          'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html',
        ),
        expiresAt: DateTime.now(),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [vnPayGatewayProvider.overrideWithValue(gateway)],
          child: MaterialApp(home: VnPayStatusPage(intent: intent)),
        ),
      );
      await tester.pump();
      expect(find.text(label), findsOneWidget);
      expect(find.text('Thanh toán Sandbox thành công'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
