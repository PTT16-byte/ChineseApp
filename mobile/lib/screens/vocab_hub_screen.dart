import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../models/course_models.dart';
import '../services/audio_service.dart';
import '../widgets/hc_widgets.dart';

/// Phase 4: KP Hub — Searchable 4,997 HSK 1-6 Vocab & 9,574 Hanzi Dictionary
class VocabHubScreen extends StatefulWidget {
  const VocabHubScreen({super.key});

  @override
  State<VocabHubScreen> createState() => _VocabHubScreenState();
}

class _VocabHubScreenState extends State<VocabHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  int _selectedHsk = 1;
  List<VocabCard> _vocabs = [];
  List<HanziItem> _hanzis = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 2, vsync: this);
    _fetchData();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchData() async {
    setState(() => _loading = true);
    final q = _searchCtrl.text.trim();
    try {
      final base = await ApiConfig.getBaseUrl();
      final vUri = q.isNotEmpty
          ? Uri.parse('$base/v1/vocab?q=${Uri.encodeQueryComponent(q)}&limit=80')
          : Uri.parse('$base/v1/vocab?hsk_level=$_selectedHsk&limit=100');
      final hUri = q.isNotEmpty
          ? Uri.parse('$base/v1/hanzi?q=${Uri.encodeQueryComponent(q)}&limit=80')
          : Uri.parse('$base/v1/hanzi?hsk_level=$_selectedHsk&limit=80');

      final res = await Future.wait([
        http.get(vUri).timeout(const Duration(seconds: 8)),
        http.get(hUri).timeout(const Duration(seconds: 8)),
      ]);
      if (!mounted) return;
      if (res[0].statusCode == 200) {
        final list = jsonDecode(res[0].body) as List<dynamic>;
        _vocabs = list.map((e) => VocabCard.fromJson(e as Map<String, dynamic>)).toList();
      }
      if (res[1].statusCode == 200) {
        final list = jsonDecode(res[1].body) as List<dynamic>;
        _hanzis = list.map((e) => HanziItem.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kho Từ vựng & Chữ Hán', style: TextStyle(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabCtrl,
          labelColor: HCColors.primaryDark,
          indicatorColor: HCColors.primary,
          tabs: [
            Tab(text: 'Từ vựng (${_vocabs.length})'),
            Tab(text: 'Chữ Hán (${_hanzis.length})'),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _fetchData(),
              decoration: InputDecoration(
                hintText: 'Tra cứu 4,997 từ & 9,574 chữ Hán...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _fetchData,
                ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: List.generate(6, (i) {
                final lv = i + 1;
                final active = lv == _selectedHsk && _searchCtrl.text.trim().isEmpty;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('HSK $lv'),
                    selected: active,
                    selectedColor: HCColors.holoGreen,
                    onSelected: (_) {
                      _searchCtrl.clear();
                      setState(() => _selectedHsk = lv);
                      _fetchData();
                    },
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(
                    controller: _tabCtrl,
                    children: [
                      // Tab 1: Vocab list
                      ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _vocabs.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, i) {
                          final v = _vocabs[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(vertical: 4),
                            title: Row(
                              children: [
                                HCZhText(v.hanzi, baseSize: 20, fontWeight: FontWeight.bold),
                                const SizedBox(width: 10),
                                Text(v.pinyin, style: const TextStyle(color: HCColors.primaryDark, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            subtitle: Text(v.meaningVi, maxLines: 2, overflow: TextOverflow.ellipsis),
                            trailing: IconButton(
                              icon: const Icon(Icons.volume_up, color: HCColors.primary),
                              onPressed: () => AudioService.playPath(
                                v.audioUrl ?? '/v1/audio/tts?text=${Uri.encodeQueryComponent(v.hanzi)}',
                              ),
                            ),
                          );
                        },
                      ),

                      // Tab 2: Hanzi grid
                      GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 4,
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 0.9,
                        ),
                        itemCount: _hanzis.length,
                        itemBuilder: (context, i) {
                          final h = _hanzis[i];
                          return Card(
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                AudioService.playPath('/v1/audio/tts?text=${Uri.encodeQueryComponent(h.char)}');
                                showModalBottomSheet(
                                  context: context,
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                                  ),
                                  builder: (_) => Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(h.char, style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w900)),
                                            const SizedBox(width: 16),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(h.pinyin, style: const TextStyle(fontSize: 22, color: HCColors.primaryDark, fontWeight: FontWeight.bold)),
                                                  Text(h.meaningVi, style: const TextStyle(fontSize: 16)),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 14),
                                        Text('• Bộ thủ: ${h.radical}   • Số nét: ${h.strokeCount}   • Chiết tự: ${h.decomposition}'),
                                        const SizedBox(height: 14),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(h.char, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                                  Text(h.pinyin, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: HCColors.primaryDark)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
