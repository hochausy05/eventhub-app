import 'package:eventhub_app/features/discovery/domain/entities/event.dart';

enum ListingAction {
  feature,
  hide,
  publish;

  Event apply(Event event) {
    return Event(
      id: event.id,
      syncVersion: event.syncVersion,
      organizerId: event.organizerId,
      organizerName: event.organizerName,
      title: event.title,
      summary: event.summary,
      description: event.description,
      category: event.category,
      venueName: event.venueName,
      address: event.address,
      city: event.city,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
      bannerAssetPath: event.bannerAssetPath,
      ticketTypes: event.ticketTypes,
      isFeatured: this == feature ? !event.isFeatured : event.isFeatured,
      status: switch (this) {
        feature => event.status,
        hide => EventStatus.draft,
        publish => EventStatus.published,
      },
    );
  }
}
