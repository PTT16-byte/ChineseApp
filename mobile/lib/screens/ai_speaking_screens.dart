import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:speech_to_text/speech_to_text.dart';

import '../config/api_config.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';

// ---------------------------------------------------------------------------
// 1. AI CHAT HUB (Chọn kịch bản nhập vai — AIChatActivity)
// ---------------------------------------------------------------------------
class AIChatHubScreen extends StatefulWidget {
  const AIChatHubScreen({super.key});

  @override
  State<AIChatHubScreen> createState() => _AIChatHubScreenState();
}

class _AIChatHubScreenState extends State<AIChatHubScreen> {
  List<Map<String, dynamic>> _scenarios = [];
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
          .get(Uri.parse('$base/v1/ai/scenarios'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body) as List<dynamic>;
        _scenarios = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text(
          'AI Chat Nhập vai',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : _scenarios.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Không tải được danh sách tình huống.', style: TextStyle(color: HCColors.subText(context))),
                      const SizedBox(height: 12),
                      ElevatedButton(onPressed: _load, child: const Text('Thử lại')),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                  itemCount: _scenarios.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (ctx, idx) {
                    if (idx == 0) {
                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF00BFA5), Color(0xFF00897B)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(Icons.smart_toy_rounded, color: Colors.white, size: 28),
                                SizedBox(width: 10),
                                Text(
                                  'Trò chuyện tiếng Trung với AI',
                                  style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900),
                                ),
                              ],
                            ),
                            SizedBox(height: 6),
                            Text(
                              'Thực hành nói hoặc gõ tiếng Trung theo tình huống thực tế. AI tự động phát âm bản xứ, gợi ý câu trả lời và nhận xét ngữ pháp.',
                              style: TextStyle(color: Colors.white70, fontSize: 13),
                            ),
                          ],
                        ),
                      );
                    }
                    final sc = _scenarios[idx - 1];
                    return Material(
                      color: HCColors.card(ctx),
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => Navigator.push(
                          ctx,
                          MaterialPageRoute(builder: (_) => AIChatScreen(scenario: sc)),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: HCColors.holoBg(ctx),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                alignment: Alignment.center,
                                child: Text((sc['emoji'] ?? '💬').toString(), style: const TextStyle(fontSize: 28)),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: HCColors.primary.withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'HSK ${sc['hsk_level']}',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HCColors.primary),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            (sc['title_zh'] ?? '').toString(),
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: HCColors.subText(ctx)),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      (sc['title'] ?? '').toString(),
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: HCColors.text(ctx)),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      (sc['goal_vi'] ?? '').toString(),
                                      style: TextStyle(fontSize: 12, color: HCColors.subText(ctx)),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: HCColors.primary),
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

// ---------------------------------------------------------------------------
// 2. AI CHAT SCREEN (Hội thoại 2 chiều + TTS + Gợi ý + Micro zh_CN)
// ---------------------------------------------------------------------------
class _ChatBubble {
  final bool isUser;
  final String zh;
  final String pinyin;
  final String vi;
  final String? feedback;
  final int? score;

  _ChatBubble({
    required this.isUser,
    required this.zh,
    this.pinyin = '',
    this.vi = '',
    this.feedback,
    this.score,
  });
}

class AIChatScreen extends StatefulWidget {
  final Map<String, dynamic> scenario;
  const AIChatScreen({super.key, required this.scenario});

  @override
  State<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends State<AIChatScreen> {
  final AudioPlayer _player = AudioPlayer();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  final List<_ChatBubble> _messages = [];
  List<Map<String, dynamic>> _suggestions = [];
  int _turnIndex = 0;
  bool _done = false;
  bool _sending = false;
  bool _showPinyin = true;
  bool _showVi = true;
  bool _isListening = false;
  final List<int> _turnScores = [];

  @override
  void initState() {
    super.initState();
    final opening = Map<String, dynamic>.from(widget.scenario['opening'] as Map);
    _messages.add(_ChatBubble(
      isUser: false,
      zh: (opening['ai_zh'] ?? '').toString(),
      pinyin: (opening['ai_pinyin'] ?? '').toString(),
      vi: (opening['ai_vi'] ?? '').toString(),
    ));
    _suggestions = ((opening['suggestions'] as List?) ?? [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    _playZh((opening['ai_zh'] ?? '').toString());
  }

  @override
  void dispose() {
    _player.dispose();
    _speech.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _playZh(String text) async {
    if (text.isEmpty) return;
    try {
      final base = await ApiConfig.getBaseUrl();
      await _player.stop();
      await _player.play(UrlSource('$base/v1/audio/tts?text=${Uri.encodeComponent(text)}'));
    } catch (_) {}
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }
    final available = await _speech.initialize();
    if (!available) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thiết bị chưa hỗ trợ nhận diện giọng nói, bạn có thể gõ hoặc bấm gợi ý.')),
        );
      }
      return;
    }
    setState(() => _isListening = true);
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'zh_CN'),
      onResult: (res) {
        if (!mounted) return;
        setState(() {
          _inputCtrl.text = res.recognizedWords;
        });
        if (res.finalResult) {
          setState(() => _isListening = false);
        }
      },
    );
  }

  Future<void> _sendMessage(String text) async {
    final clean = text.trim();
    if (clean.isEmpty || _sending || _done) return;

    _inputCtrl.clear();
    setState(() {
      _sending = true;
      _messages.add(_ChatBubble(isUser: true, zh: clean));
    });
    _scrollToBottom();

    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/ai/chat'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'scenario_id': widget.scenario['id'],
              'user_text': clean,
              'turn_index': _turnIndex,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final tScore = (data['turn_score'] as num?)?.toInt() ?? 85;
        _turnScores.add(tScore);
        final fb = (data['feedback_vi'] ?? '').toString();

        // Update user's last bubble with feedback
        final lastUser = _messages.removeLast();
        _messages.add(_ChatBubble(
          isUser: true,
          zh: lastUser.zh,
          feedback: fb,
          score: tScore,
        ));

        final aiZh = (data['ai_zh'] ?? '').toString();
        _messages.add(_ChatBubble(
          isUser: false,
          zh: aiZh,
          pinyin: (data['ai_pinyin'] ?? '').toString(),
          vi: (data['ai_vi'] ?? '').toString(),
        ));

        _turnIndex = (data['turn_index'] as num?)?.toInt() ?? (_turnIndex + 1);
        _done = data['done'] == true;
        _suggestions = ((data['suggestions'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        _playZh(aiZh);
        if (_done) {
          _claimChatReward();
        }
      }
    } catch (_) {}

    if (!mounted) return;
    setState(() => _sending = false);
    _scrollToBottom();
  }

  Future<void> _claimChatReward() async {
    final avg = _turnScores.isEmpty
        ? 85
        : (_turnScores.reduce((a, b) => a + b) / _turnScores.length).round();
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
          body: jsonEncode({
            'game_type': 'ai_chat',
            'score': avg * 2,
            'hsk_level': widget.scenario['hsk_level'] ?? 1,
          }),
        );
      }
    } catch (_) {}
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final avgScore = _turnScores.isEmpty
        ? 0
        : (_turnScores.reduce((a, b) => a + b) / _turnScores.length).round();

    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (widget.scenario['title'] ?? 'AI Chat').toString(),
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: HCColors.text(context)),
            ),
            Text(
              (widget.scenario['ai_role'] ?? '').toString(),
              style: TextStyle(fontSize: 12, color: HCColors.subText(context)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Bật/Tắt Pinyin',
            icon: Icon(Icons.spellcheck, color: _showPinyin ? HCColors.primary : HCColors.subText(context)),
            onPressed: () => setState(() => _showPinyin = !_showPinyin),
          ),
          IconButton(
            tooltip: 'Bật/Tắt Nghĩa Việt',
            icon: Icon(Icons.translate, color: _showVi ? HCColors.primary : HCColors.subText(context)),
            onPressed: () => setState(() => _showVi = !_showVi),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_done ? 1 : 0),
              itemBuilder: (ctx, i) {
                if (_done && i == _messages.length) {
                  return Container(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: HCColors.holoBg(ctx),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: HCColors.primary),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.verified_rounded, color: HCColors.primary, size: 40),
                        const SizedBox(height: 8),
                        Text(
                          'Hoàn thành hội thoại! Điểm trung bình: $avgScore/100',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: HCColors.text(ctx)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Đã cộng thưởng XP & Xu vào tài khoản của bạn.',
                          style: TextStyle(fontSize: 13, color: HCColors.subText(ctx)),
                        ),
                      ],
                    ),
                  );
                }
                final m = _messages[i];
                return Align(
                  alignment: m.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(ctx).size.width * 0.82),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: m.isUser ? HCColors.primary : HCColors.card(ctx),
                      borderRadius: BorderRadius.circular(18),
                      border: m.isUser ? null : Border.all(color: HCColors.border(ctx)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                m.zh,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: m.isUser ? Colors.white : HCColors.text(ctx),
                                ),
                              ),
                            ),
                            if (!m.isUser) ...[
                              const SizedBox(width: 8),
                              GestureDetector(
                                onTap: () => _playZh(m.zh),
                                child: const Icon(Icons.volume_up_rounded, color: HCColors.primary, size: 22),
                              ),
                            ],
                          ],
                        ),
                        if (!m.isUser && _showPinyin && m.pinyin.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(m.pinyin, style: const TextStyle(fontSize: 13, color: HCColors.primary, fontWeight: FontWeight.w600)),
                        ],
                        if (!m.isUser && _showVi && m.vi.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(m.vi, style: TextStyle(fontSize: 13, color: HCColors.subText(ctx))),
                        ],
                        if (m.isUser && m.feedback != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '★ ${m.score ?? 85}/100 • ${m.feedback}',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_suggestions.isNotEmpty && !_done)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              color: HCColors.card(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Gợi ý trả lời nhanh:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: HCColors.subText(context))),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _suggestions.map((s) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            backgroundColor: HCColors.holoBg(context),
                            label: Text(
                              '${s['zh']} (${s['vi']})',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: HCColors.text(context)),
                            ),
                            onPressed: () => _sendMessage((s['zh'] ?? '').toString()),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              color: HCColors.card(context),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(
                      _isListening ? Icons.mic : Icons.mic_none_rounded,
                      color: _isListening ? HCColors.error : HCColors.primary,
                      size: 28,
                    ),
                    onPressed: _done ? null : _toggleMic,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _inputCtrl,
                      enabled: !_done && !_sending,
                      style: TextStyle(color: HCColors.text(context)),
                      decoration: InputDecoration(
                        hintText: _isListening ? 'Đang nghe tiếng Trung...' : 'Nói hoặc gõ tiếng Trung...',
                        hintStyle: TextStyle(color: HCColors.subText(context)),
                        filled: true,
                        fillColor: HCColors.input(context),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: _sendMessage,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: _sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: HCColors.primary))
                        : const Icon(Icons.send_rounded, color: HCColors.primary),
                    onPressed: _done ? null : () => _sendMessage(_inputCtrl.text),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. SPEAKING LAB (Luyện phát âm chấm điểm từng chữ — Q36Speaking 1:1)
// ---------------------------------------------------------------------------
class SpeakingLabScreen extends StatefulWidget {
  const SpeakingLabScreen({super.key});

  @override
  State<SpeakingLabScreen> createState() => _SpeakingLabScreenState();
}

class _SpeakingLabScreenState extends State<SpeakingLabScreen> {
  final AudioPlayer _player = AudioPlayer();
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _manualCtrl = TextEditingController();

  int _hskLevel = 1;
  List<Map<String, dynamic>> _drills = [];
  int _idx = 0;
  bool _loading = true;
  bool _isListening = false;
  String _recognized = '';
  Map<String, dynamic>? _evalResult;

  @override
  void initState() {
    super.initState();
    _loadDrills();
  }

  @override
  void dispose() {
    _player.dispose();
    _speech.stop();
    _manualCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadDrills() async {
    setState(() {
      _loading = true;
      _idx = 0;
      _recognized = '';
      _evalResult = null;
    });
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/speaking/drills?hsk_level=$_hskLevel&limit=10'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body) as List<dynamic>;
        _drills = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _playSample(double rate) async {
    if (_drills.isEmpty) return;
    final d = _drills[_idx];
    try {
      final base = await ApiConfig.getBaseUrl();
      await _player.stop();
      await _player.setPlaybackRate(rate);
      await _player.play(UrlSource('$base${d['audio_url']}'));
    } catch (_) {}
  }

  Future<void> _toggleRecord() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      if (_recognized.isNotEmpty) {
        _evaluate(_recognized);
      }
      return;
    }

    final ok = await _speech.initialize();
    if (!ok) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không truy cập được Micro / Google Speech. Bạn có thể nhập Pinyin/Hán tự bên dưới để chấm.')),
        );
      }
      return;
    }
    setState(() {
      _isListening = true;
      _recognized = '';
      _evalResult = null;
    });
    await _speech.listen(
      listenOptions: SpeechListenOptions(localeId: 'zh_CN'),
      onResult: (r) {
        if (!mounted) return;
        setState(() => _recognized = r.recognizedWords);
        if (r.finalResult) {
          setState(() => _isListening = false);
          _evaluate(r.recognizedWords);
        }
      },
    );
  }

  Future<void> _evaluate(String spokenText) async {
    if (_drills.isEmpty || spokenText.trim().isEmpty) return;
    final d = _drills[_idx];
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/speaking/evaluate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'target_hanzi': d['hanzi'],
              'target_pinyin': d['pinyin'],
              'spoken_text': spokenText,
            }),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && mounted) {
        setState(() {
          _evalResult = jsonDecode(res.body) as Map<String, dynamic>;
        });
      }
    } catch (_) {}
  }

  void _nextDrill() {
    if (_drills.isEmpty) return;
    setState(() {
      _idx = (_idx + 1) % _drills.length;
      _recognized = '';
      _evalResult = null;
      _manualCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final drill = _drills.isNotEmpty ? _drills[_idx] : null;
    final chars = (_evalResult?['chars'] as List?) ?? [];
    final score = (_evalResult?['overall_score'] as num?)?.toInt();

    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Luyện Phát âm AI', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
      ),
      body: Column(
        children: [
          Container(
            color: HCColors.card(context),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(6, (i) {
                  final lvl = i + 1;
                  final sel = _hskLevel == lvl;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('HSK $lvl', style: TextStyle(fontWeight: FontWeight.w800, color: sel ? Colors.white : HCColors.text(context))),
                      selected: sel,
                      selectedColor: HCColors.primary,
                      backgroundColor: HCColors.surface(context),
                      onSelected: (_) {
                        setState(() => _hskLevel = lvl);
                        _loadDrills();
                      },
                    ),
                  );
                }),
              ),
            ),
          ),
          Expanded(
            child: _loading || drill == null
                ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
                : ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      Text(
                        'Câu ${_idx + 1}/${_drills.length}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: HCColors.subText(context), fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: HCColors.card(context),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: HCColors.border(context)),
                        ),
                        child: Column(
                          children: [
                            if (chars.isNotEmpty)
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 4,
                                children: chars.map((c) {
                                  final m = c as Map;
                                  final ok = m['ok'] == true;
                                  return Text(
                                    (m['char'] ?? '').toString(),
                                    style: TextStyle(
                                      fontSize: 34,
                                      fontWeight: FontWeight.w900,
                                      color: ok ? HCColors.primary : HCColors.error,
                                    ),
                                  );
                                }).toList(),
                              )
                            else
                              Text(
                                (drill['hanzi'] ?? '').toString(),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                              ),
                            const SizedBox(height: 10),
                            Text(
                              (drill['pinyin'] ?? '').toString(),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HCColors.primary),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              (drill['meaning_vi'] ?? '').toString(),
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 15, color: HCColors.subText(context)),
                            ),
                            const SizedBox(height: 14),
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: HCColors.surface(context),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.tips_and_updates_rounded, color: Color(0xFFFF9800), size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      (drill['tips_vi'] ?? '').toString(),
                                      style: TextStyle(fontSize: 12, color: HCColors.text(context)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: HCColors.holoBg(context),
                                    foregroundColor: HCColors.primaryDark,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  onPressed: () => _playSample(1.0),
                                  icon: const Icon(Icons.volume_up_rounded),
                                  label: const Text('Nghe mẫu', style: TextStyle(fontWeight: FontWeight.w800)),
                                ),
                                const SizedBox(width: 12),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: HCColors.primary,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  ),
                                  onPressed: () => _playSample(0.7),
                                  icon: const Icon(Icons.speed, size: 18),
                                  label: const Text('Chậm 0.7x', style: TextStyle(fontWeight: FontWeight.w700)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Center(
                        child: GestureDetector(
                          onTap: _toggleRecord,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: _isListening ? 96 : 84,
                            height: _isListening ? 96 : 84,
                            decoration: BoxDecoration(
                              color: _isListening ? HCColors.error : HCColors.primary,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: (_isListening ? HCColors.error : HCColors.primary).withValues(alpha: 0.35),
                                  blurRadius: 18,
                                  spreadRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                              color: Colors.white,
                              size: 42,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _isListening
                            ? 'Đang nghe... Nhấn lại để chấm điểm'
                            : (_recognized.isNotEmpty ? 'Bạn vừa đọc: $_recognized' : 'Nhấn Micro để đọc câu tiếng Trung'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: HCColors.subText(context)),
                      ),
                      if (score != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: score >= 70 ? HCColors.holoBg(context) : HCColors.errorBg(context),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: score >= 70 ? HCColors.primary : HCColors.error),
                          ),
                          child: Column(
                            children: [
                              Text(
                                'Điểm phát âm: $score / 100',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                  color: score >= 70 ? HCColors.primaryDark : HCColors.error,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                (_evalResult?['feedback_vi'] ?? '').toString(),
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: HCColors.text(context)),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _manualCtrl,
                              style: TextStyle(color: HCColors.text(context)),
                              decoration: InputDecoration(
                                hintText: 'Hoặc gõ Pinyin/Hán tự để chấm thử...',
                                hintStyle: TextStyle(color: HCColors.subText(context), fontSize: 13),
                                filled: true,
                                fillColor: HCColors.card(context),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: HCColors.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => _evaluate(_manualCtrl.text),
                            child: const Text('Chấm', style: TextStyle(fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      HCButton(text: 'Câu tiếp theo', onPressed: _nextDrill),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
