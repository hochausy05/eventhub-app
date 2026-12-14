import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final adminServiceProvider = Provider(
  (ref) => EventManagementService.admin(
    ownerId: ref.watch(accountProvider)?.id ?? demoOrganizerId,
    events: ref.watch(eventRepositoryProvider),
    bookings: ref.watch(bookingRepositoryProvider),
  ),
);

final adminReportProvider = FutureProvider.autoDispose<AdminReport>((
  ref,
) async {
  final events = ref.watch(allEventsProvider.future);
  final orders = ref.watch(bookingsProvider.future);
  final now = ref.watch(currentTimeProvider);
  final (catalog, bookings) = await (events, orders).wait;
  return AdminReport(catalog, bookings, now());
});
