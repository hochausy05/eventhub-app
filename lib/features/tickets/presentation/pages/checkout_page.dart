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
        Text('Đặt vé mô phỏng', style: Theme.of(context).textTheme.titleLarge),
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
          color: AppColors.softIndigo,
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
        const SizedBox(height: AppSpacing.x3),
        const Text(
          'Đây là giao dịch mô phỏng. Không phát sinh thanh toán thực tế.',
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
        const SizedBox(height: AppSpacing.x4),
        AppButton(
          key: const ValueKey('confirm-booking'),
          label: submitting ? 'Đang lưu...' : 'Xác nhận đặt vé',
          onPressed: submitting || remaining == 0
              ? null
              : () => _confirm(selectedQuantity, event, type),
        ),
      ],
    );
  }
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
