import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../config/app_settings.dart';
import '../services/api_client.dart';
import '../services/notification_service.dart';
import '../widgets/hc_widgets.dart';

// ---------------------------------------------------------------------------
// 1. ACCOUNT MANAGEMENT (Đổi tên & Đổi mật khẩu — SetName / SetPassword)
// ---------------------------------------------------------------------------
class AccountManageScreen extends StatefulWidget {
  final String currentName;
  final String? email;
  const AccountManageScreen({super.key, required this.currentName, this.email});

  @override
  State<AccountManageScreen> createState() => _AccountManageScreenState();
}

class _AccountManageScreenState extends State<AccountManageScreen> {
  late TextEditingController _nameCtrl;
  final _oldPassCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _savingName = false;
  bool _savingPass = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.currentName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _oldPassCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _savingName = true);
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .patch(
            Uri.parse('$base/v1/auth/profile'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'display_name': name}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        await ApiClient.refreshProfile();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã cập nhật tên hiển thị!')),
          );
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _savingName = false);
  }

  Future<void> _changePassword() async {
    if (_oldPassCtrl.text.isEmpty || _newPassCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mật khẩu mới cần tối thiểu 6 ký tự.')),
      );
      return;
    }
    setState(() => _savingPass = true);
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/change-password'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'old_password': _oldPassCtrl.text,
              'new_password': _newPassCtrl.text,
            }),
          )
          .timeout(const Duration(seconds: 8));
      final body = jsonDecode(res.body);
      final msg = (body is Map ? (body['message'] ?? body['detail']) : null)?.toString() ?? 'Lỗi hệ thống';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
        if (res.statusCode == 200) {
          _oldPassCtrl.clear();
          _newPassCtrl.clear();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Không kết nối được server: $e')));
      }
    }
    if (mounted) setState(() => _savingPass = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Quản lý Tài khoản', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: HCColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: HCColors.border(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Tên hiển thị', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: HCColors.text(context))),
                if (widget.email != null) ...[
                  const SizedBox(height: 4),
                  Text('Email: ${widget.email}', style: TextStyle(fontSize: 13, color: HCColors.subText(context))),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  style: TextStyle(color: HCColors.text(context)),
                  decoration: InputDecoration(
                    hintText: 'Nhập tên mới...',
                    filled: true,
                    fillColor: HCColors.input(context),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                HCButton(text: 'LƯU TÊN MỚI', loading: _savingName, onPressed: _saveName),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: HCColors.card(context),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: HCColors.border(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Đổi mật khẩu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: HCColors.text(context))),
                const SizedBox(height: 12),
                TextField(
                  controller: _oldPassCtrl,
                  obscureText: true,
                  style: TextStyle(color: HCColors.text(context)),
                  decoration: InputDecoration(
                    hintText: 'Mật khẩu hiện tại',
                    hintStyle: TextStyle(color: HCColors.subText(context)),
                    filled: true,
                    fillColor: HCColors.input(context),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _newPassCtrl,
                  obscureText: true,
                  style: TextStyle(color: HCColors.text(context)),
                  decoration: InputDecoration(
                    hintText: 'Mật khẩu mới (tối thiểu 6 ký tự)',
                    hintStyle: TextStyle(color: HCColors.subText(context)),
                    filled: true,
                    fillColor: HCColors.input(context),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),
                HCButton(text: 'CẬP NHẬT MẬT KHẨU', loading: _savingPass, onPressed: _changePassword),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. FORGOT PASSWORD 2-STEP FLOW (ForgotPassword1 & ForgotPassword2)
// ---------------------------------------------------------------------------
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  bool _step2 = false;
  bool _busy = false;
  String? _infoMsg;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _requestOtp() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty) return;
    setState(() {
      _busy = true;
      _infoMsg = null;
    });
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/forgot-password'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'email': email}),
          )
          .timeout(const Duration(seconds: 8));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200) {
        final otp = body['otp_preview']?.toString() ?? '';
        setState(() {
          _step2 = true;
          _infoMsg = 'Mã OTP khôi phục của bạn: $otp (hiệu lực 15 phút)';
          _otpCtrl.text = otp;
        });
      } else {
        setState(() => _infoMsg = (body['detail'] ?? 'Email không tồn tại').toString());
      }
    } catch (e) {
      setState(() => _infoMsg = 'Lỗi kết nối: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resetPassword() async {
    if (_otpCtrl.text.trim().isEmpty || _newPassCtrl.text.length < 6) {
      setState(() => _infoMsg = 'Nhập đủ mã OTP và mật khẩu mới (≥ 6 ký tự).');
      return;
    }
    setState(() => _busy = true);
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/reset-password'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': _emailCtrl.text.trim(),
              'code': _otpCtrl.text.trim(),
              'new_password': _newPassCtrl.text,
            }),
          )
          .timeout(const Duration(seconds: 8));
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode == 200 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text((body['message'] ?? 'Đặt lại mật khẩu thành công!').toString())),
        );
        Navigator.pop(context);
        return;
      }
      setState(() => _infoMsg = (body['detail'] ?? 'Mã OTP không hợp lệ').toString());
    } catch (e) {
      setState(() => _infoMsg = 'Lỗi kết nối: $e');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Quên mật khẩu', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _step2 ? 'Bước 2: Nhập mã OTP & Mật khẩu mới' : 'Bước 1: Nhập Email đã đăng ký',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: HCColors.text(context)),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _emailCtrl,
              enabled: !_step2,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: HCColors.text(context)),
              decoration: InputDecoration(
                hintText: 'Email tài khoản',
                filled: true,
                fillColor: HCColors.input(context),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            if (_step2) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otpCtrl,
                keyboardType: TextInputType.number,
                style: TextStyle(color: HCColors.text(context)),
                decoration: InputDecoration(
                  hintText: 'Mã OTP 6 chữ số',
                  filled: true,
                  fillColor: HCColors.input(context),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                style: TextStyle(color: HCColors.text(context)),
                decoration: InputDecoration(
                  hintText: 'Mật khẩu mới (tối thiểu 6 ký tự)',
                  filled: true,
                  fillColor: HCColors.input(context),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ],
            if (_infoMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HCColors.holoBg(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_infoMsg!, style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(context))),
              ),
            ],
            const SizedBox(height: 20),
            HCButton(
              text: _step2 ? 'ĐẶT LẠI MẬT KHẨU' : 'NHẬN MÃ OTP',
              loading: _busy,
              onPressed: _step2 ? _resetPassword : _requestOtp,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. DISPLAY & REMINDER SETTINGS (Cỡ chữ Hán, Giản/Phồn thể, Nhắc giờ học)
// ---------------------------------------------------------------------------
class DisplayReminderSettingsScreen extends StatefulWidget {
  const DisplayReminderSettingsScreen({super.key});

  @override
  State<DisplayReminderSettingsScreen> createState() => _DisplayReminderSettingsScreenState();
}

class _DisplayReminderSettingsScreenState extends State<DisplayReminderSettingsScreen> {
  Future<void> _toggleReminder(bool enabled) async {
    final s = AppSettings.instance;
    if (enabled) {
      final granted = await NotificationService.requestPermissions();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Bạn chưa cấp quyền Thông báo. Hãy bật quyền trong Cài đặt ứng dụng Android.'),
            ),
          );
        }
        return;
      }
      await s.setReminder(enabled: true);
      await NotificationService.scheduleDailyReminder(hour: s.reminderHour, minute: s.reminderMinute);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã bật nhắc học nền mỗi ngày lúc ${s.reminderTimeLabel}')),
        );
      }
    } else {
      await s.setReminder(enabled: false);
      await NotificationService.cancelDailyReminder();
    }
  }

  Future<void> _pickReminderTime() async {
    final s = AppSettings.instance;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
    );
    if (picked != null) {
      final granted = await NotificationService.requestPermissions();
      await s.setReminder(enabled: true, hour: picked.hour, minute: picked.minute);
      if (granted) {
        await NotificationService.scheduleDailyReminder(hour: picked.hour, minute: picked.minute);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              granted
                  ? 'Đã đặt báo thức nhắc học nền lúc ${s.reminderTimeLabel} mỗi ngày'
                  : 'Đã lưu giờ ${s.reminderTimeLabel}, hãy cấp quyền Thông báo để nhận nhắc nền.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _testBackgroundNotif() async {
    final ok = await NotificationService.scheduleTestIn5Seconds();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã hẹn thông báo thử sau 5 giây! Bạn có thể tắt app ngay để kiểm tra.'
              : 'Chưa được cấp quyền Thông báo trên thiết bị.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppSettings.instance,
      builder: (ctx, _) {
        final s = AppSettings.instance;
        final previewZh = AppSettings.formatZh('学习汉语很有趣！');
        return Scaffold(
          backgroundColor: HCColors.bgSoft(ctx),
          appBar: AppBar(
            backgroundColor: HCColors.card(ctx),
            elevation: 0,
            iconTheme: IconThemeData(color: HCColors.text(ctx)),
            title: Text('Hiển thị & Nhắc học', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(ctx))),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Live preview card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: HCColors.card(ctx),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: HCColors.primary, width: 1.5),
                ),
                child: Column(
                  children: [
                    Text('Xem trước hiển thị chữ Hán', style: TextStyle(fontSize: 12, color: HCColors.subText(ctx))),
                    const SizedBox(height: 8),
                    Text(
                      previewZh,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26 * s.hanziScale,
                        fontWeight: FontWeight.w900,
                        color: HCColors.text(ctx),
                      ),
                    ),
                    if (s.showPinyin) ...[
                      const SizedBox(height: 4),
                      const Text('Xuéxí Hànyǔ hěn yǒuqù!', style: TextStyle(color: HCColors.primary, fontWeight: FontWeight.w700)),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Script & Display toggles
              Container(
                decoration: BoxDecoration(
                  color: HCColors.card(ctx),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text('Chế độ Tối (Dark Mode)', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(ctx))),
                      value: s.darkMode,
                      activeTrackColor: HCColors.primary,
                      onChanged: (v) => s.setDarkMode(v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text('Hiển thị Pinyin', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(ctx))),
                      value: s.showPinyin,
                      activeTrackColor: HCColors.primary,
                      onChanged: (v) => s.setShowPinyin(v),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text('Chữ Phồn thể (繁體中文)', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(ctx))),
                      subtitle: Text(
                        s.traditionalChinese ? 'Đang dùng: Phồn thể (漢語)' : 'Đang dùng: Giản thể (汉语)',
                        style: TextStyle(fontSize: 12, color: HCColors.subText(ctx)),
                      ),
                      value: s.traditionalChinese,
                      activeTrackColor: HCColors.primary,
                      onChanged: (v) => s.setTraditionalChinese(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Hanzi font size slider
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: HCColors.card(ctx),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Cỡ chữ Hán', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: HCColors.text(ctx))),
                        Text('${(s.hanziScale * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800, color: HCColors.primary)),
                      ],
                    ),
                    Slider(
                      value: s.hanziScale,
                      min: 0.85,
                      max: 1.4,
                      divisions: 11,
                      activeColor: HCColors.primary,
                      onChanged: (v) => s.setHanziScale(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Daily Study Reminder
              Container(
                decoration: BoxDecoration(
                  color: HCColors.card(ctx),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text('Nhắc giờ học hàng ngày', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(ctx))),
                      subtitle: Text(
                        s.reminderEnabled ? 'Đang bật: nhắc nền lúc ${s.reminderTimeLabel} mỗi ngày' : 'Đang tắt',
                        style: TextStyle(fontSize: 12, color: HCColors.subText(ctx)),
                      ),
                      value: s.reminderEnabled,
                      activeTrackColor: HCColors.primary,
                      onChanged: _toggleReminder,
                    ),
                    if (s.reminderEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.alarm_rounded, color: HCColors.primary),
                        title: Text('Chọn giờ nhắc', style: TextStyle(color: HCColors.text(ctx), fontWeight: FontWeight.w600)),
                        trailing: Text(
                          s.reminderTimeLabel,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: HCColors.primary),
                        ),
                        onTap: _pickReminderTime,
                      ),
                    ],
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.notifications_active_outlined, color: Color(0xFFFF9800)),
                      title: Text('Gửi thông báo thử (sau 5 giây)', style: TextStyle(color: HCColors.text(ctx), fontWeight: FontWeight.w600)),
                      subtitle: Text('Xin quyền Android 13+ & kiểm tra đẩy nền khi tắt app', style: TextStyle(fontSize: 12, color: HCColors.subText(ctx))),
                      trailing: const Icon(Icons.send_rounded, size: 18, color: Color(0xFFFF9800)),
                      onTap: _testBackgroundNotif,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 4. 4-SKILL RADAR / PIE CHART SCREEN (AllSkillPieActivity 1:1)
// ---------------------------------------------------------------------------
class SkillPieScreen extends StatefulWidget {
  const SkillPieScreen({super.key});

  @override
  State<SkillPieScreen> createState() => _SkillPieScreenState();
}

class _SkillPieScreenState extends State<SkillPieScreen> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(
            Uri.parse('$base/v1/profile/skills'),
            headers: {if (token != null) 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        _data = jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    _data ??= {
      'listening': 40,
      'speaking': 32,
      'reading': 48,
      'writing': 36,
      'overall': 39,
      'lessons_completed': 0,
      'srs_cards_reviewed': 0,
      'legendary_units': 0,
      'avg_accuracy': 80,
    };
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final l = (_data?['listening'] as num?)?.toDouble() ?? 30;
    final s = (_data?['speaking'] as num?)?.toDouble() ?? 30;
    final r = (_data?['reading'] as num?)?.toDouble() ?? 30;
    final w = (_data?['writing'] as num?)?.toDouble() ?? 30;
    final overall = (_data?['overall'] as num?)?.toInt() ?? 30;

    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Biểu đồ 4 Kỹ năng', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: HCColors.card(context),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: HCColors.border(context)),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Tổng quan năng lực: $overall / 100',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: 240,
                        height: 240,
                        child: CustomPaint(
                          painter: _FourSkillRadarPainter(
                            listening: l / 100,
                            speaking: s / 100,
                            reading: r / 100,
                            writing: w / 100,
                            isDark: HCColors.isDark(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _skillBar(context, 'Nghe (Listening)', l.toInt(), const Color(0xFF4285F4), Icons.headphones_rounded),
                const SizedBox(height: 10),
                _skillBar(context, 'Nói (Speaking)', s.toInt(), const Color(0xFFFF5722), Icons.mic_rounded),
                const SizedBox(height: 10),
                _skillBar(context, 'Đọc (Reading)', r.toInt(), const Color(0xFF00D592), Icons.menu_book_rounded),
                const SizedBox(height: 10),
                _skillBar(context, 'Viết (Writing)', w.toInt(), const Color(0xFF9C27B0), Icons.draw_rounded),
              ],
            ),
    );
  }

  Widget _skillBar(BuildContext ctx, String label, int val, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: HCColors.card(ctx),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(ctx)))),
              Text('$val%', style: TextStyle(fontWeight: FontWeight.w900, color: color)),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: (val / 100).clamp(0.0, 1.0),
            minHeight: 8,
            backgroundColor: HCColors.border(ctx),
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ],
      ),
    );
  }
}

class _FourSkillRadarPainter extends CustomPainter {
  final double listening;
  final double speaking;
  final double reading;
  final double writing;
  final bool isDark;

  _FourSkillRadarPainter({
    required this.listening,
    required this.speaking,
    required this.reading,
    required this.writing,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.36;
    final gridPaint = Paint()
      ..color = isDark ? const Color(0xFF3E3E44) : const Color(0xFFD8DEE6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    // 4 concentric diamonds
    for (int step = 1; step <= 4; step++) {
      final r = radius * (step / 4);
      final p = Path()
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r, center.dy)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r, center.dy)
        ..close();
      canvas.drawPath(p, gridPaint);
    }
    canvas.drawLine(Offset(center.dx, center.dy - radius), Offset(center.dx, center.dy + radius), gridPaint);
    canvas.drawLine(Offset(center.dx - radius, center.dy), Offset(center.dx + radius, center.dy), gridPaint);

    // Skill polygon (Top=Nghe, Right=Nói, Bottom=Đọc, Left=Viết)
    final pTop = Offset(center.dx, center.dy - radius * max(0.15, listening));
    final pRight = Offset(center.dx + radius * max(0.15, speaking), center.dy);
    final pBottom = Offset(center.dx, center.dy + radius * max(0.15, reading));
    final pLeft = Offset(center.dx - radius * max(0.15, writing), center.dy);

    final poly = Path()
      ..moveTo(pTop.dx, pTop.dy)
      ..lineTo(pRight.dx, pRight.dy)
      ..lineTo(pBottom.dx, pBottom.dy)
      ..lineTo(pLeft.dx, pLeft.dy)
      ..close();

    canvas.drawPath(poly, Paint()..color = HCColors.primary.withValues(alpha: 0.28)..style = PaintingStyle.fill);
    canvas.drawPath(poly, Paint()..color = HCColors.primary..style = PaintingStyle.stroke..strokeWidth = 2.6);

    for (final pt in [pTop, pRight, pBottom, pLeft]) {
      canvas.drawCircle(pt, 5, Paint()..color = HCColors.primary);
    }

    _drawLabel(canvas, 'Nghe', Offset(center.dx, center.dy - radius - 18));
    _drawLabel(canvas, 'Nói', Offset(center.dx + radius + 22, center.dy));
    _drawLabel(canvas, 'Đọc', Offset(center.dx, center.dy + radius + 18));
    _drawLabel(canvas, 'Viết', Offset(center.dx - radius - 22, center.dy));
  }

  void _drawLabel(Canvas canvas, String text, Offset pos) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : HCColors.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pos.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _FourSkillRadarPainter oldDelegate) => true;
}
