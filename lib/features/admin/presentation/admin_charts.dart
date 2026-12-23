import 'dart:math' as math;

import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eventhub_app/features/admin/presentation/admin_ui.dart';
import 'package:flutter/material.dart';

class AdminCharts extends ConsumerWidget {
  const AdminCharts(this.data, {super.key});
  final AdminReport data;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, box) {
      final metrics = [
        (
          'Tổng sự kiện',
          '${data.rows.length}',
          Icons.calendar_month_rounded,
          brand,
        ),
        (
          'Vé đã bán',
          '${data.sold}',
          Icons.confirmation_number_outlined,
          const Color(0xff138b79),
        ),
        (
          'Doanh thu',
          amount(data.revenue),
          Icons.account_balance_wallet_outlined,
          const Color(0xff3274eb),
        ),
        (
          'Tỷ lệ lấp đầy',
          '${data.occupancy}%',
          Icons.pie_chart_outline_rounded,
          const Color(0xffe78625),
        ),
      ];
      if (ref.watch(accountProvider)?.isAdmin == true) {
        final checkins = ref.watch(checkInRecordsProvider);
        metrics.add((
          'Vé đã check-in',
          checkins.when(
            data: (rows) => '${rows.length}',
            loading: () => '—',
            error: (_, _) => '—',
          ),
          Icons.how_to_reg_outlined,
          const Color(0xff8b4ad8),
        ));
      }
      final columns = box.maxWidth >= 790 ? 4 : 2;
      final gap = box.maxWidth < 570 ? 12.0 : 18.0;
      final width = (box.maxWidth - gap * (columns - 1)) / columns;
      final comparison = _Comparison(data.rows);
      final donut = _Donut(data);
      return Column(
        children: [
          Wrap(
            runSpacing: gap,
            spacing: gap,
            children: [
              for (final (title, value, icon, color) in metrics)
                SizedBox(
                  width: width,
                  child: Panel(
                    padding: EdgeInsets.symmetric(
                      horizontal: width < 190 ? 12 : 20,
                      vertical: width < 190 ? 13 : 18,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: width < 190 ? 28 : 34,
                              height: width < 190 ? 28 : 34,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .10),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                icon,
                                size: width < 190 ? 17 : 20,
                                color: color,
                              ),
                            ),
                            SizedBox(width: width < 190 ? 6 : 11),
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  title,
                                  style: label(context, 14, color: muted),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: width < 190 ? 30 : 39,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              value,
                              style: label(
                                context,
                                29,
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: gap),
          if (box.maxWidth >= 770)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 16, child: comparison),
                  SizedBox(width: gap),
                  Expanded(flex: 10, child: donut),
                ],
              ),
            )
          else ...[
            comparison,
            SizedBox(height: gap),
            donut,
          ],
        ],
      );
    },
  );
}

class _Comparison extends StatefulWidget {
  const _Comparison(this.rows);
  final List<EventSales> rows;
  @override
  State<_Comparison> createState() => _ComparisonState();
}

class _ComparisonState extends State<_Comparison> {
  bool revenue = false;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows.length > 8
        ? widget.rows.sublist(widget.rows.length - 8)
        : widget.rows;
    final values = rows
        .map((row) => revenue ? row.revenue / 1000000 : row.sold.toDouble())
        .toList();
    final peak = values.fold<double>(0, math.max);
    final scale = math
        .pow(10, (math.log(math.max(1, peak / 4)) / math.ln10).floor())
        .toDouble();
    final step = math.max(1.0, (peak / 4 / scale).ceil() * scale);
    final chart = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hiệu suất sự kiện',
                style: label(context, 17, weight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<bool>(
              tooltip: 'Chọn chỉ số',
              onSelected: (value) => setState(() => revenue = value),
              itemBuilder: (_) => const [
                PopupMenuItem(value: false, child: Text('Vé đã bán')),
                PopupMenuItem(value: true, child: Text('Doanh thu')),
              ],
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      revenue ? 'Doanh thu' : 'Vé đã bán',
                      style: label(context, 13),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.expand_more_rounded, size: 17),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Theo ngày tổ chức${revenue ? " · Triệu đồng" : ""}${rows.length < widget.rows.length ? " · 8 sự kiện cuối lịch" : ""}',
            style: label(context, 12, color: muted, weight: FontWeight.w400),
          ),
        ),
        const SizedBox(height: 21),
        SizedBox(
          height: 181,
          child: rows.isEmpty
              ? const Center(child: Text('Chưa có sự kiện'))
              : Stack(
                  children: [
                    for (var i = 0; i <= 4; i++)
                      Positioned(
                        top: (4 - i) * 38,
                        left: 0,
                        right: 0,
                        height: 16,
                        child: Row(
                          children: [
                            SizedBox(
                              width: 35,
                              child: FittedBox(
                                alignment: Alignment.centerLeft,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '${(i * step).round()}',
                                  style: label(context, 11, color: muted),
                                ),
                              ),
                            ),
                            Expanded(
                              child: CustomPaint(
                                painter: _Grid(),
                                child: const SizedBox(height: 1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Positioned(
                      top: 8,
                      bottom: 0,
                      left: 35,
                      right: 0,
                      child: Row(
                        children: [
                          for (var i = 0; i < rows.length; i++)
                            Expanded(
                              child: Tooltip(
                                triggerMode: TooltipTriggerMode.tap,
                                message:
                                    '${rows[i].event.title}\n${stamp(rows[i].event.startsAt)}\n${rows[i].sold} vé · ${amount(rows[i].revenue)}',
                                child: Column(
                                  children: [
                                    SizedBox(
                                      height: 152,
                                      child: Align(
                                        alignment: Alignment.bottomCenter,
                                        child: FractionallySizedBox(
                                          widthFactor: .54,
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 220,
                                            ),
                                            height:
                                                152 * values[i] / (4 * step),
                                            decoration: const BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Color(0xff6962f5),
                                                  brand,
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.vertical(
                                                    top: Radius.circular(6),
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    SizedBox(
                                      height: 15,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          day(rows[i].event.startsAt),
                                          style: label(
                                            context,
                                            11,
                                            color: muted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
    return Panel(child: chart);
  }
}

class _Grid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = line;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), paint);
    }
  }

  @override
  bool shouldRepaint(_Grid oldDelegate) => false;
}

const _colors = [brand, aqua, amber, Color(0xff5c9af4)];

class _Donut extends StatelessWidget {
  const _Donut(this.data);
  final AdminReport data;

  @override
  Widget build(BuildContext context) {
    final sales = data.byCity.entries.where((entry) => entry.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (sales.length > 4) {
      final other = sales
          .skip(3)
          .fold<int>(0, (total, sale) => total + sale.value);
      sales.removeRange(3, sales.length);
      sales.add(MapEntry('Thành phố khác', other));
    }
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Vé theo thành phố',
            style: label(context, 17, weight: FontWeight.w700),
          ),
          const SizedBox(height: 13),
          Center(
            child: SizedBox.square(
              dimension: 142,
              child: CustomPaint(
                painter: _Ring(
                  sales.map((entry) => entry.value / data.sold).toList(),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${data.sold}',
                      style: label(context, 25, weight: FontWeight.bold),
                    ),
                    Text('Vé đã bán', style: label(context, 12, color: muted)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (sales.isEmpty) const Center(child: Text('Chưa có vé đã bán')),
          for (var i = 0; i < sales.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  CircleAvatar(radius: 5, backgroundColor: _colors[i]),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      sales[i].key,
                      style: label(context, 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${sales[i].value}',
                    style: label(context, 13, weight: FontWeight.w700),
                  ),
                  SizedBox(
                    width: 55,
                    child: Text(
                      '${(sales[i].value / data.sold * 100).toStringAsFixed(1).replaceAll(".", ",")}%',
                      textAlign: TextAlign.right,
                      style: label(context, 12, color: muted),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring(this.fractions);
  final List<double> fractions;
  @override
  void paint(Canvas canvas, Size size) {
    final arc = (Offset.zero & size).deflate(10);
    final paint = Paint()
      ..strokeWidth = 19
      ..style = PaintingStyle.stroke
      ..color = line;
    if (fractions.isEmpty) canvas.drawOval(arc, paint);
    var angle = -math.pi / 2;
    for (var i = 0; i < fractions.length; i++) {
      final sweep = 2 * math.pi * fractions[i];
      final gap = fractions.length == 1 ? 0.0 : math.min(sweep * .1, .048);
      canvas.drawArc(
        arc,
        angle + gap / 2,
        sweep - gap,
        false,
        paint..color = _colors[i],
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_Ring oldDelegate) => true;
}
