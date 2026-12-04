import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';
import '../config/api_config.dart';
import '../db/local_db.dart';
import '../models/course_models.dart';
import '../services/api_client.dart';
import '../services/audio_service.dart';
import '../services/sfx_service.dart';
import '../widgets/hc_panda.dart';
import '../widgets/hc_widgets.dart';
import 'hanzi_canvas_screen.dart';
import 'social_challenge_screens.dart';

/// Phase 2 Full Lesson Player:
/// Supports word_card, multiple_choice, pinyin_match, sentence_build, matching, input_pinyin
/// + 1:1 HelloChinese Bottom Result Sheet (#E2FDF5 green / #FFE9E9 red) + Ending Summary
class LessonPlayerScreen extends StatefulWidget {
  final LessonItem lesson;
  const LessonPlayerScreen({super.key, required this.lesson});

  @override
  State<LessonPlayerScreen> createState() => _LessonPlayerScreenState();
}

class _LessonPlayerScreenState extends State<LessonPlayerScreen> {
  List<QuestionItem> _questions = [];
  bool _loading = true;
  int _index = 0;
  int _correctCount = 0;
  bool _finished = false;

  // Per-question state
  bool _checked = false;
  bool _isCorrect = false;
  String _correctAnswerHint = '';

  // multiple_choice / pinyin_match
  int? _selectedOption;

  // sentence_build
  final List<int> _pickedTokenIndices = [];

  // matching
  List<Map<String, String>> _matchPairs = [];
  List<String> _rightShuffled = [];
  String? _selectedLeft;
  final Set<String> _matchedLefts = {};
  String? _wrongRightFlash;

  // input_pinyin
  final _inputCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final qs = await ApiClient.fetchLessonQuestions(widget.lesson.id);
    if (!mounted) return;
    setState(() {
      _questions = qs;
      _loading = false;
    });
    _prepareQuestionState();
  }

  void _prepareQuestionState() {
    _checked = false;
    _isCorrect = false;
    _correctAnswerHint = '';
    _selectedOption = null;
    _pickedTokenIndices.clear();
    _inputCtrl.clear();
    _selectedLeft = null;
    _matchedLefts.clear();
    _wrongRightFlash = null;

    if (_questions.isEmpty || _index >= _questions.length) return;
    final q = _questions[_index];
    if (q.audioUrl != null && q.audioUrl!.isNotEmpty) {
      AudioService.playPath(q.audioUrl);
    }
    if (q.qType == 'matching') {
      final raw = (q.payload['pairs'] as List<dynamic>? ?? []);
      _matchPairs = raw
          .map((e) => {
                'left': (e['left'] ?? '').toString(),
                'right': (e['right'] ?? '').toString(),
              })
          .toList();
      _rightShuffled = _matchPairs.map((e) => e['right']!).toList()..shuffle();
    }
  }

  bool get _canCheck {
    if (_questions.isEmpty) return false;
    final q = _questions[_index];
    switch (q.qType) {
      case 'word_card':
        return true;
      case 'multiple_choice':
      case 'pinyin_match':
        return _selectedOption != null;
      case 'sentence_build':
        return _pickedTokenIndices.isNotEmpty;
      case 'matching':
        return _matchedLefts.length == _matchPairs.length && _matchPairs.isNotEmpty;
      case 'input_pinyin':
        return _inputCtrl.text.trim().isNotEmpty;
      default:
        return _selectedOption != null;
    }
  }

  void _checkCurrent() {
    final q = _questions[_index];
    bool ok = false;
    String hint = '';

    if (q.qType == 'word_card') {
      ok = true;
    } else if (q.qType == 'multiple_choice' || q.qType == 'pinyin_match') {
      final ansIdx = (q.payload['answer_index'] ?? 0) as int;
      final options = List<String>.from(q.payload['options'] ?? []);
      ok = _selectedOption == ansIdx;
      if (!ok && ansIdx < options.length) hint = options[ansIdx];
    } else if (q.qType == 'sentence_build') {
      final tokens = List<String>.from(q.payload['tokens'] ?? []);
      final ansTokens = List<String>.from(q.payload['answer_tokens'] ?? []);
      final userTokens = _pickedTokenIndices.map((i) => tokens[i]).toList();
      ok = userTokens.join('') == ansTokens.join('');
      if (!ok) hint = ansTokens.join(' ');
    } else if (q.qType == 'matching') {
      ok = _matchedLefts.length == _matchPairs.length;
    } else if (q.qType == 'input_pinyin') {
      final accepted = List<String>.from(q.payload['accepted_answers'] ?? [])
          .map((s) => s.trim().toLowerCase())
          .toSet();
      final typed = _inputCtrl.text.trim().toLowerCase();
      ok = accepted.contains(typed);
      if (!ok && accepted.isNotEmpty) hint = accepted.first;
    }

    if (ok) {
      SfxService.correct();
    } else {
      SfxService.wrong();
      _recordMistake(q, hint);
    }

    setState(() {
      _checked = true;
      _isCorrect = ok;
      _correctAnswerHint = hint;
      if (ok) _correctCount++;
    });
  }

  Future<void> _next() async {
    if (_index + 1 < _questions.length) {
      setState(() {
        _index++;
        _prepareQuestionState();
      });
      return;
    }

    final acc = _questions.isEmpty ? 1.0 : _correctCount / _questions.length;
    await LocalDb.saveLessonCompleted(
      lessonId: widget.lesson.id,
      accuracy: acc,
      xpEarned: widget.lesson.xpReward,
    );
    ApiClient.syncNow();
    SfxService.complete();
    if (!mounted) return;
    setState(() => _finished = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_finished) {
      return _buildEndingScreen();
    }

    final q = _questions[_index];
    final progress = (_index + (_checked ? 1 : 0)) / mathMax(1, _questions.length);

    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: SafeArea(
        child: Column(
          children: [
            // Top Progress Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close, color: HCColors.textSecondary, size: 26),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 12,
                        backgroundColor: const Color(0xFFEEEEEE),
                        color: HCColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '${_index + 1}/${_questions.length}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: HCColors.textSecondary),
                  ),
                ],
              ),
            ),

            // Question Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: _buildQuestionBody(q),
              ),
            ),

            // Bottom Action OR 1:1 Result Sheet (#E2FDF5 / #FFE9E9)
            if (!_checked)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                child: HCButton(
                  text: q.qType == 'word_card' ? 'ĐÃ HIỂU — TIẾP TỤC' : 'KIỂM TRA',
                  enabled: _canCheck,
                  onPressed: _checkCurrent,
                ),
              )
            else
              _buildResultPanel(q),
          ],
        ),
      ),
    );
  }

  int mathMax(int a, int b) => a > b ? a : b;

  Widget _buildQuestionBody(QuestionItem q) {
    switch (q.qType) {
      case 'word_card':
        return _buildWordCard(q);
      case 'sentence_build':
        return _buildSentenceBuilder(q);
      case 'matching':
        return _buildMatching(q);
      case 'input_pinyin':
        return _buildInputPinyin(q);
      default:
        return _buildChoiceQuestion(q);
    }
  }

  Future<void> _recordMistake(QuestionItem q, String hint) async {
    final zh = q.promptZh.trim().isNotEmpty ? q.promptZh.trim() : hint.trim();
    if (zh.isEmpty) return;
    try {
      final token = await ApiClient.ensureGuestSession();
      if (token == null || token == 'offline_guest') return;
      final base = await ApiConfig.getBaseUrl();
      await http.post(
        Uri.parse('$base/v1/practice/mistake'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'hanzi': zh,
          'pinyin': q.promptPinyin,
          'meaning_vi': q.promptVi,
        }),
      );
    } catch (_) {}
  }

  void _openQuickSpeakingSheet(String targetZh, String targetPy) {
    final speech = SpeechToText();
    bool listening = false;
    String recognized = '';
    Map<String, dynamic>? evalRes;

    showModalBottomSheet(
      context: context,
      backgroundColor: HCColors.card(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          Future<void> evaluate(String spoken) async {
            if (spoken.trim().isEmpty) return;
            try {
              final base = await ApiConfig.getBaseUrl();
              final r = await http
                  .post(
                    Uri.parse('$base/v1/speaking/evaluate'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      'target_hanzi': targetZh,
                      'target_pinyin': targetPy,
                      'spoken_text': spoken,
                    }),
                  )
                  .timeout(const Duration(seconds: 6));
              if (r.statusCode == 200) {
                setSheet(() => evalRes = jsonDecode(r.body) as Map<String, dynamic>);
              }
            } catch (_) {}
          }

          Future<void> toggleMic() async {
            if (listening) {
              await speech.stop();
              setSheet(() => listening = false);
              if (recognized.isNotEmpty) await evaluate(recognized);
              return;
            }
            final ok = await speech.initialize();
            if (!ok) return;
            setSheet(() {
              listening = true;
              recognized = '';
              evalRes = null;
            });
            await speech.listen(
              listenOptions: SpeechListenOptions(localeId: 'zh_CN'),
              onResult: (res) {
                setSheet(() => recognized = res.recognizedWords);
                if (res.finalResult) {
                  setSheet(() => listening = false);
                  evaluate(res.recognizedWords);
                }
              },
            );
          }

          final chars = (evalRes?['chars'] as List?) ?? const [];
          final score = (evalRes?['overall_score'] as num?)?.toInt();

          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Luyện phát âm nhanh', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: HCColors.text(ctx))),
                const SizedBox(height: 10),
                if (chars.isNotEmpty)
                  Wrap(
                    spacing: 4,
                    children: chars.map((c) {
                      final m = c as Map;
                      return Text(
                        (m['char'] ?? '').toString(),
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          color: m['ok'] == true ? HCColors.primary : HCColors.errorRed,
                        ),
                      );
                    }).toList(),
                  )
                else
                  HCZhText(targetZh, baseSize: 36, fontWeight: FontWeight.w900),
                Text(targetPy, style: const TextStyle(color: HCColors.primary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: toggleMic,
                  child: CircleAvatar(
                    radius: 36,
                    backgroundColor: listening ? HCColors.errorRed : HCColors.primary,
                    child: Icon(listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 36),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  listening
                      ? 'Đang nghe tiếng Trung...'
                      : (score != null
                          ? 'Điểm: $score/100 • ${evalRes?['feedback_vi'] ?? ''}'
                          : 'Nhấn Micro và đọc to từ trên'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: HCColors.subText(ctx)),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWordCard(QuestionItem q) {
    final exZh = (q.payload['example_zh'] ?? '').toString();
    final exPy = (q.payload['example_pinyin'] ?? '').toString();
    final exVi = (q.payload['example_vi'] ?? '').toString();
    final tip = (q.payload['tip'] ?? '').toString();

    return Column(
      children: [
        const Chip(
          label: Text('TỪ MỚI', style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.primaryDark)),
          backgroundColor: HCColors.holoGreen,
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: BoxDecoration(
            color: HCColors.surface(context),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            children: [
              HCZhText(q.promptZh, baseSize: 54, fontWeight: FontWeight.w900),
              const SizedBox(height: 6),
              Text(q.promptPinyin, style: const TextStyle(fontSize: 22, color: HCColors.primaryDark, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Text(q.promptVi, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: HCColors.text(context))),
              if (q.audioUrl != null) ...[
                const SizedBox(height: 14),
                _audioButtons(q.audioUrl),
              ],
              if (q.promptZh.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: HCColors.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HanziCanvasScreen(initialChar: q.promptZh.trim()[0]),
                        ),
                      ),
                      icon: const Icon(Icons.draw_rounded, size: 18),
                      label: const Text('Tập viết SVG', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFFF5722),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => _openQuickSpeakingSheet(q.promptZh.trim(), q.promptPinyin),
                      icon: const Icon(Icons.mic_rounded, size: 18),
                      label: const Text('Đọc thử', style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (exZh.isNotEmpty) ...[
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE5E5E5)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Ví dụ:', style: TextStyle(fontWeight: FontWeight.bold, color: HCColors.textSecondary)),
                const SizedBox(height: 6),
                Text(exZh, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                if (exPy.isNotEmpty) Text(exPy, style: const TextStyle(color: HCColors.primaryDark)),
                if (exVi.isNotEmpty) Text(exVi, style: const TextStyle(color: HCColors.textSecondary)),
              ],
            ),
          ),
        ],
        if (tip.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF8E1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.lightbulb, color: Color(0xFFFFB300), size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(tip, style: const TextStyle(fontSize: 14, height: 1.4))),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChoiceQuestion(QuestionItem q) {
    final options = List<String>.from(q.payload['options'] ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          q.promptVi,
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: HCColors.text(context)),
        ),
        const SizedBox(height: 18),
        if (q.promptZh.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 22),
            decoration: BoxDecoration(
              color: HCColors.surface(context),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                HCZhText(
                  q.promptZh,
                  baseSize: 44,
                  fontWeight: FontWeight.w900,
                  textAlign: TextAlign.center,
                ),
                if (q.promptPinyin.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    q.promptPinyin,
                    style: const TextStyle(fontSize: 18, color: HCColors.primaryDark, fontWeight: FontWeight.bold),
                  ),
                ],
                if (q.audioUrl != null) ...[
                  const SizedBox(height: 10),
                  _audioButtons(q.audioUrl),
                ],
              ],
            ),
          ),
        const SizedBox(height: 22),
        ...List.generate(options.length, (i) {
          final selected = _selectedOption == i;
          bool? state;
          if (_checked) {
            final answerIdx = (q.payload['answer_index'] as num?)?.toInt();
            if (answerIdx != null && i == answerIdx) {
              state = true;
            } else if (selected) {
              state = _isCorrect;
            }
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: HCTactileCard(
              selected: selected,
              isCorrectState: state,
              onTap: _checked ? null : () => setState(() => _selectedOption = i),
              child: HCZhText(
                options[i],
                baseSize: 17,
                fontWeight: FontWeight.bold,
                textAlign: TextAlign.center,
                color: selected ? HCColors.primaryDark : HCColors.text(context),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSentenceBuilder(QuestionItem q) {
    final tokens = List<String>.from(q.payload['tokens'] ?? []);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(q.promptVi, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        // Answer drop zone
        Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF6F6F6),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE0E0E0)),
          ),
          child: _pickedTokenIndices.isEmpty
              ? const Center(
                  child: Text(
                    'Chạm các khối từ bên dưới để ghép câu',
                    style: TextStyle(color: HCColors.textSecondary),
                  ),
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _pickedTokenIndices.map((idx) {
                    return ActionChip(
                      backgroundColor: HCColors.holoGreen,
                      label: Text(
                        tokens[idx],
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: HCColors.primaryDark),
                      ),
                      onPressed: _checked
                          ? null
                          : () => setState(() => _pickedTokenIndices.remove(idx)),
                    );
                  }).toList(),
                ),
        ),
        const SizedBox(height: 26),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: List.generate(tokens.length, (i) {
            final used = _pickedTokenIndices.contains(i);
            return ActionChip(
              backgroundColor: used ? const Color(0xFFEEEEEE) : Colors.white,
              side: BorderSide(color: used ? Colors.transparent : const Color(0xFFD0D0D0), width: 1.5),
              label: Text(
                tokens[i],
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: used ? Colors.transparent : HCColors.textPrimary,
                ),
              ),
              onPressed: (used || _checked)
                  ? null
                  : () => setState(() => _pickedTokenIndices.add(i)),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildMatching(QuestionItem q) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(q.promptVi, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                children: _matchPairs.map((pair) {
                  final left = pair['left']!;
                  final done = _matchedLefts.contains(left);
                  final selected = _selectedLeft == left;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: (done || _checked)
                          ? null
                          : () => setState(() {
                                _selectedLeft = left;
                                _wrongRightFlash = null;
                              }),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                        decoration: BoxDecoration(
                          color: done
                              ? const Color(0xFFE2FDF5)
                              : (selected ? HCColors.holoGreen : Colors.white),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: done
                                ? HCColors.primary.withValues(alpha: 0.4)
                                : (selected ? HCColors.primary : const Color(0xFFE0E0E0)),
                            width: selected ? 2 : 1.5,
                          ),
                        ),
                        child: Text(
                          left,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: done ? HCColors.primaryDark.withValues(alpha: 0.5) : HCColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: _rightShuffled.map((right) {
                  final ownerLeft = _matchPairs.firstWhere((p) => p['right'] == right)['left']!;
                  final done = _matchedLefts.contains(ownerLeft);
                  final isWrong = _wrongRightFlash == right;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: (done || _selectedLeft == null || _checked)
                          ? null
                          : () {
                              if (ownerLeft == _selectedLeft) {
                                setState(() {
                                  _matchedLefts.add(ownerLeft);
                                  _selectedLeft = null;
                                  _wrongRightFlash = null;
                                });
                              } else {
                                setState(() => _wrongRightFlash = right);
                              }
                            },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
                        decoration: BoxDecoration(
                          color: done
                              ? const Color(0xFFE2FDF5)
                              : (isWrong ? HCColors.errorSoft : Colors.white),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: done
                                ? HCColors.primary.withValues(alpha: 0.4)
                                : (isWrong ? HCColors.errorRed : const Color(0xFFE0E0E0)),
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          right,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: done ? HCColors.primaryDark.withValues(alpha: 0.5) : HCColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildInputPinyin(QuestionItem q) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(q.promptVi, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 18),
        Text(
          q.promptZh,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 24),
        Container(
          decoration: BoxDecoration(
            color: HCColors.inputBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: TextField(
            controller: _inputCtrl,
            enabled: !_checked,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(
              hintText: 'Nhập Pinyin...',
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            ),
          ),
        ),
      ],
    );
  }

  /// 1:1 HelloChinese Bottom Result Sheet (#E2FDF5 green / #FFE9E9 red)
  Widget _buildResultPanel(QuestionItem q) {
    final explanation = (q.payload['explanation'] ?? '').toString();
    final dark = HCColors.isDark(context);
    final bg = _isCorrect
        ? (dark ? const Color(0xFF154335) : const Color(0xFFE2FDF5))
        : (dark ? const Color(0xFF402323) : HCColors.errorSoft);
    final fg = _isCorrect ? HCColors.primary : HCColors.errorRed;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(_isCorrect ? Icons.check_circle : Icons.cancel, color: fg, size: 26),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _isCorrect ? 'Chính xác!' : 'Chưa đúng',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: fg),
                ),
              ),
              IconButton(
                tooltip: 'Thảo luận & Báo lỗi',
                icon: Icon(Icons.forum_outlined, color: fg, size: 22),
                onPressed: () => showQuestionCommentsSheet(context, q.id),
              ),
            ],
          ),
          if (!_isCorrect && _correctAnswerHint.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Đáp án đúng: $_correctAnswerHint',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: fg),
            ),
          ],
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(explanation, style: const TextStyle(fontSize: 14, color: HCColors.textPrimary)),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: _isCorrect ? HCColors.primary : HCColors.errorRed,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(25)),
              ),
              onPressed: _next,
              child: Text(
                _index + 1 < _questions.length ? 'TIẾP TỤC' : 'HOÀN THÀNH BÀI HỌC',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 1:1 GeneralEndingActivity Celebration Screen
  Widget _buildEndingScreen() {
    final acc = _questions.isEmpty ? 100 : ((_correctCount / _questions.length) * 100).round();
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const HCPandaMascot(size: 140, mood: PandaMood.cheer),
              const SizedBox(height: 16),
              Text(
                'Hoàn thành bài học!',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: HCColors.text(context)),
              ),
              const SizedBox(height: 8),
              Text(
                widget.lesson.title,
                style: const TextStyle(fontSize: 16, color: HCColors.textSecondary),
              ),
              const SizedBox(height: 28),
              Row(
                children: [
                  Expanded(child: _endingStat('+${widget.lesson.xpReward}', 'Điểm XP', HCColors.primary)),
                  const SizedBox(width: 10),
                  Expanded(child: _endingStat('$acc%', 'Chính xác', const Color(0xFF29B6F6))),
                  const SizedBox(width: 10),
                  Expanded(child: _endingStat('+5', 'Xu thưởng', const Color(0xFFFFB300))),
                ],
              ),
              const Spacer(),
              HCButton(
                text: 'QUAY LẠI LỘ TRÌNH',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _audioButtons(String? url) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FilledButton.tonalIcon(
          style: FilledButton.styleFrom(
            backgroundColor: HCColors.holoGreen,
            foregroundColor: HCColors.primaryDark,
          ),
          onPressed: () => AudioService.playPath(url, rate: 1.0),
          icon: const Icon(Icons.volume_up, size: 20),
          label: const Text('Nghe', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
        const SizedBox(width: 10),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: HCColors.primaryDark,
            side: const BorderSide(color: HCColors.primary),
          ),
          onPressed: () => AudioService.playPath(url, rate: 0.7),
          icon: const Icon(Icons.slow_motion_video, size: 18),
          label: const Text('Chậm', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _endingStat(String val, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(val, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: HCColors.textSecondary)),
        ],
      ),
    );
  }
}
