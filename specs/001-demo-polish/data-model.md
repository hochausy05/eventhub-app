# Existing demo data

- An [event](../../lib/features/discovery/domain/entities/event.dart) has a publication status, a start and end time, and ticket types.
- A [booking](../../lib/features/tickets/domain/entities/booking.dart) links one event and ticket type to a simulated order.
- A [ticket](../../lib/features/tickets/domain/entities/ticket.dart) belongs to a booking and stores a QR preview payload.

This iteration changes presentation and routing. Existing repository schemas and validation rules apply.
