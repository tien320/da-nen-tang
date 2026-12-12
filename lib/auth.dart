import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'design.dart';

enum _Step { login, register, verify }

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.api});
  final Api api;
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  final name = TextEditingController(), username = TextEditingController();
  final code = TextEditingController();
  _Step step = _Step.login;
  String? challenge, devCode, error, notice;
  bool busy = false, obscure = true;

  @override
  void dispose() {
    for (final c in [email, password, name, username, code]) {
      c.dispose();
    }
    super.dispose();
  }

  void go(_Step next) => setState(() {
    step = next;
    error = null;
    notice = null;
    code.clear();
  });

  void startVerification(dynamic data) {
    challenge = data['token'] as String;
    devCode = data['devCode']?.toString();
    go(_Step.verify);
  }

  Future<void> resend() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final data = await widget.api.post('user/send-verification-code', {
        'email': email.text.trim(),
      });
      if (mounted) startVerification(data);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (busy || !_form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
      notice = null;
    });
    try {
      switch (step) {
        case _Step.login:
          await widget.api.login(email.text.trim(), password.text);
        case _Step.register:
          final data = await widget.api.post('user', {
            'email': email.text.trim(),
            'password': password.text,
            'name': name.text.trim(),
            'username': username.text.trim(),
            'language': 'vi',
            'timezone': 'Asia/Ho_Chi_Minh',
            'deviceId': 'flutter',
          });
          if (mounted) startVerification(data);
        case _Step.verify:
          await widget.api.post('user/verify-email', {
            'token': challenge,
            'code': code.text.trim(),
          });
          if (mounted) {
            go(_Step.login);
            setState(() => notice = 'Email đã xác minh. Bạn có thể đăng nhập.');
          }
      }
    } on ApiException catch (e) {
      if (mounted && step == _Step.login && e.code == '00044') {
        await resend();
      } else if (mounted) {
        setState(() => error = e.message);
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget field(
    TextEditingController c,
    String label, {
    IconData? icon,
    TextInputType? type,
    bool secret = false,
    String? hint,
    List<String>? autofill,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextFormField(
        key: ValueKey(label),
        controller: c,
        enabled: !busy,
        obscureText: secret && obscure,
        keyboardType: type,
        autofillHints: autofill,
        textInputAction: TextInputAction.next,
        inputFormatters: c == code
            ? [FilteringTextInputFormatter.digitsOnly]
            : null,
        decoration: InputDecoration(
          labelText: label,
          helperText: hint,
          prefixIcon: icon != null ? Icon(icon, color: muted) : null,
          suffixIcon: secret
              ? IconButton(
                  tooltip: obscure ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  icon: Icon(
                    obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => obscure = !obscure),
                )
              : null,
        ),
        validator: (v) {
          if (v == null || v.trim().isEmpty) {
            return 'Vui lòng nhập ${label.toLowerCase()}.';
          }
          if (c == email &&
              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())) {
            return 'Địa chỉ email chưa hợp lệ.';
          }
          if (c == password &&
              step == _Step.register &&
              (v.length < 7 || v.length > 19)) {
            return 'Mật khẩu cần từ 7 đến 19 ký tự.';
          }
          return null;
        },
        onFieldSubmitted: c == password || c == code ? (_) => submit() : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (step) {
      _Step.login => 'Đăng nhập',
      _Step.register => 'Tạo tài khoản',
      _Step.verify => 'Xác minh email',
    };
    final form = Form(
      key: _form,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeading(
              title,
              subtitle: step == _Step.verify
                  ? (devCode == null
                        ? 'Nhập mã gửi đến ${email.text.trim()}'
                        : 'Mã xác minh: $devCode')
                  : null,
            ),
            const SizedBox(height: 6),
            if (step == _Step.register) ...[
              field(
                name,
                'Họ và tên',
                icon: Icons.badge_outlined,
                autofill: [AutofillHints.name],
              ),
              field(
                username,
                'Tên đăng nhập',
                icon: Icons.alternate_email,
                hint: '4–14 ký tự, viết liền không dấu',
              ),
            ],
            if (step != _Step.verify) ...[
              field(
                email,
                'Email',
                icon: Icons.email_outlined,
                type: TextInputType.emailAddress,
                autofill: [AutofillHints.email],
              ),
              field(
                password,
                'Mật khẩu',
                icon: Icons.lock_outline,
                secret: true,
                autofill: [
                  step == _Step.register
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
              ),
            ] else
              field(
                code,
                'Mã xác minh',
                icon: Icons.pin_outlined,
                type: TextInputType.number,
                autofill: [AutofillHints.oneTimeCode],
              ),
            if (error != null) ErrorNotice(error!),
            if (notice != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(notice!, style: const TextStyle(color: forest)),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy ? null : submit,
              child: busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(title),
            ),
            const SizedBox(height: 10),
            if (step == _Step.verify) ...[
              OutlinedButton(
                onPressed: busy ? null : resend,
                child: const Text('Gửi lại mã'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () =>
                        go(step == _Step.login ? _Step.register : _Step.login),
              child: Text(
                step == _Step.login
                    ? 'Chưa có tài khoản? Đăng ký'
                    : 'Trở về đăng nhập',
              ),
            ),
          ],
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 780;
            final photo = ClipRRect(
              borderRadius: BorderRadius.circular(wide ? 32 : 20),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    'assets/market.jpg',
                    fit: BoxFit.cover,
                    alignment: const Alignment(.3, 0),
                    excludeFromSemantics: true,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x240d210e),
                          Color(0x00172413),
                          Color(0xba10251b),
                        ],
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: EdgeInsets.all(wide ? 30 : 18),
                      child: const Brand(light: true),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomLeft,
                    child: Padding(
                      padding: EdgeInsets.all(wide ? 32 : 18),
                      child: Text(
                        'Sổ đi chợ\ngia đình',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: wide ? 52 : 31,
                          letterSpacing: -1.5,
                          height: 1.05,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
            if (wide) {
              return Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    Expanded(flex: 5, child: photo),
                    Expanded(
                      flex: 4,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(32),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 386),
                            child: form,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                SizedBox(
                  height: step == _Step.register ? 138 : 192,
                  child: photo,
                ),
                const SizedBox(height: 26),
                form,
              ],
            );
          },
        ),
      ),
    );
  }
}
