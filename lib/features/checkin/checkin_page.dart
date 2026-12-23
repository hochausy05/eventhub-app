import 'dart:async';

import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class CheckInPage extends ConsumerStatefulWidget {
  const CheckInPage({super.key});
  @override
  ConsumerState<CheckInPage> createState() => _CheckInPageState();
}

class _CheckInPageState extends ConsumerState<CheckInPage> {
  final _manual = TextEditingController();
  final _camera = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  String? _eventId;
  String? _message;
  bool _busy = false;
  bool _scanning = false;

  @override
  void dispose() {
    _manual.dispose();
    unawaited(_camera.dispose());
    super.dispose();
  }

  Future<void> _submit(String raw) async {
    final eventId = _eventId;
    final gateway = ref.read(checkInGatewayProvider);
    if (_busy || eventId == null || gateway == null) return;
    final qr = raw.trim();
    if (qr.isEmpty) {
      setState(() => _message = 'Vui lòng quét hoặc nhập mã QR.');
      return;
    }
    final wasScanning = _scanning;
    setState(() {
      _busy = true;
      _scanning = false;
      _message = null;
    });
    try {
      if (wasScanning) await _camera.stop();
      final result = await gateway.checkIn(eventId: eventId, qr: qr);
      if (!mounted) return;
      final time = result.checkedInAt;
      final stamp = time == null
          ? ''
          : ' · ${TimeOfDay.fromDateTime(time).format(context)} ${time.day.toString().padLeft(2, '0')}/${time.month.toString().padLeft(2, '0')}/${time.year}';
      setState(
        () => _message = switch (result.status) {
          'checked_in' => 'Check-in mô phỏng thành công$stamp',
          'already_checked_in' => 'Vé đã được check-in trước đó$stamp',
          _ => 'Mã QR không hợp lệ hoặc không thuộc sự kiện này.',
        },
      );
      _manual.clear();
      ref.invalidate(checkInRecordsProvider);
    } on CheckInException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Không thể check-in. Kiểm tra kết nối và thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    final events = ref.watch(
      account?.isAdmin == true ? allEventsProvider : organizerEventsProvider,
    );
    final records = ref.watch(checkInRecordsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Check-in mô phỏng'),
        leading: BackButton(
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(account?.isAdmin == true ? '/admin' : '/organizer'),
        ),
      ),
      body: SafeArea(
        child: events.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Không tải được sự kiện.'),
                TextButton(
                  onPressed: () {
                    ref.invalidate(allEventsProvider);
                    ref.invalidate(organizerEventsProvider);
                  },
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
          data: (items) {
            final published = items
                .where(
                  (event) =>
                      event.status == EventStatus.published ||
                      event.status == EventStatus.stopped ||
                      event.status == EventStatus.hidden,
                )
                .toList();
            final selected = published.any((event) => event.id == _eventId)
                ? _eventId
                : null;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const Text('Chọn sự kiện, sau đó quét mã QR vé.'),
                    const SizedBox(height: 18),
                    DropdownButtonFormField<String>(
                      key: ValueKey('checkin-event-${published.length}'),
                      initialValue: selected,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Sự kiện'),
                      items: [
                        for (final event in published)
                          DropdownMenuItem(
                            value: event.id,
                            child: Text(
                              event.title,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _busy
                          ? null
                          : (id) {
                              setState(() {
                                _eventId = id;
                                _message = null;
                                _scanning = false;
                              });
                              unawaited(_camera.stop());
                            },
                    ),
                    if (published.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: Text(
                          'Không có sự kiện đã xuất bản để check-in.',
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (selected != null)
                      records.when(
                        loading: () => const Text('Đang tải số lượt check-in…'),
                        error: (_, _) => Row(
                          children: [
                            const Expanded(
                              child: Text('Không tải được số lượt check-in.'),
                            ),
                            TextButton(
                              onPressed: () =>
                                  ref.invalidate(checkInRecordsProvider),
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                        data: (rows) => Text(
                          'Đã check-in: ${rows.where((row) => row.eventId == selected).length} vé',
                        ),
                      ),
                    const SizedBox(height: 18),
                    if (_scanning) ...[
                      SizedBox(
                        height: 300,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: MobileScanner(
                            controller: _camera,
                            onDetect: (capture) {
                              for (final code in capture.barcodes) {
                                final value = code.rawValue;
                                if (value != null && value.isNotEmpty) {
                                  unawaited(_submit(value));
                                  break;
                                }
                              }
                            },
                            errorBuilder: (context, error) => const Center(
                              child: Text(
                                'Không mở được camera. Kiểm tra quyền camera hoặc nhập mã QR.',
                              ),
                            ),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => _scanning = false);
                          unawaited(_camera.stop());
                        },
                        child: const Text('Đóng camera'),
                      ),
                    ] else
                      FilledButton.icon(
                        onPressed: selected == null || _busy
                            ? null
                            : () => setState(() {
                                _message = null;
                                _scanning = true;
                              }),
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Quét QR bằng camera'),
                      ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _manual,
                      obscureText: true,
                      enabled: selected != null && !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Nhập mã QR',
                        helperText: 'Dùng khi camera không khả dụng.',
                      ),
                      onSubmitted: _submit,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: selected == null || _busy
                          ? null
                          : () => _submit(_manual.text),
                      child: Text(_busy ? 'Đang kiểm tra…' : 'Kiểm tra mã'),
                    ),
                    if (_message != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 20),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _message!,
                            key: const ValueKey('checkin-result'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
