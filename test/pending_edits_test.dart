import 'dart:async';

import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/offline/pending_edits.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Memory implements CacheBackend {
  final data = <String, String>{};
  @override
  Future<void> delete(String key) async {
    data.remove(key);
  }

  @override
  Future<String?> read(String key) async => data[key];
  @override
  Future<Map<String, String>> readAll() async => Map.of(data);
  @override
  Future<void> write(String key, String value) async {
    data[key] = value;
  }
}

Event _draft({
  String title = 'Draft',
  int? version = 1,
  EventStatus status = EventStatus.draft,
}) {
  final e = sampleEvents.first;
  return Event(
    id: e.id,
    organizerId: e.organizerId,
    organizerName: e.organizerName,
    title: title,
    summary: e.summary,
    description: e.description,
    category: e.category,
    venueName: e.venueName,
    address: e.address,
    city: e.city,
    startsAt: e.startsAt,
    endsAt: e.endsAt,
    bannerAssetPath: e.bannerAssetPath,
    isFeatured: e.isFeatured,
    status: status,
    ticketTypes: e.ticketTypes,
    syncVersion: version,
  );
}

class _Remote implements EventRepository {
  Event server = _draft();
  Object? failure;
  bool loseResponse = false;
  int attempts = 0;
  @override
  Future<void> updateEvent(Event e) async {
    attempts++;
    if (failure case final error?) throw error;
    if (server.syncVersion != e.syncVersion) {
      throw const EventConflictException();
    }
    server = _draft(title: e.title, version: e.syncVersion! + 1);
    if (loseResponse) {
      loseResponse = false;
      throw TimeoutException('response lost');
    }
  }

  @override
  Future<Event?> getEventById(String id) async => server;
  @override
  Future<List<Event>> getAllEvents() async => [server];
  @override
  Future<List<Event>> getPublishedEvents() async => [];
  @override
  Future<void> createEvent(Event event) async {}
}

void main() {
  test(
    'persists offline drafts across restart, age expiry and local sign-out',
    () async {
      final storage = _Memory();
      var now = DateTime.utc(2026);
      final cache = UserCache('a', storage, now: () => now);
      final remote = _Remote();
      final queue = PendingEdits(cache, remote);
      await queue.enqueue(_draft(title: 'Local'));
      await cache.clear();
      now = now.add(const Duration(days: 20));
      final restored = PendingEdits(
        UserCache('a', storage, now: () => now),
        remote,
      );
      await restored.load();
      expect(restored.items.value.single.event.title, 'Local');
      final other = PendingEdits(
        UserCache('b', storage, now: () => now),
        remote,
      );
      await other.load();
      expect(other.items.value, isEmpty);
    },
  );
  test(
    'retries offline edits, then removes only after server confirms',
    () async {
      final remote = _Remote()..failure = TimeoutException('offline');
      final queue = PendingEdits(UserCache('a', _Memory()), remote);
      await queue.enqueue(_draft(title: 'Local'));
      expect(await queue.sync(), isFalse);
      expect(queue.items.value.single.problem, isNull);
      remote.failure = null;
      expect(await queue.sync(), isTrue);
      expect(queue.items.value, isEmpty);
      expect(remote.server.title, 'Local');
    },
  );
  test(
    'retains conflict for user review and never overwrites newer data',
    () async {
      final remote = _Remote()..server = _draft(title: 'Server', version: 2);
      final queue = PendingEdits(UserCache('a', _Memory()), remote);
      await queue.enqueue(_draft(title: 'Local'));
      expect(await queue.sync(), isFalse);
      expect(queue.items.value.single.problem, isNotNull);
      expect(remote.server.title, 'Server');
      final attempts = remote.attempts;
      await queue.sync();
      expect(remote.attempts, attempts);
      await queue.discard(remote.server.id);
      expect(queue.items.value, isEmpty);
    },
  );
  test(
    'lost response is resolved without retrying or duplicating the edit',
    () async {
      final remote = _Remote()..loseResponse = true;
      final queue = PendingEdits(UserCache('a', _Memory()), remote);
      await queue.enqueue(_draft(title: 'Local'));
      expect(await queue.sync(), isFalse);
      expect(queue.items.value.length, 1);
      expect(await queue.sync(), isTrue);
      expect(queue.items.value, isEmpty);
      expect(remote.server.syncVersion, 2);
    },
  );
  test('never queues unversioned or published changes', () async {
    final queue = PendingEdits(UserCache('a', _Memory()), _Remote());
    await expectLater(
      queue.enqueue(_draft(version: null)),
      throwsA(isA<EventManagementException>()),
    );
    await expectLater(
      queue.enqueue(_draft(status: EventStatus.published)),
      throwsA(isA<EventManagementException>()),
    );
    expect(queue.items.value, isEmpty);
  });
}
