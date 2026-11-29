// ============================================================
// CANH BAO DI UNG / BENH LY KHI OFFLINE
//  - OfflineHealth.sync : luc co mang, tai ho so suc khoe ve may
//  - OfflineHealth.check: luc mat mang, doi chieu mon an voi ho so da luu
// Chi dua tren TEN MON va so lieu uoc tinh -> canh bao tham khao, KHONG phai
// bao dam an toan. Khi co mang, backend se kiem tra day du hon.
// ============================================================

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../auth_http.dart' as http;
import 'offline_service.dart' show OfflineFood;

class OfflineWarning {
  final String level; // 'red' | 'orange'
  final String message;

  const OfflineWarning(this.level, this.message);
}

class OfflineHealth {
  static const _key = 'health_profile_cache_v1';
  static const disclaimer =
      'Cảnh báo ngoại tuyến chỉ dựa trên tên món và số liệu ước tính, '
      'dùng để tham khảo. Khi có mạng app sẽ kiểm tra đầy đủ hơn.';

  /// Goi khi co mang (loi thi bo qua): luu ho so suc khoe de dung luc offline.
  static Future<void> sync(String baseUrl, String userKey) async {
    try {
      final res = await http
          .get(Uri.parse('$baseUrl/api/health/$userKey'))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return;

      final h = jsonDecode(res.body)['health'];
      if (h is! Map) return;

      List<String> list(String k) =>
          ((h[k] as List?) ?? const []).map((e) => '$e').toList();

      final profile = {
        'allergies': list('allergies'),
        'conditions': list('conditions'),
        'medications': list('medications'),
      };

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(profile));
    } catch (_) {}
  }

  /// null = chua tung dong bo ho so (chua dang nhap / chua co mang lan nao).
  static Future<Map<String, List<String>>?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null || raw.isEmpty) return null;

      final m = jsonDecode(raw) as Map<String, dynamic>;
      List<String> list(String k) =>
          ((m[k] as List?) ?? const []).map((e) => '$e').toList();

      return {
        'allergies': list('allergies'),
        'conditions': list('conditions'),
        'medications': list('medications'),
      };
    } catch (_) {
      return null;
    }
  }

  // Tu khoa thuong gap trong ten mon (viet thuong, co dau) theo tung di ung.
  static const Map<String, List<String>> _allergenWords = {
    'đậu nành': ['đậu phụ', 'đậu hũ', 'tào phớ', 'đậu nành', 'bún đậu', 'chay'],
    'đậu phộng': ['đậu phộng', 'lạc', 'gỏi cuốn', 'bánh tráng trộn'],
    'tôm': ['tôm', 'gỏi cuốn', 'bánh xèo', 'lẩu thái', 'mì quảng', 'bún mắm', 'bánh bột lọc'],
    'cua/ghẹ': ['cua', 'ghẹ', 'bún riêu'],
    'hải sản': ['tôm', 'cua', 'ghẹ', 'mực', 'ốc', 'cá', 'mắm', 'lẩu thái', 'gỏi cuốn'],
    'sữa': ['sữa', 'phô mai', 'hamburger'],
    'trứng': ['trứng', 'cơm chiên', 'chả giò', 'bánh mì'],
    'gluten': ['bánh mì', 'mì trộn', 'nui', 'hamburger', 'bột chiên', 'bánh bao'],
    'mè': ['mè', 'xôi'],
  };

  static const _purineWords = ['lòng', 'ốc', 'tôm', 'cua', 'mực', 'bún riêu', 'lẩu', 'bò'];
  static const _saltyWords = ['mắm', 'dưa chua', 'củ kiệu', 'lẩu thái', 'bún bò'];
  static const _fatWords = ['lòng', 'xối mỡ', 'heo quay', 'chiên', 'chả giò'];
  static const _stomachWords = ['lẩu thái', 'bún bò', 'dưa chua', 'ớt', 'chanh', 'cam', 'bún riêu'];
  static const _sugarWords = ['trà chanh', 'sầu riêng', 'vải', 'nho', 'xoài'];

  static bool _has(String name, List<String> words) =>
      words.any((w) => name.contains(w));

  static List<OfflineWarning> check(
    Map<String, List<String>> profile,
    OfflineFood food,
    double scale,
  ) {
    final name = food.nameVi.toLowerCase();
    final out = <OfflineWarning>[];

    final kcal = food.calories * scale;
    final protein = food.proteinG * scale;
    final fat = food.fatG * scale;
    final carbs = food.carbsG * scale;

    for (final raw in profile['allergies'] ?? const <String>[]) {
      final a = raw.trim().toLowerCase();
      if (a.isEmpty) continue;

      final direct = name.contains(a) || (name.length >= 3 && a.contains(name));
      final words = _allergenWords[a];

      if (direct) {
        out.add(OfflineWarning(
          'red',
          '${food.nameVi} có $raw — bạn đang ghi dị ứng $raw.',
        ));
      } else if (words != null && _has(name, words)) {
        out.add(OfflineWarning(
          'red',
          'Món này có thể chứa $raw (dựa trên tên món) — bạn đang ghi dị ứng. '
          'Hãy kiểm tra lại thành phần.',
        ));
      }
    }

    for (final raw in profile['conditions'] ?? const <String>[]) {
      final c = raw.trim().toLowerCase();

      if (c == 'tiểu đường') {
        if (carbs >= 60) {
          out.add(OfflineWarning(
            'orange',
            'Tinh bột khá cao (~${carbs.round()}g) so với bệnh tiểu đường của bạn.',
          ));
        } else if (_has(name, _sugarWords)) {
          out.add(const OfflineWarning(
            'orange',
            'Món này thường nhiều đường, cần lưu ý với bệnh tiểu đường.',
          ));
        }
      } else if (c == 'gout') {
        if (_has(name, _purineWords)) {
          out.add(const OfflineWarning(
            'orange',
            'Món này có thể nhiều purin, cần lưu ý với bệnh gout.',
          ));
        }
      } else if (c == 'huyết áp cao') {
        if (_has(name, _saltyWords)) {
          out.add(const OfflineWarning(
            'orange',
            'Món này thường mặn, cần lưu ý với huyết áp cao.',
          ));
        }
      } else if (c == 'mỡ máu' || c == 'cholesterol cao') {
        if (fat >= 25 || _has(name, _fatWords)) {
          out.add(OfflineWarning(
            'orange',
            'Món này nhiều chất béo (~${fat.round()}g), cần lưu ý với $raw.',
          ));
        }
      } else if (c == 'béo phì') {
        if (kcal >= 600) {
          out.add(OfflineWarning(
            'orange',
            'Món này khoảng ${kcal.round()} kcal, khá cao cho một bữa.',
          ));
        }
      } else if (c == 'bệnh thận') {
        if (protein >= 35) {
          out.add(OfflineWarning(
            'orange',
            'Lượng đạm khá cao (~${protein.round()}g), cần lưu ý với bệnh thận.',
          ));
        }
      } else if (c == 'đau dạ dày') {
        if (_has(name, _stomachWords)) {
          out.add(const OfflineWarning(
            'orange',
            'Món này có thể cay hoặc chua, cần lưu ý với đau dạ dày.',
          ));
        }
      }
    }

    out.sort((a, b) => (a.level == 'red' ? 0 : 1).compareTo(b.level == 'red' ? 0 : 1));
    return out;
  }
}