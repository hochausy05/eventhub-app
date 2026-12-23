import 'package:eventhub_app/app/app.dart';
import 'package:eventhub_app/features/sync/cloud_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('EVENTHUB_LOCAL')) {
    runApp(const ProviderScope(child: EventHubApp()));
    return;
  }
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  if (!url.startsWith('https://') || !key.startsWith('sb_publishable_')) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'Thiếu cấu hình Supabase. Hãy kiểm tra tệp cấu hình bản dựng.',
            ),
          ),
        ),
      ),
    );
    return;
  }
  final supabase = await Supabase.initialize(
    url: url,
    publishableKey: key,
    authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
  );
  runApp(ProviderScope(child: CloudApp(client: supabase.client)));
}
