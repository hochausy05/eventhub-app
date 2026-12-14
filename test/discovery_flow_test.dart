import 'dart:async';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/core/providers/current_time_provider.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

DateTime _beforeSampleEvents() => DateTime.utc(2026, 11, 11);

Widget _demoApp({DateTime Function() now = _beforeSampleEvents}) {
  return ProviderScope(
    overrides: [currentTimeProvider.overrideWithValue(now)],
    child: const EventHubApp(),
  );
}

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  testWidgets('Discovery displays mock events and featured section', (
    tester,
  ) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    expect(find.text('Sự kiện nổi bật'), findsOneWidget);
    expect(find.text('Sự kiện sắp diễn ra'), findsOneWidget);
    expect(find.text('Saigon Tech Meetup: AI trong đời sống'), findsWidgets);
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Search is connected to events and can be cleared', (
    tester,
  ) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('discovery-search-field'));
    await tester.enterText(search, '  khởi nghiệp  ');
    await tester.pumpAndSettle();

    expect(find.text('Ngày hội ý tưởng khởi nghiệp Đà Nẵng'), findsWidgets);
    expect(find.text('Đêm nhạc indie bên hiên'), findsNothing);

    await tester.enterText(search, 'khong co su kien nay');
    await tester.pumpAndSettle();
    expect(find.text('Không tìm thấy sự kiện'), findsOneWidget);

    final clearButton = find.text('Xóa tìm kiếm và bộ lọc');
    await tester.ensureVisible(clearButton);
    await tester.tap(clearButton);
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy sự kiện'), findsNothing);
    expect(find.text('Đêm nhạc indie bên hiên'), findsWidgets);
  });

  testWidgets('Category chips filter the visible list', (tester) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    final musicChip = find.text('Âm nhạc').first;
    await tester.ensureVisible(musicChip);
    await tester.pumpAndSettle();
    await tester.tap(musicChip);
    await tester.pumpAndSettle();

    expect(find.text('Đêm nhạc indie bên hiên'), findsWidgets);
    expect(find.text('Saigon Tech Meetup: AI trong đời sống'), findsNothing);
  });

  testWidgets('event card opens details with the event tickets and organizer', (
    tester,
  ) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    final eventTitle = find.text('Đêm nhạc indie bên hiên').first;
    await tester.ensureVisible(eventTitle);
    await tester.tap(eventTitle);
    await tester.pumpAndSettle();

    expect(find.text('Đêm nhạc indie bên hiên'), findsOneWidget);
    expect(find.text('Saigon Sounds'), findsOneWidget);
    expect(find.text('Vé phổ thông'), findsOneWidget);
    expect(find.text('Vé chỗ ngồi'), findsOneWidget);
    expect(find.text('280.000 ₫'), findsOneWidget);
    expect(find.text('420.000 ₫'), findsOneWidget);
    expect(find.text('Chọn vé'), findsWidgets);
    expect(find.textContaining('Đặt vé mô phỏng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android Back returns to discovery with search state intact', (
    tester,
  ) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey('discovery-search-field'));
    await tester.enterText(search, 'ha noi');
    await tester.pumpAndSettle();
    expect(find.text('Ngày hội món ngon ba miền'), findsWidgets);

    final eventTitle = find.text('Ngày hội món ngon ba miền').first;
    await tester.ensureVisible(eventTitle);
    await tester.tap(eventTitle);
    await tester.pumpAndSettle();
    expect(find.text('Vé thử món'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('discovery-search-field')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(
            find.descendant(of: search, matching: find.byType(TextField)),
          )
          .controller!
          .text,
      'ha noi',
    );
    expect(find.text('Ngày hội món ngon ba miền'), findsWidgets);
  });

  testWidgets('unknown event IDs show a not-found state', (tester) async {
    appRouter.go('/events/not-a-real-event');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy sự kiện'), findsOneWidget);
    expect(find.text('Về khám phá'), findsOneWidget);
  });

  testWidgets('loading state is visible while events are loading', (
    tester,
  ) async {
    final eventsCompleter = Completer<List<Event>>();
    appRouter.go('/discovery');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentTimeProvider.overrideWithValue(_beforeSampleEvents),
          publishedEventsProvider.overrideWith((ref) => eventsCompleter.future),
        ],
        child: const EventHubApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    eventsCompleter.complete(sampleEvents);
    await tester.pumpAndSettle();
    expect(find.text('Sự kiện nổi bật'), findsOneWidget);
  });

  testWidgets('empty catalog and retry after a load error are distinct', (
    tester,
  ) async {
    var attempts = 0;
    appRouter.go('/discovery');
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          publishedEventsProvider.overrideWith((ref) async {
            if (attempts++ == 0) throw StateError('Temporary read failure');
            return [];
          }),
        ],
        child: const EventHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chưa tải được sự kiện'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('Chưa có sự kiện được công bố'), findsOneWidget);
    expect(find.text('Xóa tìm kiếm và bộ lọc'), findsNothing);
  });

  testWidgets(
    'past events leave Discovery but direct details explain closure',
    (tester) async {
      final pastEvent = sampleEvents.first;
      appRouter.go('/discovery');
      await tester.pumpWidget(_demoApp(now: () => DateTime.utc(2026, 12, 13)));
      await tester.pumpAndSettle();

      expect(find.text(pastEvent.title), findsNothing);
      expect(find.text('Sự kiện nổi bật'), findsOneWidget);

      appRouter.go('/events/${pastEvent.id}');
      await tester.pumpAndSettle();
      expect(find.text(pastEvent.title), findsOneWidget);
      expect(find.text('Sự kiện đã kết thúc.'), findsOneWidget);
      expect(find.text('Chọn vé'), findsNothing);
      await tester.tap(find.byTooltip('Quay lại'));
      await tester.pumpAndSettle();
      expect(find.text('Khám phá sự kiện'), findsOneWidget);
    },
  );

  testWidgets('all-past catalog explains why there are no listings', (
    tester,
  ) async {
    appRouter.go('/discovery');
    await tester.pumpWidget(_demoApp(now: () => DateTime.utc(2028)));
    await tester.pumpAndSettle();

    expect(find.text('Chưa có sự kiện sắp diễn ra'), findsOneWidget);
    expect(find.text('Sự kiện nổi bật'), findsNothing);
  });

  testWidgets(
    'event inventory failures can be retried before choosing a ticket',
    (tester) async {
      var attempts = 0;
      appRouter.go('/events/${sampleEvents.first.id}');
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            currentTimeProvider.overrideWithValue(_beforeSampleEvents),
            myTicketsProvider.overrideWith((ref) async {
              if (attempts++ == 0) throw StateError('Temporary read failure');
              return [];
            }),
          ],
          child: const EventHubApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa kiểm tra được số vé còn lại'), findsOneWidget);
      expect(find.text('Chọn vé'), findsNothing);
      final retry = find.text('Thử lại');
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Chọn vé'), findsWidgets);
    },
  );

  testWidgets('incomplete checkout and confirmation links recover safely', (
    tester,
  ) async {
    appRouter.go('/checkout');
    await tester.pumpWidget(_demoApp());
    await tester.pumpAndSettle();
    expect(find.text('Khám phá sự kiện'), findsOneWidget);

    appRouter.go('/booking-confirmation/unknown');
    await tester.pumpAndSettle();
    expect(find.text('Bạn chưa có vé'), findsOneWidget);

    appRouter.go('/checkout', extra: 'invalid arguments');
    await tester.pumpAndSettle();
    expect(find.text('Khám phá sự kiện'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'discovery and detail layouts fit narrow screens and large text',
    (tester) async {
      for (final width in [320.0, 360.0, 390.0, 430.0]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        appRouter.go('/discovery');

        await tester.pumpWidget(_demoApp());
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Discovery width $width',
        );

        final eventTitle = find.text('Xưởng tư duy thiết kế thực hành').first;
        await tester.ensureVisible(eventTitle);
        await tester.tap(eventTitle);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'Details width $width');
      }

      tester.view.physicalSize = const Size(320, 900);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      appRouter.go('/discovery');
      await tester.pumpWidget(_demoApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Discovery at 2x text');

      appRouter.go('/events/evt-indie-music-night');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'Details at 2x text');

      tester.platformDispatcher.clearTextScaleFactorTestValue();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
}
