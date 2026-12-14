import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  static Future<CloudAccount> load(SupabaseClient client, String userId) async {
    final staff = await client
        .from('eh_staff')
        .select('role')
        .eq('user_id', userId)
        .maybeSingle();
    return CloudAccount(
      id: userId,
      role: staff?['role'],
      signOut: () => client.auth.signOut(scope: SignOutScope.local),
    );
  }
}
