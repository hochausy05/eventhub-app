import 'package:eventhub_app/features/profile/profile_gateway.dart';
import 'package:eventhub_app/features/sync/account.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});
  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final phone = TextEditingController();
  bool saving = false;
  String? error;
  late final UserProfile? profile;

  @override
  void initState() {
    super.initState();
    profile = ref.read(profileGatewayProvider)?.current;
    name.text = profile?.name ?? '';
    phone.text = profile?.phone ?? '';
  }

  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (saving || !(form.currentState?.validate() ?? false)) return;
    final gateway = ref.read(profileGatewayProvider);
    if (gateway == null) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final updated = await gateway.save(name: name.text, phone: phone.text);
      if (!mounted) return;
      name.text = updated.name;
      phone.text = updated.phone;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu thông tin cá nhân.')),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Không thể lưu hồ sơ. Vui lòng kiểm tra kết nối và thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(accountProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hồ sơ cá nhân'),
        leading: IconButton(
          tooltip: 'Quay lại',
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/discovery');
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: profile == null
                      ? const Text(
                          'Vui lòng đăng nhập để quản lý hồ sơ cá nhân.',
                        )
                      : Form(
                          key: form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CircleAvatar(
                                radius: 32,
                                child: Icon(
                                  Icons.person_outline,
                                  size: 34,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Thông tin tài khoản',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                account?.isAdmin == true
                                    ? 'Quản trị viên'
                                    : account?.canOrganize == true
                                    ? 'Ban tổ chức'
                                    : 'Người tham dự',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                initialValue: profile!.email,
                                readOnly: true,
                                decoration: const InputDecoration(
                                  labelText: 'Email đăng nhập',
                                  prefixIcon: Icon(Icons.alternate_email),
                                ),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: name,
                                maxLength: 100,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  labelText: 'Họ và tên',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().isEmpty
                                    ? 'Vui lòng nhập họ và tên.'
                                    : null,
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: phone,
                                maxLength: 25,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  labelText: 'Số điện thoại (không bắt buộc)',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                                validator: (value) {
                                  final text = (value ?? '').trim();
                                  return text.isNotEmpty &&
                                          !RegExp(r'^[0-9+(). -]{6,25}$')
                                              .hasMatch(text)
                                      ? 'Số điện thoại chưa hợp lệ.'
                                      : null;
                                },
                              ),
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Text(
                                    error!,
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .error,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 10),
                              FilledButton.icon(
                                onPressed: saving ? null : save,
                                icon: const Icon(Icons.save_outlined),
                                label: Text(
                                  saving ? 'Đang lưu…' : 'Lưu thay đổi',
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
