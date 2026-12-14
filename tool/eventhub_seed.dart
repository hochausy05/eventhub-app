import 'dart:convert';
import 'dart:io';

import 'package:eventhub_app/features/discovery/data/mock/sample_events.dart';
import 'package:eventhub_app/features/sync/event_codec.dart';

void main() {
  final data = sampleEvents.map(encodeEvent).toList();
  final types = [for (final row in data) ...row.remove('ticket_types') as List];
  final seed = StringBuffer('begin;\n');
  void append(String table, List rows) {
    final json = jsonEncode(rows).replaceAll("'", "''");
    seed.writeln(
      "insert into public.$table select * from jsonb_populate_recordset(null::public.$table, '$json') on conflict (id) do nothing;",
    );
  }

  append('eh_events', data);
  for (final type in types) {
    type['reserved'] = 0;
  }
  append('eh_ticket_types', types);
  seed.writeln(
    'update public.eh_sync set revision=gen_random_uuid() where id;\ncommit;',
  );
  File('supabase/seed.sql').writeAsStringSync(seed.toString());
}
