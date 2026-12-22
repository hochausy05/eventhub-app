import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final recommendationGatewayProvider = Provider<RecommendationGateway?>(
  (ref) => null,
);

class EventRecommendation {
  const EventRecommendation({required this.eventId, required this.reason});
  final String eventId;
  final String reason;
}

abstract interface class RecommendationGateway {
  Future<List<EventRecommendation>> recommend(String preferences);
}

class CloudRecommendationGateway implements RecommendationGateway {
  const CloudRecommendationGateway(this.client);
  final SupabaseClient client;

  @override
  Future<List<EventRecommendation>> recommend(String preferences) async {
    final query = preferences.trim();
    if (query.length < 3 || query.length > 500) {
      throw const RecommendationException('Nhập sở thích từ 3 đến 500 ký tự.');
    }
    try {
      final result = await client.functions.invoke(
        'recommend-events',
        body: {'preferences': query},
      );
      final data = result.data;
      if (data is! Map || data['recommendations'] is! List) {
        throw const RecommendationException('Không đọc được kết quả gợi ý.');
      }
      final suggestions = <EventRecommendation>[];
      final seen = <String>{};
      for (final item in data['recommendations'] as List) {
        if (item is! Map ||
            item['id'] is! String ||
            item['reason'] is! String) {
          continue;
        }
        final id = (item['id'] as String).trim();
        final reason = (item['reason'] as String).trim();
        if (id.isEmpty || reason.isEmpty || !seen.add(id)) continue;
        suggestions.add(EventRecommendation(eventId: id, reason: reason));
        if (suggestions.length == 3) break;
      }
      return suggestions;
    } on RecommendationException {
      rethrow;
    } on FunctionException catch (error) {
      throw RecommendationException(switch (error.status) {
        429 => 'Bạn đã gửi nhiều yêu cầu. Vui lòng thử lại sau.',
        401 => 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        503 => 'Gợi ý AI chưa sẵn sàng. Vui lòng thử lại sau.',
        _ => 'Không thể nhận gợi ý lúc này. Vui lòng thử lại.',
      });
    } catch (_) {
      throw const RecommendationException(
        'Không thể nhận gợi ý. Kiểm tra kết nối và thử lại.',
      );
    }
  }
}

class RecommendationException implements Exception {
  const RecommendationException(this.message);
  final String message;
  @override
  String toString() => message;
}
