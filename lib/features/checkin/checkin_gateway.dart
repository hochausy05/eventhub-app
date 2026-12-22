import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final checkInGatewayProvider = Provider<CheckInGateway?>((ref) => null);

final checkInRecordsProvider = FutureProvider.autoDispose<List<CheckInRecord>>((
  ref,
) async {
  final gateway = ref.watch(checkInGatewayProvider);
  return gateway == null ? const [] : gateway.records();
});

class CheckInRecord {
  const CheckInRecord({
    required this.ticketId,
    required this.eventId,
    required this.checkedInAt,
  });
  final String ticketId;
  final String eventId;
  final DateTime checkedInAt;
}

class CheckInResult {
  const CheckInResult({required this.status, this.checkedInAt});
  final String status;
  final DateTime? checkedInAt;
}

abstract interface class CheckInGateway {
  Future<CheckInResult> checkIn({required String eventId, required String qr});
  Future<List<CheckInRecord>> records();
}

class CloudCheckInGateway implements CheckInGateway {
  CloudCheckInGateway(this.client);
  final SupabaseClient client;

  @override
  Future<CheckInResult> checkIn({
    required String eventId,
    required String qr,
  }) async {
    try {
      final result = await client.rpc(
        'eh_checkin_ticket',
        params: {'p_event': eventId, 'p_qr': qr},
      ) as Map<String, dynamic>;
      final status = result['status'] as String;
      if (!const {
        'checked_in',
        'already_checked_in',
        'invalid',
      }.contains(status)) {
        throw const CheckInException('Kết quả check-in không hợp lệ.');
      }
      final time = result['checked_in_at'] as String?;
      return CheckInResult(
        status: status,
        checkedInAt: time == null ? null : DateTime.parse(time).toLocal(),
      );
    } on PostgrestException catch (error) {
      throw CheckInException(switch (error.message) {
        'not_allowed' => 'Bạn không có quyền check-in cho sự kiện này.',
        'event_closed' => 'Sự kiện hiện không mở check-in.',
        _ => 'Không thể check-in. Kiểm tra kết nối và thử lại.',
      });
    }
  }

  @override
  Future<List<CheckInRecord>> records() async {
    const size = 500;
    final records = <CheckInRecord>[];
    for (var offset = 0; ; offset += size) {
      final page = await client
          .from('eh_checkins')
          .select('ticket_id,event_id,checked_in_at')
          .order('ticket_id')
          .range(offset, offset + size - 1);
      records.addAll(
        page.map(
          (row) => CheckInRecord(
            ticketId: row['ticket_id'] as String,
            eventId: row['event_id'] as String,
            checkedInAt: DateTime.parse(row['checked_in_at'] as String)
                .toLocal(),
          ),
        ),
      );
      if (page.length < size) return records;
    }
  }
}

class CheckInException implements Exception {
  const CheckInException(this.message);
  final String message;
  @override
  String toString() => message;
}
