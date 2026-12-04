import 'package:flutter/material.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';

/// Phase 3: Interactive Pinyin Chart & 4 Tones Trainer (1:1 PyMainActivity + ToneLessonActivity)
class PinyinChartScreen extends StatefulWidget {
  const PinyinChartScreen({super.key});

  @override
  State<PinyinChartScreen> createState() => _PinyinChartScreenState();
}

class _PinyinChartScreenState extends State<PinyinChartScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  String _activeSyllable = 'ba';

  static const _syllables = [
    ('ba', 'py_ba', 'bā'), ('pa', 'py_pa', 'pā'), ('ma', 'py_ma', 'mā'), ('fa', 'py_fa', 'fā'),
    ('da', 'py_da', 'dā'), ('ta', 'py_ta', 'tā'), ('na', 'py_na', 'nā'), ('la', 'py_la', 'lā'),
    ('ga', 'py_ga', 'gā'), ('ka', 'py_ka', 'kā'), ('ha', 'py_ha', 'hā'), ('ji', 'py_ji', 'jī'),
    ('qi', 'py_qi', 'qī'), ('xi', 'py_xi', 'xī'), ('zhi', 'py_zhi', 'zhī'), ('chi', 'py_chi', 'chī'),
    ('shi', 'py_shi', 'shī'), ('ri', 'py_ri', 'rì'), ('zi', 'py_zi', 'zī'), ('ci', 'py_ci', 'cí'),
    ('si', 'py_si', 'sī'), ('bo', 'py_bo', 'bō'), ('po', 'py_po', 'pō'), ('mo', 'py_mo', 'mō'),
    ('fo', 'py_fo', 'fó'), ('de', 'py_de', 'de'), ('te', 'py_te', 'tè'), ('ne', 'py_ne', 'ne'),
    ('le', 'py_le', 'le'), ('ge', 'py_ge', 'gē'), ('ke', 'py_ke', 'kē'), ('he', 'py_he', 'hē'),
    ('bu', 'py_bu', 'bù'), ('pu', 'py_pu', 'pū'), ('mu', 'py_mu', 'mù'), ('fu', 'py_fu', 'fū'),
    ('du', 'py_du', 'dū'), ('tu', 'py_tu', 'tú'), ('nu', 'py_nu', 'nǔ'), ('lu', 'py_lu', 'lù'),
    ('gu', 'py_gu', 'gū'), ('ku', 'py_ku', 'kū'), ('hu', 'py_hu', 'hū'), ('ju', 'py_ju', 'jū'),
    ('qu', 'py_qu', 'qū'), ('xu', 'py_xu', 'xū'),
  ];

  static const _tones = [
    (id: 'tone_1', num: 1, hanzi: '妈', py: 'mā', name: 'Thanh 1 (Ngang cao 55)', vi: 'Mẹ', color: Color(0xFF00D592)),
    (id: 'tone_2', num: 2, hanzi: '麻', py: 'má', name: 'Thanh 2 (Đi lên 35)', vi: 'Tê / Cây gai', color: Color(0xFF29B6F6)),
    (id: 'tone_3', num: 3, hanzi: '马', py: 'mǎ', name: 'Thanh 3 (Xuống rồi lên 214)', vi: 'Con ngựa', color: Color(0xFFFF9800)),
    (id: 'tone_4', num: 4, hanzi: '骂', py: 'mà', name: 'Thanh 4 (Xuống mạnh 51)', vi: 'Mắng', color: Color(0xFFE24646)),
  ];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bg(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: const Text('Pinyin & 4 Thanh điệu', style: TextStyle(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: HCColors.primaryDark,
          indicatorColor: HCColors.primary,
          tabs: const [
            Tab(text: 'Bảng Pinyin'),
            Tab(text: '4 Thanh điệu'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabCtrl,
        children: [
          // Tab 1: Interactive Pinyin Grid
          Column(
            children: [
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: HCColors.holoGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.volume_up, color: HCColors.primaryDark, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Chạm bất kỳ âm tiết nào để nghe giọng chuẩn Bắc Kinh (Đang chọn: $_activeSyllable)',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: HCColors.primaryDark),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.35,
                  ),
                  itemCount: _syllables.length,
                  itemBuilder: (context, i) {
                    final (label, audioKey, toneLabel) = _syllables[i];
                    final selected = _activeSyllable == label;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        setState(() => _activeSyllable = label);
                        AudioService.playPath('/static/audio/$audioKey.mp3');
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected ? HCColors.primary : HCColors.surface(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              toneLabel,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: selected ? Colors.white : HCColors.text(context),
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

          // Tab 2: 4 Tones Visual Pitch Curves
          ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _tones.length,
            itemBuilder: (context, i) {
              final t = _tones[i];
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => AudioService.playPath('/static/audio/${t.id}.mp3'),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: t.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(t.hanzi, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: t.color)),
                              Text(t.py, style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: t.color)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(t.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text('Nghĩa: ${t.vi}', style: const TextStyle(color: HCColors.textSecondary)),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 60,
                          height: 44,
                          child: CustomPaint(painter: _ToneCurvePainter(tone: t.num, color: t.color)),
                        ),
                        const SizedBox(width: 6),
                        Icon(Icons.volume_up, color: t.color),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ToneCurvePainter extends CustomPainter {
  final int tone;
  final Color color;
  _ToneCurvePainter({required this.tone, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    if (tone == 1) {
      path.moveTo(6, size.height * 0.25);
      path.lineTo(size.width - 6, size.height * 0.25);
    } else if (tone == 2) {
      path.moveTo(6, size.height * 0.72);
      path.quadraticBezierTo(size.width * 0.5, size.height * 0.55, size.width - 6, size.height * 0.2);
    } else if (tone == 3) {
      path.moveTo(6, size.height * 0.55);
      path.quadraticBezierTo(size.width * 0.45, size.height * 0.95, size.width - 6, size.height * 0.35);
    } else {
      path.moveTo(6, size.height * 0.18);
      path.lineTo(size.width - 6, size.height * 0.85);
    }
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _ToneCurvePainter oldDelegate) => false;
}
