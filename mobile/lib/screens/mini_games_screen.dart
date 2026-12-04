import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../services/api_client.dart';
import '../widgets/hc_widgets.dart';

class GameVocab {
  final String id;
  final String hanzi;
  final String pinyin;
  final String meaningVi;
  final int hskLevel;
  final String audioUrl;

  GameVocab({
    required this.id,
    required this.hanzi,
    required this.pinyin,
    required this.meaningVi,
    required this.hskLevel,
    required this.audioUrl,
  });

  factory GameVocab.fromJson(Map<String, dynamic> j) => GameVocab(
        id: (j['id'] ?? '').toString(),
        hanzi: (j['hanzi'] ?? '').toString(),
        pinyin: (j['pinyin'] ?? '').toString(),
        meaningVi: (j['meaning_vi'] ?? '').toString(),
        hskLevel: (j['hsk_level'] as num?)?.toInt() ?? 1,
        audioUrl: (j['audio_url'] ?? '').toString(),
      );
}

class _GameApi {
  static Future<List<GameVocab>> fetchPool(int hskLevel, {int limit = 24}) async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .get(Uri.parse('$base/v1/games/pool?hsk_level=$hskLevel&limit=$limit'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.map((e) => GameVocab.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    // Offline fallback pool
    return [
      GameVocab(id: 'f1', hanzi: '你好', pinyin: 'nǐ hǎo', meaningVi: 'Xin chào', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E4%BD%A0%E5%A5%BD'),
      GameVocab(id: 'f2', hanzi: '谢谢', pinyin: 'xièxie', meaningVi: 'Cảm ơn', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E8%B0%A2%E8%B0%A2'),
      GameVocab(id: 'f3', hanzi: '再见', pinyin: 'zàijiàn', meaningVi: 'Tạm biệt', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%86%8D%E8%A7%81'),
      GameVocab(id: 'f4', hanzi: '朋友', pinyin: 'péngyou', meaningVi: 'Bạn bè', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E6%9C%8B%E5%8F%8B'),
      GameVocab(id: 'f5', hanzi: '老师', pinyin: 'lǎoshī', meaningVi: 'Giáo viên', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E8%80%81%E5%B8%88'),
      GameVocab(id: 'f6', hanzi: '学生', pinyin: 'xuésheng', meaningVi: 'Học sinh', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%AD%A6%E7%94%9F'),
      GameVocab(id: 'f7', hanzi: '中国', pinyin: 'Zhōngguó', meaningVi: 'Trung Quốc', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E4%B8%AD%E5%9B%BD'),
      GameVocab(id: 'f8', hanzi: '喜欢', pinyin: 'xǐhuan', meaningVi: 'Thích', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%96%9C%E6%AC%A2'),
      GameVocab(id: 'f9', hanzi: '学习', pinyin: 'xuéxí', meaningVi: 'Học tập', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%AD%A6%E4%B9%A0'),
      GameVocab(id: 'f10', hanzi: '今天', pinyin: 'jīntiān', meaningVi: 'Hôm nay', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E4%BB%8A%E5%A4%A9'),
      GameVocab(id: 'f11', hanzi: '喝茶', pinyin: 'hē chá', meaningVi: 'Uống trà', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%96%9D%E8%8C%B6'),
      GameVocab(id: 'f12', hanzi: '吃饭', pinyin: 'chī fàn', meaningVi: 'Ăn cơm', hskLevel: 1, audioUrl: '/v1/audio/tts?text=%E5%90%83%E9%A5%AD'),
    ];
  }

  static Future<Map<String, int>> submitReward(String gameType, int score, int hskLevel) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'highscore_$gameType';
    final oldBest = prefs.getInt(key) ?? 0;
    if (score > oldBest) {
      await prefs.setInt(key, score);
    }

    int xp = (score ~/ 10).clamp(5, 60);
    int coins = (score ~/ 25).clamp(2, 25);

    try {
      final token = await ApiClient.ensureGuestSession();
      if (token != null && token != 'offline_guest') {
        final base = await ApiConfig.getBaseUrl();
        final res = await http
            .post(
              Uri.parse('$base/v1/games/reward'),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
              body: jsonEncode({
                'game_type': gameType,
                'score': score,
                'hsk_level': hskLevel,
              }),
            )
            .timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          xp = (data['xp_gained'] as num?)?.toInt() ?? xp;
          coins = (data['coins_gained'] as num?)?.toInt() ?? coins;
        }
      }
    } catch (_) {}

    return {'xp': xp, 'coins': coins, 'best': max(oldBest, score)};
  }
}

/// Cổng vào Mini-Games Arcade (GameEntranceActivity 1:1)
class GameEntranceScreen extends StatefulWidget {
  const GameEntranceScreen({super.key});

  @override
  State<GameEntranceScreen> createState() => _GameEntranceScreenState();
}

class _GameEntranceScreenState extends State<GameEntranceScreen> {
  int _hskLevel = 1;
  Map<String, int> _highScores = {};

  @override
  void initState() {
    super.initState();
    _loadHighScores();
  }

  Future<void> _loadHighScores() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _highScores = {
        'matching': prefs.getInt('highscore_matching') ?? 0,
        'recognition': prefs.getInt('highscore_recognition') ?? 0,
        'listening': prefs.getInt('highscore_listening') ?? 0,
        'truefalse': prefs.getInt('highscore_truefalse') ?? 0,
      };
    });
  }

  Future<void> _launchGame(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _loadHighScores();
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
          'Mini-Games Arcade',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF7B1FA2), Color(0xFF512DA8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.sports_esports, color: Colors.white, size: 28),
                    SizedBox(width: 10),
                    Text(
                      'Đấu trường Hán tự',
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Chọn cấp độ HSK từ kho 4,997 từ vựng để đua tốc độ, kiếm XP và Xu thưởng!',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: List.generate(6, (idx) {
                      final lvl = idx + 1;
                      final selected = _hskLevel == lvl;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(
                            'HSK $lvl',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: selected ? const Color(0xFF512DA8) : Colors.white,
                            ),
                          ),
                          selected: selected,
                          selectedColor: const Color(0xFFFFE600),
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          side: BorderSide.none,
                          onSelected: (_) => setState(() => _hskLevel = lvl),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _gameTile(
            context,
            title: 'Nối cặp siêu tốc',
            code: 'r-2-matching',
            subtitle: 'Ghép 6 cặp Hán tự & nghĩa Việt trong 60 giây',
            icon: Icons.grid_view_rounded,
            color: const Color(0xFF00D592),
            bestScore: _highScores['matching'] ?? 0,
            onTap: () => _launchGame(MatchingGameScreen(hskLevel: _hskLevel)),
          ),
          const SizedBox(height: 12),
          _gameTile(
            context,
            title: 'Nhận diện Hán tự',
            code: 'c-1-wordrecognition',
            subtitle: 'Nhìn nghĩa chọn đúng chữ Hán — 45 giây, 3 tim',
            icon: Icons.flash_on_rounded,
            color: const Color(0xFFFF9800),
            bestScore: _highScores['recognition'] ?? 0,
            onTap: () => _launchGame(WordRecognitionGameScreen(hskLevel: _hskLevel)),
          ),
          const SizedBox(height: 12),
          _gameTile(
            context,
            title: 'Nghe hiểu tốc độ',
            code: 'l-1-comprehension',
            subtitle: 'Nghe phát âm bản xứ chọn từ chính xác (10 câu)',
            icon: Icons.headphones_rounded,
            color: const Color(0xFF4285F4),
            bestScore: _highScores['listening'] ?? 0,
            onTap: () => _launchGame(ListeningGameScreen(hskLevel: _hskLevel)),
          ),
          const SizedBox(height: 12),
          _gameTile(
            context,
            title: 'Đúng hay Sai Blitz',
            code: 'r-1-classification',
            subtitle: 'Phản xạ 1 giây: Hán tự & nghĩa có khớp không?',
            icon: Icons.bolt_rounded,
            color: const Color(0xFFE91E63),
            bestScore: _highScores['truefalse'] ?? 0,
            onTap: () => _launchGame(TrueFalseGameScreen(hskLevel: _hskLevel)),
          ),
        ],
      ),
    );
  }

  Widget _gameTile(
    BuildContext context, {
    required String title,
    required String code,
    required String subtitle,
    required IconData icon,
    required Color color,
    required int bestScore,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HCColors.card(context),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: color, size: 30),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: HCColors.text(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: HCColors.subText(context)),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Kỷ lục: $bestScore điểm',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_circle_fill, color: color, size: 34),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared Result Dialog for Mini-Games
// ---------------------------------------------------------------------------
Future<void> _showGameEndSheet(
  BuildContext context, {
  required String title,
  required String gameType,
  required int score,
  required int hskLevel,
  required VoidCallback onReplay,
}) async {
  final reward = await _GameApi.submitReward(gameType, score, hskLevel);
  if (!context.mounted) return;
  showModalBottomSheet(
    context: context,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: HCColors.card(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_rounded, color: Color(0xFFFFC107), size: 58),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: HCColors.text(ctx)),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _statBox(ctx, 'Điểm', '$score', HCColors.primary),
              _statBox(ctx, 'Kỷ lục', '${reward['best']}', const Color(0xFFFF9800)),
              _statBox(ctx, 'Thưởng', '+${reward['xp']} XP • +${reward['coins']} Xu', const Color(0xFF9C27B0)),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pop(context);
                  },
                  child: const Text('Quay lại', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HCButton(
                  text: 'Chơi tiếp',
                  onPressed: () {
                    Navigator.pop(ctx);
                    onReplay();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _statBox(BuildContext ctx, String label, String value, Color color) {
  return Column(
    children: [
      Text(label, style: TextStyle(fontSize: 12, color: HCColors.subText(ctx))),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
    ],
  );
}

// ---------------------------------------------------------------------------
// 1. MATCHING GAME (Nối cặp siêu tốc — r-2-matching)
// ---------------------------------------------------------------------------
class _MatchCard {
  final String pairId;
  final String text;
  final String? subText;
  final bool isHanzi;
  bool matched = false;

  _MatchCard({
    required this.pairId,
    required this.text,
    this.subText,
    required this.isHanzi,
  });
}

class MatchingGameScreen extends StatefulWidget {
  final int hskLevel;
  const MatchingGameScreen({super.key, required this.hskLevel});

  @override
  State<MatchingGameScreen> createState() => _MatchingGameScreenState();
}

class _MatchingGameScreenState extends State<MatchingGameScreen> {
  List<GameVocab> _pool = [];
  List<_MatchCard> _cards = [];
  int? _selectedIdx;
  int? _wrongIdxA;
  int? _wrongIdxB;
  int _score = 0;
  int _combo = 0;
  int _secondsLeft = 60;
  bool _loading = true;
  bool _finished = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startNewGame() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _finished = false;
      _score = 0;
      _combo = 0;
      _secondsLeft = 60;
      _selectedIdx = null;
    });
    _pool = await _GameApi.fetchPool(widget.hskLevel, limit: 30);
    if (!mounted) return;
    _dealBoard();
    setState(() => _loading = false);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        _finishGame();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _dealBoard() {
    final rnd = Random();
    final copy = List<GameVocab>.from(_pool)..shuffle(rnd);
    final chosen = copy.take(6).toList();
    final cards = <_MatchCard>[];
    for (final v in chosen) {
      cards.add(_MatchCard(pairId: v.id, text: v.hanzi, subText: v.pinyin, isHanzi: true));
      cards.add(_MatchCard(pairId: v.id, text: v.meaningVi, isHanzi: false));
    }
    cards.shuffle(rnd);
    setState(() {
      _cards = cards;
      _selectedIdx = null;
      _wrongIdxA = null;
      _wrongIdxB = null;
    });
  }

  void _onTapCard(int idx) {
    if (_finished || _cards[idx].matched || _wrongIdxA != null) return;
    if (_selectedIdx == null) {
      setState(() => _selectedIdx = idx);
      return;
    }
    if (_selectedIdx == idx) {
      setState(() => _selectedIdx = null);
      return;
    }

    final first = _cards[_selectedIdx!];
    final second = _cards[idx];
    if (first.pairId == second.pairId && first.isHanzi != second.isHanzi) {
      setState(() {
        first.matched = true;
        second.matched = true;
        _combo++;
        _score += 20 + (_combo * 5);
        _selectedIdx = null;
      });
      if (_cards.every((c) => c.matched)) {
        _score += 30;
        Future.delayed(const Duration(milliseconds: 350), () {
          if (mounted && !_finished) _dealBoard();
        });
      }
    } else {
      final a = _selectedIdx!;
      setState(() {
        _combo = 0;
        _wrongIdxA = a;
        _wrongIdxB = idx;
        _selectedIdx = null;
      });
      Future.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) return;
        setState(() {
          _wrongIdxA = null;
          _wrongIdxB = null;
        });
      });
    }
  }

  void _finishGame() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    _showGameEndSheet(
      context,
      title: 'Hết giờ! Nối cặp siêu tốc',
      gameType: 'matching',
      score: _score,
      hskLevel: widget.hskLevel,
      onReplay: _startNewGame,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Nối cặp • HSK ${widget.hskLevel}', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '⏱ ${_secondsLeft}s  •  $_score đ',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: HCColors.primary),
              ),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  if (_combo >= 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        '🔥 Combo x$_combo!',
                        style: const TextStyle(color: Color(0xFFFF9800), fontWeight: FontWeight.w900, fontSize: 16),
                      ),
                    ),
                  Expanded(
                    child: GridView.builder(
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                        childAspectRatio: 0.92,
                      ),
                      itemCount: _cards.length,
                      itemBuilder: (ctx, i) {
                        final c = _cards[i];
                        final isSel = _selectedIdx == i;
                        final isWrong = _wrongIdxA == i || _wrongIdxB == i;
                        if (c.matched) {
                          return const SizedBox.shrink();
                        }
                        Color bg = HCColors.card(ctx);
                        Color border = HCColors.border(ctx);
                        if (isWrong) {
                          bg = HCColors.errorBg(ctx);
                          border = HCColors.error;
                        } else if (isSel) {
                          bg = HCColors.holoBg(ctx);
                          border = HCColors.primary;
                        }
                        return InkWell(
                          onTap: () => _onTapCard(i),
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: border, width: isSel || isWrong ? 2.5 : 1.2),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  c.text,
                                  textAlign: TextAlign.center,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: c.isHanzi ? 22 : 13,
                                    fontWeight: FontWeight.w800,
                                    color: HCColors.text(ctx),
                                  ),
                                ),
                                if (c.subText != null && c.subText!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    c.subText!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 11, color: HCColors.subText(ctx)),
                                  ),
                                ],
                              ],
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

// ---------------------------------------------------------------------------
// 2. WORD RECOGNITION GAME (Nhận diện Hán tự — c-1-wordrecognition)
// ---------------------------------------------------------------------------
class WordRecognitionGameScreen extends StatefulWidget {
  final int hskLevel;
  const WordRecognitionGameScreen({super.key, required this.hskLevel});

  @override
  State<WordRecognitionGameScreen> createState() => _WordRecognitionGameScreenState();
}

class _WordRecognitionGameScreenState extends State<WordRecognitionGameScreen> {
  List<GameVocab> _pool = [];
  GameVocab? _current;
  List<GameVocab> _options = [];
  int _score = 0;
  int _hearts = 3;
  int _secondsLeft = 45;
  bool _showPinyin = true;
  bool _loading = true;
  bool _finished = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startNewGame() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _finished = false;
      _score = 0;
      _hearts = 3;
      _secondsLeft = 45;
    });
    _pool = await _GameApi.fetchPool(widget.hskLevel, limit: 36);
    if (!mounted) return;
    _nextQuestion();
    setState(() => _loading = false);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        _finishGame();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _nextQuestion() {
    if (_pool.length < 4) return;
    final rnd = Random();
    final shuffled = List<GameVocab>.from(_pool)..shuffle(rnd);
    final opts = shuffled.take(4).toList();
    final target = opts[rnd.nextInt(4)];
    setState(() {
      _current = target;
      _options = opts;
    });
  }

  void _pick(GameVocab opt) {
    if (_finished || _current == null) return;
    if (opt.id == _current!.id) {
      setState(() => _score += 25);
      _nextQuestion();
    } else {
      setState(() => _hearts--);
      if (_hearts <= 0) {
        _finishGame();
      } else {
        _nextQuestion();
      }
    }
  }

  void _finishGame() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    _showGameEndSheet(
      context,
      title: _hearts <= 0 ? 'Hết tim mất rồi!' : 'Hoàn thành Nhận diện Hán tự',
      gameType: 'recognition',
      score: _score,
      hskLevel: widget.hskLevel,
      onReplay: _startNewGame,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Nhận diện Hán tự', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
        actions: [
          IconButton(
            tooltip: 'Bật/Tắt Pinyin',
            icon: Icon(_showPinyin ? Icons.visibility : Icons.visibility_off, color: HCColors.primary),
            onPressed: () => setState(() => _showPinyin = !_showPinyin),
          ),
        ],
      ),
      body: _loading || _current == null
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: List.generate(
                          3,
                          (i) => Icon(
                            Icons.favorite,
                            color: i < _hearts ? const Color(0xFFE24646) : HCColors.border(context),
                            size: 24,
                          ),
                        ),
                      ),
                      Text('⏱ ${_secondsLeft}s', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: HCColors.text(context))),
                      Text('$_score điểm', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: HCColors.primary)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: HCColors.card(context),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: HCColors.border(context)),
                    ),
                    child: Column(
                      children: [
                        Text('Chọn chữ Hán cho nghĩa:', style: TextStyle(color: HCColors.subText(context), fontSize: 13)),
                        const SizedBox(height: 10),
                        Text(
                          _current!.meaningVi,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                        ),
                        if (_showPinyin) ...[
                          const SizedBox(height: 8),
                          Text(
                            _current!.pinyin,
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: HCColors.primary),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Expanded(
                    child: GridView.count(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 1.35,
                      children: _options.map((o) {
                        return Material(
                          color: HCColors.card(context),
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _pick(o),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: HCColors.border(context), width: 1.5),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                o.hanzi,
                                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: HCColors.text(context)),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. LISTENING GAME (Nghe hiểu tốc độ — l-1-comprehension)
// ---------------------------------------------------------------------------
class ListeningGameScreen extends StatefulWidget {
  final int hskLevel;
  const ListeningGameScreen({super.key, required this.hskLevel});

  @override
  State<ListeningGameScreen> createState() => _ListeningGameScreenState();
}

class _ListeningGameScreenState extends State<ListeningGameScreen> {
  final AudioPlayer _player = AudioPlayer();
  List<GameVocab> _pool = [];
  GameVocab? _current;
  List<GameVocab> _options = [];
  int _round = 0;
  final int _totalRounds = 10;
  int _score = 0;
  String? _pickedId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _startNewGame() async {
    setState(() {
      _loading = true;
      _round = 0;
      _score = 0;
      _pickedId = null;
    });
    _pool = await _GameApi.fetchPool(widget.hskLevel, limit: 32);
    if (!mounted) return;
    setState(() => _loading = false);
    _nextRound();
  }

  void _nextRound() {
    if (_round >= _totalRounds) {
      _showGameEndSheet(
        context,
        title: 'Hoàn thành Nghe hiểu!',
        gameType: 'listening',
        score: _score,
        hskLevel: widget.hskLevel,
        onReplay: _startNewGame,
      );
      return;
    }
    final rnd = Random();
    final shuffled = List<GameVocab>.from(_pool)..shuffle(rnd);
    final opts = shuffled.take(4).toList();
    final target = opts[rnd.nextInt(4)];
    setState(() {
      _round++;
      _current = target;
      _options = opts;
      _pickedId = null;
    });
    _playAudio(1.0);
  }

  Future<void> _playAudio(double rate) async {
    if (_current == null) return;
    try {
      final base = await ApiConfig.getBaseUrl();
      await _player.stop();
      await _player.setPlaybackRate(rate);
      await _player.play(UrlSource('$base${_current!.audioUrl}'));
    } catch (_) {}
  }

  void _pick(GameVocab opt) {
    if (_pickedId != null || _current == null) return;
    final ok = opt.id == _current!.id;
    setState(() {
      _pickedId = opt.id;
      if (ok) _score += 30;
    });
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted) _nextRound();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Nghe hiểu • Câu $_round/$_totalRounds', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('$_score đ', style: const TextStyle(fontWeight: FontWeight.w900, color: HCColors.primary)),
            ),
          ),
        ],
      ),
      body: _loading || _current == null
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: () => _playAudio(1.0),
                        child: Container(
                          width: 96,
                          height: 96,
                          decoration: const BoxDecoration(
                            color: HCColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.volume_up_rounded, color: Colors.white, size: 46),
                        ),
                      ),
                      const SizedBox(width: 20),
                      GestureDetector(
                        onTap: () => _playAudio(0.7),
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: HCColors.card(context),
                            shape: BoxShape.circle,
                            border: Border.all(color: HCColors.primary, width: 2),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.speed, color: HCColors.primary, size: 22),
                              Text('0.7x', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HCColors.primary)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Expanded(
                    child: ListView.separated(
                      itemCount: _options.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (ctx, i) {
                        final o = _options[i];
                        Color bg = HCColors.card(ctx);
                        Color border = HCColors.border(ctx);
                        if (_pickedId != null) {
                          if (o.id == _current!.id) {
                            bg = HCColors.holoBg(ctx);
                            border = HCColors.primary;
                          } else if (o.id == _pickedId) {
                            bg = HCColors.errorBg(ctx);
                            border = HCColors.error;
                          }
                        }
                        return InkWell(
                          onTap: () => _pick(o),
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                            decoration: BoxDecoration(
                              color: bg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: border, width: 1.6),
                            ),
                            child: Row(
                              children: [
                                Text(o.hanzi, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: HCColors.text(ctx))),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(o.pinyin, style: const TextStyle(color: HCColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                                      Text(o.meaningVi, style: TextStyle(color: HCColors.subText(ctx), fontSize: 13)),
                                    ],
                                  ),
                                ),
                              ],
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

// ---------------------------------------------------------------------------
// 4. TRUE / FALSE BLITZ (Đúng hay Sai — r-1-classification)
// ---------------------------------------------------------------------------
class TrueFalseGameScreen extends StatefulWidget {
  final int hskLevel;
  const TrueFalseGameScreen({super.key, required this.hskLevel});

  @override
  State<TrueFalseGameScreen> createState() => _TrueFalseGameScreenState();
}

class _TrueFalseGameScreenState extends State<TrueFalseGameScreen> {
  List<GameVocab> _pool = [];
  GameVocab? _shownWord;
  String _shownMeaning = '';
  bool _isCorrectPair = true;
  int _score = 0;
  int _streak = 0;
  int _secondsLeft = 45;
  bool _loading = true;
  bool _finished = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startNewGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _startNewGame() async {
    _timer?.cancel();
    setState(() {
      _loading = true;
      _finished = false;
      _score = 0;
      _streak = 0;
      _secondsLeft = 45;
    });
    _pool = await _GameApi.fetchPool(widget.hskLevel, limit: 36);
    if (!mounted) return;
    _nextCard();
    setState(() => _loading = false);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        t.cancel();
        _finishGame();
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  void _nextCard() {
    if (_pool.length < 2) return;
    final rnd = Random();
    final word = _pool[rnd.nextInt(_pool.length)];
    final match = rnd.nextBool();
    String meaning = word.meaningVi;
    if (!match) {
      GameVocab other = _pool[rnd.nextInt(_pool.length)];
      while (other.id == word.id) {
        other = _pool[rnd.nextInt(_pool.length)];
      }
      meaning = other.meaningVi;
    }
    setState(() {
      _shownWord = word;
      _shownMeaning = meaning;
      _isCorrectPair = match;
    });
  }

  void _answer(bool userSaysTrue) {
    if (_finished) return;
    if (userSaysTrue == _isCorrectPair) {
      setState(() {
        _streak++;
        _score += 15 + (_streak * 3);
      });
    } else {
      setState(() {
        _streak = 0;
        _score = max(0, _score - 10);
      });
    }
    _nextCard();
  }

  void _finishGame() {
    if (_finished) return;
    _finished = true;
    _timer?.cancel();
    _showGameEndSheet(
      context,
      title: 'Hoàn thành Đúng hay Sai Blitz!',
      gameType: 'truefalse',
      score: _score,
      hskLevel: widget.hskLevel,
      onReplay: _startNewGame,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Đúng hay Sai • HSK ${widget.hskLevel}', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text('⏱ ${_secondsLeft}s • $_score đ', style: const TextStyle(fontWeight: FontWeight.w900, color: HCColors.primary)),
            ),
          ),
        ],
      ),
      body: _loading || _shownWord == null
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_streak >= 2)
                    Text('🔥 Chuỗi đúng x$_streak', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFFFF9800))),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                    decoration: BoxDecoration(
                      color: HCColors.card(context),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: HCColors.border(context), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text(
                          _shownWord!.hanzi,
                          style: TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _shownWord!.pinyin,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: HCColors.primary),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: Divider(),
                        ),
                        Text(
                          _shownMeaning,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: HCColors.text(context)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFE24646),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: () => _answer(false),
                          icon: const Icon(Icons.close_rounded, size: 26),
                          label: const Text('SAI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: HCColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: () => _answer(true),
                          icon: const Icon(Icons.check_rounded, size: 26),
                          label: const Text('ĐÚNG', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
