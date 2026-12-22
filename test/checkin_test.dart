import 'dart:convert';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/features/checkin/checkin_page.dart';
import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeCheckIn implements CheckInGateway {
  int calls = 0;
  final List<CheckInRecord> saved = [];
  @override
  Future<CheckInResult> checkIn({
    required String eventId,
    required String qr,
  }) async {
    calls++;
    if (qr != 'valid-code') return const CheckInResult(status: 'invalid');
    if (saved.isNotEmpty) {
      return CheckInResult(
        status: 'already_checked_in',
        checkedInAt: saved.first.checkedInAt,
      );
    }
    final now = DateTime(2030, 1, 2, 9);
    saved.add(
      CheckInRecord(ticketId: 'ticket-1', eventId: eventId, checkedInAt: now),
    );
    return CheckInResult(status: 'checked_in', checkedInAt: now);
  }

  @override
  Future<List<CheckInRecord>> records() async => [...saved];
}

void main() {
  test('cloud gateway sends selected event and scanned QR to RPC, and reads records', () async {
    var called = false;
    final client = SupabaseClient(
      'https://eventhub.example.com',
      'test-public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path.endsWith('/rpc/eh_checkin_ticket')) {
          called = true;
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['p_event'], 'event-1');
          expect(body['p_qr'], 'test-qr');
          return http.Response(
            jsonEncode({
              'status': 'checked_in',
              'checked_in_at': '2030-01-02T09:00:00Z',
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        return http.Response(
          jsonEncode([
            {
              'ticket_id': 'ticket-1',
              'event_id': 'event-1',
              'checked_in_at': '2030-01-02T09:00:00Z',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final gateway = CloudCheckInGateway(client);
    expect(
      (await gateway.checkIn(eventId: 'event-1', qr: 'test-qr')).status,
      'checked_in',
    );
    expect(called, isTrue);
    expect((await gateway.records()).single.ticketId, 'ticket-1');
  });

  testWidgets('staff check-in reports success, duplicate and invalid QR', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final fake = _FakeCheckIn();
    final admin = CloudAccount(
      id: 'admin',
      role: 'admin',
      signOut: () async {},
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accountProvider.overrideWithValue(admin),
          checkInGatewayProvider.overrideWithValue(fake),
          allEventsProvider.overrideWith((ref) async => [sampleEvents.first]),
        ],
        child: const MaterialApp(home: CheckInPage()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text(sampleEvents.first.title).last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'valid-code');
    await tester.tap(find.text('Kiểm tra mã'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check-in mô phỏng thành công'), findsOneWidget);
    expect(find.text('Đã check-in: 1 vé'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'valid-code');
    await tester.tap(find.text('Kiểm tra mã'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Vé đã được check-in trước đó'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'bad-code');
    await tester.tap(find.text('Kiểm tra mã'));
    await tester.pumpAndSettle();
    expect(
      find.text('Mã QR không hợp lệ hoặc không thuộc sự kiện này.'),
      findsOneWidget,
    );
    expect(fake.calls, 3);
  });

  testWidgets('attendees cannot navigate to check-in', (tester) async {
    final attendee = CloudAccount(
      id: 'attendee',
      role: null,
      signOut: () async {},
    );
    final router = createRouter(account: attendee);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [accountProvider.overrideWithValue(attendee)],
        child: EventHubApp(router: router),
      ),
    );
    await tester.pumpAndSettle();
    router.go('/check-in');
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/discovery');
  });
}
