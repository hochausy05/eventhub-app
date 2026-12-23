import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/features/admin/domain/listing_action.dart';
import 'package:eventhub_app/features/admin/presentation/admin_actions.dart';
import 'package:eventhub_app/features/admin/presentation/admin_ui.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class AdminEvents extends StatefulWidget {
  const AdminEvents(this.data, {this.organizer, super.key});
  final AdminReport data;
  final String? organizer;
  @override
  State<AdminEvents> createState() => _AdminEventsState();
}

class _AdminEventsState extends State<AdminEvents> {
  final query = TextEditingController();
  SaleStatus? status;
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final organizer = widget.organizer;
    final entries = organizer == null
        ? widget.data.rows
        : widget.data.organizers[organizer] ?? <EventSales>[];
    final rows = entries.where((row) {
      final e = row.event;
      return (status == null || row.status == status) &&
          matches(
            query.text,
            '${e.title} ${e.city} ${e.category.label} ${e.venueName} ${e.organizerName ?? ""}',
          );
    }).toList();
    final search = AdminSearch(
      hint: 'Tìm sự kiện, địa điểm, ban tổ chức',
      controller: query,
      onChanged: (_) => setState(() {}),
    );
    final filter = DropdownButtonFormField<SaleStatus?>(
      key: const ValueKey('admin-status-filter'),
      initialValue: status,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        prefixIcon: Icon(Icons.filter_list_rounded, size: 19),
        contentPadding: EdgeInsets.symmetric(vertical: 13, horizontal: 12),
      ),
      style: label(context, 14),
      items: [
        const DropdownMenuItem(value: null, child: Text('Mọi trạng thái')),
        for (final item in SaleStatus.values)
          DropdownMenuItem(value: item, child: Text(item.label)),
      ],
      onChanged: (value) => setState(() => status = value),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (organizer != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: InputChip(
              label: Text(
                entries.firstOrNull?.event.organizerName ?? organizer,
                overflow: TextOverflow.ellipsis,
              ),
              onDeleted: () => context.go('/admin/events'),
              deleteButtonTooltipMessage: 'Bỏ lọc ban tổ chức',
            ),
          ),
        LayoutBuilder(
          builder: (context, box) => box.maxWidth < 570
              ? Column(children: [search, const SizedBox(height: 10), filter])
              : Row(
                  children: [
                    Expanded(child: search),
                    const SizedBox(width: 14),
                    SizedBox(width: 205, child: filter),
                  ],
                ),
        ),
        const SizedBox(height: 18),
        EventTable(rows),
      ],
    );
  }
}

class EventTable extends StatelessWidget {
  const EventTable(this.rows, {this.overview = false, super.key});
  final List<EventSales> rows;
  final bool overview;
  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: LayoutBuilder(
      builder: (context, box) {
        final compact = box.maxWidth < 710;
        final showMoney = box.maxWidth >= 870;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      overview
                          ? 'Sự kiện sắp tới'
                          : 'Tất cả sự kiện (${rows.length})',
                      style: label(context, 17, weight: FontWeight.w700),
                    ),
                  ),
                  if (overview)
                    TextButton(
                      onPressed: () => context.go('/admin/events'),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Xem tất cả'),
                          SizedBox(width: 6),
                          Icon(Icons.arrow_forward_rounded, size: 17),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            if (rows.isEmpty)
              NoResults(
                overview
                    ? 'Chưa có sự kiện sắp diễn ra.'
                    : 'Không có sự kiện phù hợp.',
              )
            else ...[
              if (!compact)
                ColoredBox(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    child: DefaultTextStyle(
                      style: label(
                        context,
                        12,
                        color: muted,
                        weight: FontWeight.w600,
                      ),
                      child: Row(
                        children: [
                          const Expanded(flex: 4, child: Text('Sự kiện')),
                          const Expanded(flex: 2, child: Text('Thời gian')),
                          const Expanded(flex: 2, child: Text('Vé đã bán')),
                          if (showMoney)
                            const Expanded(flex: 2, child: Text('Doanh thu')),
                          const SizedBox(width: 120, child: Text('Trạng thái')),
                          const SizedBox(width: 38),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final row in rows) ...[
                const Divider(height: 1, color: line),
                _EventRow(row, compact: compact, showMoney: showMoney),
              ],
            ],
          ],
        );
      },
    ),
  );
}

class _EventRow extends ConsumerWidget {
  const _EventRow(this.row, {required this.compact, required this.showMoney});
  final EventSales row;
  final bool compact;
  final bool showMoney;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = row.event;
    final title = Row(
      children: [
        Stack(
          children: [
            EventImage(event),
            if (row.upcoming && event.isFeatured)
              Positioned(
                right: 3,
                top: 3,
                child: Tooltip(
                  message: 'Nổi bật',
                  child: CircleAvatar(
                    radius: 9,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    child: Icon(
                      Icons.star_rounded,
                      size: 15,
                      color: Color(0xffea9a0b),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                style: label(context, 14, weight: FontWeight.w600),
                maxLines: compact ? 2 : 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                compact ? stamp(event.startsAt) : event.city,
                style: label(
                  context,
                  12,
                  color: muted,
                  weight: FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
    final menu = SizedBox(
      width: 38,
      child: PopupMenuButton<String>(
        tooltip: 'Thao tác với ${event.title}',
        icon: const Icon(Icons.more_horiz_rounded, color: muted),
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'view', child: Text('Xem chi tiết')),
          if (event.status != EventStatus.stopped &&
              event.status != EventStatus.hidden)
            const PopupMenuItem(value: 'edit', child: Text('Chỉnh sửa')),
          if (row.upcoming)
            PopupMenuItem(
              value: 'feature',
              child: Text(event.isFeatured ? 'Bỏ nổi bật' : 'Đặt nổi bật'),
            ),
          if (event.status == EventStatus.published)
            const PopupMenuItem(value: 'hide', child: Text('Chuyển về nháp')),
          if (event.status == EventStatus.draft)
            const PopupMenuItem(value: 'publish', child: Text('Xuất bản')),
          if (event.status == EventStatus.published &&
              event.startsAt.isAfter(ref.watch(currentTimeProvider)()))
            const PopupMenuItem(value: 'stopSales', child: Text('Dừng bán vé')),
          if (event.status == EventStatus.stopped &&
              event.startsAt.isAfter(ref.watch(currentTimeProvider)()))
            const PopupMenuItem(
              value: 'resumeSales',
              child: Text('Mở bán lại'),
            ),
          if (event.status == EventStatus.published ||
              event.status == EventStatus.stopped)
            const PopupMenuItem(
              value: 'archive',
              child: Text('Xóa khỏi danh sách'),
            ),
          if (event.status == EventStatus.hidden)
            const PopupMenuItem(
              value: 'restore',
              child: Text('Khôi phục hiển thị'),
            ),
        ],
        onSelected: (action) async {
          switch (action) {
            case 'view':
              context.push('/events/${event.id}');
            case 'edit':
              await editEvent(context, ref, event);
            case 'stopSales':
            case 'restore':
              await changeEventLifecycle(
                context,
                ref,
                event,
                EventStatus.stopped,
              );
            case 'resumeSales':
              await changeEventLifecycle(
                context,
                ref,
                event,
                EventStatus.published,
              );
            case 'archive':
              await changeEventLifecycle(
                context,
                ref,
                event,
                EventStatus.hidden,
              );
            default:
              await changeListing(
                context,
                ref,
                event,
                ListingAction.values.byName(action),
              );
          }
        },
      ),
    );
    final progress = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${row.sold} / ${row.capacity}', style: label(context, 13)),
        const SizedBox(height: 5),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 100),
          child: LinearProgressIndicator(
            value: row.occupancy.clamp(0, 1),
            backgroundColor: const Color(0xffeaeafa),
            color: brand,
            minHeight: 5,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
      ],
    );
    final money = Text(
      amount(row.revenue),
      style: label(context, 13),
      overflow: TextOverflow.ellipsis,
    );
    final date = stamp(event.startsAt).split(' · ');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap:
            event.status == EventStatus.stopped ||
                event.status == EventStatus.hidden
            ? null
            : () => editEvent(context, ref, event),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 20,
            vertical: 14,
          ),
          child: compact
              ? Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: title),
                        menu,
                      ],
                    ),
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        Expanded(child: progress),
                        const SizedBox(width: 12),
                        if (MediaQuery.sizeOf(context).width >= 450) ...[
                          money,
                          const SizedBox(width: 12),
                        ],
                        _Status(row.status),
                      ],
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(flex: 4, child: title),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(date.first, style: label(context, 13)),
                          const SizedBox(height: 3),
                          Text(
                            date.last,
                            style: label(context, 12, color: muted),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 14),
                        child: progress,
                      ),
                    ),
                    if (showMoney) Expanded(flex: 2, child: money),
                    SizedBox(
                      width: 120,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _Status(row.status),
                      ),
                    ),
                    menu,
                  ],
                ),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.status);
  final SaleStatus status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      SaleStatus.open => const Color(0xff07835e),
      SaleStatus.started => brand,
      SaleStatus.draft => const Color(0xffa5630b),
      SaleStatus.stopped => const Color(0xffa5630b),
      SaleStatus.cancelled => Colors.red.shade700,
      _ => muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(backgroundColor: color, radius: 3),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              status.label,
              style: label(context, 12, color: color, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
