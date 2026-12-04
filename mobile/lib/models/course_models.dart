class QuestionItem {
  final String id;
  final String qType;
  final String promptZh;
  final String promptPinyin;
  final String promptVi;
  final String? audioUrl;
  final Map<String, dynamic> payload;

  QuestionItem({
    required this.id,
    required this.qType,
    required this.promptZh,
    required this.promptPinyin,
    required this.promptVi,
    this.audioUrl,
    required this.payload,
  });

  factory QuestionItem.fromJson(Map<String, dynamic> j) => QuestionItem(
        id: j['id'] as String,
        qType: j['q_type'] as String,
        promptZh: (j['prompt_zh'] ?? '') as String,
        promptPinyin: (j['prompt_pinyin'] ?? '') as String,
        promptVi: (j['prompt_vi'] ?? '') as String,
        audioUrl: j['audio_url'] as String?,
        payload: Map<String, dynamic>.from(j['payload'] ?? {}),
      );
}

class LessonItem {
  final String id;
  final String title;
  final String lessonType;
  final int xpReward;
  final bool isPremium;
  final bool completed;

  LessonItem({
    required this.id,
    required this.title,
    required this.lessonType,
    required this.xpReward,
    required this.isPremium,
    this.completed = false,
  });
}

class UnitItem {
  final String id;
  final String title;
  final String subtitle;
  final bool isPremium;
  final List<LessonItem> lessons;

  UnitItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.isPremium,
    required this.lessons,
  });
}

class VocabCard {
  final String id;
  final String hanzi;
  final String pinyin;
  final String meaningVi;
  final String exampleZh;
  final String exampleVi;
  final String? audioUrl;

  VocabCard({
    required this.id,
    required this.hanzi,
    required this.pinyin,
    required this.meaningVi,
    required this.exampleZh,
    required this.exampleVi,
    this.audioUrl,
  });

  factory VocabCard.fromJson(Map<String, dynamic> j) => VocabCard(
        id: j['id'] as String,
        hanzi: j['hanzi'] as String,
        pinyin: j['pinyin'] as String,
        meaningVi: j['meaning_vi'] as String,
        exampleZh: (j['example_zh'] ?? '') as String,
        exampleVi: (j['example_vi'] ?? '') as String,
        audioUrl: j['audio_url'] as String?,
      );
}

class HanziItem {
  final String char;
  final String pinyin;
  final String meaningVi;
  final String radical;
  final int strokeCount;
  final String decomposition;
  final List<String> strokeHints;
  final List<String> svgStrokes;
  final List<List<List<double>>> medians;

  HanziItem({
    required this.char,
    required this.pinyin,
    required this.meaningVi,
    required this.radical,
    required this.strokeCount,
    required this.decomposition,
    required this.strokeHints,
    this.svgStrokes = const [],
    this.medians = const [],
  });

  factory HanziItem.fromJson(Map<String, dynamic> j) {
    final rawMedians = (j['medians'] as List<dynamic>?) ?? const [];
    final parsedMedians = rawMedians.map((stroke) {
      final pts = (stroke as List<dynamic>?) ?? const [];
      return pts.map((pt) {
        final pair = (pt as List<dynamic>?) ?? const [0, 0];
        return <double>[
          (pair[0] as num).toDouble(),
          (pair[1] as num).toDouble(),
        ];
      }).toList();
    }).toList();

    return HanziItem(
      char: j['char'] as String,
      pinyin: (j['pinyin'] ?? '') as String,
      meaningVi: (j['meaning_vi'] ?? '') as String,
      radical: (j['radical'] ?? '') as String,
      strokeCount: (j['stroke_count'] ?? 1) as int,
      decomposition: (j['decomposition'] ?? '') as String,
      strokeHints: List<String>.from(j['stroke_hints'] ?? []),
      svgStrokes: List<String>.from(j['svg_strokes'] ?? []),
      medians: parsedMedians,
    );
  }
}
