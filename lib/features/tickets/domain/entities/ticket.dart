enum TicketStatus { valid }

/// How the booking was confirmed; unknown covers old offline snapshots.
enum TicketPayment { simulated, paid, unknown }

String ticketPaymentLabel(TicketPayment payment) => switch (payment) {
  TicketPayment.simulated => 'Vé mô phỏng',
  TicketPayment.paid => 'Đã thanh toán',
  TicketPayment.unknown => 'Chưa xác định thanh toán',
};

class Ticket {
  const Ticket({
    required this.id,
    required this.bookingId,
    required this.eventId,
    required this.ticketTypeId,
    required this.qrPayload,
    required this.createdAt,
    this.status = TicketStatus.valid,
    this.payment = TicketPayment.unknown,
  });

  final String id;
  final String bookingId;
  final String eventId;
  final String ticketTypeId;
  final String qrPayload;
  final DateTime createdAt;
  final TicketStatus status;
  final TicketPayment payment;
}
