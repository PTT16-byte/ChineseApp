import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';

/// Phase 5 — Tab 4: "Hội thoại" (Live Immerse Dialogs + Roleplay + Walkman Audio Player)
class ImmerseScreen extends StatefulWidget {
  const ImmerseScreen({super.key});

  @override
  State<ImmerseScreen> createState() => _ImmerseScreenState();
}

class _ImmerseScreenState extends State<ImmerseScreen> {
  List<Map<String, dynamic>> _dialogs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/dialogs'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        _dialogs = List<Map<String, dynamic>>.from(jsonDecode(res.body) as List);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text(
          'Hội thoại & Immerse',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  // Walkman Passive Listening Banner
                  InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const WalkmanScreen()),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF00D592), Color(0xFF00AF78)],
                        ),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.headphones, color: Colors.white, size: 36),
                          SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Walkman — Nghe thụ động',
                                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Lặp lại liên tục các mẫu câu giao tiếp tốc độ 1.0x / 0.75x.',
                                  style: TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.play_circle_fill, color: Colors.white, size: 34),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ..._dialogs.map((d) => Card(
                        color: HCColors.card(context),
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(14),
                          leading: const CircleAvatar(
                            radius: 24,
                            backgroundColor: HCColors.holoGreen,
                            child: Icon(Icons.record_voice_over, color: HCColors.primaryDark),
                          ),
                          title: Text(
                            '${d['title_zh']} — ${d['title_vi']}',
                            style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.text(context)),
                          ),
                          subtitle: Text(
                            'HSK ${d['hsk_level']} • ${d['category']} • ${d['lines_count']} lượt thoại',
                            style: TextStyle(color: HCColors.subText(context)),
                          ),
                          trailing: const Icon(Icons.play_circle_fill, color: HCColors.primary, size: 32),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DialogPlayerScreen(dialogId: d['id'] as String),
                              ),
                            );
                          },
                        ),
                      )),
                ],
              ),
            ),
    );
  }
}

/// Interactive Dialog Player with Roleplay Mode (hides Speaker B lines to practice speaking)
class DialogPlayerScreen extends StatefulWidget {
  final String dialogId;
  const DialogPlayerScreen({super.key, required this.dialogId});

  @override
  State<DialogPlayerScreen> createState() => _DialogPlayerScreenState();
}

class _DialogPlayerScreenState extends State<DialogPlayerScreen> {
  Map<String, dynamic>? _dialog;
  bool _loading = true;
  bool _roleplayMode = false;
  final Set<int> _revealed = {};
  int _activeLine = -1;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/dialogs/${widget.dialogId}'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        _dialog = jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_dialog == null) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        appBar: AppBar(),
        body: const Center(child: Text('Không tải được hội thoại.')),
      );
    }

    final lines = List<Map<String, dynamic>>.from(_dialog!['lines'] ?? []);
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text(
          _dialog!['title_vi'] as String,
          style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.text(context)),
        ),
        actions: [
          FilterChip(
            label: const Text('Đóng vai'),
            selected: _roleplayMode,
            selectedColor: HCColors.holoGreen,
            onSelected: (v) => setState(() {
              _roleplayMode = v;
              _revealed.clear();
            }),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: lines.length,
        itemBuilder: (context, i) {
          final ln = lines[i];
          final isMe = ln['speaker'] == 'B';
          final hidden = _roleplayMode && isMe && !_revealed.contains(i);
          final active = _activeLine == i;

          return Align(
            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _activeLine = i;
                  if (hidden) _revealed.add(i);
                });
                AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(ln['zh'] as String)}');
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(14),
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
                decoration: BoxDecoration(
                  color: isMe
                      ? (HCColors.isDark(context) ? const Color(0xFF175743) : HCColors.holoGreen)
                      : HCColors.surface(context),
                  borderRadius: BorderRadius.circular(16),
                  border: active ? Border.all(color: HCColors.primary, width: 2) : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          ln['role'] as String,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: isMe ? HCColors.primaryDark : HCColors.subText(context),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.volume_up, size: 16, color: HCColors.primary),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (hidden)
                      Text(
                        'Chạm để hiện câu của bạn (Luyện nói: "${ln['vi']}")',
                        style: const TextStyle(fontStyle: FontStyle.italic, color: HCColors.primaryDark),
                      )
                    else ...[
                      Text(
                        ln['zh'] as String,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: HCColors.text(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        ln['pinyin'] as String,
                        style: const TextStyle(fontSize: 13, color: HCColors.primaryDark, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ln['vi'] as String,
                        style: TextStyle(fontSize: 13, color: HCColors.subText(context)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Walkman — Passive Audio Loop Player (WalkManActivity)
class WalkmanScreen extends StatefulWidget {
  const WalkmanScreen({super.key});

  @override
  State<WalkmanScreen> createState() => _WalkmanScreenState();
}

class _WalkmanScreenState extends State<WalkmanScreen> {
  final _tracks = const [
    ('你好！请问你叫什么名字？', 'Nǐ hǎo! Qǐngwèn nǐ jiào shénme míngzi?', 'Xin chào! Xin hỏi bạn tên là gì?'),
    ('我要一杯珍珠奶茶，少糖、去冰。', 'Wǒ yào yì bēi zhēnzhū nǎichá, shǎo táng, qù bīng.', 'Cho mình 1 ly trà sữa trân châu, ít đường, không đá.'),
    ('请问，地铁站在哪儿？', 'Qǐngwèn, dìtiězhàn zài nǎr?', 'Xin hỏi, ga tàu điện ngầm ở đâu vậy ạ?'),
    ('这件多少钱？能便宜一点吗？', 'Zhè jiàn duōshao qián? Néng piányi yìdiǎn ma?', 'Cái này bao nhiêu tiền? Bớt chút được không?'),
    ('很高兴认识你！明天见！', 'Hěn gāoxìng rènshi nǐ! Míngtiān jiàn!', 'Rất vui được quen bạn! Hẹn gặp lại ngày mai!'),
  ];
  int _idx = 0;
  double _rate = 1.0;

  void _playCurrent() {
    final zh = _tracks[_idx].$1;
    AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(zh)}', rate: _rate);
  }

  @override
  Widget build(BuildContext context) {
    final cur = _tracks[_idx];
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text('Walkman Nghe thụ động', style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.text(context))),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(color: HCColors.holoGreen, shape: BoxShape.circle),
              child: const Icon(Icons.headphones, color: HCColors.primaryDark, size: 56),
            ),
            const SizedBox(height: 28),
            Text(
              cur.$1,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: HCColors.text(context)),
            ),
            const SizedBox(height: 8),
            Text(
              cur.$2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: HCColors.primaryDark, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              cur.$3,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: HCColors.subText(context)),
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('0.75x Chậm'),
                  selected: _rate == 0.75,
                  selectedColor: HCColors.holoGreen,
                  onSelected: (_) => setState(() => _rate = 0.75),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: const Text('1.0x Chuẩn'),
                  selected: _rate == 1.0,
                  selectedColor: HCColors.holoGreen,
                  onSelected: (_) => setState(() => _rate = 1.0),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  iconSize: 40,
                  icon: const Icon(Icons.skip_previous_rounded),
                  onPressed: () {
                    setState(() => _idx = (_idx - 1 + _tracks.length) % _tracks.length);
                    _playCurrent();
                  },
                ),
                FloatingActionButton.large(
                  backgroundColor: HCColors.primary,
                  onPressed: _playCurrent,
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 46),
                ),
                IconButton(
                  iconSize: 40,
                  icon: const Icon(Icons.skip_next_rounded),
                  onPressed: () {
                    setState(() => _idx = (_idx + 1) % _tracks.length);
                    _playCurrent();
                  },
                ),
              ],
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
