import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/recommendations/recommendation_gateway.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class RecommendationPanel extends ConsumerStatefulWidget {
  const RecommendationPanel({super.key});
  @override
  ConsumerState<RecommendationPanel> createState() =>
      _RecommendationPanelState();
}

class _RecommendationPanelState extends ConsumerState<RecommendationPanel> {
  final _preferences = TextEditingController();
  bool _loading = false;
  String? _message;
  List<EventRecommendation>? _results;

  @override
  void dispose() {
    _preferences.dispose();
    super.dispose();
  }

  Future<void> _recommend() async {
    if (_loading) return;
    final gateway = ref.read(recommendationGatewayProvider);
    if (gateway == null) return;
    setState(() {
      _loading = true;
      _message = null;
      _results = null;
    });
    try {
      final result = await gateway.recommend(_preferences.text);
      if (mounted) setState(() => _results = result);
    } on RecommendationException catch (error) {
      if (mounted) setState(() => _message = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Không thể nhận gợi ý. Vui lòng thử lại.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(recommendationGatewayProvider) == null) {
      return const SizedBox.shrink();
    }
    final events = ref.watch(publishedEventsProvider).value ?? [];
    final byId = {for (final event in events) event.id: event};
    final visible = (_results ?? const <EventRecommendation>[])
        .where((item) => byId.containsKey(item.eventId))
        .toList();
    return Card(
      color: Theme.of(context).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.auto_awesome_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Gợi ý sự kiện với Gemini',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Nhập sở thích để gửi tới dịch vụ AI. Không nhập thông tin nhạy cảm.',
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('recommendation-preferences'),
              controller: _preferences,
              enabled: !_loading,
              maxLength: 500,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Bạn muốn tham gia sự kiện nào?',
                hintText: 'Ví dụ: workshop công nghệ tại Hà Nội',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _loading ? null : _recommend,
              icon: _loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_outlined),
              label: Text(_loading ? 'Đang tìm gợi ý...' : 'Gợi ý sự kiện'),
            ),
            if (_message != null) ...[
              const SizedBox(height: 10),
              Semantics(
                liveRegion: true,
                child: Text(
                  _message!,
                  style: const TextStyle(color: AppColors.error),
                ),
              ),
            ],
            if (_results != null && visible.isEmpty) ...[
              const SizedBox(height: 12),
              const Text('Chưa có sự kiện phù hợp trong danh sách hiện tại.'),
            ],
            for (final item in visible) ...[
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(byId[item.eventId]!.title),
                subtitle: Text(item.reason),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/events/${item.eventId}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
