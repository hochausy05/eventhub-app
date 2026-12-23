import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/tickets/domain/entities/booking.dart';

enum SaleStatus {
  open('Đang mở bán'),
  draft('Bản nháp'),
  stopped('Dừng bán vé'),
  hidden('Đã ẩn'),
  started('Đang diễn ra'),
  finished('Đã kết thúc'),
  cancelled('Đã hủy'),
  soldOut('Hết vé');

  const SaleStatus(this.label);
  final String label;
}

class EventSales {
  EventSales(this.event, List<Booking> orders, DateTime now)
    : capacity = event.ticketTypes.fold<int>(0, (n, t) => n + t.capacity),
      sold =
          event.ticketTypes.fold<int>(0, (n, t) => n + t.soldQuantity) +
          orders.fold<int>(0, (n, b) => n + b.quantity),
      revenue =
          event.ticketTypes.fold<int>(
            0,
            (n, t) => n + t.soldQuantity * t.priceVnd,
          ) +
          orders.fold<int>(0, (n, b) => n + b.totalVnd) {
    status = switch (event.status) {
      EventStatus.draft => SaleStatus.draft,
      EventStatus.cancelled => SaleStatus.cancelled,
      EventStatus.hidden => SaleStatus.hidden,
      EventStatus.stopped when !event.endsAt.isAfter(now) =>
        SaleStatus.finished,
      EventStatus.stopped => SaleStatus.stopped,
      _ when !event.endsAt.isAfter(now) => SaleStatus.finished,
      _ when !event.startsAt.isAfter(now) => SaleStatus.started,
      _ when sold >= capacity => SaleStatus.soldOut,
      _ => SaleStatus.open,
    };
  }
  final Event event;
  final int capacity;
  final int sold;
  final int revenue;
  late final SaleStatus status;
  bool get upcoming =>
      status == SaleStatus.open || status == SaleStatus.soldOut;
  double get occupancy => capacity == 0 ? 0 : sold / capacity;
}

class AdminReport {
  AdminReport(List<Event> events, this.orders, this.now) {
    final byEvent = <String, List<Booking>>{};
    for (final order in orders) {
      if (order.status == BookingStatus.confirmed) {
        (byEvent[order.eventId] ??= []).add(order);
      }
    }
    for (final event in events) {
      final row = EventSales(event, byEvent[event.id] ?? const [], now);
      rows.add(row);
      byId[event.id] = row;
      (organizers[event.organizerId] ??= []).add(row);
      byCity.update(event.city, (n) => n + row.sold, ifAbsent: () => row.sold);
    }
    rows.sort((a, b) => a.event.startsAt.compareTo(b.event.startsAt));
  }
  final DateTime now;
  final List<Booking> orders;
  final rows = <EventSales>[];
  final byId = <String, EventSales>{};
  final organizers = <String, List<EventSales>>{};
  final byCity = <String, int>{};
  int get sold => rows.fold(0, (n, row) => n + row.sold);
  int get revenue => rows.fold(0, (n, row) => n + row.revenue);
  int get capacity => rows.fold(0, (n, row) => n + row.capacity);
  int get occupancy => capacity == 0 ? 0 : (100 * sold / capacity).round();
  Iterable<EventSales> get upcoming => rows.where((row) => row.upcoming);
}
