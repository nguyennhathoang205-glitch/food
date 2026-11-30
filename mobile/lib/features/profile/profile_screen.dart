import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';
import '../../core/app_config.dart';
import '../../core/app_session.dart';
import '../../core/body_prefs.dart';
import '../../core/nutrition_calc.dart' show Gender;
import '../../models/models.dart';
import '../../more_extras.dart' show HealthProfileCard;
import '../community/family_meal_screen.dart';
import '../community/recipes_screen.dart';
import '../community/teach_food_screen.dart';
import '../tdee_calculator_dialog.dart';

// ============================================================
// PROFILE SCREEN
// ============================================================

class ProfileScreen extends StatefulWidget {
  final UserProfile profile;
  final Future<void> Function(UserProfile) onSave;

  /// Goi khi nguoi dung sua di ung/benh ly -> app tai lai de loc goi y mon.
  final VoidCallback? onHealthChanged;

  const ProfileScreen({
    super.key,
    required this.profile,
    required this.onSave,
    this.onHealthChanged,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController nameController;
  late TextEditingController heightController;
  late TextEditingController weightController;
  late TextEditingController calorieController;
  TextEditingController? _ageController;
  TextEditingController get ageController =>
      _ageController ??= TextEditingController(text: '25');
  Gender? _gender;
  Gender get _safeGender => _gender ?? Gender.male;

  bool saving = false;

  @override
  void initState() {
    super.initState();
    BodyPrefs.load().then((p) {
      if (!mounted) return;
      setState(() {
        _gender = p.gender;
        ageController.text = '${p.age}';
      });
    });
    nameController = TextEditingController();
    heightController = TextEditingController();
    weightController = TextEditingController();
    calorieController = TextEditingController();
    _fillFrom(widget.profile);
  }

  void _fillFrom(UserProfile p) {
    nameController.text = p.displayName;
    heightController.text =
        p.heightCm == null ? '' : p.heightCm!.toStringAsFixed(0);
    weightController.text =
        p.weightKg == null ? '' : p.weightKg!.toStringAsFixed(1);
    calorieController.text = p.dailyGoal.toStringAsFixed(0);
  }

  // Ho so co the doi tu noi khac (hop tinh TDEE, tai lai du lieu): cap nhat
  // lai o nhap, neu khong man hinh nay van hien so cu.
  @override
  void didUpdateWidget(covariant ProfileScreen old) {
    super.didUpdateWidget(old);
    if (old.profile != widget.profile) {
      _fillFrom(widget.profile);
    }
  }

  void _openTdee() {
    TdeeCalculatorDialog.show(
      context,
      initialWeight: double.tryParse(weightController.text) ?? 65,
      initialHeight: double.tryParse(heightController.text) ?? 168,
      initialAge: (int.tryParse(ageController.text) ?? 25).clamp(10, 100),
      initialGender: _safeGender,
      onTargetsApplied: (targets, weightKg, heightCm) {
        setState(() {
          heightController.text = heightCm.toStringAsFixed(0);
          weightController.text = weightKg.toStringAsFixed(1);
          calorieController.text = targets.calories.toStringAsFixed(0);
        });
        widget.onSave(widget.profile.copyWith(
          userKey: AppSession.currentUserKey,
          displayName: nameController.text.trim().isEmpty
              ? null
              : nameController.text.trim(),
          dailyGoal: targets.calories,
          weightKg: weightKg,
          heightCm: heightCm,
        ));
      },
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Đăng xuất?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok == true) {
      AppSession.appLogout?.call();
    }
  }

  @override
  void dispose() {
    nameController.dispose();
    heightController.dispose();
    weightController.dispose();
    calorieController.dispose();
    _ageController?.dispose();
    super.dispose();
  }

  double? get bmi {
    final height = double.tryParse(heightController.text.replaceAll(',', '.'));
    final weight = double.tryParse(weightController.text.replaceAll(',', '.'));

    if (height == null ||
        weight == null ||
        !height.isFinite ||
        !weight.isFinite ||
        height <= 0 ||
        weight <= 0) {
      return null;
    }

    final meters = height / 100;
    final res = weight / (meters * meters);
    return (res.isFinite && res > 0) ? res : null;
  }

  Future<void> save() async {
    setState(() {
      saving = true;
    });

    await BodyPrefs.save(_safeGender, int.tryParse(ageController.text) ?? 25);
    await widget.onSave(
      UserProfile(
        userKey: widget.profile.userKey.isNotEmpty ? widget.profile.userKey : AppSession.currentUserKey,
        displayName: nameController.text.trim().isEmpty
            ? 'Người dùng Food Scan'
            : nameController.text.trim(),
        heightCm: double.tryParse(heightController.text),
        weightKg: double.tryParse(weightController.text),
        dailyGoal: double.tryParse(calorieController.text) ?? 2000,
      ),
    );

    if (!mounted) {
      return;
    }

    setState(() {
      saving = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 100),
            children: [
              const Text(
                'Hồ sơ của bạn',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w900,
                  fontSize: 25,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Cá nhân hóa mục tiêu dinh dưỡng theo cơ thể của bạn 🌿',
                style: TextStyle(
                  color: Color(0xFF047857),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF0D9488)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.24),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 32,
                      backgroundColor: Color(0x33FFFFFF),
                      child: Icon(
                        Icons.sentiment_satisfied_alt_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            nameController.text.isEmpty
                                ? 'Người dùng Food Scan'
                                : nameController.text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '🎯 Mục tiêu: ${widget.profile.dailyGoal.toStringAsFixed(0)} kcal/ngày',
                            style: const TextStyle(
                              color: Color(0xFFECFDF5),
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: ProfileMetric(
                      title: 'Chiều cao',
                      value: heightController.text.isEmpty
                          ? '--'
                          : '${heightController.text} cm',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: ProfileMetric(
                      title: 'Cân nặng',
                      value: weightController.text.isEmpty
                          ? '--'
                          : '${weightController.text} kg',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: ProfileMetric(
                      title: 'BMI',
                      value: bmi == null ? '--' : bmi!.toStringAsFixed(1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _BmiCard(
                bmi: bmi,
                heightCm: double.tryParse(heightController.text),
                weightKg: double.tryParse(weightController.text),
                dailyGoal: double.tryParse(calorieController.text) ??
                    widget.profile.dailyGoal,
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    TextField(
                      controller: nameController,
                      onChanged: (_) {
                        setState(() {});
                      },
                      decoration: InputDecoration(
                        labelText: 'Tên hiển thị',
                        filled: true,
                        fillColor: background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: heightController,
                            keyboardType: TextInputType.number,
                            onChanged: (_) {
                              setState(() {});
                            },
                            decoration: InputDecoration(
                              labelText: 'Chiều cao',
                              suffixText: 'cm',
                              filled: true,
                              fillColor: background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: weightController,
                            keyboardType: TextInputType.number,
                            onChanged: (_) {
                              setState(() {});
                            },
                            decoration: InputDecoration(
                              labelText: 'Cân nặng',
                              suffixText: 'kg',
                              filled: true,
                              fillColor: background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SegmentedButton<Gender>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(
                                value: Gender.male,
                                label: Text('Nam'),
                                icon: Icon(Icons.male_rounded, size: 18),
                              ),
                              ButtonSegment(
                                value: Gender.female,
                                label: Text('Nữ'),
                                icon: Icon(Icons.female_rounded, size: 18),
                              ),
                            ],
                            selected: {_safeGender},
                            onSelectionChanged: (s) =>
                                setState(() => _gender = s.first),
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 110,
                          child: TextField(
                            controller: ageController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Tuổi',
                              filled: true,
                              fillColor: background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: calorieController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Mục tiêu năng lượng',
                        suffixText: 'kcal/ngày',
                        filled: true,
                        fillColor: background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: saving ? null : save,
                        style: FilledButton.styleFrom(backgroundColor: primary),
                        child: Text(saving ? 'Đang lưu...' : 'Lưu thông tin'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: _openTdee,
                        icon: const Icon(Icons.calculate_rounded, size: 18),
                        label: const Text('Tính mục tiêu calo theo cơ thể (TDEE)'),
                        style: TextButton.styleFrom(foregroundColor: primaryDark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              HealthProfileCard(
                baseUrl: AppConfig.baseUrl,
                userKey: AppSession.currentUserKey,
                onChanged: widget.onHealthChanged,
              ),
              const SizedBox(height: 18),
              // Cong dong & tien ich: gom 3 muc vao 1 the cho gon
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 8),
                child: Text(
                  'Cộng đồng & Tiện ích Gia đình',
                  style: TextStyle(
                    color: accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.school_rounded,
                          color: primaryDark,
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'Dạy AI món mới (CLIP Few-shot)',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: const Text(
                        'Chụp 1–5 ảnh món đặc sản để AI nhận ra ngay',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => TeachFoodScreen.open(context),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.family_restroom_rounded,
                          color: Color(0xFF2563EB),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'Mâm cơm gia đình',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: const Text(
                        'Quét mâm cơm chung & chia khẩu phần từng người',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await FamilyMealScreen.open(context);
                        widget.onHealthChanged?.call();
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF7ED),
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          color: Color(0xFFEA580C),
                          size: 20,
                        ),
                      ),
                      title: const Text(
                        'Sổ tay Công thức Cộng đồng',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                      subtitle: const Text(
                        'Chia sẻ công thức tự tính calo & ghi nhật ký 1 chạm',
                        style: TextStyle(fontSize: 11.5),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () async {
                        await RecipesScreen.open(context);
                        widget.onHealthChanged?.call();
                      },
                    ),
                  ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: OutlinedButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Đăng xuất'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                    side: const BorderSide(color: Color(0xFFFECACA)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Phan loai BMI theo chuan WHO danh cho nguoi chau A - Thai Binh Duong
/// (phu hop nguoi Viet): <18.5 thieu can, 18.5-22.9 binh thuong,
/// 23-24.9 thua can (tien beo phi), 25-29.9 beo phi I, >=30 beo phi II.
({String label, Color color}) bmiCategory(double bmi) {
  if (bmi < 18.5) return (label: 'Thiếu cân', color: const Color(0xFF0284C7));
  if (bmi < 23) return (label: 'Bình thường', color: const Color(0xFF059669));
  if (bmi < 25) return (label: 'Thừa cân', color: const Color(0xFFD97706));
  if (bmi < 30) return (label: 'Béo phì độ I', color: const Color(0xFFEA580C));
  return (label: 'Béo phì độ II', color: const Color(0xFFDC2626));
}

class _BmiCard extends StatelessWidget {
  final double? bmi;
  final double? heightCm;
  final double? weightKg;
  final double dailyGoal;

  const _BmiCard({
    required this.bmi,
    required this.heightCm,
    required this.weightKg,
    required this.dailyGoal,
  });

  @override
  Widget build(BuildContext context) {
    final b = bmi;
    if (b == null || heightCm == null || weightKg == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Text(
          'Nhập chiều cao & cân nặng để xem chỉ số BMI và cân nặng lý tưởng.',
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
      );
    }
    final cat = bmiCategory(b);
    final m = heightCm! / 100;
    final idealMin = 18.5 * m * m;
    final idealMax = 22.9 * m * m;
    String advice;
    if (weightKg! > idealMax) {
      advice = 'Nên giảm khoảng ${(weightKg! - idealMax).toStringAsFixed(1)} kg '
          'để về mức bình thường.';
    } else if (weightKg! < idealMin) {
      advice = 'Nên tăng khoảng ${(idealMin - weightKg!).toStringAsFixed(1)} kg '
          'để về mức bình thường.';
    } else {
      advice = 'Cân nặng của bạn đang ở mức lý tưởng. Hãy duy trì nhé!';
    }
    // Vi tri con tro tren thanh: thang 15..35.
    final pos = ((b - 15) / 20).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Chỉ số BMI',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cat.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  cat.label,
                  style: TextStyle(
                    color: cat.color,
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            b.toStringAsFixed(1),
            style: TextStyle(
              color: cat.color,
              fontWeight: FontWeight.w900,
              fontSize: 34,
            ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) {
              final maxW = c.maxWidth.isFinite
                  ? math.max(14.0, c.maxWidth)
                  : 300.0;
              final safePos = pos.isFinite ? pos.clamp(0.0, 1.0) : 0.5;
              final leftPos = (maxW * safePos - 7.0).clamp(0.0, maxW - 14.0);
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Row(
                    children: [
                      for (final e in const [
                        (3.5, Color(0xFF38BDF8)),
                        (4.5, Color(0xFF34D399)),
                        (2.0, Color(0xFFFBBF24)),
                        (5.0, Color(0xFFFB923C)),
                        (5.0, Color(0xFFEF4444)),
                      ])
                        Expanded(
                          flex: (e.$1 * 10).round(),
                          child: Container(height: 8, color: e.$2),
                        ),
                    ],
                  ),
                  Positioned(
                    left: leftPos,
                    top: -4,
                    child: Container(
                      width: 14,
                      height: 16,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: accent, width: 2.5),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('18.5', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              Text('23', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              Text('25', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
              Text('30', style: TextStyle(fontSize: 10, color: Color(0xFF64748B))),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat(
                  'Cân nặng lý tưởng',
                  '${idealMin.toStringAsFixed(1)} – ${idealMax.toStringAsFixed(1)} kg',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _stat(
                  'Mục tiêu / ngày',
                  '${dailyGoal.toStringAsFixed(0)} kcal',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            advice,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF475569),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Phân loại theo chuẩn WHO cho người châu Á.',
            style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
          ),
        ],
      ),
    );
  }

  Widget _stat(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10.5,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              color: accent,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileMetric extends StatelessWidget {
  final String title;
  final String value;

  const ProfileMetric({super.key, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: accent,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: TextStyle(color: accent.withValues(alpha: 0.55), fontSize: 11),
          ),
        ],
      ),
    );
  }
}