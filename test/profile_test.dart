import 'package:eventhub_app/features/profile/profile_gateway.dart';
import 'package:eventhub_app/features/profile/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeProfile implements ProfileGateway {
  @override
  UserProfile current = const UserProfile(
    email: 'user@example.com',
    name: 'Tên cũ',
    phone: '',
  );
  int saves = 0;
  @override
  Future<UserProfile> save({
    required String name,
    required String phone,
  }) async {
    saves++;
    return current = UserProfile(
      email: current.email,
      name: name,
      phone: phone,
    );
  }
}

void main() {
  testWidgets('profile validates and saves contact information', (
    tester,
  ) async {
    final gateway = FakeProfile();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [profileGatewayProvider.overrideWithValue(gateway)],
        child: const MaterialApp(home: ProfilePage()),
      ),
    );
    expect(find.text('user@example.com'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Họ và tên'), '');
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Vui lòng nhập họ và tên.'), findsOneWidget);
    expect(gateway.saves, 0);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Họ và tên'),
      'Nguyễn An',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Số điện thoại (không bắt buộc)'),
      'abc',
    );
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Số điện thoại chưa hợp lệ.'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Số điện thoại (không bắt buộc)'),
      '0901234567',
    );
    await tester.tap(find.text('Lưu thay đổi'));
    await tester.pumpAndSettle();
    expect(gateway.saves, 1);
    expect(gateway.current.name, 'Nguyễn An');
    expect(gateway.current.phone, '0901234567');
    expect(find.text('Đã lưu thông tin cá nhân.'), findsOneWidget);
  });
}
