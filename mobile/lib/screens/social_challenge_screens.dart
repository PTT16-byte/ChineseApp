import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../db/local_db.dart';
import '../models/course_models.dart';
import '../services/api_client.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';

/// 1:1 CommentsActivity BottomSheet — Thảo luận, Like & Báo lỗi dưới từng câu hỏi
Future<void> showQuestionCommentsSheet(BuildContext context, String questionId) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: HCColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) => _QuestionCommentsBody(questionId: questionId),
  );
}

class _QuestionCommentsBody extends StatefulWidget {
  final String questionId;
  const _QuestionCommentsBody({required this.questionId});

  @override
  State<_QuestionCommentsBody> createState() => _QuestionCommentsBodyState();
}

class _QuestionCommentsBodyState extends State<_QuestionCommentsBody> {
  final TextEditingController _ctrl = TextEditingController();
  List<Map<String, dynamic>> _comments = [];
  bool _loading = true;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/questions/${widget.questionId}/comments'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body) as List<dynamic>;
        _comments = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _postComment() async {
    final txt = _ctrl.text.trim();
    if (txt.isEmpty || _posting) return;
    setState(() => _posting = true);
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/questions/${widget.questionId}/comments'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'content': txt}),
          )
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        _ctrl.clear();
        await _load();
      }
    } catch (_) {}
    if (mounted) setState(() => _posting = false);
  }

  Future<void> _like(String commentId) async {
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final res = await http.post(
        Uri.parse('$base/v1/comments/$commentId/like'),
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      );
      if (res.statusCode == 200) {
        await _load();
      }
    } catch (_) {}
  }

  Future<void> _reportQuestion() async {
    final reasonCtrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: HCColors.card(dCtx),
        title: Text('Báo lỗi câu hỏi', style: TextStyle(color: HCColors.text(dCtx), fontWeight: FontWeight.w800)),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          style: TextStyle(color: HCColors.text(dCtx)),
          decoration: InputDecoration(
            hintText: 'Mô tả lỗi sai (âm thanh, nghĩa Việt, đáp án...)',
            hintStyle: TextStyle(color: HCColors.subText(dCtx)),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: HCColors.errorRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dCtx, reasonCtrl.text.trim()),
            child: const Text('Gửi báo lỗi'),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty) return;

    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      await http.post(
        Uri.parse('$base/v1/questions/${widget.questionId}/report'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({'reason': reason}),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đã gửi báo lỗi câu hỏi. Cảm ơn bạn!')),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.72,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 14),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(Icons.forum_rounded, color: HCColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Thảo luận câu hỏi (${_comments.length})',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: HCColors.text(context)),
                  ),
                ),
                TextButton.icon(
                  onPressed: _reportQuestion,
                  icon: const Icon(Icons.flag_outlined, size: 18, color: HCColors.errorRed),
                  label: const Text('Báo lỗi', style: TextStyle(color: HCColors.errorRed, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
            const Divider(),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
                  : _comments.isEmpty
                      ? Center(
                          child: Text(
                            'Chưa có bình luận nào. Hãy đặt câu hỏi đầu tiên!',
                            style: TextStyle(color: HCColors.subText(context)),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _comments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (ctx, i) {
                            final c = _comments[i];
                            return ListTile(
                              contentPadding: const EdgeInsets.symmetric(vertical: 4),
                              leading: CircleAvatar(
                                backgroundColor: HCColors.holoBg(ctx),
                                child: Text(
                                  ((c['author_name'] ?? 'H').toString().isNotEmpty
                                          ? (c['author_name'] ?? 'H').toString()[0]
                                          : 'H')
                                      .toUpperCase(),
                                  style: const TextStyle(color: HCColors.primaryDark, fontWeight: FontWeight.w800),
                                ),
                              ),
                              title: Text(
                                (c['author_name'] ?? 'Học viên').toString(),
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: HCColors.text(ctx)),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  (c['content'] ?? '').toString(),
                                  style: TextStyle(fontSize: 14, color: HCColors.text(ctx)),
                                ),
                              ),
                              trailing: InkWell(
                                onTap: () => _like((c['id'] ?? '').toString()),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.thumb_up_alt_outlined, size: 16, color: HCColors.primary),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${c['likes'] ?? 0}',
                                        style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.text(ctx)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    style: TextStyle(color: HCColors.text(context)),
                    decoration: InputDecoration(
                      hintText: 'Viết bình luận hoặc hỏi ngữ pháp...',
                      hintStyle: TextStyle(color: HCColors.subText(context)),
                      filled: true,
                      fillColor: HCColors.input(context),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onSubmitted: (_) => _postComment(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: _posting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send_rounded, color: HCColors.primary),
                  onPressed: _postComment,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 1:1 Unit Shortcut (Test Out) & Legendary Gold Challenge Screen
class UnitChallengeScreen extends StatefulWidget {
  final String unitId;
  final String unitTitle;
  final String mode; // 'shortcut' | 'legendary'

  const UnitChallengeScreen({
    super.key,
    required this.unitId,
    required this.unitTitle,
    required this.mode,
  });

  @override
  State<UnitChallengeScreen> createState() => _UnitChallengeScreenState();
}

class _UnitChallengeScreenState extends State<UnitChallengeScreen> {
  List<QuestionItem> _questions = [];
  bool _loading = true;
  int _idx = 0;
  int _correct = 0;
  String? _selected;
  bool _checked = false;
  bool _isRight = false;
  bool _finished = false;
  Map<String, dynamic>? _result;

  bool get _isLegendary => widget.mode == 'legendary';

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
            Uri.parse('$base/v1/units/${widget.unitId}/challenge?mode=${widget.mode}'),
            headers: {if (token != null) 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final rawQ = (data['questions'] as List<dynamic>?) ?? [];
        _questions = rawQ.map((e) => QuestionItem.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
  }

  List<String> _extractOptions(QuestionItem q) {
    final opts = q.payload['options'];
    if (opts is List && opts.isNotEmpty) {
      return opts.map((e) => e.toString()).toList();
    }
    final tokens = q.payload['tokens'];
    if (tokens is List && tokens.isNotEmpty) {
      return tokens.map((e) => e.toString()).toList();
    }
    final ans = (q.payload['answer'] ?? q.payload['hanzi'] ?? '').toString();
    return {ans, '不知道', '谢谢', '再见'}.toList();
  }

  String _extractAnswer(QuestionItem q) {
    return (q.payload['answer'] ??
            q.payload['correct'] ??
            q.payload['hanzi'] ??
            q.payload['pinyin'] ??
            '')
        .toString()
        .trim();
  }

  void _check() {
    if (_selected == null || _questions.isEmpty) return;
    final q = _questions[_idx];
    final ans = _extractAnswer(q);
    final ok = _selected!.trim().toLowerCase() == ans.toLowerCase();
    setState(() {
      _checked = true;
      _isRight = ok;
      if (ok) _correct++;
    });
  }

  Future<void> _next() async {
    if (_idx + 1 < _questions.length) {
      setState(() {
        _idx++;
        _selected = null;
        _checked = false;
      });
      return;
    }

    final acc = _questions.isEmpty ? 0.0 : _correct / _questions.length;
    Map<String, dynamic>? resp;
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      final r = await http
          .post(
            Uri.parse('$base/v1/units/${widget.unitId}/complete-challenge'),
            headers: {
              'Content-Type': 'application/json',
              if (token != null) 'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'mode': widget.mode, 'accuracy': acc}),
          )
          .timeout(const Duration(seconds: 8));
      if (r.statusCode == 200) {
        resp = jsonDecode(r.body) as Map<String, dynamic>;
        final completedIds = (resp['completed_lesson_ids'] as List?) ?? [];
        for (final lid in completedIds) {
          await LocalDb.saveLessonCompleted(
            lessonId: lid.toString(),
            accuracy: acc,
            xpEarned: 0,
          );
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _finished = true;
      _result = resp ?? {'passed': acc >= 0.8, 'xp_gained': 0, 'coins_gained': 0};
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = _isLegendary ? const Color(0xFFFFB300) : const Color(0xFF7B1FA2);

    if (_loading) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        body: Center(child: CircularProgressIndicator(color: accent)),
      );
    }

    if (_finished) {
      final passed = _result?['passed'] == true;
      final pct = _questions.isEmpty ? 0 : ((_correct / _questions.length) * 100).round();
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  passed
                      ? (_isLegendary ? Icons.workspace_premium_rounded : Icons.fast_forward_rounded)
                      : Icons.sentiment_dissatisfied_rounded,
                  size: 84,
                  color: passed ? accent : HCColors.errorRed,
                ),
                const SizedBox(height: 16),
                Text(
                  passed
                      ? (_isLegendary ? 'ĐẠT HUYỀN THOẠI GOLD!' : 'NHẢY CÓC THÀNH CÔNG!')
                      : 'Chưa vượt qua thử thách',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  'Độ chính xác: $pct% ($_correct/${_questions.length}) • ${widget.unitTitle}',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: HCColors.subText(context)),
                ),
                if (passed) ...[
                  const SizedBox(height: 14),
                  Text(
                    '+${_result?['xp_gained'] ?? 50} XP  •  +${_result?['coins_gained'] ?? 15} Xu',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: accent),
                  ),
                ],
                const SizedBox(height: 32),
                HCButton(
                  text: 'QUAY LẠI LỘ TRÌNH',
                  onPressed: () => Navigator.pop(context, passed),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_questions.isEmpty) {
      return Scaffold(
        backgroundColor: HCColors.bg(context),
        appBar: AppBar(backgroundColor: HCColors.card(context)),
        body: Center(
          child: Text('Chương này chưa có đủ câu hỏi thử thách.', style: TextStyle(color: HCColors.subText(context))),
        ),
      );
    }

    final q = _questions[_idx];
    final options = _extractOptions(q);
    final audioUrl = q.payload['audio_url']?.toString();

    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text(
          '${_isLegendary ? "👑 Huyền thoại" : "⚡ Nhảy cóc"} • ${_idx + 1}/${_questions.length}',
          style: TextStyle(fontWeight: FontWeight.w800, color: accent),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LinearProgressIndicator(
              value: (_idx + 1) / _questions.length,
              backgroundColor: HCColors.border(context),
              color: accent,
              minHeight: 8,
              borderRadius: BorderRadius.circular(4),
            ),
            const SizedBox(height: 22),
            Text(
              q.promptVi,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: HCColors.text(context)),
            ),
            if (q.payload['hanzi'] != null) ...[
              const SizedBox(height: 12),
              Text(
                q.payload['hanzi'].toString(),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: HCColors.text(context)),
              ),
            ],
            if (audioUrl != null && audioUrl.isNotEmpty) ...[
              const SizedBox(height: 12),
              Center(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(backgroundColor: accent, foregroundColor: Colors.white),
                  onPressed: () => AudioService.playPath(audioUrl),
                  icon: const Icon(Icons.volume_up_rounded),
                  label: const Text('Nghe âm thanh'),
                ),
              ),
            ],
            const SizedBox(height: 20),
            Expanded(
              child: ListView.separated(
                itemCount: options.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (ctx, i) {
                  final o = options[i];
                  final isSel = _selected == o;
                  Color bg = HCColors.card(ctx);
                  Color bd = HCColors.border(ctx);
                  if (_checked) {
                    if (o.toLowerCase() == _extractAnswer(q).toLowerCase()) {
                      bg = HCColors.holoBg(ctx);
                      bd = HCColors.primary;
                    } else if (isSel) {
                      bg = HCColors.errorBg(ctx);
                      bd = HCColors.errorRed;
                    }
                  } else if (isSel) {
                    bg = accent.withValues(alpha: 0.14);
                    bd = accent;
                  }
                  return InkWell(
                    onTap: _checked ? null : () => setState(() => _selected = o),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: bd, width: 1.6),
                      ),
                      child: Text(
                        o,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HCColors.text(ctx)),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (_checked)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _isRight ? '✓ Chính xác!' : '✗ Đáp án đúng: ${_extractAnswer(q)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _isRight ? HCColors.primary : HCColors.errorRed,
                  ),
                ),
              ),
            HCButton(
              text: _checked ? (_idx + 1 < _questions.length ? 'TIẾP TỤC' : 'XEM KẾT QUẢ') : 'KIỂM TRA',
              enabled: _selected != null,
              onPressed: _checked ? _next : _check,
            ),
          ],
        ),
      ),
    );
  }
}
