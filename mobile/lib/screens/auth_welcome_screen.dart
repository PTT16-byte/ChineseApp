import 'package:flutter/material.dart';
import '../widgets/hc_panda.dart';
import '../widgets/hc_widgets.dart';
import 'login_screen.dart';

/// 1:1 replica of activity_pre_login.xml
/// - Top 76.4% area: centered mascot/logo illustration
/// - Bottom stack (marginHorizontal 20dp, gap 20dp):
///   1) HCButton level1 ("BẮT ĐẦU" -> LoginScreen)
///   2) HCButton level2 ("ĐĂNG NHẬP" -> LoginScreen)
class AuthWelcomeScreen extends StatelessWidget {
  final VoidCallback onAuthenticated;
  const AuthWelcomeScreen({super.key, required this.onAuthenticated});

  void _openLogin(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LoginScreen(onAuthenticated: onAuthenticated),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: SafeArea(
        child: Column(
          children: [
            // Top 76.4% visual zone matching activity_pre_login.xml
            const Expanded(
              flex: 76,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    HCPandaMascot(size: 156, mood: PandaMood.happy),
                    SizedBox(height: 14),
                    Text(
                      'HelloChinese',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        color: HCColors.primary,
                        letterSpacing: 0.3,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Học tiếng Trung dễ dàng mỗi ngày',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: HCColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Bottom CTA buttons matching try_btn (level1) + login_btn (level2)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                children: [
                  HCButton(
                    text: 'BẮT ĐẦU',
                    level: HCButtonLevel.level1,
                    onPressed: () => _openLogin(context),
                  ),
                  const SizedBox(height: 20),
                  HCButton(
                    text: 'ĐĂNG NHẬP',
                    level: HCButtonLevel.level2,
                    onPressed: () => _openLogin(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
