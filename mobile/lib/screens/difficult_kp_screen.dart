import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../services/api_client.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';
import 'hanzi_canvas_screen.dart';

/// 1:1 DifficultKpListActivity — Danh sách Từ hay sai tự động thu thập từ Bài học
class DifficultKpScreen extends StatefulWidget {
  const DifficultKpScreen({super.key});

  @override
  State<DifficultKpScreen> createState() => _DifficultKpScreenState();
}

class _DifficultKpScreenState extends State<DifficultKpScreen> {
  List<Map<String, dynamic>> _mistakes = [];
  bool _loading = true;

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
            Uri.parse('$base/v1/practice/mistakes'),
            headers: {if (token != null) 'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body) as List<dynamic>;
        _mistakes = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _markMastered(String id) async {
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      await http.delete(
        Uri.parse('$base/v1/practice/mistakes/$id'),
        headers: {if (token != null) 'Authorization': 'Bearer $token'},
      );
      await _load();
    } catch (_) {}
  }

  Future<void> _addToSrs(Map<String, dynamic> m) async {
    try {
      final token = await ApiClient.ensureGuestSession();
      final base = await ApiConfig.getBaseUrl();
      await http.post(
        Uri.parse('$base/v1/srs/add-word'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'hanzi': m['hanzi'],
          'pinyin': m['pinyin'] ?? '',
          'meaning_vi': m['meaning_vi'] ?? '',
          'hsk_level': 1,
        }),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã đưa "${m['hanzi']}" vào hàng đợi ôn tập SRS!')),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: HCColors.bgSoft(context),
      appBar: AppBar(
        backgroundColor: HCColors.card(context),
        elevation: 0,
        iconTheme: IconThemeData(color: HCColors.text(context)),
        title: Text('Từ hay sai (${_mistakes.length})', style: TextStyle(fontWeight: FontWeight.w800, color: HCColors.text(context))),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: HCColors.primary))
          : _mistakes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_rounded, color: HCColors.primary, size: 64),
                        const SizedBox(height: 12),
                        Text(
                          'Chưa có từ nào hay sai!',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: HCColors.text(context)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Mỗi khi bạn trả lời nhầm trong bài học, từ khó sẽ tự động được gom về đây để ôn lại.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: HCColors.subText(context)),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _mistakes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final m = _mistakes[i];
                    final zh = (m['hanzi'] ?? '').toString();
                    final py = (m['pinyin'] ?? '').toString();
                    final vi = (m['meaning_vi'] ?? '').toString();
                    final cnt = (m['wrong_count'] as num?)?.toInt() ?? 1;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: HCColors.card(ctx),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: HCColors.border(ctx)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        HCZhText(zh, baseSize: 22, fontWeight: FontWeight.w900),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: HCColors.errorBg(ctx),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            'Sai $cnt lần',
                                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: HCColors.errorRed),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (py.isNotEmpty)
                                      Text(py, style: const TextStyle(color: HCColors.primary, fontWeight: FontWeight.w700, fontSize: 13)),
                                    if (vi.isNotEmpty)
                                      Text(vi, style: TextStyle(color: HCColors.subText(ctx), fontSize: 14)),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.volume_up_rounded, color: HCColors.primary),
                                onPressed: () => AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(zh)}'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => _addToSrs(m),
                                icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                                label: const Text('Ôn SRS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                              ),
                              const SizedBox(width: 8),
                              if (zh.isNotEmpty)
                                OutlinedButton.icon(
                                  onPressed: () => Navigator.push(
                                    ctx,
                                    MaterialPageRoute(builder: (_) => HanziCanvasScreen(initialChar: zh[0])),
                                  ),
                                  icon: const Icon(Icons.draw_outlined, size: 16),
                                  label: const Text('Tập viết', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                ),
                              const Spacer(),
                              TextButton.icon(
                                onPressed: () => _markMastered((m['id'] ?? '').toString()),
                                icon: const Icon(Icons.check_circle_outline, size: 18, color: HCColors.primary),
                                label: const Text('Đã thuộc', style: TextStyle(color: HCColors.primary, fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
