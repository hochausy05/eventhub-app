import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/domain/entities/ticket_type.dart';

typedef RowData = Map<String, dynamic>;

RowData encodeEvent(Event event) => {
  'id': event.id,
  if (event.syncVersion != null) 'sync_version': event.syncVersion,
  'organizer_id': event.organizerId,
  'organizer_name': event.organizerName,
  'title': event.title,
  'summary': event.summary,
  'description': event.description,
  'category': event.category.name,
  'venue_name': event.venueName,
  'address': event.address,
  'city': event.city,
  'starts_at': event.startsAt.toUtc().toIso8601String(),
  'ends_at': event.endsAt.toUtc().toIso8601String(),
  'banner_asset_path': event.bannerAssetPath,
  'is_featured': event.isFeatured,
  'status': event.status.name,
  'ticket_types': [
    for (final type in event.ticketTypes)
      {
        'id': type.id,
        'event_id': type.eventId,
        'name': type.name,
        'price_vnd': type.priceVnd,
        'capacity': type.capacity,
        'sold_quantity': type.soldQuantity,
      },
  ],
};

Event decodeEvent(RowData data) => Event(
  id: data['id'],
  syncVersion: data['sync_version'] as int?,
  organizerId: data['organizer_id'],
  organizerName: data['organizer_name'],
  title: data['title'],
  summary: data['summary'],
  description: data['description'],
  category: EventCategory.values.byName(data['category']),
  venueName: data['venue_name'],
  address: data['address'],
  city: data['city'],
  startsAt: DateTime.parse(data['starts_at']).toLocal(),
  endsAt: DateTime.parse(data['ends_at']).toLocal(),
  bannerAssetPath: data['banner_asset_path'],
  isFeatured: data['is_featured'],
  status: EventStatus.values.byName(data['status']),
  ticketTypes: [
    for (final type in data['ticket_types'] as List)
      TicketType(
        id: type['id'],
        eventId: type['event_id'],
        name: type['name'],
        priceVnd: type['price_vnd'],
        capacity: type['capacity'],
        soldQuantity: type['sold_quantity'],
        reserved: type['reserved'] ?? 0,
      ),
  ],
);
