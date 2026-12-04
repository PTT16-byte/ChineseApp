import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings extends ChangeNotifier {
  static final AppSettings instance = AppSettings._();
  AppSettings._();

  static const _keyDarkMode = 'setting_dark_mode';
  static const _keyShowPinyin = 'setting_show_pinyin';
  static const _keyTraditional = 'setting_traditional_zh';
  static const _keyHanziScale = 'setting_hanzi_scale';
  static const _keyReminderEnabled = 'setting_reminder_enabled';
  static const _keyReminderHour = 'setting_reminder_hour';
  static const _keyReminderMinute = 'setting_reminder_minute';

  bool _darkMode = false;
  bool _showPinyin = true;
  bool _traditionalChinese = false;
  double _hanziScale = 1.0;
  bool _reminderEnabled = false;
  int _reminderHour = 20;
  int _reminderMinute = 0;

  bool get darkMode => _darkMode;
  bool get showPinyin => _showPinyin;
  bool get traditionalChinese => _traditionalChinese;
  double get hanziScale => _hanziScale;
  bool get reminderEnabled => _reminderEnabled;
  int get reminderHour => _reminderHour;
  int get reminderMinute => _reminderMinute;

  String get reminderTimeLabel =>
      '${_reminderHour.toString().padLeft(2, '0')}:${_reminderMinute.toString().padLeft(2, '0')}';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _darkMode = prefs.getBool(_keyDarkMode) ?? false;
    _showPinyin = prefs.getBool(_keyShowPinyin) ?? true;
    _traditionalChinese = prefs.getBool(_keyTraditional) ?? false;
    _hanziScale = prefs.getDouble(_keyHanziScale) ?? 1.0;
    _reminderEnabled = prefs.getBool(_keyReminderEnabled) ?? false;
    _reminderHour = prefs.getInt(_keyReminderHour) ?? 20;
    _reminderMinute = prefs.getInt(_keyReminderMinute) ?? 0;
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _darkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyDarkMode, value);
    notifyListeners();
  }

  Future<void> setShowPinyin(bool value) async {
    _showPinyin = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyShowPinyin, value);
    notifyListeners();
  }

  Future<void> setTraditionalChinese(bool value) async {
    _traditionalChinese = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyTraditional, value);
    notifyListeners();
  }

  Future<void> setHanziScale(double value) async {
    _hanziScale = value.clamp(0.85, 1.4);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_keyHanziScale, _hanziScale);
    notifyListeners();
  }

  Future<void> setReminder({required bool enabled, int? hour, int? minute}) async {
    _reminderEnabled = enabled;
    if (hour != null) _reminderHour = hour;
    if (minute != null) _reminderMinute = minute;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyReminderEnabled, _reminderEnabled);
    await prefs.setInt(_keyReminderHour, _reminderHour);
    await prefs.setInt(_keyReminderMinute, _reminderMinute);
    notifyListeners();
  }

  /// Common Simplified -> Traditional converter for HSK display preview & UI
  static const Map<String, String> _s2t = {
    '汉': '漢', '语': '語', '学': '學', '习': '習', '国': '國', '爱': '愛',
    '欢': '歡', '迎': '迎', '请': '請', '问': '問', '谢': '謝', '对': '對',
    '没': '沒', '关': '關', '系': '係', '再': '再', '见': '見', '这': '這',
    '个': '個', '们': '們', '时': '時', '间': '間', '点': '點', '钱': '錢',
    '买': '買', '卖': '賣', '书': '書', '电': '電', '话': '話', '车': '車',
    '飞': '飛', '机': '機', '场': '場', '医': '醫', '院': '院', '饭': '飯',
    '馆': '館', '菜': '菜', '茶': '茶', '热': '熱', '听': '聽', '说': '說',
    '读': '讀', '写': '寫', '认': '認', '识': '識', '兴': '興', '觉': '覺',
    '乐': '樂', '长': '長', '开': '開', '门': '門', '来': '來', '进': '進',
    '经': '經', '常': '常', '帮': '幫', '助': '助', '准': '準', '备': '備',
    '练': '練', '试': '試', '题': '題', '词': '詞', '汇': '彙', '声': '聲',
    '调': '調', '画': '畫', '笔': '筆', '顺': '順', '简': '簡', '体': '體',
    '繁': '繁', '网': '網', '络': '絡', '软': '軟', '件': '件', '数': '數',
  };

  static String formatZh(String text) {
    if (!instance.traditionalChinese) return text;
    final sb = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      final ch = text[i];
      sb.write(_s2t[ch] ?? ch);
    }
    return sb.toString();
  }
}
