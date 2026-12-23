import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final vnPayGatewayProvider = Provider<VnPayGateway?>((ref) => null);

class VnPayIntent {
  const VnPayIntent({
    required this.id,
    required this.paymentUrl,
    required this.expiresAt,
  });
  final String id;
  final Uri paymentUrl;
  final DateTime expiresAt;
}

class VnPayState {
  const VnPayState({required this.status, this.bookingId});
  final String status;
  final String? bookingId;
}

class VnPayPending {
  const VnPayPending({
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

abstract interface class VnPayGateway {
  Future<VnPayIntent> create({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    required String requestId,
  });
  Future<VnPayState> status(String id);
  Future<List<VnPayPending>> pending();
  Future<VnPayState> cancel(String id);
}

class CloudVnPayGateway implements VnPayGateway {
  const CloudVnPayGateway(this.client);
  final SupabaseClient client;
  @override
  Future<VnPayIntent> create({
    required String eventId,
    required String ticketTypeId,
    required int quantity,
    required int unitPriceVnd,
    required String requestId,
  }) async {
    try {
      final response = await client.functions.invoke(
        'vnpay-create',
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
      if (url.scheme != 'https' ||
          url.host != 'sandbox.vnpayment.vn' ||
          url.path != '/paymentv2/vpcpay.html') {
        throw const VnPayException('Địa chỉ thanh toán Sandbox không hợp lệ.');
      }
      return VnPayIntent(
        id: data['id'] as String,
        paymentUrl: url,
        expiresAt: DateTime.parse(data['expiresAt'] as String),
      );
    } on VnPayException {
      rethrow;
    } on FunctionException catch (e) {
      final details = e.details;
      final code = details is Map ? details['error'] : null;
      throw VnPayException(switch (code) {
        'sold_out' => 'Số vé còn lại không đủ.',
        'ticket_changed' => 'Giá vé đã thay đổi. Vui lòng chọn lại.',
        'vnpay_minimum' => 'VNPay Sandbox yêu cầu tối thiểu 5.000 đ.',
        'event_closed' => 'Sự kiện không còn mở đặt vé.',
        'too_many_pending' => 'Bạn có quá nhiều giao dịch đang chờ.',
        'service_not_configured' => 'VNPay Sandbox chưa được cấu hình.',
        'payment_not_pending' || 'payment_expired' =>
          'Giao dịch đã kết thúc. Hãy quay lại và tạo giao dịch mới.',
        _ => 'Không tạo được giao dịch. Hãy kiểm tra kết nối và thử lại.',
      }, code: code is String ? code : null);
    } catch (_) {
      throw const VnPayException(
        'Không tạo được giao dịch. Hãy kiểm tra kết nối và thử lại.',
      );
    }
  }

  @override
  Future<VnPayState> status(String id) async {
    final row = await client
        .from('eh_vnpay_payments')
        .select('status,booking_id')
        .eq('id', id)
        .maybeSingle();
    if (row == null) {
      throw const VnPayException('Không tìm thấy giao dịch của bạn.');
    }
    return VnPayState(
      status: row['status'] as String,
      bookingId: row['booking_id'] as String?,
    );
  }

  @override
  Future<List<VnPayPending>> pending() async {
    final rows = await client
        .from('eh_vnpay_payments')
        .select('id,event_id,quantity,amount_vnd,created_at')
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return rows
        .map(
          (row) => VnPayPending(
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
  Future<VnPayState> cancel(String id) async {
    final row = Map<String, dynamic>.from(
      await client.rpc('eh_cancel_vnpay', params: {'p_id': id}) as Map,
    );
    return VnPayState(
      status: row['status'] as String,
      bookingId: row['booking_id'] as String?,
    );
  }
}

class VnPayException implements Exception {
  const VnPayException(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}
