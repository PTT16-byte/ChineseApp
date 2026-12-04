import 'package:flutter/material.dart';
import '../widgets/hc_widgets.dart';
import 'ai_speaking_screens.dart';
import 'difficult_kp_screen.dart';
import 'gamification_screens.dart';
import 'hanzi_canvas_screen.dart';
import 'mini_games_screen.dart';
import 'pinyin_chart_screen.dart';
import 'srs_review_screen.dart';
import 'vocab_hub_screen.dart';

/// Tab 2: "Luyện tập" (Review & Practice Hub)
class PracticeHubScreen extends StatelessWidget {
  const PracticeHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        title: Text(
          'Luyện tập',
          style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context)),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          // Smart SRS Review Hero Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF00D592), Color(0xFF00AF78)],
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
                    Icon(Icons.auto_awesome, color: Colors.white, size: 26),
                    SizedBox(width: 8),
                    Text(
                      'Ôn tập thông minh (SRS)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Ôn lại từ vựng đúng thời điểm sắp quên theo thuật toán SM-2.',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: HCColors.primaryDark,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SrsReviewScreen()),
                    );
                  },
                  child: const Text('Bắt đầu ôn ngay', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Kỹ năng chuyên biệt',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: HCColors.text(context)),
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.25,
            children: [
              _practiceCard(
                context,
                icon: Icons.sports_esports_rounded,
                color: const Color(0xFF673AB7),
                title: 'Mini-Games Arcade',
                subtitle: '4 game đua tốc độ HSK 1-6',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GameEntranceScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.smart_toy_rounded,
                color: const Color(0xFF00BFA5),
                title: 'AI Chat Nhập vai',
                subtitle: '5 tình huống giao tiếp thật',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AIChatHubScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.mic_rounded,
                color: const Color(0xFFFF5722),
                title: 'Luyện Phát âm AI',
                subtitle: 'Chấm điểm từng chữ Hán',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SpeakingLabScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.error_outline_rounded,
                color: const Color(0xFFE24646),
                title: 'Từ hay sai',
                subtitle: 'Ôn lại lỗi sai từ bài học',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DifficultKpScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.draw,
                color: const Color(0xFF00D592),
                title: 'Viết chữ Hán',
                subtitle: 'Lưới điền tự 田字格',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HanziCanvasScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.style,
                color: const Color(0xFFFF9800),
                title: 'Flashcard từ vựng',
                subtitle: 'Lật thẻ nhớ nhanh',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SrsReviewScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.hearing,
                color: const Color(0xFF4285F4),
                title: 'Luyện nghe & Pinyin',
                subtitle: '4 thanh điệu chuẩn',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const PinyinChartScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.menu_book,
                color: const Color(0xFF9C27B0),
                title: 'Kho Từ & Hán tự',
                subtitle: '4,997 từ • 9,574 chữ',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const VocabHubScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.task_alt,
                color: const Color(0xFFE91E63),
                title: 'Nhiệm vụ ngày',
                subtitle: 'Nhận thưởng Xu mỗi ngày',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const DailyQuestsScreen()),
                ),
              ),
              _practiceCard(
                context,
                icon: Icons.storefront,
                color: const Color(0xFFFFB300),
                title: 'Cửa hàng Xu',
                subtitle: 'Đổi Băng Streak & x2 XP',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CoinShopScreen()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _practiceCard(
    BuildContext context, {
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: HCColors.card(context),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 10),
              Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: HCColors.text(context))),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 12, color: HCColors.subText(context))),
            ],
          ),
        ),
      ),
    );
  }
}
