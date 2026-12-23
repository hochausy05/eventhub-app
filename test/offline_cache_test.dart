import 'dart:async';

import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/offline/cached_repositories.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/domain/repositories/booking_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MemoryBackend implements CacheBackend {
  final values = <String, String>{};
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<Map<String, String>> readAll() async => Map.of(values);
  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _Events implements EventRepository {
  Object? error;
  final events = <Event>[sampleEvents.first];
  Future<T> _result<T>(T value) async {
    if (error case final e?) throw e;
    return value;
  }

  @override
  Future<List<Event>> getAllEvents() => _result(events);
  @override
  Future<List<Event>> getPublishedEvents() => _result(events);
  @override
  Future<Event?> getEventById(String id) =>
      _result(events.where((e) => e.id == id).firstOrNull);
  @override
  Future<void> createEvent(Event event) async {}
  @override
  Future<void> updateEvent(Event event) async {}
}

class _Bookings implements BookingRepository {
  Object? error;
  final ticket = Ticket(
    id: 't1',
    bookingId: 'b1',
    eventId: sampleEvents.first.id,
    ticketTypeId: sampleEvents.first.ticketTypes.first.id,
    qrPayload: 'demo-qr',
    payment: TicketPayment.paid,
    createdAt: DateTime.utc(2026),
  );
  Future<T> _result<T>(T value) async {
    if (error case final e?) throw e;
    return value;
  }

  @override
  Future<List<Ticket>> getMyTickets() => _result([ticket]);
  @override
  Future<List<Ticket>> getTicketsForBooking(String bookingId) =>
      _result([ticket]);
  @override
  Future<Ticket?> getTicketById(String id) => _result(ticket);
  @override
  Future<List<Booking>> getBookings() => _result([]);
  @override
  Future<Booking> createBooking({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    String? requestId,
  }) async => throw TimeoutException('offline');
}

class _CheckIn implements CheckInGateway {
  Object? error;
  @override
  Future<CheckInResult> checkIn({
    required String eventId,
    required String qr,
  }) async => throw TimeoutException('offline');
  @override
  Future<List<CheckInRecord>> records() async {
    if (error case final e?) throw e;
    return [
      CheckInRecord(
        ticketId: 't1',
        eventId: 'e1',
        checkedInAt: DateTime.utc(2026),
      ),
    ];
  }
}

void main() {
  test(
    'account cache is isolated, bounded by age and cleared per user',
    () async {
      final backend = _MemoryBackend();
      var now = DateTime.utc(2026, 1, 1);
      final a = UserCache('a', backend, now: () => now);
      final b = UserCache('b', backend, now: () => now);
      await a.write('tickets', ['private-a']);
      await b.write('tickets', ['private-b']);
      expect((await a.read('tickets'))!.value, ['private-a']);
      expect((await b.read('tickets'))!.value, ['private-b']);
      await a.clear();
      expect(await a.read('tickets'), isNull);
      expect((await b.read('tickets'))!.value, ['private-b']);
      now = now.add(const Duration(days: 8));
      expect(await b.read('tickets'), isNull);
    },
  );
  test(
    'events fall back only on network failures, never on permission errors',
    () async {
      final remote = _Events();
      final cache = UserCache('a', _MemoryBackend());
      final repo = CachedEvents(remote, cache);
      final online = await repo.getPublishedEvents();
      remote.error = TimeoutException('offline');
      final offline = await repo.getPublishedEvents();
      expect(offline.single.id, online.single.id);
      expect(cache.status.value.usingCache, isTrue);
      expect(
        (await repo.getEventById(online.single.id))!.title,
        online.single.title,
      );
      remote.error = const PostgrestException(message: 'denied', code: '42501');
      await expectLater(
        repo.getPublishedEvents(),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        repo.getEventById(online.single.id),
        throwsA(isA<PostgrestException>()),
      );
    },
  );
  test('tickets and checkins use snapshots; booking and checkin never fake success offline', () async {
    final cache = UserCache('a', _MemoryBackend());
    final remote = _Bookings();
    final repo = CachedBookings(remote, cache);
    final checkinRemote = _CheckIn();
    final checkins = CachedCheckInGateway(checkinRemote, cache);
    await repo.getMyTickets();
    await checkins.records();
    remote.error = TimeoutException('offline');
    checkinRemote.error = TimeoutException('offline');
    final offlineTicket = (await repo.getMyTickets()).single;
    expect(offlineTicket.qrPayload, 'demo-qr');
    expect(offlineTicket.payment, TicketPayment.paid);
    expect((await repo.getTicketById('t1'))!.bookingId, 'b1');
    expect((await checkins.records()).single.ticketId, 't1');
    await expectLater(
      repo.createBooking(
        eventId: 'e',
        ticketTypeId: 't',
        quantity: 1,
        unitPriceVnd: 0,
      ),
      throwsA(isA<TimeoutException>()),
    );
    await expectLater(
      checkins.checkIn(eventId: 'e', qr: 'q'),
      throwsA(isA<TimeoutException>()),
    );
  });
  test('an older response cannot overwrite a newer cached snapshot', () async {
    final cache = UserCache('a', _MemoryBackend());
    final old = Completer<String>();
    final newer = Completer<String>();
    Future<String> read(Future<String> future) => cache.readThrough(
      name: 'data',
      fetch: () => future,
      encode: (v) => v,
      decode: (v) => v as String,
    );
    final first = read(old.future);
    final second = read(newer.future);
    newer.complete('new');
    expect(await second, 'new');
    old.complete('old');
    expect(await first, 'old');
    expect((await cache.read('data'))!.value, 'new');
  });
  test(
    'older offline ticket snapshots do not claim a payment status',
    () async {
      final cache = UserCache('a', _MemoryBackend());
      await cache.write('tickets', [
        {
          'id': 't1',
          'booking_id': 'b1',
          'event_id': 'e1',
          'ticket_type_id': 'type1',
          'qr_payload': 'qr',
          'created_at': '2026-12-01T00:00:00Z',
        },
      ]);
      final remote = _Bookings()..error = TimeoutException('offline');
      final tickets = await CachedBookings(remote, cache).getMyTickets();
      expect(tickets.single.payment, TicketPayment.unknown);
    },
  );
}
