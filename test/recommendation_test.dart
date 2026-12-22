import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/recommendations/recommendation_gateway.dart';
import 'package:eventhub_app/features/recommendations/recommendation_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _UnusedClient extends Fake implements SupabaseClient {}

class _Gateway implements RecommendationGateway {
  _Gateway(this.result);
  final List<EventRecommendation> result;
  String? query;
  @override
  Future<List<EventRecommendation>> recommend(String preferences) async {
    query = preferences;
    return result;
  }
}

void main() {
  test(
    'client rejects invalid preferences without calling the server',
    () async {
      final gateway = CloudRecommendationGateway(_UnusedClient());
      await expectLater(
        gateway.recommend('ab'),
        throwsA(isA<RecommendationException>()),
      );
      await expectLater(
        gateway.recommend('x' * 501),
        throwsA(isA<RecommendationException>()),
      );
    },
  );

  testWidgets('shows only catalogue events returned by the AI service', (
    tester,
  ) async {
    final event = sampleEvents.first;
    final gateway = _Gateway([
      EventRecommendation(eventId: event.id, reason: 'Phù hợp sở thích'),
      const EventRecommendation(
        eventId: 'invented-id',
        reason: 'Không tồn tại',
      ),
    ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          recommendationGatewayProvider.overrideWithValue(gateway),
          publishedEventsProvider.overrideWith((ref) async => [event]),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: RecommendationPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('recommendation-preferences')),
      'workshop công nghệ',
    );
    await tester.tap(find.text('Gợi ý sự kiện'));
    await tester.pumpAndSettle();
    expect(gateway.query, 'workshop công nghệ');
    expect(find.text(event.title), findsOneWidget);
    expect(find.text('Phù hợp sở thích'), findsOneWidget);
    expect(find.text('Không tồn tại'), findsNothing);
  });

  testWidgets('does not present AI in the local demo without a gateway', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: Scaffold(body: RecommendationPanel())),
      ),
    );
    expect(find.text('Gợi ý sự kiện'), findsNothing);
  });
}
