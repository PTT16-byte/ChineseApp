import 'dart:async';
import 'dart:math';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/api_config.dart';
import '../models/course_models.dart';
import '../services/api_client.dart';
import '../utils/hanzi_svg.dart';
import '../widgets/hc_widgets.dart';

/// Phase 7: Hanzi SVG Stroke-Order Animator + Tianzige (田字格) Guided Stroke Scorer
/// Powered by Make Me a Hanzi (9,574 chars with SVG outlines + medians).
class HanziCanvasScreen extends StatefulWidget {
  final String? initialChar;
  const HanziCanvasScreen({super.key, this.initialChar});

  @override
  State<HanziCanvasScreen> createState() => _HanziCanvasScreenState();
}

class _HanziCanvasScreenState extends State<HanziCanvasScreen> with SingleTickerProviderStateMixin {
  final AudioPlayer _audio = AudioPlayer();
  final TextEditingController _searchCtrl = TextEditingController();

  int _hskLevel = 1;
  List<HanziItem> _items = [];
  bool _loading = true;
  int _charIdx = 0;

  // Writing state
  int _completedStrokes = 0;
  final List<int> _strokeScores = [];
  List<Offset> _activeStroke = [];
  List<Offset>? _wrongFlashStroke;
  String _feedbackText = 'Đặt bút vào chấm tròn xanh và kéo theo hướng mũi tên.';
  bool _feedbackIsError = false;
  bool _showOutlineGuide = true;
  bool _showNextArrow = true;
  double _canvasSize = 300;

  // Animation state (either full character replay or single-stroke hint)
  late AnimationController _animCtrl;
  bool _animatingFull = false;
  int? _hintStrokeIdx;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..addListener(() {
        if (mounted) setState(() {});
      })
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          if (_animatingFull) {
            final total = _currentStrokeTotal;
            if ((_hintStrokeIdx ?? 0) + 1 < total) {
              setState(() => _hintStrokeIdx = (_hintStrokeIdx ?? 0) + 1);
              _animCtrl.forward(from: 0);
            } else {
              setState(() {
                _animatingFull = false;
                _hintStrokeIdx = null;
              });
            }
          } else {
            setState(() => _hintStrokeIdx = null);
          }
        }
      });
    _load(query: widget.initialChar);
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    _audio.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  HanziItem? get _currentItem => _items.isNotEmpty ? _items[_charIdx] : null;

  int get _currentStrokeTotal {
    final item = _currentItem;
    if (item == null) return 0;
    if (item.svgStrokes.isNotEmpty) return item.svgStrokes.length;
    return item.strokeCount;
  }

  Future<void> _load({String? query}) async {
    setState(() => _loading = true);
    final list = await ApiClient.fetchHanziList(hskLevel: _hskLevel, query: query);
    if (!mounted) return;
    setState(() {
      _items = list;
      _charIdx = 0;
      _loading = false;
      _resetWritingState();
    });
  }

  void _resetWritingState() {
    _animCtrl.stop();
    _animatingFull = false;
    _hintStrokeIdx = null;
    _completedStrokes = 0;
    _strokeScores.clear();
    _activeStroke = [];
    _wrongFlashStroke = null;
    _feedbackIsError = false;
    _feedbackText = 'Đặt bút vào chấm tròn xanh và kéo theo hướng mũi tên.';
  }

  void _playFullAnimation() {
    if (_currentStrokeTotal == 0) return;
    setState(() {
      _animatingFull = true;
      _hintStrokeIdx = 0;
    });
    _animCtrl.duration = const Duration(milliseconds: 780);
    _animCtrl.forward(from: 0);
  }

  void _playSingleStrokeHint(int strokeIdx) {
    if (strokeIdx >= _currentStrokeTotal) return;
    setState(() {
      _animatingFull = false;
      _hintStrokeIdx = strokeIdx;
    });
    _animCtrl.duration = const Duration(milliseconds: 850);
    _animCtrl.forward(from: 0);
  }

  Future<void> _playPronunciation(String hanzi) async {
    try {
      final base = await ApiConfig.getBaseUrl();
      await _audio.stop();
      await _audio.play(UrlSource('$base/v1/audio/tts?text=${Uri.encodeComponent(hanzi)}'));
    } catch (_) {}
  }

  void _onPanStart(DragStartDetails d) {
    if (_animatingFull) return;
    if (_completedStrokes >= _currentStrokeTotal) return;
    setState(() {
      _wrongFlashStroke = null;
      _activeStroke = [d.localPosition];
    });
  }

  void _onPanUpdate(DragUpdateDetails d) {
    if (_activeStroke.isEmpty) return;
    setState(() {
      _activeStroke.add(d.localPosition);
    });
  }

  void _onPanEnd(DragEndDetails d) {
    final item = _currentItem;
    if (item == null || _activeStroke.isEmpty) return;

    final strokePts = List<Offset>.from(_activeStroke);
    setState(() => _activeStroke = []);

    final total = _currentStrokeTotal;
    if (_completedStrokes >= total) return;

    // Evaluate against Make Me a Hanzi median if available
    if (_completedStrokes < item.medians.length) {
      final expectedMedian = HanziSvgUtils.convertMedian(item.medians[_completedStrokes], _canvasSize);
      final eval = HanziSvgUtils.scoreStroke(strokePts, expectedMedian, _canvasSize);

      if (eval.ok) {
        HapticFeedback.lightImpact();
        setState(() {
          _completedStrokes++;
          _strokeScores.add(eval.accuracy);
          _feedbackIsError = false;
          if (_completedStrokes >= total) {
            final avg = _strokeScores.isEmpty
                ? 100
                : (_strokeScores.reduce((a, b) => a + b) / _strokeScores.length).round();
            _feedbackText = 'Xuất sắc! Hoàn thành chữ "${item.char}" • Độ chính xác $avg%';
            _playPronunciation(item.char);
          } else {
            _feedbackText = '✓ ${eval.feedback} — Tiếp tục nét ${_completedStrokes + 1}/$total';
          }
        });
      } else {
        HapticFeedback.vibrate();
        setState(() {
          _wrongFlashStroke = strokePts;
          _feedbackIsError = true;
          _feedbackText = eval.feedback;
        });
        _playSingleStrokeHint(_completedStrokes);
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) setState(() => _wrongFlashStroke = null);
        });
      }
    } else {
      // Graceful fallback if medians missing
      setState(() {
        _completedStrokes++;
        _strokeScores.add(90);
        _feedbackIsError = false;
        _feedbackText = 'Nét $_completedStrokes/$total hoàn thành!';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = _currentItem;
    final total = _currentStrokeTotal;
    final doneChar = item != null && total > 0 && _completedStrokes >= total;

    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text(
          item == null
              ? 'Viết chữ Hán SVG'
              : 'Viết Hán tự (${_charIdx + 1}/${_items.length})',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
        actions: [
          if (item != null)
            IconButton(
              tooltip: 'Nghe phát âm',
              icon: const Icon(Icons.volume_up_rounded, color: HCColors.primary),
              onPressed: () => _playPronunciation(item.char),
            ),
          IconButton(
            tooltip: _showOutlineGuide ? 'Ẩn nét mờ (Luyện trí nhớ)' : 'Hiện nét mờ',
            icon: Icon(
              _showOutlineGuide ? Icons.visibility_rounded : Icons.visibility_off_rounded,
              color: _showOutlineGuide ? HCColors.primary : HCColors.subText(context),
            ),
            onPressed: () => setState(() => _showOutlineGuide = !_showOutlineGuide),
          ),
        ],
      ),
      body: Column(
        children: [
          // HSK Selector + Search 9,574 Hanzi
          Container(
            color: HCColors.card(context),
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: List.generate(6, (i) {
                            final lvl = i + 1;
                            final sel = _hskLevel == lvl && _searchCtrl.text.isEmpty;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  'HSK $lvl',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: sel ? Colors.white : HCColors.text(context),
                                  ),
                                ),
                                selected: sel,
                                selectedColor: HCColors.primary,
                                backgroundColor: HCColors.surface(context),
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  _searchCtrl.clear();
                                  setState(() => _hskLevel = lvl);
                                  _load();
                                },
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 112,
                      height: 36,
                      child: TextField(
                        controller: _searchCtrl,
                        style: TextStyle(fontSize: 13, color: HCColors.text(context)),
                        decoration: InputDecoration(
                          hintText: 'Tìm chữ...',
                          hintStyle: TextStyle(fontSize: 12, color: HCColors.subText(context)),
                          filled: true,
                          fillColor: HCColors.input(context),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                          suffixIcon: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.search, size: 18, color: HCColors.primary),
                            onPressed: () => _load(query: _searchCtrl.text),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (v) => _load(query: v),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
                : item == null
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Không tìm thấy chữ Hán phù hợp.', style: TextStyle(color: HCColors.subText(context))),
                            const SizedBox(height: 12),
                            ElevatedButton(
                              onPressed: () {
                                _searchCtrl.clear();
                                _load();
                              },
                              child: const Text('Quay lại HSK 1'),
                            ),
                          ],
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                        child: Column(
                          children: [
                            // Character header info
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  item.char,
                                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: HCColors.text(context)),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.pinyin}  •  ${item.meaningVi}',
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: HCColors.text(context)),
                                    ),
                                    Text(
                                      'Bộ ${item.radical} • $total nét${item.decomposition.isNotEmpty ? " • ${item.decomposition}" : ""}',
                                      style: TextStyle(fontSize: 12, color: HCColors.subText(context)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Feedback & Stroke counter banner
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: _feedbackIsError
                                    ? HCColors.errorBg(context)
                                    : (doneChar ? HCColors.holoBg(context) : HCColors.card(context)),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _feedbackIsError
                                      ? HCColors.error
                                      : (doneChar ? HCColors.primary : HCColors.border(context)),
                                ),
                              ),
                              child: Text(
                                _feedbackText,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: _feedbackIsError
                                      ? HCColors.error
                                      : (doneChar ? HCColors.primaryDark : HCColors.text(context)),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Tianzige SVG Canvas
                            Expanded(
                              child: Center(
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: LayoutBuilder(
                                    builder: (ctx, constraints) {
                                      _canvasSize = constraints.maxWidth;
                                      return Container(
                                        decoration: BoxDecoration(
                                          color: HCColors.card(ctx),
                                          border: Border.all(
                                            color: doneChar ? HCColors.primary : HCColors.primaryDark,
                                            width: 2.5,
                                          ),
                                          borderRadius: BorderRadius.circular(20),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.08),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(18),
                                          child: GestureDetector(
                                            onPanStart: _onPanStart,
                                            onPanUpdate: _onPanUpdate,
                                            onPanEnd: _onPanEnd,
                                            child: CustomPaint(
                                              size: Size(_canvasSize, _canvasSize),
                                              painter: _TianzigeSvgPainter(
                                                svgStrokes: item.svgStrokes,
                                                medians: item.medians,
                                                completedStrokes: _completedStrokes,
                                                activeStroke: _activeStroke,
                                                wrongFlashStroke: _wrongFlashStroke,
                                                animatingFull: _animatingFull,
                                                hintStrokeIdx: _hintStrokeIdx,
                                                animProgress: _animCtrl.value,
                                                showOutlineGuide: _showOutlineGuide,
                                                showNextArrow: _showNextArrow,
                                                isDark: HCColors.isDark(ctx),
                                                inkColor: HCColors.text(ctx),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Tool buttons: Animate Full / Stroke Hint / Toggle Arrow
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _miniActionBtn(
                                  context,
                                  icon: Icons.play_circle_outline_rounded,
                                  label: 'Xem nét',
                                  onTap: _playFullAnimation,
                                ),
                                _miniActionBtn(
                                  context,
                                  icon: Icons.lightbulb_outline_rounded,
                                  label: 'Gợi ý nét',
                                  onTap: () => _playSingleStrokeHint(
                                    _completedStrokes < total ? _completedStrokes : 0,
                                  ),
                                ),
                                _miniActionBtn(
                                  context,
                                  icon: _showNextArrow ? Icons.assistant_direction : Icons.directions_off,
                                  label: _showNextArrow ? 'Mũi tên: Bật' : 'Mũi tên: Tắt',
                                  onTap: () => setState(() => _showNextArrow = !_showNextArrow),
                                ),
                                _miniActionBtn(
                                  context,
                                  icon: Icons.refresh_rounded,
                                  label: 'Viết lại',
                                  onTap: () => setState(_resetWritingState),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Prev / Next character
                            Row(
                              children: [
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _charIdx = (_charIdx - 1 + _items.length) % _items.length;
                                      _resetWritingState();
                                    });
                                  },
                                  child: const Icon(Icons.chevron_left_rounded),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: HCButton(
                                    text: doneChar ? 'CHỮ TIẾP THEO ✓' : 'CHỮ TIẾP THEO',
                                    onPressed: () {
                                      setState(() {
                                        _charIdx = (_charIdx + 1) % _items.length;
                                        _resetWritingState();
                                      });
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _miniActionBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: HCColors.card(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: HCColors.border(context)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: HCColors.primary),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: HCColors.text(context))),
          ],
        ),
      ),
    );
  }
}

class _TianzigeSvgPainter extends CustomPainter {
  final List<String> svgStrokes;
  final List<List<List<double>>> medians;
  final int completedStrokes;
  final List<Offset> activeStroke;
  final List<Offset>? wrongFlashStroke;
  final bool animatingFull;
  final int? hintStrokeIdx;
  final double animProgress;
  final bool showOutlineGuide;
  final bool showNextArrow;
  final bool isDark;
  final Color inkColor;

  _TianzigeSvgPainter({
    required this.svgStrokes,
    required this.medians,
    required this.completedStrokes,
    required this.activeStroke,
    required this.wrongFlashStroke,
    required this.animatingFull,
    required this.hintStrokeIdx,
    required this.animProgress,
    required this.showOutlineGuide,
    required this.showNextArrow,
    required this.isDark,
    required this.inkColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 1. Tianzige dashed cross + faint diagonals
    final gridPaint = Paint()
      ..color = isDark ? const Color(0xFF3A3A40) : const Color(0xFFDDE3EA)
      ..strokeWidth = 1.2;
    _drawDashedLine(canvas, Offset(w / 2, 0), Offset(w / 2, h), gridPaint);
    _drawDashedLine(canvas, Offset(0, h / 2), Offset(w, h / 2), gridPaint);

    final diagPaint = Paint()
      ..color = (isDark ? const Color(0xFF3A3A40) : const Color(0xFFDDE3EA)).withValues(alpha: 0.45)
      ..strokeWidth = 1.0;
    _drawDashedLine(canvas, Offset.zero, Offset(w, h), diagPaint);
    _drawDashedLine(canvas, Offset(w, 0), Offset(0, h), diagPaint);

    // 2. Parse SVG paths
    final paths = svgStrokes.map((d) => HanziSvgUtils.parseStrokePath(d, w)).toList();

    // 3. Draw faint outline guide for all strokes
    if (showOutlineGuide) {
      final outlinePaint = Paint()
        ..color = isDark ? const Color(0xFF3E3E44) : const Color(0xFFE0E4E8)
        ..style = PaintingStyle.fill;
      for (final p in paths) {
        canvas.drawPath(p, outlinePaint);
      }
    }

    // 4. Draw completed strokes (or prior strokes during full animation)
    final filledCount = animatingFull ? (hintStrokeIdx ?? 0) : completedStrokes;
    final donePaint = Paint()
      ..color = animatingFull ? const Color(0xFF00AF78) : HCColors.primary
      ..style = PaintingStyle.fill;
    for (int i = 0; i < filledCount && i < paths.length; i++) {
      canvas.drawPath(paths[i], donePaint);
    }

    // 5. Draw animated brush-sweep stroke (clipped to exact SVG calligraphy outline!)
    if (hintStrokeIdx != null && hintStrokeIdx! < paths.length) {
      final idx = hintStrokeIdx!;
      final strokePath = paths[idx];
      if (idx < medians.length && medians[idx].length >= 2) {
        final medPts = HanziSvgUtils.convertMedian(medians[idx], w);
        final medPath = HanziSvgUtils.buildMedianPath(medPts);
        final metrics = medPath.computeMetrics().toList();
        if (metrics.isNotEmpty) {
          final m = metrics.first;
          final extract = m.extractPath(0, m.length * animProgress.clamp(0.0, 1.0));
          canvas.save();
          canvas.clipPath(strokePath);
          final brushPaint = Paint()
            ..color = animatingFull ? HCColors.primary : const Color(0xFFFF9800)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * 0.22
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round;
          canvas.drawPath(extract, brushPaint);
          canvas.restore();
        }
      } else {
        canvas.drawPath(
          strokePath,
          Paint()
            ..color = const Color(0xFFFF9800).withValues(alpha: 0.7)
            ..style = PaintingStyle.fill,
        );
      }
    }

    // 6. Next-stroke direction guide (green start dot + dashed arrow along median)
    if (!animatingFull && showNextArrow && completedStrokes < medians.length) {
      final medPts = HanziSvgUtils.convertMedian(medians[completedStrokes], w);
      if (medPts.length >= 2) {
        final guidePaint = Paint()
          ..color = HCColors.primary.withValues(alpha: 0.55)
          ..strokeWidth = 2.6
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round;
        final guidePath = HanziSvgUtils.buildMedianPath(medPts);
        canvas.drawPath(guidePath, guidePaint);

        // Start circle dot
        canvas.drawCircle(medPts.first, 8, Paint()..color = HCColors.primary);
        canvas.drawCircle(medPts.first, 3.5, Paint()..color = Colors.white);

        // Direction arrowhead at end
        final pEnd = medPts.last;
        final pPrev = medPts[medPts.length - 2];
        final angle = atan2(pEnd.dy - pPrev.dy, pEnd.dx - pPrev.dx);
        const arrowLen = 11.0;
        final arrowPath = Path()
          ..moveTo(pEnd.dx, pEnd.dy)
          ..lineTo(pEnd.dx - arrowLen * cos(angle - 0.5), pEnd.dy - arrowLen * sin(angle - 0.5))
          ..moveTo(pEnd.dx, pEnd.dy)
          ..lineTo(pEnd.dx - arrowLen * cos(angle + 0.5), pEnd.dy - arrowLen * sin(angle + 0.5));
        canvas.drawPath(arrowPath, guidePaint..strokeWidth = 3.0);
      }
    }

    // 7. Wrong-stroke red flash
    if (wrongFlashStroke != null && wrongFlashStroke!.length >= 2) {
      final redPaint = Paint()
        ..color = HCColors.error.withValues(alpha: 0.85)
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(HanziSvgUtils.buildMedianPath(wrongFlashStroke!), redPaint);
    }

    // 8. User's live active ink stroke
    if (activeStroke.length >= 2) {
      final livePaint = Paint()
        ..color = inkColor.withValues(alpha: 0.9)
        ..strokeWidth = 11
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      canvas.drawPath(HanziSvgUtils.buildMedianPath(activeStroke), livePaint);
    }
  }

  void _drawDashedLine(Canvas canvas, Offset p1, Offset p2, Paint paint) {
    const dash = 6.0;
    const gap = 5.0;
    final total = (p2 - p1).distance;
    final dir = (p2 - p1) / (total == 0 ? 1 : total);
    double cur = 0;
    while (cur < total) {
      final end = min(cur + dash, total);
      canvas.drawLine(p1 + dir * cur, p1 + dir * end, paint);
      cur += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _TianzigeSvgPainter oldDelegate) => true;
}
