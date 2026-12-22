import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eventhub_app/features/offline/network_failure.dart';
import 'package:eventhub_app/features/offline/user_cache.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final accountProvider = Provider<CloudAccount?>((ref) => null);

class CloudAccount {
  const CloudAccount({
    required this.id,
    required this.role,
    required this.signOut,
  });
  final String id;
  final String? role;
  final Future<void> Function() signOut;

  bool get isAdmin => role == 'admin';
  bool get canOrganize => isAdmin || role == 'organizer';

  static Future<CloudAccount> load(
    SupabaseClient client,
    String userId, {
    UserCache? cache,
  }) async {
    String? role;
    try {
      final staff = await client
          .from('eh_staff')
          .select('role')
          .eq('user_id', userId)
          .maybeSingle();
      role = staff?['role'] as String?;
      try {
        await cache?.write('role', role);
      } catch (_) {
        /* Cache is optional online. */
      }
    } catch (error) {
      if (cache == null || !isNetworkFailure(error)) rethrow;
      final saved = await cache.read('role');
      if (saved == null || (saved.value != null && saved.value is! String)) {
        rethrow;
      }
      role = saved.value as String?;
      cache.status.value = OfflineState(
        usingCache: true,
        cachedAt: saved.savedAt,
      );
    }
    return CloudAccount(
      id: userId,
      role: role,
      signOut: () async {
        try {
          await client.auth.signOut(scope: SignOutScope.local);
        } finally {
          try {
            await cache?.clear();
          } catch (_) {
            /* Sign-out still completes. */
          }
        }
      },
    );
  }
}
