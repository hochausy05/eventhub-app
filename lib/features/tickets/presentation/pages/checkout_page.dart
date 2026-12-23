import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:eventhub_app/features/payments/polar_pending_page.dart';
import 'package:eventhub_app/features/payments/polar_status_page.dart';
import 'package:eventhub_app/features/payments/vnpay_pending_page.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';
import 'package:eventhub_app/features/payments/vnpay_status_page.dart';
import 'package:uuid/uuid.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/core/theme/app_spacing.dart';
import 'package:eventhub_app/core/widgets/app_button.dart';
import 'package:eventhub_app/core/widgets/app_empty_state.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/entities/ticket_type.dart';
import 'package:eventhub_app/features/discovery/presentation/utils/discovery_filters.dart';
import 'package:eventhub_app/features/discovery/presentation/widgets/event_banner.dart';
import 'package:eventhub_app/features/tickets/domain/services/booking_service.dart';
import 'package:eventhub_app/features/tickets/presentation/pages/booking_confirmation_page.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class CheckoutArgs {
  const CheckoutArgs({required this.event, required this.ticketType});
  final Event event;
  final TicketType ticketType;
}

class CheckoutPage extends ConsumerStatefulWidget {
  const CheckoutPage({required this.args, super.key});
  final CheckoutArgs args;
  @override
  ConsumerState<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends ConsumerState<CheckoutPage> {
  // A retry of the same checkout must not create another order.
  final _requests = <int, String>{};
  final _vnpayRequests = <int, String>{};
  final _polarRequests = <int, String>{};
  int quantity = 1;
  bool submitting = false;
  String? error;

  Future<void> _confirm(
    int selectedQuantity,
    Event event,
    TicketType type,
  ) async {
    if (submitting) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final booking = await ref
          .read(bookingServiceProvider)
          .book(
            event: event,
            ticketType: type,
            requestId: _requests.putIfAbsent(
              selectedQuantity,
              () => const Uuid().v4(),
            ),
            quantity: selectedQuantity,
            now: ref.read(currentTimeProvider)(),
          );
      if (!mounted) return;
      ref.invalidate(eventByIdProvider(event.id));
      ref.invalidate(bookingsProvider);
      ref.invalidate(myTicketsProvider);
      context.go(
        '/booking-confirmation/${booking.id}',
        extra: ConfirmationArgs(booking: booking, event: event),
      );
    } on BookingException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Chưa xác nhận được đơn. Kiểm tra Vé của tôi trước khi đặt lại.',
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _startVnPay(
    int selectedQuantity,
    Event event,
    TicketType type,
  ) async {
    final gateway = ref.read(vnPayGatewayProvider);
    if (gateway == null || submitting) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final intent = await gateway.create(
        eventId: event.id,
        ticketTypeId: type.id,
        quantity: selectedQuantity,
        unitPriceVnd: type.priceVnd,
        requestId: _vnpayRequests.putIfAbsent(
          selectedQuantity,
          () => const Uuid().v4(),
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => VnPayStatusPage(intent: intent),
        ),
      );
      try {
        final current = await gateway.status(intent.id);
        if (current.status != 'pending') {
          _vnpayRequests.remove(selectedQuantity);
        }
      } catch (_) {
        // Keep the request id if the status is unknown, so a retry is safe.
      }
      if (mounted) {
        ref.invalidate(eventByIdProvider(event.id));
      }
    } on VnPayException catch (e) {
      if (e.code == 'payment_not_pending' || e.code == 'payment_expired') {
        _vnpayRequests.remove(selectedQuantity);
      }
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Chưa tạo được giao dịch VNPay. Hãy thử lại.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _startPolar(
    int selectedQuantity,
    Event event,
    TicketType type,
  ) async {
    final gateway = ref.read(polarGatewayProvider);
    if (gateway == null || submitting) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final intent = await gateway.create(
        eventId: event.id,
        ticketTypeId: type.id,
        quantity: selectedQuantity,
        unitPriceVnd: type.priceVnd,
        requestId: _polarRequests.putIfAbsent(
          selectedQuantity,
          () => const Uuid().v4(),
        ),
      );
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PolarStatusPage(intent: intent),
        ),
      );
      try {
        final current = await gateway.status(intent.id);
        if (current.status != 'pending') {
          _polarRequests.remove(selectedQuantity);
        }
      } catch (_) {
        // Keep the request id if the status is unknown, so a retry is safe.
      }
      if (mounted) {
        ref.invalidate(eventByIdProvider(event.id));
      }
    } on PolarException catch (e) {
      if (e.code == 'payment_not_pending' || e.code == 'payment_expired') {
        _polarRequests.remove(selectedQuantity);
      }
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Chưa tạo được giao dịch Polar. Hãy thử lại.');
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.args.event;
    final type = widget.args.ticketType;
    return PopScope(
      canPop: !submitting,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !submitting,
          title: const Text('Xác nhận đặt vé'),
        ),
        body: SafeArea(
          child: type.reserved != null
              ? ref
                    .watch(eventByIdProvider(event.id))
                    .when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (_, _) => Center(
                        child: TextButton(
                          onPressed: () =>
                              ref.invalidate(eventByIdProvider(event.id)),
                          child: const Text('Tải lại số vé còn lại'),
                        ),
                      ),
                      data: (fresh) {
                        final option = fresh?.ticketTypes
                            .where((t) => t.id == type.id)
                            .firstOrNull;
                        if (fresh == null ||
                            option == null ||
                            fresh.status != EventStatus.published ||
                            option.priceVnd != type.priceVnd) {
                          return Center(
                            child: TextButton(
                              onPressed: () => context.go('/discovery'),
                              child: const Text(
                                'Sự kiện đã thay đổi. Về Khám phá',
                              ),
                            ),
                          );
                        }
                        return _bookingForm(
                          context,
                          fresh,
                          option,
                          option.availableQuantity,
                        );
                      },
                    )
              : ref
                    .watch(myTicketsProvider)
                    .when(
                      skipLoadingOnRefresh: false,
                      loading: () => const Center(
                        child: CircularProgressIndicator(
                          semanticsLabel: 'Đang tải số vé còn lại',
                        ),
                      ),
                      error: (_, _) => Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpacing.x5),
                          child: AppEmptyState(
                            icon: Icons.error_outline,
                            title: 'Chưa tải được số vé còn lại',
                            description:
                                'Không đọc được dữ liệu vé trên thiết bị.',
                            actionLabel: 'Thử lại',
                            onAction: () => ref.invalidate(myTicketsProvider),
                          ),
                        ),
                      ),
                      data: (tickets) {
                        final remaining = type.remainingAfter(
                          tickets
                              .where((ticket) => ticket.ticketTypeId == type.id)
                              .length,
                        );
                        return _bookingForm(context, event, type, remaining);
                      },
                    ),
        ),
      ),
    );
  }

  Widget _bookingForm(
    BuildContext context,
    Event event,
    TicketType type,
    int remaining,
  ) {
    final maxQuantity = remaining.clamp(0, 4);
    final selectedQuantity = quantity.clamp(0, maxQuantity);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.x5),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: 160,
            child: EventBanner(
              assetPath: event.bannerAssetPath,
              fallbackIcon: Icons.event_outlined,
              semanticLabel: event.title,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.x4),
        Text('Thông tin đặt vé', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.x2),
        Text(event.title, style: Theme.of(context).textTheme.headlineSmall),
        Text(
          '${formatEventDateTime(event.startsAt)}\n${event.venueName}, ${event.city}',
        ),
        const Divider(height: 32),
        _line(context, 'Loại vé', type.name),
        _line(context, 'Đơn giá', formatVnd(type.priceVnd)),
        _line(context, 'Còn lại', '$remaining vé'),
        const SizedBox(height: AppSpacing.x3),
        Row(
          children: [
            const Expanded(child: Text('Số lượng')),
            IconButton(
              tooltip: 'Giảm số lượng',
              onPressed: !submitting && selectedQuantity > 1
                  ? () => setState(() => quantity = selectedQuantity - 1)
                  : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$selectedQuantity',
              key: const ValueKey('checkout-quantity'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            IconButton(
              tooltip: 'Tăng số lượng',
              onPressed: !submitting && selectedQuantity < maxQuantity
                  ? () => setState(() => quantity = selectedQuantity + 1)
                  : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.x4),
            child: _line(
              context,
              'Tổng cộng',
              formatVnd(type.priceVnd * selectedQuantity),
              bold: true,
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: AppSpacing.x2),
          Semantics(
            liveRegion: true,
            child: Text(error!, style: const TextStyle(color: AppColors.error)),
          ),
        ],
        if (remaining == 0) ...[
          const SizedBox(height: AppSpacing.x2),
          const Text(
            'Loại vé hiện đã hết.',
            style: TextStyle(color: AppColors.error),
          ),
        ],
        if ((ref.watch(polarGatewayProvider) != null ||
                ref.watch(vnPayGatewayProvider) != null) &&
            type.priceVnd > 0) ...[
          const SizedBox(height: AppSpacing.x4),
          Text(
            'Phương thức thanh toán',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.x1),
          const Text(
            'Các cổng đang ở môi trường Sandbox và không thu tiền thật.',
          ),
          const SizedBox(height: AppSpacing.x2),
        ],
        if (ref.watch(polarGatewayProvider) != null && type.priceVnd > 0) ...[
          _PaymentMethodCard(
            title: 'Polar Sandbox',
            icon: Icons.credit_card,
            paymentKey: const ValueKey('polar-checkout'),
            paymentLabel: 'Thanh toán Polar',
            onPay:
                submitting ||
                    remaining == 0 ||
                    type.priceVnd * selectedQuantity < 20000
                ? null
                : () => _startPolar(selectedQuantity, event, type),
            pendingKey: const ValueKey('polar-pending'),
            pendingLabel: 'Xem giao dịch Polar đang chờ',
            onPending: submitting
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PolarPendingPage(),
                      ),
                    );
                    if (context.mounted) {
                      ref.invalidate(eventByIdProvider(event.id));
                    }
                  },
            note: 'Tổng tối thiểu 20.000 đ. Vé được giữ 15 phút; thanh toán sau hạn cần được đối soát.',
          ),
          const SizedBox(height: AppSpacing.x2),
        ],
        if (ref.watch(vnPayGatewayProvider) != null && type.priceVnd > 0) ...[
          _PaymentMethodCard(
            title: 'VNPay Sandbox',
            icon: Icons.account_balance_wallet_outlined,
            paymentKey: const ValueKey('vnpay-checkout'),
            paymentLabel: 'Thanh toán VNPay',
            onPay: submitting || remaining == 0
                ? null
                : () => _startVnPay(selectedQuantity, event, type),
            pendingKey: const ValueKey('vnpay-pending'),
            pendingLabel: 'Xem giao dịch VNPay đang chờ',
            onPending: submitting
                ? null
                : () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const VnPayPendingPage(),
                      ),
                    );
                    if (context.mounted) {
                      ref.invalidate(eventByIdProvider(event.id));
                    }
                  },
            note: 'Vé được tạo sau khi máy chủ nhận và xác nhận kết quả thanh toán.',
          ),
          const SizedBox(height: AppSpacing.x3),
        ],
        AppButton(
          key: const ValueKey('confirm-booking'),
          variant: AppButtonVariant.secondary,
          label: submitting ? 'Đang lưu...' : 'Xác nhận đặt vé mô phỏng',
          onPressed: submitting || remaining == 0
              ? null
              : () => _confirm(selectedQuantity, event, type),
        ),
      ],
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.title,
    required this.icon,
    required this.paymentKey,
    required this.paymentLabel,
    required this.onPay,
    required this.pendingKey,
    required this.pendingLabel,
    required this.onPending,
    required this.note,
  });
  final String title;
  final IconData icon;
  final Key paymentKey;
  final String paymentLabel;
  final VoidCallback? onPay;
  final Key pendingKey;
  final String pendingLabel;
  final VoidCallback? onPending;
  final String note;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.x4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: AppSpacing.x2),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          FilledButton.icon(
            key: paymentKey,
            onPressed: onPay,
            icon: Icon(icon),
            label: Text(paymentLabel),
          ),
          const SizedBox(height: AppSpacing.x1),
          TextButton.icon(
            key: pendingKey,
            onPressed: onPending,
            icon: const Icon(Icons.pending_actions),
            label: Text(pendingLabel),
          ),
          const SizedBox(height: AppSpacing.x1),
          Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    ),
  );
}

Widget _line(
  BuildContext context,
  String label,
  String value, {
  bool bold = false,
}) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Expanded(child: Text(label)),
    const SizedBox(width: AppSpacing.x2),
    Expanded(
      flex: 2,
      child: Text(
        value,
        textAlign: TextAlign.end,
        style: bold
            ? Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: AppColors.primary)
            : null,
      ),
    ),
  ],
);
