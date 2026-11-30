import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/nutrition_calc.dart';
import 'package:mobile/features/explore/food_explorer_hub.dart';
import 'package:mobile/features/home/home_screen.dart';
import 'package:mobile/features/journal/journal_screen.dart';
import 'package:mobile/features/profile/profile_screen.dart';
import 'package:mobile/features/scan/scan_screen.dart';
import 'package:mobile/features/stats/statistics_screen.dart';
import 'package:mobile/models/models.dart';

void main() {
  final normalProfile = UserProfile(
    userKey: 'u',
    displayName: 'admon',
    dailyGoal: 2375,
    heightCm: 180,
    weightKg: 85,
  );

  final zeroAndNanProfile = UserProfile(
    userKey: 'u2',
    displayName: '',
    dailyGoal: double.nan,
    heightCm: double.nan,
    weightKg: 0,
  );

  final sampleEntries = [
    MealEntry(
      id: 1,
      name: 'Cơm tấm',
      mealType: 'Bữa tối',
      time: DateTime.now(),
      portionG: 450,
      calories: 786,
      proteinG: 45.3,
      fatG: 35.2,
      carbsG: 69.2,
    ),
    MealEntry(
      id: 2,
      name: 'Nước lọc',
      mealType: 'Bữa sáng',
      time: DateTime.now(),
      portionG: 0,
      calories: 0,
      proteinG: 0,
      fatG: 0,
      carbsG: 0,
    ),
  ];

  test('calculateBMR never returns NaN or Infinity on invalid inputs', () {
    expect(
      NutritionCalculator.calculateBMR(
        weightKg: double.nan,
        heightCm: 180,
        age: 25,
        gender: Gender.male,
      ).isFinite,
      isTrue,
    );
    expect(
      NutritionCalculator.calculateBMR(
        weightKg: 85,
        heightCm: double.infinity,
        age: 0,
        gender: Gender.female,
      ).isFinite,
      isTrue,
    );
  });

  testWidgets('HomeScreen renders cleanly with normal and NaN/zero data', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(600, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeScreen(
            entries: sampleEntries,
            profile: normalProfile,
            onScan: () {},
            onJournal: () {},
            onRefresh: () async {},
            onSaveProfile: (_) {},
            onManualAdd: ({
              required name,
              required mealType,
              required portionG,
              required calories,
              required proteinG,
              required fatG,
              required carbsG,
            }) async {},
            onOpenProfile: () {},
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeScreen(
            entries: const [],
            profile: zeroAndNanProfile,
            onScan: () {},
            onJournal: () {},
            onRefresh: () async {},
            onSaveProfile: (_) {},
            onManualAdd: ({
              required name,
              required mealType,
              required portionG,
              required calories,
              required proteinG,
              required fatG,
              required carbsG,
            }) async {},
            onOpenProfile: () {},
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
  });

  testWidgets('ProfileScreen renders cleanly with normal and empty profile', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(600, 2200));
    addTearDown(() => t.binding.setSurfaceSize(null));

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(profile: normalProfile, onSave: (_) async {}),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileScreen(
            profile: UserProfile.empty(),
            onSave: (_) async {},
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
  });

  testWidgets('StatisticsScreen, JournalScreen, ScanScreen & DetailSheet render cleanly', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(600, 2000));
    addTearDown(() => t.binding.setSurfaceSize(null));

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatisticsScreen(
            entries: sampleEntries,
            profile: zeroAndNanProfile,
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: JournalScreen(
            entries: sampleEntries,
            onDelete: (_) async {},
            onEdit: (_) async {},
            onReLog: (_) async {},
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);

    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ScanScreen(onAddMeal: (_) async {}, dailyGoal: 2000),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);

    // Open FoodNutritionDetailSheet with 0-macro item to verify no 0/0 NaN
    late BuildContext hostCtx;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) {
            hostCtx = ctx;
            return const Scaffold(body: SizedBox());
          },
        ),
      ),
    );
    showFoodNutritionDetailSheet(
      hostCtx,
      item: const ExplorerFoodItem(
        id: 'zero_test',
        title: 'Nước suối',
        category: 'food',
        baseGrams: 100,
        calories: 0,
        proteinG: 0,
        fatG: 0,
        carbsG: 0,
      ),
      initialMealSlot: 'Bữa tối',
      userWeightKg: 85,
      onAddMeal: (_) async {},
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}

