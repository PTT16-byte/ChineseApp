import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../config/app_settings.dart';
import '../db/local_db.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';
import 'account_skills_screens.dart';
import 'gamification_screens.dart';
import 'login_screen.dart';
import 'register_screen.dart';
import 'vocab_hub_screen.dart';

/// Tab 5: "Tôi" — 1:1 replica of fragment_user_center2.xml + layout_user_id_card.xml
class ProfileScreen extends StatefulWidget {
  final VoidCallback onLoggedOut;
  const ProfileScreen({super.key, required this.onLoggedOut});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  int _completedLessons = 0;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final u = await ApiClient.refreshProfile();
    final completed = await LocalDb.getCompletedLessonIds();
    if (!mounted) return;
    setState(() {
      _user = u;
      _completedLessons = completed.length;
    });
  }

  void _openSettingsSheet() async {
    final currentUrl = await ApiConfig.getBaseUrl();
    if (!mounted) return;
    final urlCtrl = TextEditingController(text: currentUrl);
    String syncStatus = '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Cài đặt & Đồng bộ',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Chế độ Tối (Dark Mode)', style: TextStyle(fontWeight: FontWeight.w600)),
                value: AppSettings.instance.darkMode,
                activeTrackColor: HCColors.primary,
                onChanged: (v) async {
                  await AppSettings.instance.setDarkMode(v);
                  setSheetState(() {});
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hiển thị Pinyin', style: TextStyle(fontWeight: FontWeight.w600)),
                value: AppSettings.instance.showPinyin,
                activeTrackColor: HCColors.primary,
                onChanged: (v) async {
                  await AppSettings.instance.setShowPinyin(v);
                  setSheetState(() {});
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: urlCtrl,
                decoration: InputDecoration(
                  labelText: 'Server Backend URL',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 12),
              HCButton(
                text: 'LƯU & ĐỒNG BỘ NGAY',
                onPressed: () async {
                  await ApiConfig.setBaseUrl(urlCtrl.text);
                  final msg = await ApiClient.syncNow();
                  await _loadProfile();
                  setSheetState(() => syncStatus = msg);
                },
              ),
              if (syncStatus.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(syncStatus, style: const TextStyle(fontSize: 13, color: HCColors.primaryDark)),
              ],
              const SizedBox(height: 14),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: HCColors.errorRed,
                  side: const BorderSide(color: HCColors.errorRed),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  await ApiClient.logout();
                  widget.onLoggedOut();
                },
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = (_user?['display_name'] ?? 'Học viên').toString();
    final email = _user?['email']?.toString();
    final isGuest = _user?['is_guest'] == true || email == null;
    final xp = (_user?['xp'] ?? 0) as int;
    final streak = (_user?['streak_days'] ?? 0) as int;
    final coins = (_user?['coins'] ?? 50) as int;

    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: Stack(
        children: [
          // Top decorative gradient header matching bg_me_tab_none_premium
          Container(
            height: 180,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: HCColors.isDark(context)
                    ? [const Color(0xFF007A53), const Color(0xFF161618)]
                    : [const Color(0xFF00D592), const Color(0xFF6CEAC2), Colors.white],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
          ),
          SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadProfile,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 105),
                children: [
                  // Top bar icons (Messages + Settings gear)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.sync, color: Colors.white),
                          tooltip: 'Đồng bộ ngay',
                          onPressed: () async {
                            final msg = await ApiClient.syncNow();
                            await _loadProfile();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.settings, color: Colors.white),
                          tooltip: 'Cài đặt',
                          onPressed: _openSettingsSheet,
                        ),
                      ],
                    ),
                  ),

                  // 1:1 UserIDCard (layout_user_id_card.xml)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          margin: const EdgeInsets.only(top: 35),
                          constraints: const BoxConstraints(minHeight: 171),
                          decoration: BoxDecoration(
                            color: HCColors.card(context),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 14, offset: Offset(0, 4)),
                            ],
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 54, 16, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!isGuest)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.bold,
                                                color: HCColors.text(context),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              email,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color: HCColors.subText(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right, color: HCColors.textSecondary),
                                    ],
                                  )
                                else
                                  // no_user_layout: 2 side-by-side buttons (Đăng ký | Đăng nhập)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: SizedBox(
                                          height: 40,
                                          child: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: HCColors.primary,
                                              foregroundColor: Colors.white,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                            ),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => RegisterScreen(onAuthenticated: _loadProfile),
                                                ),
                                              );
                                            },
                                            child: const Text('Đăng ký', style: TextStyle(fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: SizedBox(
                                          height: 40,
                                          child: ElevatedButton(
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: HCColors.holoGreen,
                                              foregroundColor: HCColors.primaryDark,
                                              elevation: 0,
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                            ),
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => LoginScreen(onAuthenticated: _loadProfile),
                                                ),
                                              );
                                            },
                                            child: const Text('Đăng nhập', style: TextStyle(fontWeight: FontWeight.bold)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 18),
                                // 4 badge counters row (join_days, max_streak, max_xp_day, coins)
                                Row(
                                  children: [
                                    _miniBadge(Icons.calendar_today, '1 ngày', Colors.teal),
                                    _miniBadge(Icons.local_fire_department, '$streak', Colors.deepOrange),
                                    _miniBadge(Icons.bolt, '$xp XP', Colors.amber[800]!),
                                    _miniBadge(Icons.monetization_on, '$coins', Colors.orange),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Overlapping 80x80 avatar on top-left (avatar_base)
                        Positioned(
                          left: 20,
                          top: 0,
                          child: Container(
                            width: 78,
                            height: 78,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 3),
                              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 8)],
                            ),
                            child: CircleAvatar(
                              backgroundColor: HCColors.holoGreen,
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : 'H',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  color: HCColors.primaryDark,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 1:1 Statistics section (FlowerTitle + 2 rows of MeTabStatisticView)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: [
                        const Icon(Icons.spa, color: HCColors.primary, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          'Thống kê',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: HCColors.text(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: _statBox('$xp', 'Tổng điểm XP', false)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const StreakCalendarScreen()),
                                ),
                                child: _statBox('$streak ngày', 'Chuỗi ngày học', true),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: _statBox('$_completedLessons', 'Bài đã hoàn thành', false)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => const VocabHubScreen()),
                                ),
                                child: _statBox('4,997', 'Kho từ vựng HSK', true),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Skill Medals header matching skill_pie_container
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SkillPieScreen()),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.emoji_events, color: Color(0xFFFFC611), size: 20),
                              const SizedBox(width: 6),
                              Text(
                                'Biểu đồ 4 kỹ năng',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: HCColors.text(context),
                                ),
                              ),
                            ],
                          ),
                          const Text(
                            'Xem chi tiết >',
                            style: TextStyle(fontSize: 13, color: HCColors.primary, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const SkillPieScreen()),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: HCColors.surface(context),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _MedalDot(label: 'Nghe', icon: Icons.headphones),
                            _MedalDot(label: 'Nói', icon: Icons.mic),
                            _MedalDot(label: 'Đọc', icon: Icons.menu_book),
                            _MedalDot(label: 'Viết', icon: Icons.edit),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: HCColors.surface(context),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.manage_accounts_rounded, color: HCColors.primary),
                            title: Text('Quản lý Tài khoản', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(context))),
                            subtitle: Text('Đổi tên hiển thị & mật khẩu', style: TextStyle(fontSize: 12, color: HCColors.subText(context))),
                            trailing: Icon(Icons.chevron_right, color: HCColors.subText(context)),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AccountManageScreen(currentName: name, email: email),
                                ),
                              );
                              _loadProfile();
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.tune_rounded, color: Color(0xFF4285F4)),
                            title: Text('Hiển thị & Nhắc học', style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(context))),
                            subtitle: Text('Cỡ chữ Hán, Giản/Phồn thể, Nhắc giờ học', style: TextStyle(fontSize: 12, color: HCColors.subText(context))),
                            trailing: Icon(Icons.chevron_right, color: HCColors.subText(context)),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const DisplayReminderSettingsScreen()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniBadge(IconData icon, String text, Color color) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HCColors.text(context)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statBox(String numText, String label, bool hasArrow) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        color: HCColors.surface(context),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  numText,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: HCColors.text(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: HCColors.subText(context)),
                ),
              ],
            ),
          ),
          if (hasArrow) Icon(Icons.chevron_right, size: 20, color: HCColors.subText(context)),
        ],
      ),
    );
  }
}

class _MedalDot extends StatelessWidget {
  final String label;
  final IconData icon;
  const _MedalDot({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: HCColors.holoGreen,
          child: Icon(icon, color: HCColors.primaryDark, size: 20),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
