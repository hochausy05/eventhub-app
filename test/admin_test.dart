import 'package:eventhub_app/app/theme/app_theme.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/admin/presentation/admin_page.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/data/repositories/local_event_repository.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/presentation/pages/discovery_page.dart';
import 'package:eventhub_app/features/organizer/domain/services/event_management_service.dart';
import 'package:eventhub_app/features/tickets/data/repositories/local_booking_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );

  test('report counts seed inventory once and adds browser orders at checkout price', () async {
    final event = sampleEvents.first;
    final repo = LocalBookingRepository(SharedPreferencesAsync());
    final initial = AdminReport([event], [], DateTime(2025));
    expect(initial.sold, 92);
    expect(initial.revenue, 14940000);
    expect(initial.occupancy, 46);
    await repo.createBooking(
      eventId: event.id,
      ticketTypeId: event.ticketTypes.first.id,
      quantity: 2,
      unitPriceVnd: 120000,
    );
    final after = AdminReport(
      [event],
      await repo.getBookings(),
      event.startsAt,
    );
    expect(after.sold, 94);
    expect(after.revenue, 15180000);
    expect(after.byCity[event.city], 94);
    expect(after.upcoming, isEmpty);
    expect(after.rows.single.status, SaleStatus.started);
    expect(AdminReport([], [], DateTime(2025)).occupancy, 0);
  });

  test(
    'demo admin may edit a seed but organizer ownership is still enforced',
    () async {
      final repo = LocalEventRepository(SharedPreferencesAsync());
      final bookings = LocalBookingRepository(SharedPreferencesAsync());
      final event = sampleEvents.first;
      final organizer = EventManagementService(
        events: repo,
        bookings: bookings,
      );
      final admin = EventManagementService.admin(
        events: repo,
        bookings: bookings,
      );
      await expectLater(
        organizer.updateEvent(original: event, edited: event),
        throwsA(isA<EventManagementException>()),
      );
      await admin.updateEvent(original: event, edited: event);
      await expectLater(
        admin.updateEvent(original: event, edited: sampleEvents.last),
        throwsA(isA<EventManagementException>()),
      );
    },
  );

  Future<GoRouter> launch(
    WidgetTester tester, {
    String path = '/admin',
    double width = 1340,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 960);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: path,
      routes: [
        ...adminRoutes,
        GoRoute(
          path: '/discovery',
          builder: (_, _) => const Scaffold(body: DiscoveryPage()),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentTimeProvider.overrideWithValue(() => DateTime(2025)),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('vi')],
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
    'overview and event management fit desktop and narrow viewports',
    (tester) async {
      final router = await launch(tester);
      expect(find.text('Hiệu suất sự kiện'), findsOneWidget);
      expect(find.text('Vé theo thành phố'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final width in [1010.0, 800.0, 360.0, 320.0]) {
        tester.view.physicalSize = Size(width, 780);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.tap(find.byType(DrawerButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sự kiện'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/admin/events');
      expect(tester.takeException(), isNull);
      await tester.enterText(find.byType(TextField), 'dem nhac');
      await tester.pumpAndSettle();
      expect(find.text('Tất cả sự kiện (1)'), findsOneWidget);
      expect(find.text(sampleEvents[1].title), findsOneWidget);
    },
  );

  testWidgets(
    'admin confirms stop, hide and restore without deleting the event',
    (tester) async {
      await launch(tester, path: '/admin/events');
      final event = sampleEvents.last;
      final repo = LocalEventRepository(SharedPreferencesAsync());
      await tester.enterText(
        find.byType(TextField).first,
        'da nang photography',
      );
      await tester.pumpAndSettle();
      // Search by title so the event is the only row.
      await tester.enterText(find.byType(TextField).first, 'dao pho');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Thao tác với ${event.title}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dừng bán vé'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hủy'));
      await tester.pumpAndSettle();
      expect(
        (await repo.getEventById(event.id))!.status,
        EventStatus.published,
      );
      await tester.tap(find.byTooltip('Thao tác với ${event.title}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dừng bán vé'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Dừng bán vé'));
      await tester.pumpAndSettle();
      expect((await repo.getEventById(event.id))!.status, EventStatus.stopped);
      expect(find.text('Dừng bán vé'), findsWidgets);
      await tester.tap(find.byTooltip('Thao tác với ${event.title}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xóa khỏi danh sách'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Ẩn sự kiện'));
      await tester.pumpAndSettle();
      expect((await repo.getEventById(event.id))!.status, EventStatus.hidden);
      expect(
        (await repo.getPublishedEvents()).any((item) => item.id == event.id),
        isFalse,
      );
      await tester.tap(find.byTooltip('Thao tác với ${event.title}'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Khôi phục hiển thị'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Khôi phục hiển thị'));
      await tester.pumpAndSettle();
      expect((await repo.getEventById(event.id))!.status, EventStatus.stopped);
    },
  );

  testWidgets('saving an incomplete form returns to the missing title', (
    tester,
  ) async {
    await launch(tester);
    await tester.tap(find.text('Tạo sự kiện'));
    await tester.pumpAndSettle();
    final save = find.byKey(const ValueKey('save-event'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(
      find.text('Vui lòng nhập tên sự kiện.').hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing publication persists and updates attendee discovery', (
    tester,
  ) async {
    final router = await launch(tester, path: '/admin/events');
    final event = sampleEvents[1];
    final repo = LocalEventRepository(SharedPreferencesAsync());
    final menu = find.byTooltip('Thao tác với ${event.title}');
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chuyển về nháp'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Chuyển về nháp'));
    await tester.pumpAndSettle();
    expect((await repo.getEventById(event.id))?.status, EventStatus.draft);
    router.go('/discovery');
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('discovery-search-field')),
      'dem nhac',
    );
    await tester.pumpAndSettle();
    expect(find.text(event.title), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'admin can change a seed title without changing ticket identity',
    (tester) async {
      await launch(tester, path: '/admin/events');
      final event = sampleEvents[1];
      await tester.tap(find.text(event.title));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('field-title')),
        'Đêm nhạc mới',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final save = find.byKey(const ValueKey('save-event'));
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(save.hitTestable(), findsOneWidget);
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Đêm nhạc mới'), findsOneWidget);
      final stored = await LocalEventRepository(SharedPreferencesAsync())
          .getEventById(event.id);
      expect(stored?.organizerId, event.organizerId);
      expect(
        stored?.ticketTypes.map((t) => t.id),
        event.ticketTypes.map((t) => t.id),
      );
    },
  );

  testWidgets('organizers drill down to matching events and clear the filter', (
    tester,
  ) async {
    await launch(tester, path: '/admin/organizers');
    await tester.tap(find.text('Saigon Sounds'));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả sự kiện (1)'), findsOneWidget);
    await tester.tap(find.byTooltip('Bỏ lọc ban tổ chức'));
    await tester.pumpAndSettle();
    expect(find.text('Tất cả sự kiện (8)'), findsOneWidget);
  });

  testWidgets('order directory opens stored booking details', (tester) async {
    final event = sampleEvents.first;
    final order = await LocalBookingRepository(SharedPreferencesAsync())
        .createBooking(
          eventId: event.id,
          ticketTypeId: event.ticketTypes.first.id,
          quantity: 2,
          unitPriceVnd: 180000,
        );
    await launch(tester, path: '/admin/orders');
    await tester.tap(find.text(event.title));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết đơn đặt vé'), findsOneWidget);
    expect(find.text(order.id), findsOneWidget);
    expect(find.textContaining('360.000 ₫'), findsWidgets);
  });
}
