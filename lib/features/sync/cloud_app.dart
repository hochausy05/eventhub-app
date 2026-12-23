import 'package:eventhub_app/features/payments/polar_gateway.dart';
import 'package:eventhub_app/features/profile/profile_gateway.dart';
import 'package:eventhub_app/features/payments/vnpay_gateway.dart';

import 'dart:async';

import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/features/checkin/checkin_gateway.dart';
import 'package:eventhub_app/app/router/app_router.dart';
import 'package:eventhub_app/app/theme/app_theme.dart';
import 'package:eventhub_app/app/theme/theme_mode.dart';
import 'package:eventhub_app/features/discovery/presentation/providers/event_providers.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:eventhub_app/features/offline/cached_repositories.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:eventhub_app/features/offline/pending_edits.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:eventhub_app/features/recommendations/recommendation_gateway.dart';
import 'package:eventhub_app/features/sync/cloud_repositories.dart';
import 'package:eventhub_app/features/sync/refresh.dart';
import 'package:eventhub_app/features/organizer/presentation/providers/organizer_providers.dart';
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
  UserCache? cache;
  CachedEvents? cachedEvents;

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
      cache =
          id != null &&
              !kIsWeb &&
              defaultTargetPlatform == TargetPlatform.android
          ? UserCache(id, const SecureCacheBackend(FlutterSecureStorage()))
          : null;
      cachedEvents = cache == null
          ? null
          : CachedEvents(CloudEvents(widget.client), cache!);
      account = id == null
          ? null
          : CloudAccount.load(widget.client, id, cache: cache);
    });
  }

  @override
  void dispose() {
    subscription.cancel();
    super.dispose();
  }

  // Keep authentication and the signed-in session in independent root scopes.
  // A nested ProviderScope would let derived providers read local demo data
  // from the parent container instead of the session's cloud overrides.
  Widget _screen(Widget child) => ProviderScope(
    key: const ValueKey('auth-scope'),
    child: Consumer(
      builder: (context, ref, _) => MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ref.watch(themeModeProvider).value ?? ThemeMode.system,
        debugShowCheckedModeBanner: false,
        title: 'EventHub',
        initialRoute: '/',
        home: child,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final client = widget.client;
    if (account == null) {
      return _screen(SignInPage(client: client, showThemeControl: true));
    }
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
        final currentCache = cache;
        final currentCachedEvents = cachedEvents;
        final cloudEvents = CloudEvents(client);
        final cloudBookings = CloudBookings(client);
        final cloudCheckIn = CloudCheckInGateway(client);
        return ProviderScope(
          key: ValueKey('session-${identity.id}'),
          overrides: [
            accountProvider.overrideWithValue(identity),
            profileGatewayProvider.overrideWithValue(
              CloudProfileGateway(client),
            ),
            offlineCacheProvider.overrideWithValue(currentCache),
            pendingEditsProvider.overrideWithValue(
              currentCachedEvents?.pending,
            ),
            vnPayGatewayProvider.overrideWithValue(CloudVnPayGateway(client)),
            if (const bool.fromEnvironment(
              'ENABLE_POLAR_SANDBOX',
              defaultValue: true,
            ))
              polarGatewayProvider.overrideWithValue(CloudPolarGateway(client)),
            recommendationGatewayProvider.overrideWithValue(
              CloudRecommendationGateway(client),
            ),
            checkInGatewayProvider.overrideWithValue(
              currentCache == null
                  ? cloudCheckIn
                  : CachedCheckInGateway(cloudCheckIn, currentCache),
            ),
            eventRepositoryProvider.overrideWithValue(
              currentCachedEvents ?? cloudEvents,
            ),
            bookingRepositoryProvider.overrideWithValue(
              currentCache == null
                  ? cloudBookings
                  : CachedBookings(cloudBookings, currentCache),
            ),
          ],
          child: _Session(
            client: client,
            account: identity,
            cache: currentCache,
            cachedEvents: currentCachedEvents,
          ),
        );
      },
    );
  }
}

class _Session extends ConsumerStatefulWidget {
  const _Session({
    required this.client,
    required this.account,
    required this.cache,
    required this.cachedEvents,
  });
  final SupabaseClient client;
  final CloudAccount account;
  final UserCache? cache;
  final CachedEvents? cachedEvents;
  @override
  ConsumerState<_Session> createState() => _SessionState();
}

@visibleForTesting
bool missingSyncTable(PostgrestException error) =>
    error.code == 'PGRST205' || error.code == '42P01';

class _SessionState extends ConsumerState<_Session> {
  late final router = createRouter(account: widget.account);
  late final RealtimeChannel channel;
  RealtimeChannel? legacyChannel;
  late final AppLifecycleListener lifecycle;
  late final Timer timer;
  final _events = <String, Map<String, dynamic>>{};
  Map<String, dynamic>? _user;
  final _pendingEvents = <String>{};
  Timer? _debounce;
  bool _fullPending = false;
  bool _userPending = false;
  bool _checking = false;
  bool _hasBaseline = false;
  bool _legacyMode = false;
  String? _legacyRevision;

  @override
  void initState() {
    super.initState();
    // Realtime signals marker changes; read current revisions under RLS.
    channel = widget.client
        .channel('eventhub-${widget.account.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'eh_event_sync',
          callback: (change) {
            final id = change.newRecord['event_id'] as String?;
            if (id != null) _queueEvent(id);
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'eh_user_sync',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: widget.account.id,
          ),
          callback: (_) {
            _userPending = true;
            _schedule();
          },
        )
        .subscribe((status, error) {
          if (status == RealtimeSubscribeStatus.subscribed) _check();
        });
    timer = Timer.periodic(const Duration(seconds: 30), (_) => _check());
    lifecycle = AppLifecycleListener(onResume: _check);
    _check();
  }

  void _queueEvent(String id) {
    _pendingEvents.add(id);
    _schedule();
  }

  void _check() {
    unawaited(_syncPending());
    if (mounted && (widget.cache?.status.value.usingCache ?? false)) {
      refreshData(ref);
    }
    _fullPending = true;
    _userPending = true;
    _schedule();
  }

  Future<void> _syncPending() async {
    final pending = widget.cachedEvents?.pending;
    if (pending == null) return;
    try {
      final changed = await pending.sync();
      if (changed && mounted) refreshData(ref);
    } catch (_) {
      // Keep queued edits; the next timer, reconnect or resume retries.
    }
  }

  void _schedule() {
    if (!mounted || _checking || (_debounce?.isActive ?? false)) return;
    _debounce = Timer(const Duration(milliseconds: 120), _drain);
  }

  void _applyEvent(Map<String, dynamic> row) {
    final id = row['event_id'] as String;
    final previous = _events[id];
    _events[id] = row;
    if (!_hasBaseline || !mounted) return;
    final catalog = previous?['catalog_revision'] != row['catalog_revision'];
    final booking = previous?['booking_revision'] != row['booking_revision'];
    final checkin = previous?['checkin_revision'] != row['checkin_revision'];
    if (catalog) {
      ref.invalidate(allEventsProvider);
      ref.invalidate(publishedEventsProvider);
      ref.invalidate(organizerEventsProvider);
    }
    if (catalog || booking) ref.invalidate(eventByIdProvider(id));
    if (booking && widget.account.canOrganize) ref.invalidate(bookingsProvider);
    if (checkin && widget.account.canOrganize) {
      ref.invalidate(checkInRecordsProvider);
    }
  }

  void _applyUser(Map<String, dynamic>? row) {
    final previous = _user;
    _user = row;
    if (!_hasBaseline || !mounted || row == null) return;
    if (previous?['booking_revision'] != row['booking_revision']) {
      ref.invalidate(bookingsProvider);
      ref.invalidate(myTicketsProvider);
    }
    if (previous?['checkin_revision'] != row['checkin_revision']) {
      ref.invalidate(checkInRecordsProvider);
    }
  }

  Future<void> _drain() async {
    if (_checking || !mounted) return;
    _checking = true;
    var switchedToLegacy = false;
    try {
      while (mounted &&
          (_fullPending || _userPending || _pendingEvents.isNotEmpty)) {
        final full = _fullPending;
        final user = _userPending;
        final ids = _pendingEvents.toList();
        _fullPending = false;
        _userPending = false;
        _pendingEvents.clear();
        if (_legacyMode) {
          final row = await widget.client
              .from('eh_sync')
              .select('revision')
              .single();
          final value = row['revision'] as String;
          if (mounted && value != _legacyRevision) {
            _legacyRevision = value;
            refreshData(ref);
          }
          continue;
        }
        if (full) {
          const size = 500;
          for (var offset = 0; ; offset += size) {
            final rows = await widget.client
                .from('eh_event_sync')
                .select(
                  'event_id,catalog_revision,booking_revision,checkin_revision',
                )
                .order('event_id')
                .range(offset, offset + size - 1);
            for (final row in rows) {
              _applyEvent(row);
            }
            if (rows.length < size) break;
          }
        } else {
          for (var start = 0; start < ids.length; start += 100) {
            final end = (start + 100).clamp(0, ids.length);
            final rows = await widget.client
                .from('eh_event_sync')
                .select(
                  'event_id,catalog_revision,booking_revision,checkin_revision',
                )
                .inFilter('event_id', ids.sublist(start, end));
            for (final row in rows) {
              _applyEvent(row);
            }
          }
        }
        if (user || full) {
          final row = await widget.client
              .from('eh_user_sync')
              .select('booking_revision,checkin_revision')
              .eq('user_id', widget.account.id)
              .maybeSingle();
          _applyUser(row);
        }
        if (full && !_hasBaseline && mounted) {
          _hasBaseline = true;
          // Close the gap between screen loading and the initial snapshot.
          refreshData(ref);
        }
      }
    } catch (error) {
      if (!mounted) return;
      // Older deployments still use the single marker until migration.
      if (!_legacyMode &&
          error is PostgrestException &&
          missingSyncTable(error)) {
        _legacyMode = true;
        switchedToLegacy = true;
        widget.client.removeChannel(channel);
        legacyChannel = widget.client
            .channel('eventhub-legacy-${widget.account.id}')
            .onPostgresChanges(
              event: PostgresChangeEvent.update,
              schema: 'public',
              table: 'eh_sync',
              callback: (_) => _check(),
            )
            .subscribe((status, error) {
              if (status == RealtimeSubscribeStatus.subscribed) _check();
            });
      }
      // A reconnect, resume or timer retries transient errors.
      _fullPending = true;
      _userPending = true;
    } finally {
      _checking = false;
      if (switchedToLegacy) _schedule();
    }
  }

  @override
  void dispose() {
    lifecycle.dispose();
    timer.cancel();
    _debounce?.cancel();
    widget.client.removeChannel(channel);
    final legacy = legacyChannel;
    if (legacy != null) widget.client.removeChannel(legacy);
    router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EventHubApp(router: router);
}
