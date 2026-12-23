import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/core/theme/app_spacing.dart';
import 'package:eventhub_app/core/widgets/app_empty_state.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/discovery/presentation/utils/discovery_filters.dart';
import 'package:eventhub_app/features/discovery/presentation/widgets/event_banner.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

class TicketDetailsPage extends ConsumerWidget {
  const TicketDetailsPage({required this.ticketId, super.key});
  final String ticketId;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      leading: BackButton(
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/tickets');
          }
        },
      ),
      title: const Text('Vé điện tử'),
    ),
    body: SafeArea(
      top: false,
      child: ref
          .watch(ticketByIdProvider(ticketId))
          .when(
            skipLoadingOnRefresh: false,
            loading: () => const Center(
              child: CircularProgressIndicator(semanticsLabel: 'Đang tải vé'),
            ),
            error: (_, _) => _TicketState(
              message: AppEmptyState(
                icon: Icons.error_outline,
                title: 'Chưa tải được vé',
                description: 'Không đọc được dữ liệu vé.',
                actionLabel: 'Thử lại',
                onAction: () => ref.invalidate(ticketByIdProvider(ticketId)),
              ),
            ),
            data: (ticket) {
              if (ticket == null) {
                return _TicketState(
                  message: AppEmptyState(
                    icon: Icons.qr_code_2,
                    title: 'Không tìm thấy vé',
                    description: 'Vé này không khả dụng.',
                    actionLabel: 'Về vé của tôi',
                    onAction: () => context.go('/tickets'),
                  ),
                );
              }
              final checked =
                  ref
                      .watch(checkInRecordsProvider)
                      .value
                      ?.any((row) => row.ticketId == ticket.id) ??
                  false;
              final cloud = ref.watch(accountProvider) != null;
              final eventAsync = ref.watch(eventByIdProvider(ticket.eventId));
              final event = eventAsync.value;
              final eventTitle =
                  event?.title ??
                  eventAsync.when<String>(
                    skipLoadingOnRefresh: false,
                    data: (_) => 'Sự kiện không còn trong danh sách',
                    error: (_, _) => 'Chưa tải được thông tin sự kiện',
                    loading: () => 'Đang tải thông tin sự kiện…',
                  );
              final type = event?.ticketTypes
                  .where((t) => t.id == ticket.ticketTypeId)
                  .firstOrNull;
              final booking = ref
                  .watch(bookingsProvider)
                  .value
                  ?.where((b) => b.id == ticket.bookingId)
                  .firstOrNull;
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.x4),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: SizedBox(
                      height: 180,
                      child: EventBanner(
                        assetPath: event?.bannerAssetPath,
                        fallbackIcon: Icons.event_outlined,
                        semanticLabel: event?.title ?? 'Sự kiện',
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.x3),
                  Text(
                    eventTitle,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (eventAsync.hasError && !eventAsync.isLoading)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () =>
                            ref.invalidate(eventByIdProvider(ticket.eventId)),
                        child: const Text('Tải lại thông tin sự kiện'),
                      ),
                    ),
                  if (event != null) ...[
                    Text(formatEventDateTime(event.startsAt)),
                    Text('${event.venueName}, ${event.city}'),
                  ],
                  const SizedBox(height: AppSpacing.x3),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.x3),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            type?.name ?? 'Loại vé không xác định',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text('Mã vé: ${_shortId(ticket.id)}'),
                          Text('Mã đơn: ${_shortId(ticket.bookingId)}'),
                          if (booking != null)
                            Text(
                              '${ticket.payment == TicketPayment.simulated ? 'Đơn mô phỏng' : 'Đơn đặt vé'} · ${formatVnd(booking.totalVnd)}',
                            ),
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
                  const SizedBox(height: AppSpacing.x3),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.x4),
                      child: Column(
                        children: [
                          const Text(
                            'MÃ QR VÉ MINH HỌA',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x3),
                          Container(
                            key: const ValueKey('qr-code'),
                            color: Colors.white,
                            padding: const EdgeInsets.all(AppSpacing.x3),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 232),
                              child: QrImageView(
                                data: ticket.qrPayload,
                                version: QrVersions.auto,
                                backgroundColor: Colors.white,
                                errorCorrectionLevel: QrErrorCorrectLevel.M,
                                semanticsLabel: 'Mã QR vé minh họa',
                                errorStateBuilder: (_, _) => const Center(
                                  child: Text(
                                    'Chưa hiển thị được mã QR.',
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.x2),
                          Text(
                            cloud
                                ? 'Mã dùng cho check-in mô phỏng trực tuyến; không chứng minh thanh toán thật.'
                                : 'Mã QR chỉ dùng để trình diễn. Không có xác thực vào cổng.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
    ),
  );
}

String _shortId(String value) =>
    value.substring(0, value.length < 12 ? value.length : 12);

class _TicketState extends StatelessWidget {
  const _TicketState({required this.message});

  final AppEmptyState message;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: message,
    ),
  );
}
