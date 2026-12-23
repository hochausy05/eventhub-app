import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    appRouter.go('/discovery');
  });

  testWidgets('Organizer can manage events while booking statistics fail', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var reads = 0;
    appRouter.go('/organizer');
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          bookingsProvider.overrideWith((ref) async {
            if (++reads == 1) throw StateError('Local storage unavailable');
            return [];
          }),
        ],
        child: const EventHubApp(),
      ),
    );
    await tester.pumpAndSettle();

    final retry = find.text('Thử lại');
    await tester.scrollUntilVisible(retry, 150);
    expect(find.text('Chưa tải được thống kê đặt vé.'), findsOneWidget);
    final create = find.text('Tạo sự kiện');
    await tester.scrollUntilVisible(create, 150);
    await tester.tap(create);
    await tester.pumpAndSettle();
    final banner = find.byKey(const ValueKey('event-banner'));
    await tester.scrollUntilVisible(
      banner,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(banner.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(retry, -150);
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(reads, 2);
    expect(find.text('Chưa tải được thống kê đặt vé.'), findsNothing);
    final revenue = find.byKey(const ValueKey('metric-revenue'));
    await tester.scrollUntilVisible(revenue, -150);
    expect(
      find.descendant(of: revenue, matching: find.text('0 ₫')),
      findsOneWidget,
    );
  });

  testWidgets('a reversed time range blocks saving and shows the date error', (
    tester,
  ) async {
    appRouter.go('/organizer/events/new');
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    final end = find.byKey(const ValueKey('date-Kết thúc'));
    await tester.scrollUntilVisible(
      end,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(end);
    await tester.pumpAndSettle();
    final picker = find.byType(DatePickerDialog);
    final date = tester.widget<DatePickerDialog>(picker).initialDate!;
    Navigator.pop(tester.element(picker), date);
    await tester.pumpAndSettle();
    Navigator.pop(
      tester.element(find.byType(TimePickerDialog)),
      const TimeOfDay(hour: 8, minute: 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Thời gian kết thúc phải sau thời gian bắt đầu.'),
      findsOneWidget,
    );
    final save = find.byKey(const ValueKey('save-event'));
    await tester.scrollUntilVisible(
      save,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
  });

  testWidgets('a new event can also be published directly', (tester) async {
    appRouter.go('/organizer/events/new');
    await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
    await tester.pumpAndSettle();
    await _fillNewEvent(tester, 'Mở đăng ký trực tiếp');
    final status = find.byKey(const ValueKey('event-status'));
    await tester.ensureVisible(status);
    await _publish(tester);
    expect(find.text('Khám phá sự kiện'), findsOneWidget);
    final search = find.byKey(const ValueKey('discovery-search-field'));
    await tester.enterText(search, 'Mở đăng ký');
    await tester.pumpAndSettle();
    expect(find.text('Mở đăng ký trực tiếp'), findsOneWidget);
    expect(find.text('120.000 ₫'), findsOneWidget);
  });

  testWidgets(
    'Organizer publishes a draft, attendee opens both tickets, totals update',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: EventHubApp()));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Chế độ mô phỏng: Người tham dự'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ban tổ chức · Demo'));
      await tester.pumpAndSettle();
      expect(
        find.text('Dữ liệu trên thiết bị · Quyền chỉ áp dụng tại đây'),
        findsOneWidget,
      );

      final createAction = find.text('Tạo sự kiện');
      await tester.ensureVisible(createAction);
      await tester.pumpAndSettle();
      await tester.tap(createAction);
      await tester.pumpAndSettle();
      await _fillNewEvent(tester, 'Bản nháp cộng đồng');

      final saveButton = find.byKey(const ValueKey('save-event'));
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final edit = find.text('Sửa');
      await tester.scrollUntilVisible(edit, 200);
      expect(find.text('Bản nháp cộng đồng'), findsOneWidget);
      await tester.tap(edit);
      await tester.pumpAndSettle();
      await _enter(tester, 'field-title', 'Sự kiện kiểm thử cộng đồng');
      final statusDropdown = find.byKey(const ValueKey('event-status'));
      await tester.scrollUntilVisible(
        statusDropdown,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await _publish(tester);

      expect(find.text('Khám phá sự kiện'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Chế độ mô phỏng: Ban tổ chức'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Người tham dự · Demo'));
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('discovery-search-field'));
      await tester.ensureVisible(search);
      await tester.enterText(search, 'Sự kiện kiểm thử cộng đồng');
      await tester.pumpAndSettle();
      final eventTitle = find.text('Sự kiện kiểm thử cộng đồng');
      expect(eventTitle, findsWidgets);
      await tester.tap(eventTitle.last);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chọn vé'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chọn vé'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tăng số lượng'));
      await tester.pumpAndSettle();
      expect(find.text('240.000 ₫'), findsOneWidget);
      final confirm = find.byKey(const ValueKey('confirm-booking'));
      for (var i = 0; i < 5 && confirm.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(confirm);
      await tester.pumpAndSettle();
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Đã tạo vé mô phỏng'), findsOneWidget);
      await tester.tap(find.text('Xem vé của tôi'));
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(
        tester.element(find.byType(EventHubApp)),
        listen: false,
      );
      final tickets = await container.read(myTicketsProvider.future);
      expect(tickets, hasLength(2));
      expect(tickets.first.qrPayload, isNot(tickets.last.qrPayload));
      final ticketIds = <String>{};
      final orderIds = <String>{};
      for (var i = 0; i < tickets.length; i++) {
        final card = find.byType(Card).at(i);
        await tester.ensureVisible(card);
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('qr-code')), findsOneWidget);
        ticketIds.add(tester.widget<Text>(find.textContaining('Mã vé:')).data!);
        orderIds.add(tester.widget<Text>(find.textContaining('Mã đơn:')).data!);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
      }
      expect(ticketIds, hasLength(2));
      expect(orderIds, hasLength(1));

      await tester.tap(find.byTooltip('Chế độ mô phỏng: Người tham dự'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ban tổ chức · Demo'));
      await tester.pumpAndSettle();

      final ownedEvent = find.text('Sự kiện kiểm thử cộng đồng');
      for (var i = 0; i < 4 && ownedEvent.evaluate().isEmpty; i++) {
        await tester.drag(find.byType(ListView), const Offset(0, -400));
        await tester.pumpAndSettle();
      }
      expect(ownedEvent, findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('metric-tickets')),
          matching: find.text('2'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('metric-revenue')),
          matching: find.text('240.000 ₫'),
        ),
        findsOneWidget,
      );
    },
  );
}

Future<void> _fillNewEvent(WidgetTester tester, String title) async {
  await _enter(tester, 'field-title', title);
  await _enter(tester, 'field-summary', 'Gặp gỡ cộng đồng tại Hà Nội');
  await _enter(
    tester,
    'field-description',
    'Một chương trình minh họa cho bài kiểm thử tích hợp.',
  );
  await _enter(tester, 'field-venue', 'Nhà văn hóa Demo');
  await _enter(tester, 'field-address', '12 Phố Demo');
  await _enter(tester, 'field-city', 'Hà Nội');
  await _enter(tester, 'field-ticketName', 'Vé tiêu chuẩn');
  await _enter(tester, 'field-price', '120000');
  await _enter(tester, 'field-capacity', '20');
}

Future<void> _publish(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('event-status')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Đã xuất bản').last);
  await tester.pumpAndSettle();
  final save = find.byKey(const ValueKey('save-event'));
  await tester.ensureVisible(save);
  await tester.pumpAndSettle();
  await tester.tap(save);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pumpAndSettle();
}
