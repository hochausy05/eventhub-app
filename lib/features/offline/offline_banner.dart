import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/features/offline/pending_edits.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/sync/refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  Future<void> _showPending(
    BuildContext context,
    WidgetRef ref,
    PendingEdits pending,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thay đổi chờ đồng bộ'),
        content: SizedBox(
          width: 480,
          child: ValueListenableBuilder<List<PendingEdit>>(
            valueListenable: pending.items,
            builder: (context, items, _) => items.isEmpty
                ? const Text('Không còn thay đổi đang chờ.')
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final item in items) ...[
                          Text(
                            item.event.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(item.problem ?? 'Bản nháp đang chờ kết nối.'),
                          if (item.problem != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Mô tả lưu trên thiết bị: ${item.event.summary}',
                            ),
                          ],
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () async {
                                final confirmed = await showDialog<bool>(
                                  context: dialogContext,
                                  builder: (context) => AlertDialog(
                                    title: const Text(
                                      'Bỏ bản chỉnh sửa trên thiết bị?',
                                    ),
                                    content: const Text(
                                      'Thay đổi này sẽ không được gửi lên máy chủ.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(context, false),
                                        child: const Text('Giữ lại'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: const Text('Bỏ thay đổi'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirmed != true) return;
                                await pending.discard(item.event.id);
                                if (dialogContext.mounted) refreshData(ref);
                              },
                              child: const Text('Bỏ thay đổi'),
                            ),
                          ),
                          const Divider(),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cache = ref.watch(offlineCacheProvider);
    final pending = ref.watch(pendingEditsProvider);
    if (cache == null) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: Listenable.merge([
        cache.status,
        if (pending != null) pending.items,
      ]),
      builder: (context, _) {
        final state = cache.status.value;
        final edits = pending?.items.value ?? const <PendingEdit>[];
        if (!state.usingCache && edits.isEmpty) return const SizedBox.shrink();
        final time = state.cachedAt?.toLocal();
        final stamp = time == null
            ? ''
            : ' · Lưu lúc ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')} ${time.day}/${time.month}/${time.year}';
        final conflicts = edits.where((item) => item.problem != null).length;
        final text = state.usingCache
            ? 'Đang xem dữ liệu đã lưu$stamp. Đặt vé và xuất bản cần kết nối.'
            : '${edits.length} bản chỉnh sửa chờ đồng bộ${conflicts > 0 ? ' · $conflicts cần xử lý' : ''}.';
        return Material(
          color: const Color(0xFFFFF7E6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_outlined, color: AppColors.warning),
                const SizedBox(width: 10),
                Expanded(child: Text(text)),
                if (edits.isNotEmpty && pending != null)
                  TextButton(
                    onPressed: () => _showPending(context, ref, pending),
                    child: const Text('Chi tiết'),
                  )
                else
                  TextButton(
                    onPressed: () => refreshData(ref),
                    child: const Text('Thử lại'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
