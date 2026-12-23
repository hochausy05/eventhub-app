import 'package:eventhub_app/features/discovery/domain/entities/event.dart';
import 'package:eventhub_app/features/tickets/domain/entities/ticket.dart';

import 'dart:convert';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/features/admin/domain/admin_report.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/data/repositories/mock_event_repository.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/features/sync/cloud_app.dart';
import 'package:eventhub_app/features/sync/cloud_repositories.dart';
import 'package:eventhub_app/features/sync/event_codec.dart';
import 'package:eventhub_app/features/sync/sign_in_page.dart';
import 'package:eventhub_app/features/tickets/domain/services/booking_service.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

http.Response _response(Object data, [int code = 200]) => http.Response(
  jsonEncode(data),
  code,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

SupabaseClient _client(http.Response Function(http.Request) respond) {
  final client = SupabaseClient(
    'https://eventhub.example.com',
    'test-public-key',
    authOptions: const AuthClientOptions(autoRefreshToken: false),
    httpClient: MockClient((request) async {
      final response = respond(request);
      return http.Response.bytes(
        response.bodyBytes,
        response.statusCode,
        headers: response.headers,
        request: request,
      );
    }),
  );
  addTearDown(client.dispose);
  return client;
}

// The form must validate empty credentials before attempting any API call.
class _UnusedClient extends Fake implements SupabaseClient {}

void main() {
  final source = sampleEvents.first;
  final type = source.ticketTypes.first;
  final receipt = {
    'id': 'order',
    'event_id': source.id,
    'ticket_type_id': type.id,
    'quantity': 2,
    'unit_price_vnd': type.priceVnd,
    'total_vnd': type.priceVnd * 2,
    'created_at': '2026-12-01T00:00:00Z',
  };
  final ticket = {
    'id': 'ticket',
    'booking_id': 'order',
    'event_id': source.id,
    'ticket_type_id': type.id,
    'qr_payload': 'eventhub-demo:v1:test',
    'created_at': receipt['created_at'],
  };

  test(
    'legacy fallback only treats missing sync tables as a schema mismatch',
    () {
      expect(
        missingSyncTable(
          const PostgrestException(message: 'missing', code: 'PGRST205'),
        ),
        isTrue,
      );
      expect(
        missingSyncTable(
          const PostgrestException(message: 'missing', code: '42P01'),
        ),
        isTrue,
      );
      expect(
        missingSyncTable(
          const PostgrestException(message: 'forbidden', code: '42501'),
        ),
        isFalse,
      );
    },
  );

  test('published catalog reads nested availability without counting the wallet twice', () async {
    final row = encodeEvent(source);
    row['ticket_types'][0]['reserved'] = 2;
    final client = _client((request) {
      expect(request.url.path, '/rest/v1/eh_events');
      expect(
        request.url.queryParameters['select'],
        '*,ticket_types:eh_ticket_types(*)',
      );
      expect(
        request.url.queryParameters['status'],
        'in.("published","stopped")',
      );
      return _response([
        row,
        {...row, 'status': 'stopped'},
      ]);
    });
    final events = await CloudEvents(client).getPublishedEvents();
    expect(events.map((event) => event.status), [
      EventStatus.published,
      EventStatus.stopped,
    ]);
    final event = events.first;
    expect(event.title, source.title);
    expect(event.startsAt.isAtSameMomentAs(source.startsAt), isTrue);
    final hosted = event.ticketTypes.first;
    expect(hosted.remainingAfter(2), type.availableQuantity - 2);
    expect(
      await BookingService(CloudBookings(client)).remainingFor(hosted),
      type.availableQuantity - 2,
    );
  });

  test(
    'event create and edit go through the staff RPC with UTC dates',
    () async {
      final operations = <bool>[];
      final repo = CloudEvents(
        _client((request) {
          expect(request.url.path, '/rest/v1/rpc/eh_save_event');
          expect(request.method, 'POST');
          final body = jsonDecode(request.body);
          operations.add(body['is_new']);
          expect(
            body['e']['starts_at'],
            source.startsAt.toUtc().toIso8601String(),
          );
          return http.Response('', 204);
        }),
      );
      await repo.createEvent(source);
      await repo.updateEvent(source);
      expect(operations, [true, false]);
    },
  );

  test('booking retry carries one request id, order totals reconcile and QR stays in wallet', () async {
    final requests = <String>[];
    final repo = CloudBookings(
      _client((request) {
        switch (request.url.path) {
          case '/rest/v1/rpc/eh_book_event':
            final body = jsonDecode(request.body);
            requests.add(body['p_request']);
            expect(body['p_event'], source.id);
            expect(body['p_price'], type.priceVnd);
            expect(body['p_quantity'], 2);
            expect(body['p_type'], type.id);
            return _response(receipt);
          case '/rest/v1/eh_bookings':
            expect(
              request.url.queryParameters['select'],
              isNot(contains('qr_payload')),
            );
            return _response([receipt]);
          case '/rest/v1/eh_tickets':
            return _response([ticket]);
          default:
            throw StateError('unexpected request');
        }
      }),
    );
    for (var i = 0; i < 2; i++) {
      final order = await repo.createBooking(
        eventId: source.id,
        ticketTypeId: type.id,
        quantity: 2,
        unitPriceVnd: type.priceVnd,
        requestId: 'same-intent',
      );
      expect(order.totalVnd, 2 * type.priceVnd);
    }
    expect(requests, ['same-intent', 'same-intent']);
    final report = AdminReport(
      [source],
      await repo.getBookings(),
      DateTime(2026),
    );
    final baseline = AdminReport([source], [], DateTime(2026));
    expect(report.sold, baseline.sold + 2);
    expect(report.revenue, baseline.revenue + 2 * type.priceVnd);
    expect((await repo.getMyTickets()).single.qrPayload, ticket['qr_payload']);
    expect((await repo.getTicketsForBooking('order')).single.id, 'ticket');
    expect((await repo.getTicketById('ticket'))?.bookingId, 'order');
  });

  test(
    'server rejection of a stale booking is visible in Vietnamese',
    () async {
      final repo = CloudBookings(
        _client(
          (request) => _response({'code': 'P0001', 'message': 'sold_out'}, 400),
        ),
      );
      await expectLater(
        repo.createBooking(
          eventId: source.id,
          ticketTypeId: type.id,
          quantity: 1,
          unitPriceVnd: type.priceVnd,
        ),
        throwsA(
          isA<BookingException>().having(
            (e) => e.message,
            'reason',
            'Số vé còn lại không đủ.',
          ),
        ),
      );
    },
  );

  test(
    'staff lookup scopes roles by signed-in id, missing rows are attendees',
    () async {
      final client = _client((request) {
        expect(request.url.path, '/rest/v1/eh_staff');
        final filter = request.url.queryParameters['user_id'];
        return _response(
          filter == 'eq.buyer'
              ? []
              : [
                  {'role': filter == 'eq.staff' ? 'admin' : 'organizer'},
                ],
        );
      });
      expect((await CloudAccount.load(client, 'buyer')).canOrganize, isFalse);
      expect((await CloudAccount.load(client, 'staff')).isAdmin, isTrue);
      final organizer = await CloudAccount.load(client, 'owner');
      expect(organizer.isAdmin, isFalse);
      expect(organizer.canOrganize, isTrue);
    },
  );

  test('two user scopes never share organizer listings', () async {
    final repo = MockEventRepository();
    final bookings = CloudBookings(_client((_) => _response([])));
    for (final event in sampleEvents.take(2)) {
      final scope = ProviderContainer(
        overrides: [
          accountProvider.overrideWithValue(
            CloudAccount(
              id: event.organizerId,
              role: 'organizer',
              signOut: () async {},
            ),
          ),
          eventRepositoryProvider.overrideWithValue(repo),
          bookingRepositoryProvider.overrideWithValue(bookings),
        ],
      );
      addTearDown(scope.dispose);
      final events = await scope.read(organizerEventsProvider.future);
      expect(events, isNotEmpty);
      expect(events.every((e) => e.organizerId == event.organizerId), isTrue);
      expect(
        scope.read(eventManagementServiceProvider).ownerId,
        event.organizerId,
      );
    }
  });

  testWidgets('attendees cannot open organizer tools or switch demo roles', (
    tester,
  ) async {
    final account = CloudAccount(id: 'buyer', role: null, signOut: () async {});
    final router = createRouter(account: account);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountProvider.overrideWithValue(account),
          eventRepositoryProvider.overrideWithValue(MockEventRepository()),
        ],
        child: EventHubApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    router.go('/organizer/events/new');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/discovery');
    expect(find.text('Ban tổ chức'), findsNothing);
    expect(find.byTooltip('Đăng xuất'), findsOneWidget);
    expect(find.byType(PopupMenuButton<DemoRole>), findsNothing);
  });

  testWidgets(
    'sign in and registration fit a small device and reject empty credentials',
    (tester) async {
      tester.view.physicalSize = const Size(320, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = _UnusedClient();
      await tester.pumpWidget(MaterialApp(home: SignInPage(client: client)));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Vui lòng nhập email và mật khẩu.'), findsOneWidget);
      await tester.ensureVisible(find.byType(TextButton));
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(find.text('Tạo tài khoản'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'registration rejects mismatched passwords before contacting Supabase',
    (tester) async {
      final client = _UnusedClient();
      await tester.pumpWidget(MaterialApp(home: SignInPage(client: client)));
      await tester.tap(find.text('Chưa có tài khoản? Đăng ký'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(3));
      await tester.enterText(fields.at(0), 'person@example.com');
      await tester.enterText(fields.at(1), 'password123');
      await tester.enterText(fields.at(2), 'different123');
      await tester.ensureVisible(find.byType(FilledButton));
      await tester.tap(find.byType(FilledButton));
      await tester.pumpAndSettle();
      expect(find.text('Mật khẩu nhập lại không khớp.'), findsOneWidget);
    },
  );
  test(
    'wallet classifies payment from linked Polar and VNPay bookings',
    () async {
      Map<String, Object?> entry(String id, Object? booking) => {
        'id': id,
        'booking_id': 'order-$id',
        'event_id': source.id,
        'ticket_type_id': type.id,
        'qr_payload': 'qr-$id',
        'created_at': '2026-12-01T00:00:00Z',
        'eh_bookings': booking,
      };
      final rows = [
        entry('polar', {
          'eh_polar_payments': [
            {'status': 'paid'},
          ],
          'eh_vnpay_payments': [],
        }),
        entry('vnpay', {
          'eh_polar_payments': [],
          'eh_vnpay_payments': [
            {'status': 'paid'},
          ],
        }),
        entry('simulated', {'eh_polar_payments': [], 'eh_vnpay_payments': []}),
        entry('unconfirmed', {
          'eh_polar_payments': [
            {'status': 'pending'},
          ],
          'eh_vnpay_payments': [],
        }),
        entry('unknown', null),
      ];
      final repo = CloudBookings(
        _client((request) {
          expect(
            request.url.queryParameters['select'],
            contains('eh_polar_payments(status)'),
          );
          return _response(rows);
        }),
      );
      final result = {
        for (final ticket in await repo.getMyTickets())
          ticket.id: ticket.payment,
      };
      expect(result['polar'], TicketPayment.paid);
      expect(result['vnpay'], TicketPayment.paid);
      expect(result['simulated'], TicketPayment.simulated);
      expect(result['unconfirmed'], TicketPayment.unknown);
      expect(result['unknown'], TicketPayment.unknown);
    },
  );

}
