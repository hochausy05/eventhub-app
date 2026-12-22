import 'dart:async';
import 'dart:convert';

import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/offline/network_failure.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:eventhub_app/features/sync/event_codec.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final pendingEditsProvider = Provider<PendingEdits?>((ref) => null);

class PendingEdit {
  const PendingEdit({required this.event, this.problem});
  final Event event;
  final String? problem;
}

class OfflinePendingException extends EventManagementException {
  const OfflinePendingException()
    : super(
        'Đã lưu bản nháp trên thiết bị. Thay đổi sẽ tự đồng bộ khi có mạng.',
      );
}

/// Durable, per-user draft edits. Never automatically overwrites a newer version.
class PendingEdits {
  PendingEdits(this.cache, this.remote);
  final UserCache cache;
  final EventRepository remote;
  final items = ValueNotifier<List<PendingEdit>>(const []);
  Future<void> _tail = Future.value();
  bool _loaded = false;

  Future<T> _locked<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stack) {
        completer.completeError(error, stack);
      }
    });
    return completer.future;
  }

  Future<void> _load() async {
    if (_loaded) return;
    final saved = await cache.read('pending.edits', allowExpired: true);
    if (saved != null) {
      final raw = saved.value as List;
      items.value = raw
          .map(
            (row) => PendingEdit(
              event: decodeEvent(
                Map<String, dynamic>.from(row['event'] as Map),
              ),
              problem: row['problem'] as String?,
            ),
          )
          .toList(growable: false);
    }
    _loaded = true;
  }

  Future<void> _persist(List<PendingEdit> next) async {
    await cache.write('pending.edits', [
      for (final item in next)
        {'event': encodeEvent(item.event), 'problem': item.problem},
    ]);
    items.value = List.unmodifiable(next);
  }

  Future<void> load() => _locked(_load);

  Future<void> enqueue(Event event) => _locked(() async {
    await _load();
    if (event.syncVersion == null) {
      throw const EventManagementException(
        'Máy chủ chưa hỗ trợ sửa ngoại tuyến an toàn. Hãy kết nối mạng để lưu.',
      );
    }
    if (event.status != EventStatus.draft) {
      throw const EventManagementException(
        'Chỉ bản nháp được lưu chờ đồng bộ. Xuất bản và sửa sự kiện công khai cần kết nối mạng.',
      );
    }
    final prior = items.value
        .where((item) => item.event.id == event.id)
        .firstOrNull;
    if (prior?.problem != null) {
      throw const EventManagementException(
        'Bản chỉnh sửa đang xung đột. Hãy xử lý trong mục đồng bộ trước.',
      );
    }
    final next = items.value
        .where((item) => item.event.id != event.id)
        .toList();
    next.add(PendingEdit(event: event));
    await _persist(next);
  });

  Future<void> discard(String id) => _locked(() async {
    await _load();
    await _persist(items.value.where((item) => item.event.id != id).toList());
  });

  bool _matches(Event a, Event b) {
    final first = encodeEvent(a)..remove('sync_version');
    final second = encodeEvent(b)..remove('sync_version');
    return jsonEncode(first) == jsonEncode(second);
  }

  /// Returns true if at least one queued edit was accepted by the server.
  Future<bool> sync() => _locked(() async {
    await _load();
    if (items.value.isEmpty) return false;
    var changed = false;
    final next = <PendingEdit>[];
    var offline = false;
    for (final item in items.value) {
      if (item.problem != null || offline) {
        next.add(item);
        continue;
      }
      try {
        await remote
            .updateEvent(item.event)
            .timeout(const Duration(seconds: 12));
        changed = true;
      } on EventConflictException {
        try {
          final server = await remote
              .getEventById(item.event.id)
              .timeout(const Duration(seconds: 12));
          // A response may have been lost after the server committed the same edit.
          if (server != null && _matches(item.event, server)) {
            changed = true;
            continue;
          }
          next.add(
            PendingEdit(
              event: item.event,
              problem: 'Sự kiện đã thay đổi trên máy chủ. Bản chỉnh sửa cục bộ được giữ lại.',
            ),
          );
        } catch (error) {
          if (isNetworkFailure(error)) {
            offline = true;
            next.add(item);
          } else {
            next.add(
              PendingEdit(
                event: item.event,
                problem:
                    'Không thể kiểm tra xung đột; bản chỉnh sửa được giữ lại.',
              ),
            );
          }
        }
      } on EventManagementException catch (error) {
        next.add(PendingEdit(event: item.event, problem: error.message));
      } catch (error) {
        if (isNetworkFailure(error)) {
          offline = true;
          next.add(item);
        } else {
          next.add(
            PendingEdit(
              event: item.event,
              problem: 'Không thể đồng bộ; bản chỉnh sửa được giữ lại.',
            ),
          );
        }
      }
    }
    await _persist(next);
    return changed;
  });
}
