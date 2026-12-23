import 'package:eventhub_app/core/theme/app_colors.dart';
import 'package:eventhub_app/app/theme/theme_mode.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({
    super.key,
    required this.client,
    this.showThemeControl = false,
  });
  final bool showThemeControl;
  final SupabaseClient client;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmPassword = TextEditingController();
  bool registering = false;
  bool pending = false;
  bool hidden = true;
  String? error;
  String? notice;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (pending) return;
    final address = email.text.trim();
    setState(() {
      error = null;
      notice = null;
      pending = true;
    });
    try {
      if (!address.contains('@') || password.text.isEmpty) {
        error = 'Vui lòng nhập email và mật khẩu.';
        return;
      }
      if (registering) {
        if (password.text.length < 8) {
          error = 'Mật khẩu cần ít nhất 8 ký tự.';
          return;
        }
        if (password.text != confirmPassword.text) {
          error = 'Mật khẩu nhập lại không khớp.';
          return;
        }
        final result = await widget.client.auth.signUp(
          email: address,
          password: password.text,
        );
        if (mounted && result.session == null) {
          registering = false;
          password.clear();
          confirmPassword.clear();
          notice = 'Kiểm tra email để xác nhận tài khoản, sau đó quay lại đây để đăng nhập.';
        }
      } else {
        await widget.client.auth.signInWithPassword(
          email: address,
          password: password.text,
        );
      }
    } on AuthException catch (e) {
      error = switch (e.code) {
        'email_not_confirmed' => 'Hãy xác nhận email trước khi đăng nhập.',
        'invalid_credentials' => 'Email hoặc mật khẩu không đúng.',
        'over_email_send_rate_limit' ||
        'over_request_rate_limit' => 'Quá nhiều yêu cầu. Hãy thử lại sau.',
        'weak_password' => 'Vui lòng chọn mật khẩu mạnh hơn.',
        _ => 'Chưa thể xác thực. Kiểm tra thông tin và thử lại.',
      };
    } catch (_) {
      error = 'Không kết nối được với EventHub. Vui lòng thử lại.';
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final theme = Theme.of(context).textTheme;
    final form = Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: wide ? 48 : 24, vertical: 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_activity_rounded,
                      size: 34,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'EventHub',
                      style: theme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    if (widget.showThemeControl) const ThemeModeButton(),
                  ],
                ),
                const SizedBox(height: 38),
                Text(
                  registering ? 'Tạo tài khoản' : 'Đăng nhập',
                  style: theme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  registering
                      ? 'Tạo tài khoản người tham dự để đặt vé và theo dõi sự kiện.'
                      : 'Dùng cùng một tài khoản để xem sự kiện và vé trên mọi thiết bị.',
                  style: theme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: email,
                  enabled: !pending,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: password,
                  enabled: !pending,
                  obscureText: hidden,
                  autofillHints: [
                    registering
                        ? AutofillHints.newPassword
                        : AutofillHints.password,
                  ],
                  onSubmitted: (_) => submit(),
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu',
                    helperText: registering ? 'Ít nhất 8 ký tự' : null,
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                      icon: Icon(
                        hidden
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => hidden = !hidden),
                    ),
                  ),
                ),
                if (registering) ...[
                  const SizedBox(height: 18),
                  TextField(
                    controller: confirmPassword,
                    enabled: !pending,
                    obscureText: hidden,
                    autofillHints: const [AutofillHints.newPassword],
                    onSubmitted: (_) => submit(),
                    decoration: const InputDecoration(
                      labelText: 'Nhập lại mật khẩu',
                      prefixIcon: Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                ],
                if (error != null || notice != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        error ?? notice!,
                        style: TextStyle(
                          color: error == null
                              ? AppColors.deepIndigo
                              : AppColors.error,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: pending ? null : submit,
                    child: Text(
                      pending
                          ? 'Đang xác thực…'
                          : registering
                          ? 'Đăng ký'
                          : 'Đăng nhập',
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: pending
                      ? null
                      : () => setState(() {
                          registering = !registering;
                          password.clear();
                          confirmPassword.clear();
                          error = notice = null;
                        }),
                  child: Text(
                    registering
                        ? 'Đã có tài khoản? Đăng nhập'
                        : 'Chưa có tài khoản? Đăng ký',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: SafeArea(
        child: wide
            ? Row(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/events/indie-music-night.png',
                          fit: BoxFit.cover,
                          alignment: Alignment.center,
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x080F172A), Color(0xDD151047)],
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: const EdgeInsets.all(48),
                            child: Text(
                              'Đêm nhạc Indie',
                              style: theme.headlineLarge?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: form),
                ],
              )
            : form,
      ),
    );
  }
}
