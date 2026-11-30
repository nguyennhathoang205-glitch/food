import 'package:shared_preferences/shared_preferences.dart';

import 'nutrition_calc.dart';

/// Gioi tinh & tuoi - luu cuc bo tren may (server chua co cot nay) de BMR/TDEE
/// o Trang chu, Ho so va may tinh TDEE dung CUNG mot bo so lieu thay vi
/// mac dinh "nam 25 tuoi".
class BodyPrefs {
  final Gender gender;
  final int age;

  const BodyPrefs({this.gender = Gender.male, this.age = 25});

  static const _kGender = 'body_gender';
  static const _kAge = 'body_age';

  static Future<BodyPrefs> load() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final g = sp.getString(_kGender) == 'female' ? Gender.female : Gender.male;
      final a = (sp.getInt(_kAge) ?? 25).clamp(10, 100);
      return BodyPrefs(gender: g, age: a);
    } catch (_) {
      return const BodyPrefs();
    }
  }

  static Future<void> save(Gender gender, int age) async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_kGender, gender == Gender.female ? 'female' : 'male');
      await sp.setInt(_kAge, age.clamp(10, 100));
    } catch (_) {}
  }
}

