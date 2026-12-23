import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/admin/presentation/admin_ui.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminDirectory extends StatefulWidget {
  const AdminDirectory(this.data, {required this.orders, super.key});
  final AdminReport data;
  final bool orders;
  @override
  State<AdminDirectory> createState() => _AdminDirectoryState();
}

class _AdminDirectoryState extends State<AdminDirectory> {
  final query = TextEditingController();
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final rows = <Widget>[];
    if (widget.orders) {
      for (final order in data.orders) {
        final event = data.byId[order.eventId]?.event;
        final type = event?.ticketTypes
            .where((t) => t.id == order.ticketTypeId)
            .firstOrNull;
        final name = event?.title ?? order.eventId;
        if (!matches(query.text, '${order.id} $name ${type?.name ?? ""}')) {
          continue;
        }
        rows.add(
          _DirectoryRow(
            icon: Icons.confirmation_number_outlined,
            title: name,
            detail:
                '${order.quantity} vé · ${stamp(order.createdAt)} · ${order.id.substring(0, order.id.length.clamp(0, 12))}',
            value: amount(order.totalVnd),
            onTap: () => _orderDetails(
              context,
              order,
              name,
              type?.name ?? order.ticketTypeId,
            ),
          ),
        );
      }
    } else {
      for (final entry in data.organizers.entries) {
        final events = entry.value;
        final name = events.first.event.organizerName ?? entry.key;
        if (!matches(
          query.text,
          '$name ${events.map((e) => e.event.title).join(" ")}',
        )) {
          continue;
        }
        final sold = events.fold<int>(0, (n, row) => n + row.sold);
        final revenue = events.fold<int>(0, (n, row) => n + row.revenue);
        rows.add(
          _DirectoryRow(
            icon: Icons.groups_outlined,
            title: name,
            detail: '${events.length} sự kiện · $sold vé đã bán',
            value: amount(revenue),
            onTap: () => context.go(
              Uri(
                path: '/admin/events',
                queryParameters: {'organizer': entry.key},
              ).toString(),
            ),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSearch(
          hint: widget.orders
              ? 'Tìm mã đơn, tên sự kiện, loại vé'
              : 'Tìm ban tổ chức hoặc sự kiện',
          controller: query,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 18),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.orders
                          ? 'Đơn đã xác nhận (${rows.length})'
                          : 'Danh sách ban tổ chức (${rows.length})',
                      style: label(context, 17, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      widget.orders
                          ? 'Số vé bán sẵn trong dữ liệu mẫu không có đơn chi tiết.'
                          : 'Chọn ban tổ chức để quản lý các sự kiện của họ.',
                      style: label(
                        context,
                        13,
                        color: muted,
                        weight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              if (rows.isEmpty)
                widget.orders && data.orders.isEmpty
                    ? const OrderEmpty()
                    : const NoResults('Không tìm thấy kết quả.'),
              for (final row in rows) ...[
                const Divider(height: 1, color: line),
                row,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DirectoryRow extends StatelessWidget {
  const _DirectoryRow({
    required this.title,
    required this.icon,
    required this.detail,
    required this.value,
    required this.onTap,
  });
  final String title, detail, value;
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 620;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 17, horizontal: 18),
          child: Row(
            children: [
              if (!narrow) ...[
                CircleAvatar(
                  backgroundColor: const Color(0xffefefff),
                  child: Icon(icon, color: brand, size: 20),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: label(context, 15, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: label(
                        context,
                        13,
                        color: muted,
                        weight: FontWeight.w400,
                      ),
                    ),
                    if (narrow) Text(value, style: label(context, 14)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (!narrow) Text(value, style: label(context, 14)),
              const SizedBox(width: 16),
              const Icon(Icons.chevron_right, color: muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _orderDetails(
  BuildContext context,
  Booking order,
  String title,
  String type,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('Chi tiết đơn mô phỏng'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: label(context, 18, weight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(stamp(order.createdAt)),
          const Divider(height: 28),
          Text(type),
          Text('${order.quantity} × ${amount(order.unitPriceVnd)}'),
          const SizedBox(height: 10),
          Text(
            'Tổng cộng  ${amount(order.totalVnd)}',
            style: label(context, 17, color: brand, weight: FontWeight.w700),
          ),
          const Divider(height: 28),
          Text('Mã đơn', style: label(context, 12, color: muted)),
          SelectableText(order.id),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  ),
);
