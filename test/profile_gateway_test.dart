import 'dart:convert';

import 'package:eventhub_app/features/profile/profile_gateway.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test(
    'cloud profile updates Auth metadata and retains unrelated fields',
    () async {
      Map<String, dynamic>? saved;
      Map<String, dynamic> user(Map<String, dynamic> metadata) => {
        'id': '11111111-1111-4111-8111-111111111111',
        'aud': 'authenticated',
        'email': 'qa@example.com',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, dynamic>{},
        'user_metadata': metadata,
      };
      http.Response response(Object body) => http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
      final client = SupabaseClient(
        'https://eventhub.example.com',
        'test-publishable-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
          if (request.url.path.endsWith('/token')) {
            return response({
              'access_token': 'e30.eyJzdWIiOiJ0ZXN0In0.signature',
              'token_type': 'bearer',
              'refresh_token': 'test-refresh',
              'expires_in': 3600,
              'user': user({'full_name': 'Cũ', 'custom': 'kept'}),
            });
          }
          if (request.url.path.endsWith('/user') && request.method == 'PUT') {
            saved = Map<String, dynamic>.from(
              jsonDecode(request.body)['data'] as Map,
            );
            return response(user(saved!));
          }
          return http.Response('Not found', 404);
        }),
      );
      addTearDown(client.dispose);
      await client.auth.signInWithPassword(
        email: 'qa@example.com',
        password: 'test-password',
      );
      final gateway = CloudProfileGateway(client);
      expect(gateway.current.name, 'Cũ');
      final updated = await gateway.save(
        name: ' Nguyễn An ',
        phone: ' 0901234567 ',
      );
      expect(saved, {
        'full_name': 'Nguyễn An',
        'contact_phone': '0901234567',
        'custom': 'kept',
      });
      expect(updated.email, 'qa@example.com');
      expect(updated.name, 'Nguyễn An');
      expect(updated.phone, '0901234567');
    },
  );
}
