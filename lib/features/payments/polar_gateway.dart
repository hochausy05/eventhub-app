import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final polarGatewayProvider = Provider<PolarGateway?>((ref) => null);

bool isPolarSandboxCheckout(Uri url) =>
    url.scheme == 'https' &&
    url.host == 'sandbox.polar.sh' &&
    url.userInfo.isEmpty &&
    url.path.startsWith('/checkout/');

class PolarIntent {
  const PolarIntent({
    required this.id,
    required this.paymentUrl,
    required this.expiresAt,
  });
  final String id;
  final Uri paymentUrl;
  final DateTime expiresAt;
}

class PolarState {
  const PolarState({required this.status, this.bookingId});
  final String status;
  final String? bookingId;
}

class PolarPending {
  const PolarPending({
    required this.id,
    required this.eventId,
    required this.quantity,
    required this.amountVnd,
    required this.createdAt,
  });
  final String id;
  final String eventId;
  final int quantity;
  final int amountVnd;
  final DateTime createdAt;
}

abstract interface class PolarGateway {
  Future<PolarIntent> create({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    required String requestId,
  });
  Future<PolarState> status(String id);
  Future<List<PolarPending>> pending();
  Future<PolarState> cancel(String id);
}

class CloudPolarGateway implements PolarGateway {
  const CloudPolarGateway(this.client);
  final SupabaseClient client;
  @override
  Future<PolarIntent> create({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    required String requestId,
  }) async {
    try {
      final response = await client.functions.invoke(
        'polar-create',
        body: {
          'eventId': eventId,
          'ticketTypeId': ticketTypeId,
          'quantity': quantity,
          'unitPriceVnd': unitPriceVnd,
          'requestId': requestId,
        },
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final url = Uri.parse(data['paymentUrl'] as String);
      if (!isPolarSandboxCheckout(url)) {
        throw const PolarException('Địa chỉ thanh toán Sandbox không hợp lệ.');
      }
      return PolarIntent(
        id: data['id'] as String,
        paymentUrl: url,
        expiresAt: DateTime.parse(data['expiresAt'] as String),
      );
    } on PolarException {
      rethrow;
    } on FunctionException catch (e) {
      final details = e.details;
      final code = details is Map ? details['error'] : null;
      throw PolarException(switch (code) {
        'sold_out' => 'Số vé còn lại không đủ.',
        'ticket_changed' => 'Giá vé đã thay đổi. Vui lòng chọn lại.',
        'polar_minimum' => 'Polar Sandbox yêu cầu tối thiểu 20.000 đ.',
        'event_closed' => 'Sự kiện không còn mở đặt vé.',
        'checkout_busy' =>
          'Đang tạo phiên thanh toán. Hãy thử lại sau ít giây.',
        'provider_unavailable' =>
          'Polar Sandbox chưa sẵn sàng. Hãy thử lại sau.',
        'too_many_pending' => 'Bạn có quá nhiều giao dịch đang chờ.',
        'service_not_configured' => 'Polar Sandbox chưa được cấu hình.',
        'payment_not_pending' || 'payment_expired' =>
          'Giao dịch đã kết thúc. Hãy quay lại và tạo giao dịch mới.',
        _ => 'Không tạo được giao dịch. Hãy kiểm tra kết nối và thử lại.',
      }, code: code is String ? code : null);
    } catch (_) {
      throw const PolarException(
        'Không tạo được giao dịch. Hãy kiểm tra kết nối và thử lại.',
      );
    }
  }

  @override
  Future<PolarState> status(String id) async {
    final row = await client
        .from('eh_polar_payments')
        .select('status,booking_id')
        .eq('id', id)
        .maybeSingle();
    if (row == null) {
      throw const PolarException('Không tìm thấy giao dịch của bạn.');
    }
    return PolarState(
      status: row['status'] as String,
      bookingId: row['booking_id'] as String?,
    );
  }

  @override
  Future<List<PolarPending>> pending() async {
    final rows = await client
        .from('eh_polar_payments')
        .select('id,event_id,quantity,amount_vnd,created_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return rows
        .map(
          (row) => PolarPending(
            id: row['id'] as String,
            eventId: row['event_id'] as String,
            quantity: row['quantity'] as int,
            amountVnd: row['amount_vnd'] as int,
            createdAt: DateTime.parse(row['created_at'] as String),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<PolarState> cancel(String id) async {
    final row = Map<String, dynamic>.from(
      await client.rpc('eh_cancel_polar', params: {'p_id': id}) as Map,
    );
    return PolarState(
      status: row['status'] as String,
      bookingId: row['booking_id'] as String?,
    );
  }
}

class PolarException implements Exception {
  const PolarException(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}
