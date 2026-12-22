import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void refreshData(WidgetRef ref) {
  ref.invalidate(checkInRecordsProvider);
  ref.invalidate(allEventsProvider);
  ref.invalidate(bookingsProvider);
  ref.invalidate(publishedEventsProvider);
  ref.invalidate(eventByIdProvider);
  ref.invalidate(organizerEventsProvider);
  ref.invalidate(myTicketsProvider);
  ref.invalidate(ticketByIdProvider);
}
