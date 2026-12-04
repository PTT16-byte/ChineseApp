import 'package:flutter/material.dart';
import '../db/local_db.dart';
import '../models/course_models.dart';
import '../services/api_client.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';

class SrsReviewScreen extends StatefulWidget {
  const SrsReviewScreen({super.key});

  @override
  State<SrsReviewScreen> createState() => _SrsReviewScreenState();
}

class _SrsReviewScreenState extends State<SrsReviewScreen> {
  List<VocabCard> _cards = [];
  bool _loading = true;
  int _idx = 0;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cards = await ApiClient.fetchDueSrsCards();
    if (!mounted) return;
    setState(() {
      _cards = cards;
      _loading = false;
      _idx = 0;
      _revealed = false;
    });
  }

  Future<void> _rate(int rating) async {
    final card = _cards[_idx];
    await LocalDb.enqueueSrsReview(card.id, rating);
    if (_idx + 1 < _cards.length) {
      setState(() {
        _idx++;
        _revealed = false;
      });
    } else {
      await ApiClient.syncNow();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã ôn xong toàn bộ thẻ SRS hôm nay!')),
      );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_cards.isEmpty) {
      return const Scaffold(body: Center(child: Text('Không có thẻ cần ôn tập.')));
    }
    final c = _cards[_idx];
    return Scaffold(
      appBar: AppBar(title: Text('Ôn tập SRS (${_idx + 1}/${_cards.length})')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Card(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => setState(() => _revealed = true),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(c.hanzi, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold)),
                        if (c.audioUrl != null) ...[
                          const SizedBox(height: 10),
                          IconButton.filledTonal(
                            style: IconButton.styleFrom(
                              backgroundColor: HCColors.holoGreen,
                              foregroundColor: HCColors.primaryDark,
                            ),
                            icon: const Icon(Icons.volume_up, size: 28),
                            onPressed: () => AudioService.playPath(c.audioUrl),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_revealed) ...[
                          Text(c.pinyin, style: const TextStyle(fontSize: 24, color: Colors.redAccent)),
                          const SizedBox(height: 12),
                          Text(c.meaningVi, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 20),
                          if (c.exampleZh.isNotEmpty)
                            Text(c.exampleZh, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
                          if (c.exampleVi.isNotEmpty)
                            Text(c.exampleVi, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey[600])),
                        ] else
                          Text('Chạm vào thẻ để lật đáp án', style: TextStyle(color: Colors.grey[600])),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_revealed)
              Row(
                children: [
                  Expanded(child: OutlinedButton(onPressed: () => _rate(1), child: const Text('Quên'))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () => _rate(2), child: const Text('Khó'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton(onPressed: () => _rate(3), child: const Text('Nhớ'))),
                  const SizedBox(width: 8),
                  Expanded(child: FilledButton.tonal(onPressed: () => _rate(4), child: const Text('Dễ'))),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
