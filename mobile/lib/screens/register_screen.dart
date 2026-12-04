import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';
import 'login_screen.dart';

/// 1:1 replica of activity_sign_up.xml
/// - HeaderBar (Back | "Đăng ký" | "Đăng nhập")
/// - 4 InfoEditViews (15dp spacing) in exact original order:
///   1) email
///   2) name
///   3) pwd_1
///   4) pwd_2
/// - HCButton level1 (marginTop 40dp, marginHorizontal 20dp, disabled until all 4 valid)
/// - ThirdPartyLoginButton pinned to bottom (marginHorizontal 15dp, marginBottom 15dp)
class RegisterScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  const RegisterScreen({super.key, required this.onAuthenticated});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _emailCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _pass1Ctrl = TextEditingController();
  final _pass2Ctrl = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  bool get _canSubmit =>
      _emailCtrl.text.trim().contains('@') &&
      _nameCtrl.text.trim().isNotEmpty &&
      _pass1Ctrl.text.length >= 6 &&
      _pass2Ctrl.text.length >= 6;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    _pass1Ctrl.dispose();
    _pass2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    if (_pass1Ctrl.text != _pass2Ctrl.text) {
      setState(() => _error = 'Mật khẩu nhập lại không khớp.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final res = await ApiClient.register(
      displayName: _nameCtrl.text,
      email: _emailCtrl.text,
      password: _pass1Ctrl.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.ok) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      widget.onAuthenticated();
    } else {
      setState(() => _error = res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: SafeArea(
        child: Column(
          children: [
            HCHeaderBar(
              title: 'Đăng ký',
              actionText: 'Đăng nhập',
              onAction: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LoginScreen(onAuthenticated: widget.onAuthenticated),
                  ),
                );
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 20),
                    HCInfoEditField(
                      controller: _emailCtrl,
                      hint: 'Email',
                      keyboardType: TextInputType.emailAddress,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 15),
                    HCInfoEditField(
                      controller: _nameCtrl,
                      hint: 'Tên hiển thị',
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 15),
                    HCInfoEditField(
                      controller: _pass1Ctrl,
                      hint: 'Mật khẩu (tối thiểu 6 ký tự)',
                      obscureText: _obscure,
                      onChanged: (_) => setState(() {}),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: HCColors.textSecondary,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                    const SizedBox(height: 15),
                    HCInfoEditField(
                      controller: _pass2Ctrl,
                      hint: 'Nhập lại mật khẩu',
                      obscureText: _obscure,
                      onChanged: (_) => setState(() {}),
                    ),
                    if (_error != null)
                      Container(
                        margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HCColors.errorSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: HCColors.errorRed, fontWeight: FontWeight.w600),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 40, 20, 20),
                      child: HCButton(
                        text: 'ĐĂNG KÝ',
                        level: HCButtonLevel.level1,
                        enabled: _canSubmit,
                        loading: _submitting,
                        onPressed: _submit,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            HCGoogleLoginButton(
              onPressed: _submitting
                  ? () {}
                  : () async {
                      setState(() {
                        _submitting = true;
                        _error = null;
                      });
                      final res = await ApiClient.googleLogin();
                      if (!context.mounted) return;
                      setState(() => _submitting = false);
                      if (res.ok) {
                        Navigator.of(context).popUntil((r) => r.isFirst);
                        widget.onAuthenticated();
                      } else {
                        setState(() => _error = res.message);
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }
}
