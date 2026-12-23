import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/discovery/presentation/utils/discovery_filters.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class VnPayPendingPage extends ConsumerStatefulWidget {
  const VnPayPendingPage({super.key});
  @override
  ConsumerState<VnPayPendingPage> createState() => _VnPayPendingPageState();
}

class _VnPayPendingPageState extends ConsumerState<VnPayPendingPage> {
  late Future<List<VnPayPending>> payments;
  bool cancelling = false;
  @override
  void initState() {
    super.initState();
    payments = _load();
  }

  Future<List<VnPayPending>> _load() =>
      ref.read(vnPayGatewayProvider)!.pending();
  void _refresh() {
    setState(() => payments = _load());
  }

  Future<void> _cancel(VnPayPending payment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hủy giao dịch đang chờ?'),
        content: const Text(
          'Chỉ hủy nếu bạn không còn thanh toán trên VNPay. Nếu VNPay báo thành công sau khi hủy, giao dịch cần được đối soát thủ công.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hủy giao dịch'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || cancelling) return;
    setState(() => cancelling = true);
    try {
      final result = await ref.read(vnPayGatewayProvider)!.cancel(payment.id);
      if (!mounted) return;
      final message = switch (result.status) {
        'expired' => 'Đã hủy giao dịch và giải phóng chỗ giữ.',
        'paid' => 'Giao dịch đã được xác nhận thanh toán; không thể hủy.',
        'needs_review' => 'Giao dịch cần được đối soát thủ công.',
        _ => 'Giao dịch đã thay đổi. Danh sách đã được cập nhật.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      _refresh();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Chưa hủy được giao dịch. Kiểm tra kết nối và thử lại.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Giao dịch VNPay đang chờ'),
      actions: [
        IconButton(
          onPressed: cancelling ? null : _refresh,
          tooltip: 'Làm mới',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: FutureBuilder<List<VnPayPending>>(
      future: payments,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: _refresh,
              child: const Text('Không tải được giao dịch. Thử lại'),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.requireData;
        if (rows.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Bạn không có giao dịch VNPay đang chờ.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Chọn giao dịch không còn thanh toán để hủy và giải phóng chỗ giữ. Giao dịch chờ cũng tự hết hạn sau 15 phút.',
            ),
            const SizedBox(height: 12),
            for (final item in rows)
              _PendingCard(
                payment: item,
                cancelling: cancelling,
                onCancel: () => _cancel(item),
              ),
          ],
        );
      },
    ),
  );
}

class _PendingCard extends ConsumerWidget {
  const _PendingCard({
    required this.payment,
    required this.cancelling,
    required this.onCancel,
  });
  final VnPayPending payment;
  final bool cancelling;
  final VoidCallback onCancel;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final title =
        ref.watch(eventByIdProvider(payment.eventId)).value?.title ??
        'Sự kiện ${payment.eventId}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            Text('${payment.quantity} vé · ${formatVnd(payment.amountVnd)}'),
            Text('Tạo lúc ${formatEventDateTime(payment.createdAt)}'),
            SelectableText('Mã: ${payment.id}'),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: cancelling ? null : onCancel,
                child: const Text('Hủy giao dịch chờ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
