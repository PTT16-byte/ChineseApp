import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';

/// Phase 4: Daily Quests Screen (DailyQuestDisplayActivity)
class DailyQuestsScreen extends StatefulWidget {
  const DailyQuestsScreen({super.key});

  @override
  State<DailyQuestsScreen> createState() => _DailyQuestsScreenState();
}

class _DailyQuestsScreenState extends State<DailyQuestsScreen> {
  List<Map<String, dynamic>> _quests = [];
  int _coins = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await ApiClient.ensureGuestSession();
    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/quests/today'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          _coins = (data['coins'] ?? 0) as int;
          _quests = List<Map<String, dynamic>>.from(data['quests'] ?? []);
        }
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _claim(String code) async {
    final token = await ApiClient.ensureGuestSession();
    if (token == null) return;
    final base = await ApiConfig.getBaseUrl();
    final res = await http.post(
      Uri.parse('$base/v1/quests/$code/claim'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (!mounted) return;
    if (res.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã nhận thưởng Xu vào tài khoản!')),
      );
      _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa hoàn thành nhiệm vụ để nhận thưởng.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nhiệm vụ hằng ngày', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              avatar: const Icon(Icons.monetization_on, color: Color(0xFFFFB300), size: 18),
              label: Text('$_coins Xu', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _quests.length,
              itemBuilder: (context, i) {
                final q = _quests[i];
                final prog = (q['progress'] ?? 0) as int;
                final target = (q['target'] ?? 1) as int;
                final claimed = q['claimed'] == true;
                final ready = prog >= target && !claimed;

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                q['title'] as String,
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                            ),
                            Text(
                              '+${q['reward_coins']} Xu',
                              style: const TextStyle(color: Color(0xFFFFA000), fontWeight: FontWeight.w800),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: (prog / target).clamp(0.0, 1.0),
                            minHeight: 10,
                            color: HCColors.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('$prog / $target', style: const TextStyle(fontWeight: FontWeight.w600)),
                            if (claimed)
                              const Text('Đã nhận ✓', style: TextStyle(color: HCColors.primaryDark, fontWeight: FontWeight.bold))
                            else if (ready)
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: HCColors.primary),
                                onPressed: () => _claim(q['quest_code'] as String),
                                child: const Text('Nhận thưởng'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Phase 4: Coin Shop Screen (CoinShopActivity)
class CoinShopScreen extends StatefulWidget {
  const CoinShopScreen({super.key});

  @override
  State<CoinShopScreen> createState() => _CoinShopScreenState();
}

class _CoinShopScreenState extends State<CoinShopScreen> {
  List<Map<String, dynamic>> _items = [];
  int _coins = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await ApiClient.ensureGuestSession();
    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/shop/items'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          _coins = (data['coins'] ?? 0) as int;
          _items = List<Map<String, dynamic>>.from(data['items'] ?? []);
        }
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _buy(String itemCode) async {
    final token = await ApiClient.ensureGuestSession();
    if (token == null) return;
    final base = await ApiConfig.getBaseUrl();
    final res = await http.post(
      Uri.parse('$base/v1/shop/buy'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'application/json'},
      body: jsonEncode({'item_code': itemCode}),
    );
    if (!mounted) return;
    if (res.statusCode == 200) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Mua vật phẩm thành công!')));
      _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Không đủ Xu để mua vật phẩm này.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cửa hàng Xu', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Chip(
              avatar: const Icon(Icons.monetization_on, color: Color(0xFFFFB300), size: 18),
              label: Text('$_coins Xu', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _items.length,
              itemBuilder: (context, i) {
                final it = _items[i];
                final price = (it['price_coins'] ?? 50) as int;
                final owned = (it['owned'] ?? 0) as int;
                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: CircleAvatar(
                      radius: 26,
                      backgroundColor: HCColors.holoGreen,
                      child: Icon(
                        it['item_code'] == 'streak_freeze' ? Icons.ac_unit : Icons.bolt,
                        color: HCColors.primaryDark,
                      ),
                    ),
                    title: Text(it['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('${it['description']}\nĐang sở hữu: $owned'),
                    ),
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: HCColors.primary),
                      onPressed: _coins >= price ? () => _buy(it['item_code'] as String) : null,
                      child: Text('$price Xu'),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// Phase 4: Streak Calendar Screen (CalendarActivity)
class StreakCalendarScreen extends StatefulWidget {
  const StreakCalendarScreen({super.key});

  @override
  State<StreakCalendarScreen> createState() => _StreakCalendarScreenState();
}

class _StreakCalendarScreenState extends State<StreakCalendarScreen> {
  int _streak = 0;
  Set<String> _studied = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await ApiClient.ensureGuestSession();
    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/streak/calendar'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          _streak = (data['streak_days'] ?? 0) as int;
          _studied = Set<String>.from(data['studied_dates'] ?? []);
        }
      } catch (_) {}
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysInMonth = DateUtils.getDaysInMonth(now.year, now.month);
    final monthPrefix = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch chuỗi ngày học', style: TextStyle(fontWeight: FontWeight.bold))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.local_fire_department, color: Colors.deepOrange, size: 48),
                        const SizedBox(height: 6),
                        Text(
                          '$_streak ngày liên tiếp',
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.deepOrange),
                        ),
                        const SizedBox(height: 4),
                        Text('Tháng ${now.month}/${now.year} — Đã học ${_studied.length} ngày'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: daysInMonth,
                      itemBuilder: (context, idx) {
                        final day = idx + 1;
                        final iso = '$monthPrefix-${day.toString().padLeft(2, '0')}';
                        final hit = _studied.contains(iso);
                        final isToday = day == now.day;
                        return Container(
                          decoration: BoxDecoration(
                            color: hit ? HCColors.primary : Colors.transparent,
                            shape: BoxShape.circle,
                            border: isToday ? Border.all(color: HCColors.primaryDark, width: 2) : null,
                          ),
                          child: Center(
                            child: Text(
                              '$day',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: hit ? Colors.white : null,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
