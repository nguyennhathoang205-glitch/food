// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/meal_breakdown.dart';
import 'package:mobile/features/explore/food_explorer_hub.dart';
import 'package:mobile/features/scan/scan_screen.dart';
import 'package:mobile/main.dart';
import 'package:mobile/models/models.dart';
import 'package:mobile/phone_frame_wrapper.dart';
import 'package:mobile/widgets/food_thumb.dart';

// 1x1 pixel valid PNG bytes for widget rendering tests.
final _samplePngBytes = Uint8List.fromList([
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

void main() {
  testWidgets('FoodScanApp smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const FoodScanApp());
    expect(find.byType(FoodScanApp), findsOneWidget);
  });

  testWidgets('MainDishBanner renders scanned imageBytes when provided', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MainDishBanner(
            name: 'Cơm tấm',
            confidence: 0.96,
            componentCount: 3,
            fromGemini: true,
            imageBytes: _samplePngBytes,
            matchedClassId: 26,
          ),
        ),
      ),
    );

    expect(find.text('Cơm tấm'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(FoodThumb), findsNothing);
  });

  testWidgets('MainDishBanner falls back to FoodThumb when imageBytes is null', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MainDishBanner(
            name: 'Cơm tấm',
            confidence: 0.92,
            componentCount: 1,
            matchedClassId: 26,
          ),
        ),
      ),
    );

    expect(find.byType(FoodThumb), findsOneWidget);
  });

  testWidgets('PhoneFrameWrapper injects top/bottom SafeArea padding on wide screens', (
    WidgetTester tester,
  ) async {
    EdgeInsets? observedPadding;
    await tester.binding.setSurfaceSize(const Size(1280, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: PhoneFrameWrapper(
          child: Builder(
            builder: (context) {
              observedPadding = MediaQuery.of(context).padding;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );

    expect(observedPadding, isNotNull);
    expect(observedPadding!.top, greaterThanOrEqualTo(46.0));
    expect(observedPadding!.bottom, greaterThanOrEqualTo(18.0));
  });

  testWidgets('FoodNutritionDetailSheet shows scanned imageBytes photo', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                showFoodNutritionDetailSheet(
                  context,
                  item: ExplorerFoodItem(
                    id: 'test_dish',
                    title: 'Cơm tấm',
                    category: 'food',
                    classId: 26,
                    imageBytes: _samplePngBytes,
                    baseGrams: 100,
                    calories: 194,
                    proteinG: 3.3,
                    fatG: 0.4,
                    carbsG: 57.9,
                  ),
                  initialMealSlot: 'Bữa tối',
                  userWeightKg: 65,
                  onAddMeal: (MealEntry _) async {},
                );
              },
              child: const Text('Mở chi tiết'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Mở chi tiết'));
    await tester.pumpAndSettle();

    expect(find.text('Cơm tấm'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  test('MealBreakdownHelper splits composite dishes without repeating dish name', () {
    const compositeDishes = [
      'Cơm tấm',
      'Cơm sườn',
      'Cơm gà xối mỡ',
      'Cơm chiên Dương Châu',
      'Phở bò',
      'Bún bò Huế',
      'Bún chả Hà Nội',
      'Bún thịt nướng',
      'Bún đậu mắm tôm',
      'Bún riêu cua',
      'Hủ tiếu',
      'Mì Quảng',
      'Bánh mì thịt',
      'Bánh xèo miền Trung',
      'Bánh cuốn',
      'Gỏi cuốn',
      'Bánh canh cua',
      'Bánh chưng',
      'Bánh bột lọc',
      'Thịt kho trứng',
      'Bò kho',
      'Xôi',
    ];

    for (final dish in compositeDishes) {
      final entry = MealEntry(
        name: dish,
        mealType: 'Bữa trưa',
        time: DateTime(2026, 12, 1, 12),
        portionG: 350,
        calories: 550,
        proteinG: 25,
        fatG: 18,
        carbsG: 65,
      );
      final comps = MealBreakdownHelper.componentsFor(entry);
      expect(
        comps.length,
        greaterThan(1),
        reason: '$dish must break down into multiple components',
      );
      for (final c in comps) {
        final compName = '${c['name']}'.toLowerCase();
        expect(
          compName,
          isNot(equals(dish.toLowerCase())),
          reason: '$dish must not contain itself as a component',
        );
      }
    }

    // Legacy saved Cơm tấm component should also sanitize on read.
    final legacyEntry = MealEntry(
      name: 'Cơm tấm',
      mealType: 'Bữa tối',
      time: DateTime(2026, 12, 1, 19),
      portionG: 250,
      calories: 624,
      proteinG: 30,
      fatG: 25,
      carbsG: 75,
      components: [
        {'name': 'Cơm tấm', 'grams': 101, 'calories': 196},
        {'name': 'Sườn nướng', 'grams': 53, 'calories': 199},
      ],
    );
    final sanitized = MealBreakdownHelper.componentsFor(legacyEntry);
    expect(sanitized.first['name'], equals('Cơm trắng (gạo tấm)'));
  });

  test('Every component across all composite dishes maps to an existing asset photo', () {
    const compositeDishes = [
      'Cơm tấm',
      'Cơm sườn',
      'Cơm gà xối mỡ',
      'Cơm chiên Dương Châu',
      'Phở bò',
      'Bún bò Huế',
      'Bún chả Hà Nội',
      'Bún thịt nướng',
      'Bún đậu mắm tôm',
      'Bún riêu cua',
      'Hủ tiếu',
      'Mì Quảng',
      'Bánh mì thịt',
      'Bánh xèo miền Trung',
      'Bánh cuốn',
      'Gỏi cuốn',
      'Bánh canh cua',
      'Bánh chưng',
      'Bánh bột lọc',
      'Thịt kho trứng',
      'Bò kho',
      'Xôi',
    ];

    final seenAssets = <String>{};
    for (final dish in compositeDishes) {
      for (final compName in MealBreakdownHelper.defaultIngredientNames(dish)) {
        final asset = IngredientPhotoResolver.assetForName(compName);
        expect(
          asset,
          isNotNull,
          reason: 'Missing dedicated photo for "$compName" in "$dish"',
        );
        expect(
          File(asset!).existsSync(),
          isTrue,
          reason: 'Asset file does not exist on disk: $asset',
        );
        seenAssets.add(asset);
      }
    }
    expect(seenAssets.length, greaterThanOrEqualTo(25));
  });

  test('Expanded Recipes, Menus and Extra Foods all have valid image assets', () {
    expect(kBuiltInVietnameseRecipes.length, greaterThanOrEqualTo(25));
    expect(kBuiltInVietnameseMenuCombos.length, greaterThanOrEqualTo(18));
    expect(kExtraExploreFoods.length, greaterThanOrEqualTo(40));

    for (final item in [
      ...kBuiltInVietnameseRecipes,
      ...kBuiltInVietnameseMenuCombos,
      ...kExtraExploreFoods,
    ]) {
      final path = item.assetPath ??
          (item.classId != null ? 'assets/food_thumbs/${item.classId}.jpg' : null);
      expect(path, isNotNull, reason: 'Missing photo for ${item.title}');
      expect(
        File(path!).existsSync(),
        isTrue,
        reason: 'Missing asset file $path for ${item.title}',
      );
      if (item.category == 'recipe') {
        expect(item.ingredients.isNotEmpty, isTrue, reason: '${item.title} missing ingredients');
        expect(item.steps.isNotEmpty, isTrue, reason: '${item.title} missing steps');
      }
    }

    expect(findBuiltInRecipeForDish('Bún bò Huế')?.title, contains('Bún bò'));
    expect(findBuiltInRecipeForDish('Ramen Nhật')?.steps, isNotEmpty);
  });

  test('Whole dish names resolve to full dish photos instead of raw ingredients', () {
    final cases = <(String, String)>[
      ('Bún bò thăn nạc ít mỡ + Rau sống', 'assets/food_thumbs/12.jpg'),
      ('Phở bò thăn trần nước trong + Nhiều hành giá', 'assets/food_thumbs/46.jpg'),
      ('Phở gà ta ít bánh (bỏ da)', 'assets/menu_thumbs/pho_ga.jpg'),
      ('Mì Quảng', 'assets/food_thumbs/60.jpg'),
      ('Hủ tiếu Nam Vang (tim, gan, tôm, thịt bằm)', 'assets/food_thumbs/36.jpg'),
      ('Bún thịt nướng nạc ít mỡ + Nhiều rau sống dưa leo', 'assets/food_thumbs/13.jpg'),
      ('Bún mọc thịt nạc heo + Rau sống', 'assets/food_thumbs/62.jpg'),
      ('Cơm tấm sườn bì chả trứng ốp la', 'assets/food_thumbs/26.jpg'),
      ('Lẩu thái hải sản chua cay & mì gói', 'assets/food_thumbs/39.jpg'),
      ('Bún tươi (100g)', 'assets/ing_thumbs/bun_tuoi.jpg'),
      ('Bánh phở tươi (140g)', 'assets/ing_thumbs/banh_pho.jpg'),
      ('Ổi lê tươi ít đường', 'assets/ing_thumbs/oi.jpg'),
    ];
    for (final c in cases) {
      final resolved = IngredientPhotoResolver.assetForName(c.$1);
      expect(resolved, c.$2, reason: 'Dish "${c.$1}" resolved to $resolved');
      expect(File(resolved!).existsSync(), isTrue);
    }
  });
}
