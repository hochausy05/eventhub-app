import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final profileGatewayProvider = Provider<ProfileGateway?>((ref) => null);

class UserProfile {
  const UserProfile({
    required this.email,
    required this.name,
    required this.phone,
  });
  final String email;
  final String name;
  final String phone;
}

abstract interface class ProfileGateway {
  UserProfile get current;
  Future<UserProfile> save({required String name, required String phone});
}

class CloudProfileGateway implements ProfileGateway {
  CloudProfileGateway(this.client);
  final SupabaseClient client;

  @override
  UserProfile get current {
    final user = client.auth.currentUser;
    if (user == null) throw StateError('No active session');
    return UserProfile(
      email: user.email ?? '',
      name: user.userMetadata?['full_name'] as String? ?? '',
      phone: user.userMetadata?['contact_phone'] as String? ?? '',
    );
  }

  @override
  Future<UserProfile> save({
    required String name,
    required String phone,
  }) async {
    final user = client.auth.currentUser;
    if (user == null) throw StateError('No active session');
    final response = await client.auth.updateUser(
      UserAttributes(
        data: {
          ...?user.userMetadata,
          'full_name': name.trim(),
          'contact_phone': phone.trim(),
        },
      ),
    );
    final updated = response.user;
    if (updated == null || updated.id != user.id) {
      throw StateError('Profile update failed');
    }
    return UserProfile(
      email: updated.email ?? '',
      name: updated.userMetadata?['full_name'] as String? ?? '',
      phone: updated.userMetadata?['contact_phone'] as String? ?? '',
    );
  }
}
