import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/repositories/event_repository.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:eventhub_app/features/sync/event_codec.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';
import 'package:eventhub_app/features/tickets/domain/repositories/booking_repository.dart';
import 'package:eventhub_app/features/tickets/domain/services/booking_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

// Request a stable order and page through the Data API's row limit.
Future<List<T>> _rows<T>(
  PostgrestFilterBuilder<PostgrestList> query,
  T Function(RowData) decode, {
  bool latestFirst = false,
}) async {
  const size = 500;
  final result = <T>[];
  final ordered = latestFirst
      ? query.order('created_at', ascending: false).order('id')
      : query.order('id');
  for (var offset = 0; ; offset += size) {
    final page = await ordered.range(offset, offset + size - 1);
    result.addAll(page.map(decode));
    if (page.length < size) return result;
  }
}

class CloudEvents implements EventRepository, EventLifecycleRepository {
  CloudEvents(this.client);
  final SupabaseClient client;

  PostgrestFilterBuilder<PostgrestList> get _events =>
      client.from('eh_events').select('*,ticket_types:eh_ticket_types(*)');

  @override
  Future<List<Event>> getAllEvents() => _rows(_events, decodeEvent);

  @override
  Future<List<Event>> getPublishedEvents() =>
      _rows(_events.inFilter('status', ['published', 'stopped']), decodeEvent);

  @override
  Future<Event?> getEventById(String id) async {
    final event = await _events.eq('id', id).maybeSingle();
    return event == null ? null : decodeEvent(event);
  }

  @override
  Future<void> changeLifecycle(Event original, EventStatus status) async {
    try {
      await client.rpc(
        'eh_change_event_lifecycle',
        params: {
          'p_event': original.id,
          'p_status': status.name,
          'p_expected_version': original.syncVersion,
        },
      );
    } on PostgrestException catch (error) {
      if (error.message == 'event_conflict') {
        throw const EventConflictException();
      }
      throw EventManagementException(switch (error.message) {
        'not_allowed' => 'Bạn không có quyền thay đổi trạng thái sự kiện.',
        'event_started' => 'Không thể mở bán khi sự kiện đã bắt đầu.',
        'invalid_transition' =>
          'Trạng thái đã thay đổi. Hãy tải lại và thử lại.',
        _ => 'Chưa thay đổi được trạng thái. Kiểm tra kết nối và thử lại.',
      });
    }
  }

  @override
  Future<void> createEvent(Event event) => _save(event, true);

  @override
  Future<void> updateEvent(Event event) => _save(event, false);

  Future<void> _save(Event event, bool create) async {
    try {
      await client.rpc(
        !create && event.syncVersion != null
            ? 'eh_save_event_checked'
            : 'eh_save_event',
        params: !create && event.syncVersion != null
            ? {'e': encodeEvent(event), 'expected_version': event.syncVersion}
            : {'e': encodeEvent(event), 'is_new': create},
      );
    } on PostgrestException catch (error) {
      if (error.message == 'event_conflict') {
        throw const EventConflictException();
      }
      throw EventManagementException(switch (error.message) {
        'not_allowed' => 'Bạn không có quyền lưu sự kiện này.',
        'event_started' => 'Thời gian bắt đầu đã qua. Hãy chọn thời gian mới.',
        _ => 'Chưa lưu được sự kiện. Kiểm tra thông tin và thử lại.',
      });
    }
  }
}

class CloudBookings implements BookingRepository {
  CloudBookings(this.client);
  final SupabaseClient client;

  @override
  Future<Booking> createBooking({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    String? requestId,
  }) async {
    try {
      final receipt = await client.rpc(
        'eh_book_event',
        params: {
          'p_event': eventId,
          'p_type': ticketTypeId,
          'p_quantity': quantity,
          'p_price': unitPriceVnd,
          'p_request': requestId ?? const Uuid().v4(),
        },
      );
      return _booking(receipt as RowData);
    } on PostgrestException catch (error) {
      throw BookingException(switch (error.message) {
        'sold_out' => 'Số vé còn lại không đủ.',
        'ticket_changed' => 'Giá vé đã thay đổi. Hãy chọn lại vé.',
        'event_closed' => 'Sự kiện đã qua hoặc hiện không mở đặt vé.',
        'invalid_booking' => 'Số lượng vé phải từ 1 đến 4.',
        _ => 'Chưa xác nhận được đơn. Kiểm tra Vé của tôi trước khi đặt lại.',
      });
    }
  }

  // RLS scopes orders to the buyer or authorized staff. QR data stays buyer-only.
  @override
  Future<List<Booking>> getBookings() => _rows(
    client
        .from('eh_bookings')
        .select(
          'id,event_id,ticket_type_id,quantity,unit_price_vnd,total_vnd,created_at',
        ),
    _booking,
    latestFirst: true,
  );

  // Related payment rows are scoped to the ticket buyer by RLS.
  PostgrestFilterBuilder<PostgrestList> get _tickets => client
      .from('eh_tickets')
      .select(
        '*,eh_bookings(eh_polar_payments(status),eh_vnpay_payments(status))',
      );

  @override
  Future<List<Ticket>> getMyTickets() =>
      _rows(_tickets, _ticket, latestFirst: true);

  @override
  Future<List<Ticket>> getTicketsForBooking(String bookingId) =>
      _rows(_tickets.eq('booking_id', bookingId), _ticket);

  @override
  Future<Ticket?> getTicketById(String id) async {
    final ticket = await _tickets.eq('id', id).maybeSingle();
    return ticket == null ? null : _ticket(ticket);
  }

  static Booking _booking(RowData row) => Booking(
    id: row['id'],
    eventId: row['event_id'],
    ticketTypeId: row['ticket_type_id'],
    quantity: row['quantity'],
    unitPriceVnd: row['unit_price_vnd'],
    totalVnd: row['total_vnd'],
    createdAt: DateTime.parse(row['created_at']).toLocal(),
  );

  static Ticket _ticket(RowData row) => Ticket(
    id: row['id'],
    bookingId: row['booking_id'],
    eventId: row['event_id'],
    ticketTypeId: row['ticket_type_id'],
    qrPayload: row['qr_payload'],
    createdAt: DateTime.parse(row['created_at']).toLocal(),
    payment: _ticketPayment(row),
  );

  static TicketPayment _ticketPayment(RowData row) {
    final booking = row['eh_bookings'];
    if (booking is! Map) return TicketPayment.unknown;
    final polar = booking['eh_polar_payments'];
    final vnPay = booking['eh_vnpay_payments'];
    if (polar is! List || vnPay is! List) return TicketPayment.unknown;
    final payments = [...polar, ...vnPay];
    if (payments.any((item) => item is Map && item['status'] == 'paid')) {
      return TicketPayment.paid;
    }
    return payments.isEmpty ? TicketPayment.simulated : TicketPayment.unknown;
  }
}
