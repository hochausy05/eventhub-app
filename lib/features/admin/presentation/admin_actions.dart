import 'package:eventhub_app/features/sync/refresh.dart';
import 'package:eventhub_app/features/admin/domain/listing_action.dart';
import 'package:eventhub_app/features/admin/presentation/admin_providers.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:eventhub_app/features/organizer/presentation/pages/organizer_event_form_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

Future<void> editEvent(
  BuildContext context,
  WidgetRef ref, [
  Event? event,
]) async {
  final service = ref.read(adminServiceProvider);
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 820),
        child: EventEditor(
          service: service,
          event: event,
          onSaved: () => Navigator.pop(context, true),
        ),
      ),
    ),
  );
  if (!context.mounted || saved != true) return;
  _notice(context, event == null ? 'Đã tạo sự kiện' : 'Đã cập nhật sự kiện');
  if (event == null) context.go('/admin/events');
}

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

Future<void> changeListing(
  BuildContext context,
  WidgetRef ref,
  Event event,
  ListingAction action,
) async {
  if (action == ListingAction.hide) {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Chuyển về bản nháp?'),
        content: Text(
          '“${event.title}” sẽ ẩn khỏi Khám phá. Các vé đã đặt vẫn được lưu.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ nguyên'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Chuyển về nháp'),
          ),
        ],
      ),
    );
    if (!context.mounted || ok != true) return;
  }
  try {
    await ref
        .read(adminServiceProvider)
        .updateEvent(original: event, edited: action.apply(event));
    if (!context.mounted) return;
    refreshData(ref);
    _notice(context, 'Đã cập nhật sự kiện');
  } on EventManagementException catch (error) {
    if (context.mounted) _notice(context, error.message);
  } catch (_) {
    if (context.mounted) {
      _notice(context, 'Không thể lưu thay đổi. Vui lòng thử lại.');
    }
  }
}

/// Changes the listing without deleting the event, orders, tickets or payments.
Future<void> changeEventLifecycle(
  BuildContext context,
  WidgetRef ref,
  Event event,
  EventStatus target,
) async {
  final (title, details, confirm) = switch (target) {
    EventStatus.stopped when event.status == EventStatus.hidden => (
      'Khôi phục hiển thị?',
      'Sự kiện sẽ hiển thị lại khi còn phù hợp, nhưng vẫn dừng bán vé. Bạn có thể mở bán lại sau.',
      'Khôi phục hiển thị',
    ),
    EventStatus.stopped => (
      'Dừng bán vé?',
      'Sự kiện vẫn hiển thị nhưng không nhận đặt vé mới. Các giao dịch đã bắt đầu vẫn có thể hoàn tất; vé, đơn hàng và doanh thu được giữ lại.',
      'Dừng bán vé',
    ),
    EventStatus.hidden => (
      'Ẩn sự kiện?',
      'Sự kiện sẽ không còn trong danh sách công khai và không nhận đặt vé mới. Vé, đơn hàng và doanh thu vẫn được giữ; giao dịch đang chờ vẫn có thể hoàn tất.',
      'Ẩn sự kiện',
    ),
    EventStatus.published => (
      'Mở bán lại?',
      'Sự kiện sẽ tiếp tục nhận đặt vé nếu chưa đến giờ bắt đầu và còn vé.',
      'Mở bán lại',
    ),
    _ => throw ArgumentError('Unsupported lifecycle transition'),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text('“${event.title}”\n\n$details'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  if (!context.mounted || ok != true) return;
  try {
    final repository = ref.read(eventRepositoryProvider);
    if (repository is! EventLifecycleRepository) {
      throw StateError('Lifecycle unavailable');
    }
    await (repository as EventLifecycleRepository).changeLifecycle(
      event,
      target,
    );
    if (!context.mounted) return;
    refreshData(ref);
    _notice(context, 'Đã cập nhật trạng thái sự kiện');
  } on EventManagementException catch (error) {
    if (context.mounted) _notice(context, error.message);
  } catch (_) {
    if (context.mounted) {
      _notice(
        context,
        'Không thể cập nhật trạng thái. Hãy tải lại và thử lại.',
      );
    }
  }
}
