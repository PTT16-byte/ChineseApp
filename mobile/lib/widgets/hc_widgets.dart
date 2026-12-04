import 'package:flutter/material.dart';
import '../config/app_settings.dart';

class HCColors {
  static const primary = Color(0xFF00D592);
  static const primaryDark = Color(0xFF00AF78);
  static const holoGreen = Color(0xFFCDF7EA);
  static const disabledBg = Color(0xFFE5E5E5);
  static const disabledShadow = Color(0xFFD0D0D0);
  static const disabledText = Color(0xFFA0A0A0);
  static const inputBg = Color(0xFFF2F2F2);
  static const textPrimary = Color(0xFF222222);
  static const textSecondary = Color(0xFF888888);
  static const errorRed = Color(0xFFE24646);
  static const error = errorRed;
  static const errorSoft = Color(0xFFFFE9E9);

  // Theme-aware HelloChinese Light/Dark helpers (from res/values/colors.xml)
  static bool isDark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;
  static Color bg(BuildContext context) => isDark(context) ? const Color(0xFF161618) : Colors.white;
  static Color bgSoft(BuildContext context) => isDark(context) ? const Color(0xFF161618) : const Color(0xFFF6F6F6);
  static Color card(BuildContext context) => isDark(context) ? const Color(0xFF252525) : Colors.white;
  static Color surface(BuildContext context) => isDark(context) ? const Color(0xFF252525) : const Color(0xFFF6F6F6);
  static Color input(BuildContext context) => isDark(context) ? const Color(0xFF333333) : inputBg;
  static Color text(BuildContext context) => isDark(context) ? Colors.white : textPrimary;
  static Color subText(BuildContext context) => isDark(context) ? const Color(0xFFA8A8B0) : textSecondary;
  static Color tabBar(BuildContext context) => isDark(context) ? const Color(0xFF222222) : Colors.white;
  static Color holoBg(BuildContext context) => isDark(context) ? const Color(0xFF175743) : holoGreen;
  static Color errorBg(BuildContext context) => isDark(context) ? const Color(0xFF402323) : errorSoft;
  static Color border(BuildContext context) => isDark(context) ? const Color(0xFF3A3A3E) : const Color(0xFFE5E5E5);
}

enum HCButtonLevel { level1, level2 }

/// 1:1 replica of com.wgr.ui.common.HCButton (pill 3D button with normal/disable states)
class HCButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final HCButtonLevel level;
  final bool enabled;
  final bool loading;

  const HCButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.level = HCButtonLevel.level1,
    this.enabled = true,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final isEnabled = enabled && !loading && onPressed != null;
    final Color bg;
    final Color shadow;
    final Color fg;

    if (!isEnabled) {
      bg = HCColors.disabledBg;
      shadow = HCColors.disabledShadow;
      fg = HCColors.disabledText;
    } else if (level == HCButtonLevel.level1) {
      bg = HCColors.primary;
      shadow = HCColors.primaryDark;
      fg = Colors.white;
    } else {
      bg = HCColors.holoGreen;
      shadow = const Color(0xFFA3F1D9);
      fg = HCColors.primaryDark;
    }

    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: shadow,
        borderRadius: BorderRadius.circular(27),
      ),
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(27),
        child: InkWell(
          borderRadius: BorderRadius.circular(27),
          onTap: isEnabled ? onPressed : null,
          child: Center(
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
                  )
                : Text(
                    text,
                    style: TextStyle(
                      color: fg,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.4,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// 1:1 replica of com.hellochinese.profile.view.HeaderBar
class HCHeaderBar extends StatelessWidget {
  final String title;
  final String? actionText;
  final VoidCallback? onAction;

  const HCHeaderBar({
    super.key,
    required this.title,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: Icon(Icons.arrow_back_ios_new, size: 20, color: HCColors.text(context)),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: HCColors.text(context),
            ),
          ),
          if (actionText != null && onAction != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onAction,
                child: Text(
                  actionText!,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: HCColors.primaryDark,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 1:1 replica of com.hellochinese.views.InfoEditView (@style/InfoEditText)
class HCInfoEditField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final bool obscureText;
  final TextInputType keyboardType;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;

  const HCInfoEditField({
    super.key,
    required this.controller,
    required this.hint,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.suffixIcon,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: HCColors.input(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: controller,
        obscureText: obscureText,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: HCColors.text(context),
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: HCColors.subText(context),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          suffixIcon: suffixIcon,
        ),
      ),
    );
  }
}

/// 1:1 replica of layout_third_party_login_button.xml (54dp pill, 27dp radius, 6dp elevation)
class HCGoogleLoginButton extends StatelessWidget {
  final VoidCallback onPressed;
  const HCGoogleLoginButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
      child: Material(
        elevation: 6,
        shadowColor: Colors.black26,
        color: Colors.white,
        borderRadius: BorderRadius.circular(27),
        child: InkWell(
          borderRadius: BorderRadius.circular(27),
          onTap: onPressed,
          child: SizedBox(
            height: 54,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned(
                  left: 15,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F2F2),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Center(
                      child: Text(
                        'G',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF4285F4),
                        ),
                      ),
                    ),
                  ),
                ),
                const Text(
                  'Đăng nhập bằng Google',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: HCColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 1:1 HelloChinese 3D Tactile Option Card (bottom depth shadow + press sink)
class HCTactileCard extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool selected;
  final bool? isCorrectState; // null = neutral, true = green, false = red
  final EdgeInsetsGeometry padding;

  const HCTactileCard({
    super.key,
    required this.child,
    this.onTap,
    this.selected = false,
    this.isCorrectState,
    this.padding = const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
  });

  @override
  State<HCTactileCard> createState() => _HCTactileCardState();
}

class _HCTactileCardState extends State<HCTactileCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final dark = HCColors.isDark(context);
    Color bg = HCColors.card(context);
    Color border = HCColors.border(context);
    Color depth = dark ? const Color(0xFF141416) : const Color(0xFFD4D8DE);

    if (widget.isCorrectState == true) {
      bg = HCColors.holoBg(context);
      border = HCColors.primary;
      depth = HCColors.primaryDark;
    } else if (widget.isCorrectState == false) {
      bg = HCColors.errorBg(context);
      border = HCColors.errorRed;
      depth = const Color(0xFFA92C2C);
    } else if (widget.selected) {
      bg = HCColors.holoBg(context);
      border = HCColors.primary;
      depth = HCColors.primaryDark;
    }

    final lift = _pressed ? 1.0 : 4.0;
    return GestureDetector(
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        margin: EdgeInsets.only(top: _pressed ? 3.0 : 0.0, bottom: _pressed ? 0.0 : 3.0),
        padding: widget.padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: widget.selected || widget.isCorrectState != null ? 2.2 : 1.6),
          boxShadow: [
            BoxShadow(
              color: depth,
              offset: Offset(0, lift),
              blurRadius: 0,
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

/// Global Hanzi Text widget that automatically respects AppSettings.hanziScale & Simplified/Traditional toggle.
class HCZhText extends StatelessWidget {
  final String text;
  final double baseSize;
  final FontWeight fontWeight;
  final Color? color;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const HCZhText(
    this.text, {
    super.key,
    required this.baseSize,
    this.fontWeight = FontWeight.w800,
    this.color,
    this.textAlign,
    this.maxLines,
    this.overflow,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (ctx, _) {
        final s = AppSettings.instance;
        return Text(
          AppSettings.formatZh(text),
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
          style: TextStyle(
            fontSize: baseSize * s.hanziScale,
            fontWeight: fontWeight,
            color: color ?? HCColors.text(ctx),
          ),
        );
      },
    );
  }
}
