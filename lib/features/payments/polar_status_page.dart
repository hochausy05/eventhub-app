import 'package:eventhub_app/features/payments/polar_pending_page.dart';

import 'dart:async';

import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

class PolarStatusPage extends ConsumerStatefulWidget {
  const PolarStatusPage({required this.intent, super.key});
  final PolarIntent intent;
  @override
  ConsumerState<PolarStatusPage> createState() => _PolarStatusPageState();
}

class _PolarStatusPageState extends ConsumerState<PolarStatusPage>
    with WidgetsBindingObserver {
  Timer? timer;
  PolarState? payment;
  bool checking = false;
  String? error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    timer = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _check() async {
    final gateway = ref.read(polarGatewayProvider);
    if (checking || gateway == null) return;
    checking = true;
    try {
      final next = await gateway.status(widget.intent.id);
      if (!mounted) return;
      setState(() {
        payment = next;
        error = null;
      });
      if (next.status != 'pending') {
        timer?.cancel();
        if (next.status == 'paid') {
          ref.invalidate(bookingsProvider);
          ref.invalidate(myTicketsProvider);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              error = 'Chưa kiểm tra được trạng thái. Hãy thử lại khi có mạng.',
        );
      }
    } finally {
      checking = false;
    }
  }

  Future<void> _open() async {
    try {
      final ok = await launchUrl(
        widget.intent.paymentUrl,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!ok && mounted) {
        setState(
          () => error = 'Không mở được Polar. Kiểm tra trình duyệt và thử lại.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Không mở được Polar. Kiểm tra trình duyệt và thử lại.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = payment?.status ?? 'pending';
    final (icon, title, description) = switch (state) {
      'paid' => (
        Icons.check_circle_outline,
        'Thanh toán Sandbox thành công',
        'Máy chủ đã xác nhận thanh toán và tạo vé. Bạn có thể xem vé trong ví.',
      ),
      'failed' => (
        Icons.cancel_outlined,
        'Thanh toán chưa thành công',
        'Polar báo giao dịch không thành công. Bạn có thể quay lại và thử đặt lại.',
      ),
      'expired' => (
        Icons.timer_off_outlined,
        'Giao dịch hết hạn hoặc đã hủy',
        'Chỗ giữ tạm đã được giải phóng. Không thanh toán ở trang Polar cũ; nếu đã thanh toán sau khi hết hạn, hãy liên hệ quản trị viên để đối soát.',
      ),
      'needs_review' => (
        Icons.warning_amber_outlined,
        'Cần kiểm tra giao dịch',
        'Thông báo thanh toán đến sau khi giữ chỗ hết hạn. Liên hệ quản trị viên để đối soát Sandbox.',
      ),
      _ => (
        Icons.hourglass_top,
        'Đang chờ xác nhận',
        'Mở Polar Sandbox để thanh toán thử, sau đó quay lại đây. Chỉ khi máy chủ xác nhận, vé mới được tạo.',
      ),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Polar Sandbox')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(description, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  const Text(
                    'Đây là môi trường thử nghiệm, không thu tiền thật.',
                    textAlign: TextAlign.center,
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 20),
                  if (state == 'pending')
                    FilledButton.icon(
                      onPressed: _open,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Mở Polar Sandbox'),
                    ),
                  if (state == 'pending')
                    TextButton(
                      onPressed: checking ? null : _check,
                      child: const Text('Kiểm tra trạng thái'),
                    ),
                  if (state == 'pending')
                    TextButton(
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const PolarPendingPage(),
                          ),
                        );
                        if (mounted) _check();
                      },
                      child: const Text('Quản lý giao dịch đang chờ'),
                    ),
                  if (state == 'paid')
                    FilledButton(
                      onPressed: () => context.go('/tickets'),
                      child: const Text('Xem vé của tôi'),
                    ),
                  if (state != 'pending' && state != 'paid')
                    TextButton(
                      onPressed: () => context.go('/discovery'),
                      child: const Text('Về khám phá'),
                    ),
                  const SizedBox(height: 12),
                  SelectableText(
                    'Mã giao dịch: ${widget.intent.id}',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
