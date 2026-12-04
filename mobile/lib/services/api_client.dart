import 'dart:convert';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';
import '../db/local_db.dart';
import '../models/course_models.dart';

class AuthResult {
  final bool ok;
  final String message;
  final Map<String, dynamic>? user;

  AuthResult({required this.ok, required this.message, this.user});
}

class ApiClient {
  static const _keyAccessToken = 'access_token';
  static const _keyRefreshToken = 'refresh_token';
  static const _keyUserJson = 'user_json';

  static Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    final tok = prefs.getString(_keyAccessToken);
    return tok != null && tok.isNotEmpty;
  }

  static Future<Map<String, dynamic>?> getCachedUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  static Future<void> _saveAuthSession(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccessToken, data['access_token'] as String);
    await prefs.setString(_keyRefreshToken, data['refresh_token'] as String);
    if (data['user'] != null) {
      await prefs.setString(_keyUserJson, jsonEncode(data['user']));
    }
  }

  static Future<void> logout() async {
    try {
      await GoogleSignIn().signOut();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyAccessToken);
    await prefs.remove(_keyRefreshToken);
    await prefs.remove(_keyUserJson);
  }

  static Future<AuthResult> googleLogin() async {
    try {
      final base = await ApiConfig.getBaseUrl();
      String? webClientId;
      try {
        final cfgRes = await http
            .get(Uri.parse('$base/v1/auth/google/config'))
            .timeout(const Duration(seconds: 6));
        if (cfgRes.statusCode == 200) {
          final cfg = jsonDecode(cfgRes.body) as Map<String, dynamic>;
          final cid = (cfg['web_client_id'] ?? '').toString().trim();
          if (cid.isNotEmpty) webClientId = cid;
        }
      } catch (_) {}

      GoogleSignInAccount? account;
      try {
        final googleSignIn = GoogleSignIn(
          scopes: const ['email', 'profile'],
          serverClientId: webClientId,
        );
        account = await googleSignIn.signIn();
      } catch (e) {
        // Fallback without serverClientId if GOOGLE_CLIENT_ID in .env was not a Web Client ID
        if (webClientId != null && e.toString().contains('10')) {
          final fallbackSignIn = GoogleSignIn(scopes: const ['email', 'profile']);
          account = await fallbackSignIn.signIn();
        } else {
          rethrow;
        }
      }

      if (account == null) {
        return AuthResult(ok: false, message: 'Bạn đã hủy đăng nhập Google.');
      }

      final auth = await account.authentication;
      final idToken = auth.idToken;
      final accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) && (accessToken == null || accessToken.isEmpty)) {
        return AuthResult(
          ok: false,
          message: 'Google không trả về token xác thực. Hãy kiểm tra lại OAuth Client ID trên Google Cloud Console.',
        );
      }

      final res = await http
          .post(
            Uri.parse('$base/v1/auth/google'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
              if (accessToken != null && accessToken.isNotEmpty) 'access_token': accessToken,
              'ui_lang': 'vi',
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveAuthSession(data);
        return AuthResult(
          ok: true,
          message: 'Đăng nhập Google thành công!',
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return AuthResult(ok: false, message: _extractError(res.body, res.statusCode));
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('ApiException: 10') || msg.contains('sign_in_failed')) {
        return AuthResult(
          ok: false,
          message:
              'Lỗi cấu hình Google OAuth (code 10): cần thêm Android OAuth Client ID với package "click.codexhub.chinese_app" và SHA-1 của APK trên Google Cloud Console.',
        );
      }
      return AuthResult(ok: false, message: 'Lỗi đăng nhập Google: $e');
    }
  }

  static Future<AuthResult> guestLogin({String displayName = 'Học viên'}) async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/guest'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'display_name': displayName, 'ui_lang': 'vi'}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveAuthSession(data);
        return AuthResult(
          ok: true,
          message: 'Đăng nhập chế độ khách thành công',
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return AuthResult(ok: false, message: _extractError(res.body, res.statusCode));
    } catch (_) {
      // Allow offline guest entry so app works even without internet
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyAccessToken, 'offline_guest');
      await prefs.setString(
        _keyUserJson,
        jsonEncode({
          'display_name': displayName,
          'email': null,
          'is_guest': true,
          'xp': 0,
          'streak_days': 0,
          'tier': 'free',
        }),
      );
      return AuthResult(ok: true, message: 'Đang dùng chế độ Offline');
    }
  }

  static Future<AuthResult> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/register'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'display_name': displayName.trim(),
              'email': email.trim(),
              'password': password,
              'ui_lang': 'vi',
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 201 || res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveAuthSession(data);
        return AuthResult(
          ok: true,
          message: 'Đăng ký thành công!',
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return AuthResult(ok: false, message: _extractError(res.body, res.statusCode));
    } catch (e) {
      return AuthResult(ok: false, message: 'Không kết nối được server: $e');
    }
  }

  static Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/login'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveAuthSession(data);
        return AuthResult(
          ok: true,
          message: 'Đăng nhập thành công!',
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return AuthResult(ok: false, message: _extractError(res.body, res.statusCode));
    } catch (e) {
      return AuthResult(ok: false, message: 'Không kết nối được server: $e');
    }
  }

  static Future<Map<String, dynamic>?> refreshProfile() async {
    final token = await ensureGuestSession();
    if (token == null || token == 'offline_guest') return getCachedUser();
    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http.get(
        Uri.parse('$base/v1/auth/me'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final user = jsonDecode(res.body) as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyUserJson, jsonEncode(user));
        return user;
      }
    } catch (_) {}
    return getCachedUser();
  }

  static String _extractError(String body, int code) {
    try {
      final m = jsonDecode(body);
      if (m is Map && m['detail'] != null) {
        final d = m['detail'].toString();
        if (d.contains('already registered')) return 'Email này đã được đăng ký.';
        if (d.contains('Invalid email or password')) return 'Sai email hoặc mật khẩu.';
        return d;
      }
    } catch (_) {}
    return 'Lỗi máy chủ (HTTP $code)';
  }

  static Future<String?> ensureGuestSession() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_keyAccessToken);
    if (existing != null && existing.isNotEmpty && existing != 'offline_guest') {
      return existing;
    }

    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/auth/guest'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'display_name': 'Học viên', 'ui_lang': 'vi'}),
          )
          .timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        await _saveAuthSession(data);
        return data['access_token'] as String;
      }
    } catch (_) {
      // Offline mode
    }
    return null;
  }

  static Future<List<UnitItem>> fetchCourseUnits({String courseId = 'course_hsk1_vi'}) async {
    final completed = await LocalDb.getCompletedLessonIds();
    final token = await ensureGuestSession();

    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/courses/$courseId/tree'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          await LocalDb.setCache('${courseId}_tree', res.body);
          return _parseUnits(res.body, completed);
        }
      } catch (_) {}
    }

    final cached = await LocalDb.getCache('${courseId}_tree');
    if (cached != null) {
      return _parseUnits(cached, completed);
    }

    return [
      UnitItem(
        id: 'unit_greetings',
        title: 'Chào hỏi & Giới thiệu (Offline)',
        subtitle: '你好, 谢谢, 再见, 我叫...',
        isPremium: false,
        lessons: [
          LessonItem(
            id: 'les_greet_1',
            title: 'Chào hỏi cơ bản',
            lessonType: 'standard',
            xpReward: 20,
            isPremium: false,
            completed: completed.contains('les_greet_1'),
          ),
        ],
      ),
    ];
  }

  static List<UnitItem> _parseUnits(String rawJson, Set<String> localCompleted) {
    final data = jsonDecode(rawJson) as Map<String, dynamic>;
    final sections = (data['sections'] as List<dynamic>? ?? []);
    final units = <UnitItem>[];
    for (final sec in sections) {
      for (final u in (sec['units'] as List<dynamic>? ?? [])) {
        final isPrem = (u['is_premium'] ?? false) as bool;
        final lessons = <LessonItem>[];
        for (final l in (u['lessons'] as List<dynamic>? ?? [])) {
          final lid = l['id'] as String;
          lessons.add(LessonItem(
            id: lid,
            title: l['title'] as String,
            lessonType: (l['lesson_type'] ?? 'standard') as String,
            xpReward: (l['xp_reward'] ?? 20) as int,
            isPremium: isPrem,
            completed: (l['completed'] == true) || localCompleted.contains(lid),
          ));
        }
        units.add(UnitItem(
          id: u['id'] as String,
          title: u['title'] as String,
          subtitle: (u['subtitle'] ?? '') as String,
          isPremium: isPrem,
          lessons: lessons,
        ));
      }
    }
    return units;
  }

  static Future<List<QuestionItem>> fetchLessonQuestions(String lessonId) async {
    final token = await ensureGuestSession();
    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/lessons/$lessonId'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          await LocalDb.setCache('lesson_$lessonId', res.body);
          final data = jsonDecode(res.body) as Map<String, dynamic>;
          return (data['questions'] as List<dynamic>)
              .map((q) => QuestionItem.fromJson(q as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }

    final cached = await LocalDb.getCache('lesson_$lessonId');
    if (cached != null) {
      final data = jsonDecode(cached) as Map<String, dynamic>;
      return (data['questions'] as List<dynamic>)
          .map((q) => QuestionItem.fromJson(q as Map<String, dynamic>))
          .toList();
    }

    return [
      QuestionItem(
        id: 'q_offline_1',
        qType: 'multiple_choice',
        promptZh: '你好',
        promptPinyin: 'nǐ hǎo',
        promptVi: 'Chọn nghĩa tiếng Việt đúng của từ trên',
        payload: {
          'options': ['Xin chào', 'Tạm biệt', 'Cảm ơn', 'Xin lỗi'],
          'answer_index': 0,
        },
      ),
    ];
  }

  static Future<List<VocabCard>> fetchDueSrsCards() async {
    final token = await ensureGuestSession();
    if (token != null) {
      try {
        final base = await ApiConfig.getBaseUrl();
        final res = await http.get(
          Uri.parse('$base/v1/srs/due?limit=15'),
          headers: {'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 5));
        if (res.statusCode == 200) {
          final list = jsonDecode(res.body) as List<dynamic>;
          return list
              .map((e) => VocabCard.fromJson(e['vocab'] as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {}
    }

    return [
      VocabCard(
        id: 'v_nihao',
        hanzi: '你好',
        pinyin: 'nǐ hǎo',
        meaningVi: 'Xin chào',
        exampleZh: '你好，很高兴认识你。',
        exampleVi: 'Xin chào, rất vui được làm quen với bạn.',
      ),
      VocabCard(
        id: 'v_xiexie',
        hanzi: '谢谢',
        pinyin: 'xièxie',
        meaningVi: 'Cảm ơn',
        exampleZh: '谢谢你的帮助。',
        exampleVi: 'Cảm ơn sự giúp đỡ của bạn.',
      ),
    ];
  }

  static Future<List<HanziItem>> fetchHanziList({int hskLevel = 1, String? query}) async {
    final cacheKey = 'hanzi_v2_hsk${hskLevel}_${query ?? ""}';
    try {
      final base = await ApiConfig.getBaseUrl();
      final qParam = (query != null && query.trim().isNotEmpty)
          ? '&q=${Uri.encodeComponent(query.trim())}'
          : '&hsk_level=$hskLevel';
      final res = await http
          .get(Uri.parse('$base/v1/hanzi?include_medians=true&limit=40$qParam'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        await LocalDb.setCache(cacheKey, res.body);
        final list = jsonDecode(res.body) as List<dynamic>;
        return list.map((e) => HanziItem.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}

    final cached = await LocalDb.getCache(cacheKey);
    if (cached != null) {
      final list = jsonDecode(cached) as List<dynamic>;
      return list.map((e) => HanziItem.fromJson(e as Map<String, dynamic>)).toList();
    }

    return [
      HanziItem(
        char: '你',
        pinyin: 'nǐ',
        meaningVi: 'bạn',
        radical: '亻',
        strokeCount: 7,
        decomposition: '⿰亻尔',
        strokeHints: ['Phẩy trái', 'Sổ thẳng', 'Phẩy trên', 'Ngang móc', 'Sổ móc giữa', 'Phẩy trái dưới', 'Chấm phải dưới'],
      ),
      HanziItem(
        char: '好',
        pinyin: 'hǎo',
        meaningVi: 'tốt, khỏe',
        radical: '女',
        strokeCount: 6,
        decomposition: '⿰女子',
        strokeHints: ['Phẩy chấm (女)', 'Phẩy', 'Ngang', 'Ngang gập (子)', 'Sổ móc', 'Ngang cuối'],
      ),
    ];
  }

  static Future<String> syncNow() async {
    final token = await ensureGuestSession();
    if (token == null) return 'Đang offline — tiến độ đã lưu an toàn vào SQLite.';

    final queue = await LocalDb.getPendingSyncQueue();
    final lessons = <Map<String, dynamic>>[];
    final srs = <Map<String, dynamic>>[];
    int maxId = 0;

    for (final row in queue) {
      final id = row['id'] as int;
      if (id > maxId) maxId = id;
      final payload = jsonDecode(row['payload_json'] as String) as Map<String, dynamic>;
      if (row['event_type'] == 'lesson_complete') {
        lessons.add(payload);
      } else if (row['event_type'] == 'srs_review') {
        srs.add(payload);
      }
    }

    try {
      final base = await ApiConfig.getBaseUrl();
      final res = await http
          .post(
            Uri.parse('$base/v1/sync/push'),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'lessons': lessons, 'srs_reviews': srs}),
          )
          .timeout(const Duration(seconds: 6));

      if (res.statusCode == 200) {
        if (maxId > 0) await LocalDb.clearSyncQueueUpTo(maxId);
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final user = data['user'] as Map<String, dynamic>;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyUserJson, jsonEncode(user));
        return 'Đồng bộ thành công! XP: ${user['xp']} | Streak: ${user['streak_days']} ngày';
      }
      return 'Server lỗi HTTP ${res.statusCode}';
    } catch (e) {
      return 'Không kết nối được server (offline): $e';
    }
  }
}
