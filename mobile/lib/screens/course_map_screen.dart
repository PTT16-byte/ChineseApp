import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';
import '../models/course_models.dart';
import '../services/api_client.dart';
import '../services/sfx_service.dart';
import '../widgets/hc_panda.dart';
import '../widgets/hc_widgets.dart';
import 'gamification_screens.dart';
import 'lesson_player_screen.dart';
import 'social_challenge_screens.dart';

/// Tab 1: "Học" — 1:1 replica of hc3_home_fragment.xml + layout_entrance_bar.xml
/// + winding S-curve 3D circular path nodes + CourseWindowDisplayLayout popover card
class CourseMapScreen extends StatefulWidget {
  const CourseMapScreen({super.key});

  @override
  State<CourseMapScreen> createState() => _CourseMapScreenState();
}

class _CourseMapScreenState extends State<CourseMapScreen> {
  final _scrollCtrl = ScrollController();
  late Future<List<UnitItem>> _unitsFuture;
  Map<String, dynamic>? _user;
  Set<String> _legendaryUnits = {};
  Set<String> _claimedChests = {};
  String _selectedCourseId = 'course_hsk1_vi';
  String _selectedCourseLabel = 'HSK 1';

  static const _coursesList = [
    (id: 'course_hsk1_vi', label: 'HSK 1', title: 'Tiếng Trung HSK 1 (150 từ)', sub: 'Sơ cấp 1 • 10 Chương'),
    (id: 'course_hsk2_vi', label: 'HSK 2', title: 'Tiếng Trung HSK 2 (150 từ)', sub: 'Sơ cấp 2 • 10 Chương'),
    (id: 'course_hsk3_vi', label: 'HSK 3', title: 'Tiếng Trung HSK 3 (300 từ)', sub: 'Trung cấp 1 • 20 Chương'),
    (id: 'course_hsk4_vi', label: 'HSK 4', title: 'Tiếng Trung HSK 4 (600 từ)', sub: 'Trung cấp 2 • 40 Chương'),
    (id: 'course_hsk5_vi', label: 'HSK 5', title: 'Tiếng Trung HSK 5 (1,300 từ)', sub: 'Cao cấp 1 • 86 Chương'),
    (id: 'course_hsk6_vi', label: 'HSK 6', title: 'Tiếng Trung HSK 6 (2,500 từ)', sub: 'Cao cấp 2 • 166 Chương'),
  ];

  static const _unitPalettes = [
    (main: Color(0xFF00D592), dark: Color(0xFF00AF78)),
    (main: Color(0xFF29B6F6), dark: Color(0xFF0288D1)),
    (main: Color(0xFFFF9800), dark: Color(0xFFE65100)),
    (main: Color(0xFFAB47BC), dark: Color(0xFF7B1FA2)),
  ];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _loadAll() {
    _unitsFuture = ApiClient.fetchCourseUnits(courseId: _selectedCourseId);
    ApiClient.refreshProfile().then((u) {
      if (mounted) setState(() => _user = u);
    });
    _loadMastery();
    _loadClaimedChests();
  }

  Future<void> _loadClaimedChests() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('claimed_chests') ?? const [];
    if (mounted) setState(() => _claimedChests = list.toSet());
  }

  Future<void> _openRewardChest(UnitItem unit, bool allDone) async {
    if (!allDone) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hoàn thành hết các bài trong Chương này để mở Rương thưởng +25 Xu!')),
      );
      return;
    }
    if (_claimedChests.contains(unit.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn đã mở Rương quà của Chương này rồi!')),
      );
      return;
    }

    SfxService.chest();
    final updated = {..._claimedChests, unit.id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('claimed_chests', updated.toList());
    setState(() => _claimedChests = updated);

    try {
      final token = await ApiClient.ensureGuestSession();
      if (token != null && token != 'offline_guest') {
        final base = await ApiConfig.getBaseUrl();
        await http.post(
          Uri.parse('$base/v1/games/reward'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'game_type': 'unit_chest', 'score': 250, 'hsk_level': 1}),
        );
      }
    } catch (_) {}

    if (!mounted) return;
    await showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: HCColors.card(dCtx),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const HCPandaMascot(size: 112, mood: PandaMood.cheer),
            const SizedBox(height: 10),
            Text(
              'Mở Rương Thành Công!',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: HCColors.text(dCtx)),
            ),
            const SizedBox(height: 6),
            const Text(
              '+25 XP  •  +10 Xu thưởng',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFFFFB300)),
            ),
            const SizedBox(height: 16),
            HCButton(
              text: 'NHẬN QUÀ',
              onPressed: () => Navigator.pop(dCtx),
            ),
          ],
        ),
      ),
    );
    _reload();
  }

  Future<void> _loadMastery() async {
    try {
      final token = await ApiClient.ensureGuestSession();
      if (token == null || token == 'offline_guest') return;
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/units/mastery'), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200 && mounted) {
        final raw = jsonDecode(res.body) as List<dynamic>;
        final leg = <String>{};
        for (final item in raw) {
          final m = item as Map<String, dynamic>;
          if ((m['legendary_level'] as num? ?? 0) >= 1) {
            leg.add(m['unit_id'].toString());
          }
        }
        setState(() => _legendaryUnits = leg);
      }
    } catch (_) {}
  }

  Future<void> _openUnitChallenge(UnitItem unit, String mode) async {
    final passed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => UnitChallengeScreen(
          unitId: unit.id,
          unitTitle: unit.title,
          mode: mode,
        ),
      ),
    );
    if (passed == true) _reload();
  }

  void _reload() {
    setState(() {
      _loadAll();
    });
  }

  void _openCourseSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Chọn khóa học (HSK 1 – 6)', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              ..._coursesList.map((c) {
                final active = c.id == _selectedCourseId;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: active ? HCColors.primary : HCColors.holoGreen,
                    child: Text(
                      c.label.replaceAll('HSK ', ''),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: active ? Colors.white : HCColors.primaryDark,
                      ),
                    ),
                  ),
                  title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(c.sub),
                  trailing: active ? const Icon(Icons.check_circle, color: HCColors.primary) : null,
                  onTap: () {
                    setState(() {
                      _selectedCourseId = c.id;
                      _selectedCourseLabel = c.label;
                      _unitsFuture = ApiClient.fetchCourseUnits(courseId: _selectedCourseId);
                    });
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  /// 1:1 CourseWindowDisplayLayout popover (layout_course_path_window_view.xml)
  void _openLessonPopover(
    LessonItem lesson,
    UnitItem unit,
    Color mainColor,
    Color darkColor,
    bool isLockedVip,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          decoration: BoxDecoration(
            color: isLockedVip ? const Color(0xFF222222) : mainColor,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6))],
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    isLockedVip
                        ? Icons.workspace_premium
                        : (lesson.lessonType == 'review' ? Icons.auto_awesome : Icons.menu_book),
                    color: isLockedVip ? const Color(0xFFFFE600) : Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isLockedVip
                        ? 'NỘI DUNG PREMIUM'
                        : (lesson.lessonType == 'review' ? 'ÔN TẬP CHƯƠNG' : 'BÀI HỌC CHÍNH'),
                    style: TextStyle(
                      color: isLockedVip ? const Color(0xFFFFE600) : Colors.white.withValues(alpha: 0.9),
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '+${lesson.xpReward} XP',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                lesson.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                unit.subtitle.isNotEmpty ? unit.subtitle : unit.title,
                style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 15),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isLockedVip ? const Color(0xFFFFE600) : Colors.white,
                    foregroundColor: isLockedVip ? const Color(0xFF161618) : darkColor,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    if (isLockedVip) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Unit này yêu cầu gói Premium. Nâng cấp ở tab Tôi!')),
                      );
                      return;
                    }
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => LessonPlayerScreen(lesson: lesson)),
                    );
                    _reload();
                  },
                  child: Text(
                    isLockedVip
                        ? 'MỞ KHÓA PREMIUM'
                        : (lesson.completed ? 'ÔN LẠI BÀI HỌC' : 'BẮT ĐẦU (+${lesson.xpReward} XP)'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openUnitTips(UnitItem unit) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.lightbulb, color: HCColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mẹo & Ghi chú: ${unit.title}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Từ vựng trọng tâm: ${unit.subtitle}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: HCColors.primaryDark),
            ),
            const SizedBox(height: 10),
            const Text(
              '• Chú ý thanh điệu tiếng Trung (4 thanh + thanh nhẹ).\n'
              '• Luyện đọc to từng câu và hoàn thành bài ôn tập cuối chương để ghi nhớ lâu hơn.',
              style: TextStyle(fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final streak = (_user?['streak_days'] ?? 0) as int;
    final coins = (_user?['coins'] ?? 50) as int;

    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                // 1:1 EntranceBar (layout_entrance_bar.xml — 44dp height + 1dp divider)
                SizedBox(
                  height: 50,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        // Left: Course Selector
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: _openCourseSelector,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                            child: Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: HCColors.holoGreen,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Center(
                                    child: Text(
                                      '汉',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: HCColors.primaryDark,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _selectedCourseLabel,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                    color: HCColors.text(context),
                                  ),
                                ),
                                Icon(Icons.keyboard_arrow_down, size: 20, color: HCColors.subText(context)),
                              ],
                            ),
                          ),
                        ),
                        const Spacer(),
                        // Right: StreakFireView + CoinLayout (tappable -> Calendar & CoinShop)
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const StreakCalendarScreen()),
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF3E0),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.local_fire_department, color: Colors.deepOrange, size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  '$streak',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: HCColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const CoinShopScreen()),
                            );
                            _reload();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF8E1),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.monetization_on, color: Color(0xFFFFB300), size: 20),
                                const SizedBox(width: 4),
                                Text(
                                  '$coins',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: HCColors.textPrimary,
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
                Container(
                  height: 1,
                  color: (HCColors.isDark(context) ? Colors.white : Colors.black).withValues(alpha: 0.1),
                ),

                // Winding Path Body
                Expanded(
                  child: FutureBuilder<List<UnitItem>>(
                    future: _unitsFuture,
                    builder: (context, snap) {
                      if (snap.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final units = snap.data ?? [];
                      // Find first uncompleted lesson to highlight as "BẮT ĐẦU"
                      String? currentLessonId;
                      for (final u in units) {
                        for (final l in u.lessons) {
                          if (!l.completed) {
                            currentLessonId ??= l.id;
                          }
                        }
                      }

                      return RefreshIndicator(
                        onRefresh: () async => _reload(),
                        child: ListView.builder(
                          controller: _scrollCtrl,
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                          itemCount: units.length,
                          itemBuilder: (context, uIdx) {
                            final unit = units[uIdx];
                            final isLegendary = _legendaryUnits.contains(unit.id);
                            final allDone = unit.lessons.isNotEmpty && unit.lessons.every((l) => l.completed);
                            final palette = isLegendary
                                ? (main: const Color(0xFFFFB300), dark: const Color(0xFFE68A00))
                                : _unitPalettes[uIdx % _unitPalettes.length];

                            return Column(
                              children: [
                                // Colored Unit Header Banner
                                Container(
                                  margin: const EdgeInsets.only(bottom: 24, top: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                  decoration: BoxDecoration(
                                    color: palette.main,
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: [
                                      BoxShadow(
                                        color: palette.dark.withValues(alpha: 0.25),
                                        blurRadius: 8,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'CHƯƠNG ${uIdx + 1}${isLegendary ? " • 👑 HUYỀN THOẠI" : ""}',
                                              style: TextStyle(
                                                color: Colors.white.withValues(alpha: 0.9),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              unit.title,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 18,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            if (unit.subtitle.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                unit.subtitle,
                                                style: TextStyle(
                                                  color: Colors.white.withValues(alpha: 0.9),
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                                        ),
                                        icon: Icon(
                                          allDone ? Icons.workspace_premium_rounded : Icons.fast_forward_rounded,
                                          color: Colors.white,
                                        ),
                                        tooltip: allDone ? 'Thử thách Huyền thoại Gold' : 'Kiểm tra nhảy cóc Chương',
                                        onPressed: () => _openUnitChallenge(unit, allDone ? 'legendary' : 'shortcut'),
                                      ),
                                      const SizedBox(width: 6),
                                      IconButton(
                                        style: IconButton.styleFrom(
                                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                                        ),
                                        icon: const Icon(Icons.menu_book, color: Colors.white),
                                        tooltip: 'Mẹo & Ghi chú',
                                        onPressed: () => _openUnitTips(unit),
                                      ),
                                    ],
                                  ),
                                ),

                                // Winding S-Curve Lesson Nodes + Bezier Path Connector + Reward Chest
                                Builder(
                                  builder: (ctx) {
                                    final totalNodes = unit.lessons.length + 1; // +1 for Reward Chest
                                    final xFactors = List.generate(
                                      totalNodes,
                                      (i) => math.sin((i + uIdx) * 1.15) * 0.55,
                                    );
                                    final chestClaimed = _claimedChests.contains(unit.id);
                                    return Stack(
                                      children: [
                                        Positioned.fill(
                                          child: CustomPaint(
                                            painter: _UnitPathConnectorPainter(
                                              xFactors: xFactors,
                                              color: palette.main.withValues(alpha: 0.35),
                                            ),
                                          ),
                                        ),
                                        if (uIdx == 0)
                                          const Positioned(
                                            left: 8,
                                            top: 12,
                                            child: IgnorePointer(
                                              child: HCPandaMascot(size: 68, mood: PandaMood.happy),
                                            ),
                                          ),
                                        Column(
                                          children: [
                                            ...List.generate(unit.lessons.length, (lIdx) {
                                              final lesson = unit.lessons[lIdx];
                                              final isCurrent = lesson.id == currentLessonId;
                                              final xFactor = xFactors[lIdx];

                                              return Padding(
                                                padding: const EdgeInsets.only(bottom: 26),
                                                child: Align(
                                                  alignment: Alignment(xFactor, 0),
                                                  child: _PathLessonNode(
                                                    lesson: lesson,
                                                    mainColor: palette.main,
                                                    darkColor: palette.dark,
                                                    isCurrent: isCurrent,
                                                    isLockedVip: false,
                                                    onTap: () => _openLessonPopover(
                                                      lesson,
                                                      unit,
                                                      palette.main,
                                                      palette.dark,
                                                      false,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                            // Reward Chest Node at end of Unit
                                            Padding(
                                              padding: const EdgeInsets.only(bottom: 24),
                                              child: Align(
                                                alignment: Alignment(xFactors.last, 0),
                                                child: GestureDetector(
                                                  onTap: () => _openRewardChest(unit, allDone),
                                                  child: Column(
                                                    children: [
                                                      Container(
                                                        width: 68,
                                                        height: 68,
                                                        decoration: BoxDecoration(
                                                          color: chestClaimed
                                                              ? HCColors.surface(ctx)
                                                              : (allDone ? const Color(0xFFFFC611) : HCColors.surface(ctx)),
                                                          shape: BoxShape.circle,
                                                          border: Border.all(
                                                            color: allDone && !chestClaimed
                                                                ? const Color(0xFFE68A00)
                                                                : HCColors.border(ctx),
                                                            width: 3,
                                                          ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color: (allDone && !chestClaimed
                                                                      ? const Color(0xFFE68A00)
                                                                      : Colors.black26)
                                                                  .withValues(alpha: 0.45),
                                                              offset: const Offset(0, 5),
                                                            ),
                                                          ],
                                                        ),
                                                        child: Icon(
                                                          chestClaimed
                                                              ? Icons.inventory_2_outlined
                                                              : Icons.card_giftcard_rounded,
                                                          size: 32,
                                                          color: chestClaimed
                                                              ? HCColors.subText(ctx)
                                                              : (allDone ? Colors.white : HCColors.subText(ctx)),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),
                                                      Text(
                                                        chestClaimed
                                                            ? 'Đã nhận quà'
                                                            : (allDone ? 'Mở Rương +25 Xu!' : 'Rương thưởng'),
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w800,
                                                          color: allDone && !chestClaimed
                                                              ? const Color(0xFFFF9800)
                                                              : HCColors.subText(ctx),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),

            // Floating Locate Button (locate_btn in hc3_home_fragment.xml)
            Positioned(
              right: 14,
              bottom: 92,
              child: FloatingActionButton.small(
                heroTag: 'locate_path_btn',
                backgroundColor: HCColors.card(context),
                elevation: 6,
                onPressed: () {
                  if (_scrollCtrl.hasClients) {
                    _scrollCtrl.animateTo(
                      0,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOut,
                    );
                  }
                },
                child: const Icon(Icons.my_location, color: HCColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PathLessonNode extends StatelessWidget {
  final LessonItem lesson;
  final Color mainColor;
  final Color darkColor;
  final bool isCurrent;
  final bool isLockedVip;
  final VoidCallback onTap;

  const _PathLessonNode({
    required this.lesson,
    required this.mainColor,
    required this.darkColor,
    required this.isCurrent,
    required this.isLockedVip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color nodeMain;
    final Color nodeShadow;
    final IconData icon;

    if (isLockedVip) {
      nodeMain = const Color(0xFFE5E5E5);
      nodeShadow = const Color(0xFFC8C8C8);
      icon = Icons.lock;
    } else if (lesson.completed) {
      nodeMain = const Color(0xFFFFC611);
      nodeShadow = const Color(0xFFD9A300);
      icon = Icons.star_rounded;
    } else {
      nodeMain = mainColor;
      nodeShadow = darkColor;
      icon = lesson.lessonType == 'review' ? Icons.auto_awesome : Icons.play_arrow_rounded;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isCurrent) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: HCColors.card(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: mainColor, width: 2),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 2))],
            ),
            child: Text(
              'BẮT ĐẦU',
              style: TextStyle(
                color: darkColor,
                fontSize: 12,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.all(isCurrent ? 6 : 0),
            decoration: isCurrent
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: mainColor.withValues(alpha: 0.35), width: 4),
                  )
                : null,
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: nodeShadow,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.only(bottom: 6),
              child: Container(
                decoration: BoxDecoration(
                  color: nodeMain,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: isLockedVip ? Colors.grey : Colors.white,
                  size: 34,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 130,
          child: Text(
            lesson.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
              color: isLockedVip ? HCColors.subText(context) : HCColors.text(context),
            ),
          ),
        ),
      ],
    );
  }
}

/// Draws a smooth curved dashed S-curve connecting lesson nodes and the unit reward chest.
class _UnitPathConnectorPainter extends CustomPainter {
  final List<double> xFactors;
  final Color color;

  _UnitPathConnectorPainter({required this.xFactors, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (xFactors.length < 2) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final stepY = size.height / xFactors.length;
    final points = <Offset>[];
    for (int i = 0; i < xFactors.length; i++) {
      final cx = size.width / 2 + xFactors[i] * (size.width * 0.34);
      final cy = stepY * i + 38;
      points.add(Offset(cx, cy));
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 0; i < points.length - 1; i++) {
      final p0 = points[i];
      final p1 = points[i + 1];
      final midY = (p0.dy + p1.dy) / 2;
      path.cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);
    }

    // Draw dashed segments along the smooth Bezier curve
    for (final metric in path.computeMetrics()) {
      double dist = 0;
      const dashLen = 10.0;
      const gapLen = 9.0;
      while (dist < metric.length) {
        final end = math.min(dist + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _UnitPathConnectorPainter oldDelegate) =>
      oldDelegate.xFactors.length != xFactors.length || oldDelegate.color != color;
}
