import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/app_colors.dart';
import '../../core/app_config.dart';
import '../../core/app_session.dart';
import '../../core/body_prefs.dart';
import '../../core/day_stats.dart';
import '../../core/meal_breakdown.dart';
import '../../core/nutrition_calc.dart';
import '../../models/models.dart';
import '../../home_extras.dart';
import '../../more_extras.dart';
import '../../services/offline_service.dart' show OfflineFoods;
import '../../widgets/food_thumb.dart';
import '../../widgets/pro_smart_sheets.dart';
import '../explore/food_explorer_hub.dart';

// ============================================================
// HOME
// ============================================================

class HomeScreen extends StatefulWidget {
  final List<MealEntry> entries;

  final UserProfile profile;

  final List<String> userAllergies;

  final List<String> userConditions;

  final VoidCallback onScan;

  final void Function([String? slot])? onQuickAddHub;

  final Future<void> Function(MealEntry)? onDeleteMeal;

  final Future<void> Function(MealEntry)? onUpdateMeal;

  final VoidCallback onJournal;

  final Future<void> Function() onRefresh;

  final void Function(UserProfile profile) onSaveProfile;

  final ManualMealCallback onManualAdd;

  /// Chuyen sang tab Ho so (de nhap chieu cao/can nang, suc khoe...).
  final VoidCallback onOpenProfile;

  const HomeScreen({
    super.key,
    required this.entries,
    required this.profile,
    this.userAllergies = const [],
    this.userConditions = const [],
    required this.onScan,
    this.onQuickAddHub,
    this.onDeleteMeal,
    this.onUpdateMeal,
    required this.onJournal,
    required this.onRefresh,
    required this.onSaveProfile,
    required this.onManualAdd,
    required this.onOpenProfile,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Gender? _gender;
  int? _age;

  Gender get _safeGender => _gender ?? Gender.male;
  int get _safeAge {
    final num? raw = _age;
    return (raw != null && raw.isFinite && raw > 0) ? raw.toInt() : 25;
  }

  int _safeRound(num? v, [int fallback = 0]) =>
      (v != null && v.isFinite) ? v.round() : fallback;

  double _safeClamp01(num? v) =>
      (v != null && v.isFinite) ? v.toDouble().clamp(0.0, 1.0) : 0.0;

  @override
  void initState() {
    super.initState();
    OfflineFoods.load().then((_) {
      if (mounted) setState(() {});
    });
    BodyPrefs.load().then((p) {
      if (mounted) {
        setState(() {
          _gender = p.gender;
          _age = p.age;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ho so doi (vd vua luu tuoi/gioi tinh o tab Ho so) -> doc lai.
    if (oldWidget.profile != widget.profile) {
      BodyPrefs.load().then((p) {
        if (mounted && (p.gender != _safeGender || p.age != _safeAge)) {
          setState(() {
            _gender = p.gender;
            _age = p.age;
          });
        }
      });
    }
  }

  DateTime _selectedDate = DateTime.now();
  bool _showWeeklyModeOnCard = false;
  int _dietModeIndex = 0; // 0: Cân Bằng, 1: Low-Carb, 2: Tăng Cơ, 3: Tiểu đường
  bool _expandMealDetails = true;

  static const List<(String, double, double, double)> _dietModes = [
    ('Cân Bằng', 0.50, 0.25, 0.25),
    ('Giảm cân Low-Carb', 0.30, 0.40, 0.30),
    ('Tăng cơ Giàu Đạm', 0.40, 0.35, 0.25),
    ('Kiểm soát Tiểu đường', 0.35, 0.35, 0.30),
  ];

  List<MealEntry> get entries => widget.entries;
  UserProfile get profile => widget.profile;
  List<String> get userAllergies => widget.userAllergies;
  List<String> get userConditions => widget.userConditions;
  VoidCallback get onScan => widget.onScan;
  VoidCallback get onJournal => widget.onJournal;
  Future<void> Function() get onRefresh => widget.onRefresh;
  void Function(UserProfile profile) get onSaveProfile => widget.onSaveProfile;
  ManualMealCallback get onManualAdd => widget.onManualAdd;
  VoidCallback get onOpenProfile => widget.onOpenProfile;

  bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool isToday(DateTime date) => isSameDay(date, DateTime.now());

  String greeting() {
    final hour = DateTime.now().hour;

    if (hour < 11) {
      return 'Chào buổi sáng ☀️';
    }

    if (hour < 14) {
      return 'Chào buổi trưa 👋';
    }

    if (hour < 18) {
      return 'Chào buổi chiều 🌤️';
    }

    return 'Chào buổi tối 🌙';
  }

  List<Map<String, dynamic>> _effectiveComponentsOf(MealEntry entry) =>
      MealBreakdownHelper.componentsFor(entry);

  Future<void> _removeComponentFromMeal(MealEntry entry, int compIndex) async {
    final comps = List<Map<String, dynamic>>.from(_effectiveComponentsOf(entry));
    if (compIndex < 0 || compIndex >= comps.length) return;
    if (comps.length <= 1) {
      if (widget.onDeleteMeal != null) {
        await widget.onDeleteMeal!(entry);
      }
      return;
    }
    comps.removeAt(compIndex);
    int newG = 0;
    double newCal = 0, newP = 0, newF = 0, newC = 0;
    for (final c in comps) {
      newG += ((c['grams'] as num?)?.toInt() ?? 0);
      newCal += ((c['calories'] as num?)?.toDouble() ?? 0);
      newP += ((c['protein_g'] as num?)?.toDouble() ?? 0);
      newF += ((c['fat_g'] as num?)?.toDouble() ?? 0);
      newC += ((c['carbs_g'] as num?)?.toDouble() ?? 0);
    }
    final updated = MealEntry(
      id: entry.id,
      name: entry.name,
      mealType: entry.mealType,
      time: entry.time,
      portionG: math.max(10, newG),
      calories: newCal,
      proteinG: double.parse(newP.toStringAsFixed(1)),
      fatG: double.parse(newF.toStringAsFixed(1)),
      carbsG: double.parse(newC.toStringAsFixed(1)),
      thumb: entry.thumb,
      components: comps,
    );
    if (widget.onUpdateMeal != null) {
      await widget.onUpdateMeal!(updated);
    }
  }

  /// Bam vao 1 thanh phan trong "Chi tiet bua an" -> mo man hinh chi tiet
  /// dinh duong (donut macro, tieu hao, khau phan). Bam nut o day = cap nhat
  /// so gram cua thanh phan do va tinh lai tong ca mon.
  Future<void> _openComponentDetail(MealEntry entry, int compIndex) async {
    final comps = List<Map<String, dynamic>>.from(_effectiveComponentsOf(entry));
    if (compIndex < 0 || compIndex >= comps.length) return;
    final comp = comps[compIndex];
    final g = math.max(1, ((comp['grams'] as num?)?.toDouble() ?? 100).round());
    final per = 100.0 / g;
    double per100(String k) => ((comp[k] as num?)?.toDouble() ?? 0) * per;

    final compName = '${comp['name']}';
    final isWholeDish =
        compName.trim().toLowerCase() == entry.name.trim().toLowerCase();
    final compAsset = IngredientPhotoResolver.assetForName(compName);
    final matchedClassId = isWholeDish
        ? OfflineFoods.matchClassIdSync(entry.name)
        : OfflineFoods.matchClassIdSync(compName);
    final userPhoto = isWholeDish ? entry.thumbBytes : null;
    final item = ExplorerFoodItem(
      id: 'meal_${entry.id}_$compIndex',
      title: compName,
      category: 'food',
      classId: matchedClassId,
      assetPath: compAsset,
      imageBytes: userPhoto,
      baseGrams: 100,
      calories: per100('calories'),
      proteinG: per100('protein_g'),
      fatG: per100('fat_g'),
      carbsG: per100('carbs_g'),
    );

    await showFoodNutritionDetailSheet(
      context,
      item: item,
      initialMealSlot: entry.mealType,
      userWeightKg: profile.weightKg ?? 65.0,
      confirmLabel: 'Cập nhật thành phần',
      onAddMeal: (picked) async {
        comps[compIndex] = {
          ...comp,
          'grams': picked.portionG,
          'calories': picked.calories.round(),
          'protein_g': picked.proteinG,
          'fat_g': picked.fatG,
          'carbs_g': picked.carbsG,
        };
        int newG = 0;
        double newCal = 0, newP = 0, newF = 0, newC = 0;
        for (final c in comps) {
          newG += ((c['grams'] as num?)?.toInt() ?? 0);
          newCal += ((c['calories'] as num?)?.toDouble() ?? 0);
          newP += ((c['protein_g'] as num?)?.toDouble() ?? 0);
          newF += ((c['fat_g'] as num?)?.toDouble() ?? 0);
          newC += ((c['carbs_g'] as num?)?.toDouble() ?? 0);
        }
        final updated = MealEntry(
          id: entry.id,
          name: entry.name,
          mealType: entry.mealType,
          time: entry.time,
          portionG: math.max(10, newG),
          calories: newCal,
          proteinG: double.parse(newP.toStringAsFixed(1)),
          fatG: double.parse(newF.toStringAsFixed(1)),
          carbsG: double.parse(newC.toStringAsFixed(1)),
          thumb: entry.thumb,
          components: comps,
        );
        if (widget.onUpdateMeal != null) {
          await widget.onUpdateMeal!(updated);
        }
      },
    );
  }

  Future<void> _showQuickWeightDialog() async {
    final ctrl = TextEditingController(
      text: (profile.weightKg ?? 65.0).toStringAsFixed(1),
    );
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          '⚖️ Cập nhật cân nặng hôm nay',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Cân nặng (kg)',
            suffixText: 'kg',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: primary),
            onPressed: () {
              final w = double.tryParse(ctrl.text.replaceAll(',', '.'));
              if (w != null && w >= 25 && w <= 250) {
                onSaveProfile(
                  UserProfile(
                    userKey: profile.userKey,
                    displayName: profile.displayName,
                    dailyGoal: profile.dailyGoal,
                    heightCm: profile.heightCm,
                    weightKg: w,
                  ),
                );
              }
              Navigator.pop(ctx);
            },
            child: const Text('Lưu cân nặng'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = entries.where((e) => isSameDay(e.time, _selectedDate)).toList();

    final calories = today.fold<double>(0, (sum, e) => sum + e.calories);

    final protein = today.fold<double>(0, (sum, e) => sum + e.proteinG);

    final fat = today.fold<double>(0, (sum, e) => sum + e.fatG);

    final carbs = today.fold<double>(0, (sum, e) => sum + e.carbsG);

    // Uoc tinh chat xo (Fiber) tu carb & rau cu trong bua an (~1g xo / 11g carb + 1.2g/mon)
    final double fiberG = today.isEmpty
        ? 0.0
        : double.parse((carbs * 0.085 + today.length * 1.4).toStringAsFixed(1));
    const double fiberTargetG = 30.0;

    final double effectiveGoal =
        (profile.dailyGoal.isFinite && profile.dailyGoal > 0)
        ? profile.dailyGoal
        : 2000.0;

    final double progress = _safeClamp01(calories / effectiveGoal);

    final double remaining = ((effectiveGoal - calories).isFinite)
        ? (effectiveGoal - calories).clamp(0.0, double.infinity).toDouble()
        : 0.0;

    final double bmrKcal = NutritionCalculator.calculateBMR(
      weightKg: profile.weightKg ?? 65.0,
      heightCm: profile.heightCm ?? 168.0,
      age: _safeAge,
      gender: _safeGender,
    );

    final modeTuple = _dietModes[_dietModeIndex];
    final double modeCarbTargetG = (effectiveGoal * modeTuple.$2) / 4.0;
    final double modeProTargetG = (effectiveGoal * modeTuple.$3) / 4.0;
    final double modeFatTargetG = (effectiveGoal * modeTuple.$4) / 9.0;

    // Chuoi ngay & trung binh 7 ngay: dung CHUNG DayStats voi man Thong ke.
    final caloriesByDay = DayStats.caloriesByDay(entries);
    final streak = DayStats.streak(caloriesByDay);
    final weeklyAvg = DayStats.weeklyAverage(caloriesByDay);

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: RefreshIndicator(
            color: primary,
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF10B981), Color(0xFF059669)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.spa_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${greeting()} · ${profile.displayName.isEmpty ? 'Bạn ơi!' : profile.displayName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              color: accent,
                              fontWeight: FontWeight.w900,
                              fontSize: 16.5,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Ăn ngon · Sống khỏe mỗi ngày 🌱',
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF047857),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Color(0xFFF59E0B),
                            size: 15,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '$streak ngày',
                            style: const TextStyle(
                              color: Color(0xFFB45309),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Thanh lich tuan 7 vong tron tien do ngay (30, 1, 2, 3, 4, 5, 6)
                _buildSevenDayProgressStrip(caloriesByDay, effectiveGoal),
                const SizedBox(height: 10),
                // Banner canh bao sinh ly theo nguong BMR / TDEE
                _buildBmrPhysiologicalBanner(
                  calories: calories,
                  bmr: bmrKcal,
                  goal: effectiveGoal,
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: const Color(0xFFCBD5E1),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: 0.12),
                        blurRadius: 28,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF059669), Color(0xFF0D9488)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(26),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      isToday(_selectedDate)
                                          ? '🌿 CALO & DINH DƯỠNG HÔM NAY'
                                          : '🌿 DINH DƯỠNG NGÀY ${_selectedDate.day}/${_selectedDate.month}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _buildDayWeekChip('Ngày', !_showWeeklyModeOnCard, () {
                                        setState(() => _showWeeklyModeOnCard = false);
                                      }),
                                      _buildDayWeekChip('Tuần', _showWeeklyModeOnCard, () {
                                        setState(() => _showWeeklyModeOnCard = true);
                                      }),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      RichText(
                                        text: TextSpan(
                                          style: GoogleFonts.plusJakartaSans(
                                            color: Colors.white,
                                          ),
                                          children: [
                                            TextSpan(
                                              text: _showWeeklyModeOnCard
                                                  ? weeklyAvg.average.toStringAsFixed(0)
                                                  : calories.toStringAsFixed(0),
                                              style: const TextStyle(
                                                fontSize: 34,
                                                fontWeight: FontWeight.w900,
                                                letterSpacing: -1,
                                              ),
                                            ),
                                            TextSpan(
                                              text:
                                                  ' / ${effectiveGoal.toStringAsFixed(0)}',
                                              style: const TextStyle(
                                                fontSize: 16,
                                                color: Color(0xFFD1FAE5),
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            TextSpan(
                                              text: _showWeeklyModeOnCard
                                                  ? ' kcal/ngày'
                                                  : ' kcal',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 12,
                                        runSpacing: 4,
                                        children: [
                                          _buildMiniStatPill(
                                            Icons.bolt_rounded,
                                            const Color(0xFF6EE7B7),
                                            'Mục tiêu: ${effectiveGoal.round()} kcal',
                                          ),
                                          _buildMiniStatPill(
                                            Icons.restaurant_rounded,
                                            const Color(0xFF93C5FD),
                                            'Còn lại: ${remaining.round()} kcal',
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                SizedBox(
                                  width: 82,
                                  height: 82,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SizedBox(
                                        width: 76,
                                        height: 76,
                                        child: CircularProgressIndicator(
                                          value: progress,
                                          strokeWidth: 7.5,
                                          strokeCap: StrokeCap.round,
                                          backgroundColor: Colors.white
                                              .withValues(alpha: 0.16),
                                          color: const Color(0xFF34D399),
                                        ),
                                      ),
                                      Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${(progress * 100).round()}%',
                                            style: GoogleFonts.plusJakartaSans(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w900,
                                              fontSize: 17,
                                            ),
                                          ),
                                          const Text(
                                            'Đã nạp',
                                            style: TextStyle(
                                              color: Color(0xFFD1FAE5),
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: MacroGlassCard(
                                    title: 'Carb',
                                    value: carbs,
                                    target: modeCarbTargetG,
                                    color: const Color(0xFF10B981),
                                    bgColor: const Color(0xFFECFDF5),
                                    icon: Icons.grain_rounded,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: MacroGlassCard(
                                    title: 'Chất đạm',
                                    value: protein,
                                    target: modeProTargetG,
                                    color: const Color(0xFF6366F1),
                                    bgColor: const Color(0xFFEEF2FF),
                                    icon: Icons.fitness_center_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: MacroGlassCard(
                                    title: 'Chất béo',
                                    value: fat,
                                    target: modeFatTargetG,
                                    color: const Color(0xFFF59E0B),
                                    bgColor: const Color(0xFFFFFBEB),
                                    icon: Icons.opacity_rounded,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: MacroGlassCard(
                                    title: 'Chất xơ',
                                    value: fiberG,
                                    target: fiberTargetG,
                                    color: const Color(0xFF059669),
                                    bgColor: const Color(0xFFF0FDF4),
                                    icon: Icons.eco_rounded,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Text(
                                    'Chế độ ăn: ',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF475569),
                                    ),
                                  ),
                                  PopupMenuButton<int>(
                                    onSelected: (idx) =>
                                        setState(() => _dietModeIndex = idx),
                                    itemBuilder: (_) => List.generate(
                                      _dietModes.length,
                                      (i) => PopupMenuItem<int>(
                                        value: i,
                                        child: Text(
                                          '${_dietModes[i].$1} (${(_dietModes[i].$2 * 100).round()}% Carb · ${(_dietModes[i].$3 * 100).round()}% Đạm · ${(_dietModes[i].$4 * 100).round()}% Béo)',
                                          style: TextStyle(
                                            fontWeight: i == _dietModeIndex
                                                ? FontWeight.w900
                                                : FontWeight.w600,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          modeTuple.$1,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w900,
                                            color: primaryDark,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                        const Icon(
                                          Icons.arrow_drop_down_rounded,
                                          color: primaryDark,
                                          size: 18,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                // KHOI 3: THE NHAT KY AN UONG GOP CHUNG (4 Buoi Sang/Trua/Toi/Phu + Chi tiet bua an)
                _buildFourMealSlotQuickEntryCard(today),
                if (today.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildExpandableMealBreakdownCard(today),
                ],
                const SizedBox(height: 14),
                // KHOI 4: NUOC UONG & CAN NANG GON GANG
                WaterTrackerCard(
                  baseUrl: AppConfig.baseUrl,
                  userKey: AppSession.currentUserKey,
                  saltyMealCount:
                      SaltyMealHydrationHelper.countTodaySaltyMeals(today),
                ),
                const SizedBox(height: 12),
                _buildCompactWeightAndFastingRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactWeightAndFastingRow() {
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: _showQuickWeightDialog,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.monitor_weight_rounded,
                      color: primaryDark,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Cân nặng',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${(profile.weightKg ?? 65.0).toStringAsFixed(1)} kg',
                          style: const TextStyle(
                            fontSize: 14,
                            color: accent,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.edit_outlined,
                    size: 16,
                    color: Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: InkWell(
            onTap: () => widget.onQuickAddHub?.call(),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEDE9FE),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: Color(0xFF7C3AED),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tiện ích AI',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Mở trong (+)',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: accent,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Color(0xFF94A3B8),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDayWeekChip(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: active ? primaryDark : Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniStatPill(IconData icon, Color iconColor, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: iconColor),
        const SizedBox(width: 3),
        Text(
          text,
          style: const TextStyle(
            color: Color(0xFFECFDF5),
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildSevenDayProgressStrip(
    Map<DateTime, double> caloriesByDay,
    double goal,
  ) {
    final now = DateTime.now();
    // 7 ngay gan nhat (tu 6 ngay truoc den hom nay)
    final days = List.generate(
      7,
      (i) => DateTime(now.year, now.month, now.day).subtract(
        Duration(days: 6 - i),
      ),
    );
    const weekdayNames = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: days.map((d) {
          final key = DateTime(d.year, d.month, d.day);
          final dayCal = caloriesByDay[key] ?? 0.0;
          final ratio = goal > 0 ? (dayCal / goal).clamp(0.0, 1.0) : 0.0;
          final selected = isSameDay(d, _selectedDate);
          final todayFlag = isToday(d);
          final wd = weekdayNames[(d.weekday - 1).clamp(0, 6)];

          return GestureDetector(
            onTap: () => setState(() => _selectedDate = d),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  todayFlag ? 'H.nay' : wd,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                    color: selected ? primaryDark : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 5),
                SizedBox(
                  width: 38,
                  height: 38,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          value: selected && ratio == 0 ? 1.0 : ratio,
                          strokeWidth: 3.2,
                          backgroundColor: const Color(0xFFE2E8F0),
                          color: selected
                              ? primary
                              : (ratio > 0
                                    ? const Color(0xFF34D399)
                                    : const Color(0xFFCBD5E1)),
                        ),
                      ),
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected
                              ? primary
                              : (ratio > 0
                                    ? const Color(0xFFECFDF5)
                                    : Colors.transparent),
                        ),
                        child: Text(
                          '${d.day}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: selected
                                ? Colors.white
                                : const Color(0xFF334155),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildBmrPhysiologicalBanner({
    required double calories,
    required double bmr,
    required double goal,
  }) {
    final safeBmr = (bmr.isFinite && bmr > 0) ? bmr : 1500.0;
    final safeGoal = (goal.isFinite && goal > 0) ? goal : 2000.0;
    final safeCal = calories.isFinite ? calories : 0.0;
    final bool underBmr = safeCal < safeBmr;
    final bool overGoal = safeCal > safeGoal;

    final Color bg = underBmr
        ? const Color(0xFFFFFBEB)
        : (overGoal ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5));
    final Color border = underBmr
        ? const Color(0xFFFDE68A)
        : (overGoal ? const Color(0xFFFECACA) : const Color(0xFFA7F3D0));
    final Color fg = underBmr
        ? const Color(0xFFB45309)
        : (overGoal ? const Color(0xFFB91C1C) : const Color(0xFF047857));
    final String msg = underBmr
        ? 'Bạn ăn dưới BMR (${_safeRound(safeBmr, 1500)} kcal) rồi, hãy ăn thêm!'
        : (overGoal
              ? 'Đã vượt mục tiêu ${_safeRound(safeCal - safeGoal)} kcal — ưu tiên vận động nhẹ!'
              : 'Mức năng lượng đạt trên BMR (${_safeRound(safeBmr, 1500)} kcal) và trong ngưỡng tối ưu.');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        children: [
          Icon(
            underBmr
                ? Icons.info_outline_rounded
                : (overGoal
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline_rounded),
            color: fg,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              msg,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFourMealSlotQuickEntryCard(List<MealEntry> todayMeals) {
    double kcalOfSlot(String slot) => todayMeals
        .where((e) => e.mealType == slot)
        .fold<double>(0.0, (s, e) => s + e.calories);

    final slots = [
      (
        'Bữa sáng',
        'Sáng',
        Icons.wb_sunny_rounded,
        const Color(0xFFF59E0B),
        const Color(0xFFFFFBEB),
      ),
      (
        'Bữa trưa',
        'Trưa',
        Icons.ramen_dining_rounded,
        const Color(0xFF0284C7),
        const Color(0xFFE0F2FE),
      ),
      (
        'Bữa tối',
        'Tối',
        Icons.dinner_dining_rounded,
        const Color(0xFF059669),
        const Color(0xFFECFDF5),
      ),
      (
        'Ăn phụ',
        'Phụ',
        Icons.local_cafe_rounded,
        const Color(0xFFDB2777),
        const Color(0xFFFCE7F3),
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
              const Expanded(
                child: Text(
                  'Nhật ký ăn uống',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
              ),
              InkWell(
                onTap: () => FoodExplorerHubScreen.open(
                  context,
                  initialCategory: 'food',
                  userWeightKg: profile.weightKg ?? 65.0,
                  onAddMeal: (entry) async {
                    onManualAdd(
                      name: entry.name,
                      mealType: entry.mealType,
                      portionG: entry.portionG,
                      calories: entry.calories,
                      proteinG: entry.proteinG,
                      fatG: entry.fatG,
                      carbsG: entry.carbsG,
                    );
                  },
                ),
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    'Kho Món & Thực đơn →',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: primaryDark,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: slots.map((s) {
              final kcal = kcalOfSlot(s.$1);
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (widget.onQuickAddHub != null) {
                      widget.onQuickAddHub!(s.$1);
                    } else {
                      FoodExplorerHubScreen.open(
                        context,
                        initialCategory: 'food',
                        initialMealSlot: s.$1,
                        userWeightKg: profile.weightKg ?? 65.0,
                        onAddMeal: (entry) async {
                          onManualAdd(
                            name: entry.name,
                            mealType: entry.mealType,
                            portionG: entry.portionG,
                            calories: entry.calories,
                            proteinG: entry.proteinG,
                            fatG: entry.fatG,
                            carbsG: entry.carbsG,
                          );
                        },
                      );
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 60,
                        height: 60,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 56,
                              height: 56,
                              decoration: BoxDecoration(
                                color: s.$5,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: s.$4.withValues(alpha: 0.45),
                                  width: 2,
                                ),
                              ),
                              child: Icon(s.$3, color: s.$4, size: 26),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 21,
                                height: 21,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 1.6,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        s.$2,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                      if (kcal > 0)
                        Text(
                          '${kcal.round()} kcal',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: s.$4,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          if (todayMeals.isEmpty) ...[
            const SizedBox(height: 12),
            InkWell(
              onTap: () => widget.onQuickAddHub?.call(),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.add_circle_outline_rounded,
                      size: 18,
                      color: primaryDark,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Chưa ghi bữa nào · Bấm vào buổi ở trên hoặc nút (+) để thêm món',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExpandableMealBreakdownCard(List<MealEntry> dayMeals) {
    final grouped = <String, List<MealEntry>>{};
    for (final m in dayMeals) {
      grouped.putIfAbsent(m.mealType, () => []).add(m);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () =>
                setState(() => _expandMealDetails = !_expandMealDetails),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryDark,
              backgroundColor: const Color(0xFFECFDF5),
              side: const BorderSide(color: Color(0xFFA7F3D0)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            icon: Icon(
              _expandMealDetails
                  ? Icons.keyboard_double_arrow_up_rounded
                  : Icons.keyboard_double_arrow_down_rounded,
              size: 18,
            ),
            label: Text(
              _expandMealDetails
                  ? 'Thu gọn chi tiết thành phần bữa ăn'
                  : 'Xem chi tiết bữa ăn (Từng thành phần gram & kcal)',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        if (_expandMealDetails) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Chi tiết bữa ăn',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 10),
                ...grouped.entries.map((group) {
                  final slotName = group.key;
                  final slotMeals = group.value;
                  // Tong = cong CHINH cac dong thanh phan dang hien thi, de nguoi
                  // dung cong doc luon khop tung kcal voi dong "Tong".
                  double sumComps(String k) => slotMeals.fold<double>(
                    0,
                    (s, e) =>
                        s +
                        _effectiveComponentsOf(e).fold<double>(
                          0,
                          (a, c) => a + ((c[k] as num?)?.toDouble() ?? 0),
                        ),
                  );
                  final slotCal = sumComps('calories').roundToDouble();
                  final slotCarb = sumComps('carbs_g');
                  final slotPro = sumComps('protein_g');
                  final slotFat = sumComps('fat_g');

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              slotName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _dedupNames(slotMeals),
                                textAlign: TextAlign.right,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...slotMeals.asMap().entries.expand((me) {
                          final entry = me.value;
                          final comps = _effectiveComponentsOf(entry);
                          final hasMultiComps =
                              comps.length > 1 ||
                              (comps.isNotEmpty &&
                                  comps.first['name'] != entry.name);
                          final thumbBytes = entry.thumbBytes;
                          final dishClassId = OfflineFoods.matchClassIdSync(
                            entry.name,
                          );
                          return [
                            if (slotMeals.length > 1 || hasMultiComps)
                              Padding(
                                padding: EdgeInsets.only(
                                  top: me.key == 0 ? 0 : 10,
                                  bottom: 6,
                                ),
                                child: Row(
                                  children: [
                                    if (thumbBytes != null &&
                                        thumbBytes.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: Image.memory(
                                            thumbBytes,
                                            width: 30,
                                            height: 30,
                                            fit: BoxFit.cover,
                                            gaplessPlayback: true,
                                          ),
                                        ),
                                      )
                                    else
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: dishClassId != null
                                            ? FoodThumb(
                                                classId: dishClassId,
                                                size: 30,
                                              )
                                            : IngredientThumb(
                                                name: entry.name,
                                                size: 30,
                                              ),
                                      ),
                                    Expanded(
                                      child: Text(
                                        slotMeals.length > 1
                                            ? '${me.key + 1}. ${entry.name} (${entry.portionG}g)'
                                            : '${entry.name} (${entry.portionG}g)',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w900,
                                          color: primaryDark,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${entry.calories.round()} kcal',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w900,
                                        color: primaryDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ...List.generate(comps.length, (cIdx) {
                            final c = comps[cIdx];
                            final cName = '${c['name']}';
                            final cGrams = c['grams'] ?? entry.portionG;
                            final cKcal =
                                ((c['calories'] as num?)?.round() ??
                                entry.calories.round());
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  InkWell(
                                    onTap: () =>
                                        _removeComponentFromMeal(entry, cIdx),
                                    borderRadius: BorderRadius.circular(6),
                                    child: const Padding(
                                      padding: EdgeInsets.only(
                                        right: 6,
                                        top: 2,
                                      ),
                                      child: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: InkWell(
                                      onTap: () =>
                                          _openComponentDetail(entry, cIdx),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Row(
                                        children: [
                                          Builder(
                                            builder: (_) {
                                              if (!hasMultiComps &&
                                                  thumbBytes != null &&
                                                  thumbBytes.isNotEmpty) {
                                                return Padding(
                                                  padding: const EdgeInsets.only(
                                                    right: 8,
                                                  ),
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    child: Image.memory(
                                                      thumbBytes,
                                                      width: 28,
                                                      height: 28,
                                                      fit: BoxFit.cover,
                                                      gaplessPlayback: true,
                                                    ),
                                                  ),
                                                );
                                              }
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                child: IngredientThumb(
                                                  name: cName,
                                                  size: 28,
                                                ),
                                              );
                                            },
                                          ),
                                          Expanded(
                                            child: Text(
                                              '$cName, ${cGrams}g',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF334155),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            '$cKcal kcal',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w900,
                                              color: accent,
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                            size: 16,
                                            color: Color(0xFF94A3B8),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            }),
                          ];
                        }),
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                'Tổng giá trị dinh dưỡng',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: primaryDark,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${_safeRound(slotCal)} kcal',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: primaryDark,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _buildMacroSumBadge(
                                '🌾 ${slotCarb.toStringAsFixed(1)} g',
                                const Color(0xFFECFDF5),
                                const Color(0xFF047857),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildMacroSumBadge(
                                '🥩 ${slotPro.toStringAsFixed(1)} g',
                                const Color(0xFFFEF2F2),
                                const Color(0xFFB91C1C),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _buildMacroSumBadge(
                                '🥑 ${slotFat.toStringAsFixed(1)} g',
                                const Color(0xFFFFFBEB),
                                const Color(0xFFB45309),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                Center(
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => _expandMealDetails = false),
                    icon: const Icon(Icons.keyboard_arrow_up_rounded, size: 18),
                    label: const Text(
                      'Thu gọn',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _dedupNames(List<MealEntry> meals) {
    final counts = <String, int>{};
    for (final m in meals) {
      counts[m.name] = (counts[m.name] ?? 0) + 1;
    }
    return counts.entries
        .map((e) => e.value > 1 ? '${e.key} ×${e.value}' : e.key)
        .join(', ');
  }

  Widget _buildMacroSumBadge(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w900,
          color: fg,
        ),
      ),
    );
  }
}

class MacroGlassCard extends StatelessWidget {
  final String title;
  final double value;
  final double? target;
  final Color color;
  final Color bgColor;
  final IconData? icon;

  const MacroGlassCard({
    super.key,
    required this.title,
    required this.value,
    this.target,
    this.color = const Color(0xFF10B981),
    this.bgColor = const Color(0xFFECFDF5),
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              style: GoogleFonts.plusJakartaSans(color: accent),
              children: [
                TextSpan(
                  text: value.toStringAsFixed(0),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
                TextSpan(
                  text: target == null ? 'g' : ' / ${target!.toStringAsFixed(0)}g',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          if (target != null && target!.isFinite && target! > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: value.isFinite ? (value / target!).clamp(0.0, 1.0) : 0.0,
                minHeight: 5,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PremiumEmptyMeal extends StatelessWidget {
  final VoidCallback onScan;

  const PremiumEmptyMeal({super.key, required this.onScan});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD1FAE5), width: 1.4),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFECFDF5),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.ramen_dining_rounded,
              color: primaryDark,
              size: 34,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Hôm nay bạn ăn món gì nhỉ? 🍜',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 15,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Chụp ảnh món ăn hoặc ghi nhanh bằng chữ để theo dõi dinh dưỡng nhé!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFECFDF5),
              foregroundColor: primaryDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onScan,
            icon: const Icon(Icons.camera_alt_rounded, size: 17),
            label: const Text(
              'Chụp ảnh món ăn ngay',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

