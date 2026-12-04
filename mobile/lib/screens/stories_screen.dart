import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../services/api_client.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';
import 'hanzi_canvas_screen.dart';

/// Phase 5 — Tab 3: "Truyện" (Live HSK Graded Stories + Tap-to-Lookup Reader + Quiz)
class StoriesScreen extends StatefulWidget {
  const StoriesScreen({super.key});

  @override
  State<StoriesScreen> createState() => _StoriesScreenState();
}

class _StoriesScreenState extends State<StoriesScreen> {
  int? _selectedLevel;
  List<Map<String, dynamic>> _stories = [];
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
      final q = _selectedLevel != null ? '?hsk_level=$_selectedLevel' : '';
      final res = await http
          .get(Uri.parse('$base/v1/stories$q'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        _stories = List<Map<String, dynamic>>.from(jsonDecode(res.body) as List);
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final levels = [null, 1, 2, 3, 4];
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text(
          'Truyện đọc HSK',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
      ),
      body: Column(
        children: [
          Container(
            color: HCColors.card(context),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: levels.map((lv) {
                  final active = lv == _selectedLevel;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(lv == null ? 'Tất cả' : 'HSK $lv'),
                      selected: active,
                      selectedColor: HCColors.holoGreen,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: active ? HCColors.primaryDark : HCColors.subText(context),
                      ),
                      onSelected: (_) {
                        setState(() => _selectedLevel = lv);
                        _load();
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                      itemCount: _stories.length,
                      itemBuilder: (context, i) {
                        final st = _stories[i];
                        return Card(
                          color: HCColors.card(context),
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(14),
                            leading: Container(
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: HCColors.holoGreen,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Text(
                                  'H${st['hsk_level']}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    color: HCColors.primaryDark,
                                    fontSize: 18,
                                  ),
                                ),
                              ),
                            ),
                            title: Text(
                              '${st['title_zh']} — ${st['title_vi']}',
                              style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.text(context)),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'HSK ${st['hsk_level']} • ${st['category']} • ${st['word_count']} chữ',
                                style: TextStyle(color: HCColors.subText(context)),
                              ),
                            ),
                            trailing: Icon(Icons.chevron_right, color: HCColors.subText(context)),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => StoryReaderScreen(storyId: st['id'] as String),
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Interactive HSK Story Reader with sentence TTS, tap-to-lookup words & quiz
class StoryReaderScreen extends StatefulWidget {
  final String storyId;
  const StoryReaderScreen({super.key, required this.storyId});

  @override
  State<StoryReaderScreen> createState() => _StoryReaderScreenState();
}

class _StoryReaderScreenState extends State<StoryReaderScreen> {
  Map<String, dynamic>? _story;
  bool _loading = true;
  bool _showPinyin = true;
  bool _showVi = true;
  int _activeSentence = -1;
  int? _quizSelected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/stories/${widget.storyId}'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        _story = jsonDecode(res.body) as Map<String, dynamic>;
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _playSentence(int idx, String zh) {
    setState(() => _activeSentence = idx);
    AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(zh)}');
  }

  Future<void> _saveWordToSrs(String zh, String py, String vi) async {
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/srs/add-word'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'hanzi': zh,
              'pinyin': py,
              'meaning_vi': vi,
              'hsk_level': _story?['hsk_level'] ?? 1,
            }),
          )
          .timeout(const Duration(seconds: 6));
      if (mounted) {
        final msg = res.statusCode == 200
            ? 'Đã lưu "$zh" vào hàng đợi ôn tập SRS!'
            : 'Không lưu được (HTTP ${res.statusCode})';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (_) {}
  }

  Future<void> _openAiAnalyzeSentence(Map<String, dynamic> s) async {
    final zh = (s['zh'] ?? '').toString();
    final py = (s['pinyin'] ?? '').toString();
    final vi = (s['vi'] ?? '').toString();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: HCColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => FutureBuilder<http.Response>(
        future: ApiConfig.getBaseUrl().then(
          (base) => http
              .post(
                Uri.parse('$base/v1/ai/analyze-sentence'),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({'sentence_zh': zh, 'pinyin': py, 'meaning_vi': vi}),
              )
              .timeout(const Duration(seconds: 15)),
        ),
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 240,
              child: Center(child: CircularProgressIndicator(color: HCColors.primary)),
            );
          }
          Map<String, dynamic> data = {};
          if (snap.hasData && snap.data!.statusCode == 200) {
            data = jsonDecode(snap.data!.body) as Map<String, dynamic>;
          }
          final summary = (data['summary_vi'] ?? 'Không phân tích được câu này.').toString();
          final grammar = (data['grammar_points'] as List?) ?? const [];
          final breakdown = (data['breakdown'] as List?) ?? const [];

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            maxChildSize: 0.92,
            builder: (_, scrollCtrl) => ListView(
              controller: scrollCtrl,
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    const Icon(Icons.auto_awesome, color: HCColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'AI Phân tích ngữ pháp câu',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: HCColors.text(ctx)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: HCColors.holoBg(ctx),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HCZhText(zh, baseSize: 20, fontWeight: FontWeight.w900),
                      if (py.isNotEmpty) Text(py, style: const TextStyle(color: HCColors.primaryDark, fontWeight: FontWeight.w700)),
                      if (vi.isNotEmpty) Text(vi, style: TextStyle(color: HCColors.subText(ctx))),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(summary, style: TextStyle(fontSize: 14, height: 1.4, color: HCColors.text(ctx))),
                if (grammar.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Điểm ngữ pháp chính', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: HCColors.text(ctx))),
                  const SizedBox(height: 8),
                  ...grammar.map((g) {
                    final m = g as Map;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: HCColors.surface(ctx),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text((m['pattern'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w800, color: HCColors.primary)),
                          const SizedBox(height: 3),
                          Text((m['explanation_vi'] ?? '').toString(), style: TextStyle(fontSize: 13, color: HCColors.text(ctx))),
                        ],
                      ),
                    );
                  }),
                ],
                if (breakdown.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Tách từ vựng HSK', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: HCColors.text(ctx))),
                  const SizedBox(height: 8),
                  ...breakdown.map((b) {
                    final m = b as Map;
                    final wZh = (m['word'] ?? '').toString();
                    final wPy = (m['pinyin'] ?? '').toString();
                    final wVi = (m['meaning_vi'] ?? '').toString();
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Row(
                        children: [
                          HCZhText(wZh, baseSize: 18, fontWeight: FontWeight.w800),
                          const SizedBox(width: 8),
                          Text(wPy, style: const TextStyle(color: HCColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: HCColors.primary.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('HSK ${m['hsk'] ?? 1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: HCColors.primary)),
                          ),
                        ],
                      ),
                      subtitle: Text(wVi, style: TextStyle(color: HCColors.subText(ctx))),
                      trailing: IconButton(
                        tooltip: 'Lưu vào SRS',
                        icon: const Icon(Icons.bookmark_add_outlined, color: Color(0xFFFF9800)),
                        onPressed: () => _saveWordToSrs(wZh, wPy, wVi),
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  void _openWordPopup(Map<String, dynamic> w) {
    final zh = (w['zh'] ?? '').toString();
    final py = (w['py'] ?? '').toString();
    final vi = (w['vi'] ?? '').toString();
    AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(zh)}');
    showModalBottomSheet(
      context: context,
      backgroundColor: HCColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HCZhText(zh, baseSize: 34, fontWeight: FontWeight.w900),
                      Text(
                        py,
                        style: const TextStyle(fontSize: 18, color: HCColors.primaryDark, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(vi, style: TextStyle(fontSize: 17, color: HCColors.text(ctx))),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  style: IconButton.styleFrom(backgroundColor: HCColors.holoBg(ctx)),
                  icon: const Icon(Icons.volume_up, color: HCColors.primaryDark, size: 28),
                  onPressed: () => AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(zh)}'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: HCColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      _saveWordToSrs(zh, py, vi);
                    },
                    icon: const Icon(Icons.bookmark_add_rounded, size: 18),
                    label: const Text('Lưu vào SRS', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
                if (zh.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HCColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => HanziCanvasScreen(initialChar: zh[0])),
                        );
                      },
                      icon: const Icon(Icons.draw_rounded, size: 18),
                      label: const Text('Tập viết SVG', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_story == null) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        appBar: AppBar(),
        body: const Center(child: Text('Không tải được truyện.')),
      );
    }

    final sentences = List<Map<String, dynamic>>.from(_story!['sentences'] ?? []);
    final quiz = List<Map<String, dynamic>>.from(_story!['quiz'] ?? []);

    return Scaffold(
      backgroundColor: HCColors.bg(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text(
          'HSK ${_story!['hsk_level']} • ${_story!['title_vi']}',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: HCColors.text(context)),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _showPinyin = !_showPinyin),
            child: Text(
              'Pinyin',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _showPinyin ? HCColors.primary : HCColors.subText(context),
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() => _showVi = !_showVi),
            child: Text(
              'Dịch',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: _showVi ? HCColors.primary : HCColors.subText(context),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HCZhText(
            _story!['title_zh'] as String,
            baseSize: 26,
            fontWeight: FontWeight.w900,
          ),
          Text(
            _story!['title_vi'] as String,
            style: TextStyle(fontSize: 15, color: HCColors.subText(context)),
          ),
          const SizedBox(height: 16),
          ...List.generate(sentences.length, (i) {
            final s = sentences[i];
            final words = List<Map<String, dynamic>>.from(s['words'] ?? []);
            final active = i == _activeSentence;
            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: active
                    ? (HCColors.isDark(context) ? const Color(0xFF154335) : const Color(0xFFE2FDF5))
                    : HCColors.surface(context),
                borderRadius: BorderRadius.circular(16),
                border: active ? Border.all(color: HCColors.primary, width: 1.5) : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: HCZhText(
                          s['zh'] as String,
                          baseSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        tooltip: 'AI Phân tích ngữ pháp câu',
                        icon: const Icon(Icons.auto_awesome, color: Color(0xFF9C27B0), size: 20),
                        onPressed: () => _openAiAnalyzeSentence(s),
                      ),
                      IconButton(
                        icon: const Icon(Icons.volume_up, color: HCColors.primary),
                        onPressed: () => _playSentence(i, s['zh'] as String),
                      ),
                    ],
                  ),
                  if (_showPinyin)
                    Text(
                      s['pinyin'] as String,
                      style: const TextStyle(fontSize: 14, color: HCColors.primaryDark, fontWeight: FontWeight.w600),
                    ),
                  if (_showVi) ...[
                    const SizedBox(height: 4),
                    Text(
                      s['vi'] as String,
                      style: TextStyle(fontSize: 14, color: HCColors.subText(context)),
                    ),
                  ],
                  if (words.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: words.map((w) {
                        return ActionChip(
                          backgroundColor: HCColors.card(context),
                          label: Text(
                            w['zh'] as String,
                            style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.text(context)),
                          ),
                          onPressed: () => _openWordPopup(w),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            );
          }),

          // Reading Comprehension Quiz
          if (quiz.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Kiểm tra đọc hiểu',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: HCColors.text(context)),
            ),
            const SizedBox(height: 10),
            Builder(builder: (context) {
              final q = quiz.first;
              final opts = List<String>.from(q['options'] ?? []);
              final ans = (q['answer_index'] ?? 0) as int;
              return Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: HCColors.surface(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      q['question_vi'] as String,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: HCColors.text(context)),
                    ),
                    const SizedBox(height: 12),
                    ...List.generate(opts.length, (idx) {
                      final picked = _quizSelected == idx;
                      final ok = idx == ans;
                      Color? tileColor;
                      if (_quizSelected != null) {
                        if (ok) tileColor = HCColors.primary.withValues(alpha: 0.25);
                        if (picked && !ok) tileColor = HCColors.errorRed.withValues(alpha: 0.25);
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: tileColor,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => setState(() => _quizSelected = idx),
                          child: Text(opts[idx], style: TextStyle(color: HCColors.text(context), fontWeight: FontWeight.w600)),
                        ),
                      );
                    }),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
