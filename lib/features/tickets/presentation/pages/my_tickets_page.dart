import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:eventhub_app/features/payments/polar_pending_page.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';
import 'package:eventhub_app/features/payments/vnpay_pending_page.dart';
import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/core/theme/app_spacing.dart';
import 'package:eventhub_app/core/widgets/app_empty_state.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/discovery/presentation/utils/discovery_filters.dart';
import 'package:eventhub_app/features/discovery/presentation/widgets/event_banner.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class MyTicketsPage extends ConsumerWidget {
  const MyTicketsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Start status and ticket reads together, including offline fallback.
    ref.watch(checkInRecordsProvider);
    final wallet = ref
        .watch(myTicketsProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Đang tải vé'),
          ),
          error: (_, _) => _WalletState(
            message: AppEmptyState(
              icon: Icons.error_outline,
              title: 'Chưa tải được vé',
              description: 'Không đọc được dữ liệu vé.',
              actionLabel: 'Thử lại',
              onAction: () => ref.invalidate(myTicketsProvider),
            ),
          ),
          data: (tickets) => tickets.isEmpty
              ? _WalletState(
                  message: AppEmptyState(
                    icon: Icons.confirmation_num_outlined,
                    title: 'Bạn chưa có vé',
                    description: 'Vé bạn đã đặt sẽ xuất hiện tại đây.',
                    actionLabel: 'Khám phá sự kiện',
                    onAction: () => context.go('/discovery'),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.x4),
                  children: [
                    Text(
                      'Vé của tôi',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.x1),
                    const Text('Xem và quản lý các vé của bạn.'),
                    const SizedBox(height: AppSpacing.x3),
                    ...tickets.map((ticket) => _TicketListCard(ticket: ticket)),
                  ],
                ),
        );
    return SafeArea(
      child: Column(
        children: [
          if (ref.watch(polarGatewayProvider) != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PolarPendingPage(),
                  ),
                ),
                icon: const Icon(Icons.pending_actions),
                label: const Text('Giao dịch Polar đang chờ'),
              ),
            ),
          if (ref.watch(vnPayGatewayProvider) != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const VnPayPendingPage(),
                  ),
                ),
                icon: const Icon(Icons.pending_actions),
                label: const Text('Giao dịch VNPay đang chờ'),
              ),
            ),
          Expanded(child: wallet),
        ],
      ),
    );
  }
}

class _WalletState extends StatelessWidget {
  const _WalletState({required this.message});

  final AppEmptyState message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: message,
    ),
  );
}

class _TicketListCard extends ConsumerWidget {
  const _TicketListCard({required this.ticket});
  final Ticket ticket;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checked =
        ref
            .watch(checkInRecordsProvider)
            .value
            ?.any((row) => row.ticketId == ticket.id) ??
        false;
    final event = ref.watch(eventByIdProvider(ticket.eventId)).value;
    final type = event?.ticketTypes
        .where((t) => t.id == ticket.ticketTypeId)
        .firstOrNull;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/tickets/${ticket.id}'),
        child: Row(
          children: [
            SizedBox(
              width: 80,
              height: 104,
              child: EventBanner(
                assetPath: event?.bannerAssetPath,
                fallbackIcon: Icons.event_outlined,
                semanticLabel: event?.title ?? 'Vé sự kiện',
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.x3),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event?.title ?? 'Vé sự kiện',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (event != null)
                      Text(
                        formatEventDateTime(event.startsAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    Text(type?.name ?? 'Loại vé không xác định'),
                    Text(
                      checked
                          ? 'Đã check-in · ${ticketPaymentLabel(ticket.payment)}'
                          : ticketPaymentLabel(ticket.payment),
                      style: TextStyle(color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(AppSpacing.x2),
              child: Icon(Icons.qr_code_2),
            ),
          ],
        ),
      ),
    );
  }
}
