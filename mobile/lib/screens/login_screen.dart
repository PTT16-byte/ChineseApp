import 'package:flutter/material.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';
import 'account_skills_screens.dart';
import 'register_screen.dart';

/// 1:1 replica of activity_login.xml
/// - HeaderBar (Back | "Đăng nhập" | "Đăng ký")
/// - InfoEditView: account (Email)
/// - InfoEditView (15dp gap): pwd (Password)
/// - "Quên mật khẩu?" (marginStart 30dp, marginTop 20dp)
/// - HCButton level1 (marginTop 40dp, marginHorizontal 20dp, disabled until inputs filled)
/// - ThirdPartyLoginButton pinned to bottom (marginHorizontal 15dp, marginBottom 15dp)
class LoginScreen extends StatefulWidget {
  final VoidCallback onAuthenticated;
  const LoginScreen({super.key, required this.onAuthenticated});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;
  String? _error;

  bool get _canSubmit =>
      _emailCtrl.text.trim().contains('@') && _passCtrl.text.length >= 6;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final res = await ApiClient.login(
      email: _emailCtrl.text,
      password: _passCtrl.text,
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
              title: 'Đăng nhập',
              actionText: 'Đăng ký',
              onAction: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => RegisterScreen(onAuthenticated: widget.onAuthenticated),
                  ),
                );
              },
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      controller: _passCtrl,
                      hint: 'Mật khẩu',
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
                    Padding(
                      padding: const EdgeInsets.only(left: 30, top: 20),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ForgotPasswordScreen()),
                          );
                        },
                        child: const Text(
                          'Quên mật khẩu?',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: HCColors.textSecondary,
                          ),
                        ),
                      ),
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
                      padding: const EdgeInsets.fromLTRB(20, 40, 20, 0),
                      child: HCButton(
                        text: 'ĐĂNG NHẬP',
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
