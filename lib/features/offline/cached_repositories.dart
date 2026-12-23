import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/offline/pending_edits.dart';
import 'package:eventhub_app/features/offline/network_failure.dart';
import 'package:eventhub_app/features/sync/event_codec.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/domain/repositories/booking_repository.dart';

Map<String, dynamic> _eventToCache(Event event) {
  final row = encodeEvent(event);
  final types = row['ticket_types'] as List;
  row['ticket_types'] = [
    for (var i = 0; i < types.length; i++)
      {
        ...Map<String, dynamic>.from(types[i] as Map),
        'reserved': event.ticketTypes[i].reserved,
      },
  ];
  return row;
}

List<Event> _decodeEvents(dynamic rows) => (rows as List)
    .map((row) => decodeEvent(Map<String, dynamic>.from(row as Map)))
    .toList(growable: false);

class CachedEvents implements EventRepository, EventLifecycleRepository {
  CachedEvents(this.remote, this.cache) : pending = PendingEdits(cache, remote);
  final EventRepository remote;
  final UserCache cache;
  final PendingEdits pending;

  Future<List<Event>> _list(
    String name,
    Future<List<Event>> Function() fetch,
  ) => cache.readThrough(
    name: name,
    fetch: fetch,
    encode: (events) => events.map(_eventToCache).toList(),
    decode: _decodeEvents,
  );
  @override
  Future<List<Event>> getAllEvents() async {
    final events = await _list('events.all', remote.getAllEvents);
    await pending.load();
    final pendingById = {
      for (final item in pending.items.value)
        if (item.problem == null) item.event.id: item.event,
    };
    return events
        .map((event) => pendingById[event.id] ?? event)
        .toList(growable: false);
  }

  @override
  Future<List<Event>> getPublishedEvents() =>
      _list('events.published', remote.getPublishedEvents);
  @override
  Future<Event?> getEventById(String id) async {
    try {
      final result = await cache.readThrough<Event?>(
        name: 'event.$id',
        fetch: () => remote.getEventById(id),
        encode: (event) => event == null ? null : _eventToCache(event),
        decode: (value) => value == null
            ? null
            : decodeEvent(Map<String, dynamic>.from(value as Map)),
      );
      if (result == null) return null;
      await pending.load();
      return pending.items.value
              .where((item) => item.event.id == id && item.problem == null)
              .firstOrNull
              ?.event ??
          result;
    } catch (error) {
      // A previously fetched catalogue is also a complete source for its rows.
      if (!isNetworkFailure(error)) rethrow;
      for (final key in ['events.published', 'events.all']) {
        final saved = await cache.read(key);
        if (saved == null) continue;
        for (final event in _decodeEvents(saved.value)) {
          if (event.id == id) {
            cache.status.value = OfflineState(
              usingCache: true,
              cachedAt: saved.savedAt,
            );
            await pending.load();
            return pending.items.value
                    .where(
                      (item) => item.event.id == id && item.problem == null,
                    )
                    .firstOrNull
                    ?.event ??
                event;
          }
        }
      }
      rethrow;
    }
  }

  @override
  Future<void> changeLifecycle(Event original, EventStatus status) async {
    final source = remote;
    if (source is! EventLifecycleRepository) {
      throw StateError('Lifecycle unavailable');
    }
    await (source as EventLifecycleRepository).changeLifecycle(
      original,
      status,
    );
  }

  @override
  Future<void> createEvent(Event event) => remote.createEvent(event);
  @override
  Future<void> updateEvent(Event event) async {
    await pending.load();
    if (pending.items.value.any((item) => item.event.id == event.id)) {
      await pending.enqueue(event);
      throw const OfflinePendingException();
    }
    try {
      await remote.updateEvent(event).timeout(const Duration(seconds: 12));
    } catch (error) {
      if (!isNetworkFailure(error)) rethrow;
      await pending.enqueue(event);
      throw const OfflinePendingException();
    }
  }
}

Map<String, dynamic> _bookingToCache(Booking b) => {
  'id': b.id,
  'event_id': b.eventId,
  'ticket_type_id': b.ticketTypeId,
  'quantity': b.quantity,
  'unit_price_vnd': b.unitPriceVnd,
  'total_vnd': b.totalVnd,
  'created_at': b.createdAt.toUtc().toIso8601String(),
};
Booking _bookingFromCache(dynamic value) {
  final row = Map<String, dynamic>.from(value as Map);
  return Booking(
    id: row['id'],
    eventId: row['event_id'],
    ticketTypeId: row['ticket_type_id'],
    quantity: row['quantity'],
    unitPriceVnd: row['unit_price_vnd'],
    totalVnd: row['total_vnd'],
    createdAt: DateTime.parse(row['created_at']).toLocal(),
  );
}

Map<String, dynamic> _ticketToCache(Ticket t) => {
  'id': t.id,
  'booking_id': t.bookingId,
  'event_id': t.eventId,
  'ticket_type_id': t.ticketTypeId,
  'qr_payload': t.qrPayload,
  'payment': t.payment.name,
  'created_at': t.createdAt.toUtc().toIso8601String(),
};
Ticket _ticketFromCache(dynamic value) {
  final row = Map<String, dynamic>.from(value as Map);
  return Ticket(
    id: row['id'],
    bookingId: row['booking_id'],
    eventId: row['event_id'],
    ticketTypeId: row['ticket_type_id'],
    qrPayload: row['qr_payload'],
    createdAt: DateTime.parse(row['created_at']).toLocal(),
    payment:
        TicketPayment.values
            .where((item) => item.name == row['payment'])
            .firstOrNull ??
        TicketPayment.unknown,
  );
}

class CachedBookings implements BookingRepository {
  const CachedBookings(this.remote, this.cache);
  final BookingRepository remote;
  final UserCache cache;
  @override
  Future<Booking> createBooking({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    String? requestId,
  }) => remote.createBooking(
    eventId: eventId,
    ticketTypeId: ticketTypeId,
    quantity: quantity,
    unitPriceVnd: unitPriceVnd,
    requestId: requestId,
  );
  @override
  Future<List<Booking>> getBookings() => cache.readThrough(
    name: 'bookings',
    fetch: remote.getBookings,
    encode: (rows) => rows.map(_bookingToCache).toList(),
    decode: (value) =>
        (value as List).map(_bookingFromCache).toList(growable: false),
  );
  @override
  Future<List<Ticket>> getMyTickets() => cache.readThrough(
    name: 'tickets',
    fetch: remote.getMyTickets,
    encode: (rows) => rows.map(_ticketToCache).toList(),
    decode: (value) =>
        (value as List).map(_ticketFromCache).toList(growable: false),
  );
  @override
  Future<List<Ticket>> getTicketsForBooking(String bookingId) async {
    final tickets = await getMyTickets();
    return tickets
        .where((ticket) => ticket.bookingId == bookingId)
        .toList(growable: false);
  }

  @override
  Future<Ticket?> getTicketById(String id) async {
    final tickets = await getMyTickets();
    return tickets.where((ticket) => ticket.id == id).firstOrNull;
  }
}

class CachedCheckInGateway implements CheckInGateway {
  const CachedCheckInGateway(this.remote, this.cache);
  final CheckInGateway remote;
  final UserCache cache;
  @override
  Future<CheckInResult> checkIn({
    required String eventId,
    required String qr,
  }) => remote.checkIn(eventId: eventId, qr: qr);
  @override
  Future<List<CheckInRecord>> records() => cache.readThrough(
    name: 'checkins',
    fetch: remote.records,
    encode: (rows) => rows
        .map(
          (r) => {
            'ticket_id': r.ticketId,
            'event_id': r.eventId,
            'checked_in_at': r.checkedInAt.toUtc().toIso8601String(),
          },
        )
        .toList(),
    decode: (value) => (value as List)
        .map(
          (r) => CheckInRecord(
            ticketId: r['ticket_id'],
            eventId: r['event_id'],
            checkedInAt: DateTime.parse(r['checked_in_at']).toLocal(),
          ),
        )
        .toList(growable: false),
  );
}
