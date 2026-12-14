import 'dart:async';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/app/theme/app_theme.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/features/sync/cloud_repositories.dart';
import 'package:eventhub_app/features/sync/refresh.dart';
import 'package:eventhub_app/features/sync/sign_in_page.dart';
import 'package:eventhub_app/features/tickets/presentation/providers/booking_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CloudApp extends StatefulWidget {
  const CloudApp({super.key, required this.client});
  final SupabaseClient client;
  @override
  State<CloudApp> createState() => _CloudAppState();
}

class _CloudAppState extends State<CloudApp> {
  late final StreamSubscription<AuthState> subscription;
  String? userId;
  Future<CloudAccount>? account;

  @override
  void initState() {
    super.initState();
    _load();
    subscription = widget.client.auth.onAuthStateChange.listen(
      (_) => _load(),
      onError: (Object _) => _load(),
    );
  }

  void _load({bool retry = false}) {
    final id = widget.client.auth.currentUser?.id;
    if (!mounted || (!retry && id == userId)) return;
    setState(() {
      userId = id;
      account = id == null ? null : CloudAccount.load(widget.client, id);
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  Widget _screen(Widget child) => MaterialApp(
    theme: AppTheme.light,
    debugShowCheckedModeBanner: false,
    title: 'EventHub',
    initialRoute: '/',
    home: child,
  );

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    if (account == null) return _screen(SignInPage(client: client));
    // Never keep the previous user's navigation stack or Riverpod cache.
    return FutureBuilder<CloudAccount>(
      key: ValueKey(userId),
      future: account,
      builder: (context, state) {
        if (state.hasError) {
          return _screen(
            Scaffold(
              body: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Không tải được quyền truy cập.'),
                    FilledButton(
                      onPressed: () => _load(retry: true),
                      child: const Text('Thử lại'),
                    ),
                    TextButton(
                      onPressed: () =>
                          client.auth.signOut(scope: SignOutScope.local),
                      child: const Text('Đăng xuất'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!state.hasData) {
          return _screen(
            const Scaffold(body: Center(child: CircularProgressIndicator())),
          );
        }
        final identity = state.requireData;
        return ProviderScope(
          overrides: [
            accountProvider.overrideWithValue(identity),
            eventRepositoryProvider.overrideWithValue(CloudEvents(client)),
            bookingRepositoryProvider.overrideWithValue(CloudBookings(client)),
          ],
          child: _Session(client: client, account: identity),
        );
      },
    );
  }
}

class _Session extends ConsumerStatefulWidget {
  const _Session({required this.client, required this.account});
  final SupabaseClient client;
  final CloudAccount account;
  @override
  ConsumerState<_Session> createState() => _SessionState();
}

class _SessionState extends ConsumerState<_Session> {
  late final router = createRouter(account: widget.account);
  late final RealtimeChannel channel;
  late final AppLifecycleListener lifecycle;
  late final Timer timer;
  String? revision;
  bool checking = false;

  @override
  void initState() {
    super.initState();
    // Only a random revision travels over Realtime. RLS filters the re-fetch.
    channel = widget.client
        .channel('eventhub-${widget.account.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'eh_sync',
          callback: (change) =>
              _update(change.newRecord['revision'] as String?),
        )
        .subscribe((status, error) {
          if (status == RealtimeSubscribeStatus.subscribed) _check();
        });
    timer = Timer.periodic(const Duration(seconds: 30), (_) => _check());
    lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  void _update(String? value) {
    if (!mounted || value == null || value == revision) return;
    revision = value;
    refreshData(ref);
  }

  Future<void> _check() async {
    if (checking || !mounted) return;
    checking = true;
    try {
      final row = await widget.client
          .from('eh_sync')
          .select('revision')
          .single();
      _update(row['revision'] as String);
    } catch (_) {
      // A reconnect, resume or the next timer tick will retry.
      revision = null;
    } finally {
      checking = false;
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    timer.cancel();
    widget.client.removeChannel(channel);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EventHubApp(router: router);
}
