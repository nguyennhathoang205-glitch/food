import 'dart:math' as math;

import '../models/models.dart';

class DishComponentSpec {
  final String name;
  final double grams;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;

  const DishComponentSpec(
    this.name,
    this.grams,
    this.calories,
    this.proteinG,
    this.fatG,
    this.carbsG,
  );
}

class MealBreakdownHelper {
  static final List<(bool Function(String low), List<DishComponentSpec>)>
  _templates = [
    (
      (low) => low.contains('cơm tấm') || low.contains('cơm sườn'),
      const [
        DishComponentSpec('Cơm trắng (gạo tấm)', 190, 247, 5.0, 0.6, 54.0),
        DishComponentSpec(
          'Thịt lợn, nạc nọng / sườn nướng',
          100,
          250,
          22.0,
          16.5,
          3.5,
        ),
        DishComponentSpec('Chả trứng hấp', 50, 90, 6.0, 6.2, 2.5),
        DishComponentSpec('Bì heo trộn thính', 30, 62, 5.4, 3.3, 2.6),
        DishComponentSpec('Trứng gà ốp la', 50, 110, 6.5, 8.5, 0.5),
        DishComponentSpec('Đồ chua cà rốt củ cải', 30, 24, 0.3, 0.1, 5.5),
        DishComponentSpec('Dưa leo thái lát', 20, 3, 0.1, 0.0, 0.6),
      ],
    ),
    (
      (low) => low.contains('cơm gà'),
      const [
        DishComponentSpec('Cơm nấu nước luộc gà', 190, 275, 5.4, 5.0, 52.0),
        DishComponentSpec('Thịt gà xé / chiên giòn', 120, 255, 28.0, 14.5, 2.5),
        DishComponentSpec('Đồ chua & dưa leo', 45, 18, 0.4, 0.1, 4.0),
        DishComponentSpec('Nước mắm gừng & hành ngò', 20, 22, 0.5, 0.5, 3.8),
      ],
    ),
    (
      (low) => low.contains('cơm chiên'),
      const [
        DishComponentSpec('Cơm trắng rang tơi', 200, 290, 5.4, 7.5, 50.0),
        DishComponentSpec('Trứng gà chiên lẫn', 45, 78, 5.8, 5.6, 0.6),
        DishComponentSpec('Tôm / thịt xá xíu / lạp xưởng', 75, 165, 11.5, 10.5, 5.5),
        DishComponentSpec('Đậu Hà Lan, cà rốt & hành lá', 45, 27, 1.4, 0.3, 4.8),
      ],
    ),
    (
      (low) => low.contains('phở'),
      const [
        DishComponentSpec('Bánh phở tươi', 180, 220, 4.2, 0.5, 48.5),
        DishComponentSpec('Thịt bò / gà thái lát', 85, 165, 21.0, 8.5, 0.0),
        DishComponentSpec('Nước dùng hầm xương', 140, 65, 4.5, 4.8, 1.5),
        DishComponentSpec('Giá đỗ, hành lá & rau thơm', 35, 12, 0.9, 0.1, 2.2),
      ],
    ),
    (
      (low) => low.contains('bún bò'),
      const [
        DishComponentSpec('Bún sợi to', 180, 210, 4.0, 0.4, 46.5),
        DishComponentSpec('Thịt bắp bò & giò heo', 90, 195, 22.0, 11.5, 0.0),
        DishComponentSpec('Chả bò / cua Huế', 35, 68, 5.5, 4.5, 1.4),
        DishComponentSpec('Nước dùng xương hầm sả ruốc', 130, 72, 3.8, 5.6, 1.8),
        DishComponentSpec('Rau muống bào & hoa chuối', 40, 12, 0.8, 0.1, 2.2),
      ],
    ),
    (
      (low) => low.contains('bún chả') || low.contains('bún thịt nướng'),
      const [
        DishComponentSpec('Bún tươi', 170, 195, 3.8, 0.4, 43.0),
        DishComponentSpec('Thịt / chả heo nướng', 110, 280, 22.0, 20.0, 3.0),
        DishComponentSpec('Chả giò / nem rán', 40, 110, 4.5, 7.2, 7.0),
        DishComponentSpec('Đồ chua đu đủ, cà rốt', 35, 25, 0.3, 0.1, 5.8),
        DishComponentSpec('Rau sống & nước mắm pha', 45, 28, 0.9, 0.1, 5.8),
      ],
    ),
    (
      (low) => low.contains('bún đậu'),
      const [
        DishComponentSpec('Bún lá ép', 160, 185, 3.5, 0.3, 41.0),
        DishComponentSpec('Đậu hũ chiên giòn', 80, 145, 9.5, 9.8, 3.5),
        DishComponentSpec('Thịt chân giò luộc & chả cốm', 95, 235, 17.5, 16.0, 5.5),
        DishComponentSpec('Rau kinh giới & mắm tôm pha', 40, 35, 2.5, 1.2, 3.5),
      ],
    ),
    (
      (low) =>
          low.contains('bún riêu') ||
          low.contains('bún mắm') ||
          low.contains('bún mọc'),
      const [
        DishComponentSpec('Bún tươi', 170, 195, 3.8, 0.4, 43.0),
        DishComponentSpec('Riêu cua / chả mọc / thịt cá', 95, 175, 18.0, 9.5, 4.0),
        DishComponentSpec('Đậu hũ & cà chua', 55, 65, 4.5, 3.8, 3.5),
        DishComponentSpec('Nước dùng & rau sống ăn kèm', 120, 45, 2.2, 2.0, 4.5),
      ],
    ),
    (
      (low) => low.contains('hủ tiếu'),
      const [
        DishComponentSpec('Sợi hủ tiếu dai', 165, 205, 3.8, 0.5, 45.5),
        DishComponentSpec('Thịt heo, tôm & trứng cút', 85, 155, 18.0, 7.8, 2.0),
        DishComponentSpec('Nước dùng ninh xương', 135, 62, 4.0, 4.2, 2.0),
        DishComponentSpec('Giá đỗ, hẹ & hành phi', 35, 25, 0.9, 1.2, 2.8),
      ],
    ),
    (
      (low) => low.contains('mì quảng') || low.contains('cao lầu'),
      const [
        DishComponentSpec('Sợi mì tươi truyền thống', 170, 225, 5.2, 1.5, 47.0),
        DishComponentSpec('Thịt heo, tôm / gà & trứng', 95, 185, 19.5, 10.5, 3.0),
        DishComponentSpec('Nước nhân đậm đà', 80, 75, 3.5, 5.2, 3.5),
        DishComponentSpec('Bánh tráng nướng, đậu phộng & rau', 40, 85, 3.2, 4.5, 8.0),
      ],
    ),
    (
      (low) => low.contains('bánh mì'),
      const [
        DishComponentSpec('Vỏ bánh mì giòn', 95, 255, 7.8, 1.8, 51.0),
        DishComponentSpec('Thịt heo / chả lụa', 65, 145, 13.5, 9.2, 1.8),
        DishComponentSpec('Pate gan & sốt bơ', 20, 68, 2.5, 6.2, 0.6),
        DishComponentSpec('Đồ chua, dưa leo & ngò rí', 35, 16, 0.4, 0.1, 3.4),
      ],
    ),
    (
      (low) => low.contains('bánh xèo'),
      const [
        DishComponentSpec('Vỏ bánh bột gạo nghệ chiên giòn', 130, 290, 4.5, 14.0, 36.0),
        DishComponentSpec('Tôm tươi & thịt ba chỉ', 80, 165, 14.5, 11.2, 1.2),
        DishComponentSpec('Giá đỗ & đậu xanh', 45, 38, 2.4, 0.5, 6.0),
        DishComponentSpec('Rau cải, xà lách & nước mắm', 65, 32, 1.2, 0.2, 6.5),
      ],
    ),
    (
      (low) => low.contains('bánh cuốn'),
      const [
        DishComponentSpec('Lá bánh bột gạo tráng mỏng', 165, 210, 4.2, 0.8, 45.0),
        DishComponentSpec('Nhân thịt băm & mộc nhĩ', 55, 105, 8.5, 6.5, 2.5),
        DishComponentSpec('Chả lụa & hành phi', 45, 95, 7.2, 6.2, 2.5),
        DishComponentSpec('Giá trụng, rau thơm & nước mắm', 45, 24, 0.9, 0.1, 4.8),
      ],
    ),
    (
      (low) => low.contains('gỏi cuốn'),
      const [
        DishComponentSpec('Bánh tráng gạo mỏng', 35, 105, 1.5, 0.2, 24.0),
        DishComponentSpec('Tôm & thịt heo luộc', 85, 135, 17.5, 6.5, 0.5),
        DishComponentSpec('Bún tươi & rau sống, hẹ', 90, 65, 1.8, 0.2, 14.0),
        DishComponentSpec('Tương chấm đậu phộng / mắm nêm', 30, 55, 2.0, 2.8, 5.5),
      ],
    ),
    (
      (low) => low.contains('bánh canh'),
      const [
        DishComponentSpec('Sợi bánh canh bột gạo', 175, 205, 3.6, 0.4, 46.0),
        DishComponentSpec('Thịt heo / cua / chả cá', 85, 145, 17.5, 7.2, 2.0),
        DishComponentSpec('Nước dùng sánh & hành ngò', 130, 65, 3.2, 3.8, 4.5),
      ],
    ),
    (
      (low) => low.contains('bánh chưng'),
      const [
        DishComponentSpec('Gạo nếp chín dẻo', 150, 295, 5.5, 0.8, 65.0),
        DishComponentSpec('Đậu xanh đãi vỏ nấu chín', 50, 88, 5.8, 0.5, 15.2),
        DishComponentSpec('Thịt ba chỉ heo ướp tiêu', 50, 145, 7.5, 12.5, 0.4),
      ],
    ),
    (
      (low) => low.contains('bánh bột lọc'),
      const [
        DishComponentSpec('Vỏ bột năng luộc trong', 150, 235, 0.8, 0.4, 57.0),
        DishComponentSpec('Nhân tôm rim thịt ba chỉ', 65, 135, 10.5, 8.2, 4.2),
        DishComponentSpec('Mỡ hành & nước mắm ớt', 25, 35, 0.5, 2.5, 2.5),
      ],
    ),
    (
      (low) => low.contains('thịt kho'),
      const [
        DishComponentSpec('Thịt ba chỉ heo kho mềm', 140, 390, 21.0, 32.0, 3.5),
        DishComponentSpec('Trứng vịt / gà kho', 75, 120, 9.5, 8.5, 1.0),
        DishComponentSpec('Nước kho dừa & hành tỏi', 45, 35, 0.5, 1.5, 5.0),
      ],
    ),
    (
      (low) => low.contains('bò kho'),
      const [
        DishComponentSpec('Thịt bò nạm & gân hầm', 140, 275, 28.0, 16.5, 2.5),
        DishComponentSpec('Cà rốt, hành tây & sả', 70, 38, 1.0, 0.2, 8.0),
        DishComponentSpec('Nước sốt bò kho đậm đà', 90, 65, 2.5, 4.0, 4.8),
      ],
    ),
    (
      (low) => low.contains('xôi'),
      const [
        DishComponentSpec('Gạo nếp đồ chín', 180, 315, 6.0, 0.8, 70.0),
        DishComponentSpec('Đậu xanh / thịt / chả ăn kèm', 60, 135, 9.0, 7.5, 7.5),
        DishComponentSpec('Hành phi & mỡ hành', 15, 45, 0.4, 3.8, 2.4),
      ],
    ),
    (
      (low) =>
          (low.contains('bún') || low.contains('mì') || low.contains('miến')) &&
          !low.contains('trộn'),
      const [
        DishComponentSpec('Bún / Mì / Miến tươi', 175, 205, 4.0, 0.5, 45.5),
        DishComponentSpec('Thịt & đạm chính', 85, 165, 19.5, 8.5, 2.0),
        DishComponentSpec('Nước dùng & rau sống ăn kèm', 130, 58, 3.0, 3.5, 3.5),
      ],
    ),
    (
      (low) =>
          low.contains('cơm') &&
          !low.contains('cơm trắng') &&
          !low.contains('cơm gạo lứt'),
      const [
        DishComponentSpec('Cơm trắng', 180, 234, 4.8, 0.5, 51.0),
        DishComponentSpec('Món đạm chính ăn kèm', 100, 215, 20.0, 12.5, 4.5),
        DishComponentSpec('Rau củ & đồ chua / canh', 70, 35, 1.5, 0.5, 6.2),
      ],
    ),
  ];

  /// Chuan hoa ten thanh phan neu server cu lỡ luu trung ten mon chinh.
  static String sanitizeComponentName(String compName, String dishName) {
    final cleanComp = compName.trim();
    final lowDish = dishName.trim().toLowerCase();
    final lowComp = cleanComp.toLowerCase();
    if ((lowDish.contains('cơm tấm') || lowDish.contains('cơm sườn')) &&
        lowComp == 'cơm tấm') {
      return 'Cơm trắng (gạo tấm)';
    }
    return cleanComp;
  }

  /// Danh sach ten thanh phan mac dinh (dung cho ScanScreen khi offline/fallback).
  static List<String> defaultIngredientNames(String dishName) {
    final low = dishName.trim().toLowerCase();
    for (final entry in _templates) {
      if (entry.$1(low)) {
        return entry.$2.map((e) => e.name).toList();
      }
    }
    if (low.contains('mì trộn')) {
      return const ['Sợi mì trộn', 'Thịt / trứng / topping', 'Rau & sốt trộn'];
    }
    return const [];
  }

  /// Tra ve danh sach thanh phan (grams, calories, protein_g, fat_g, carbs_g)
  /// khop tong 100% voi [entry] va khong bao gio lap ten mon chinh lam thanh phan.
  static List<Map<String, dynamic>> componentsFor(MealEntry entry) {
    final g = entry.portionG > 0 ? entry.portionG : 350;
    final cal = entry.calories.isFinite ? entry.calories : 0.0;
    final p = entry.proteinG.isFinite ? entry.proteinG : 0.0;
    final f = entry.fatG.isFinite ? entry.fatG : 0.0;
    final c = entry.carbsG.isFinite ? entry.carbsG : 0.0;

    if (entry.components.isNotEmpty) {
      return entry.components
          .map(
            (comp) => {
              ...comp,
              'name': sanitizeComponentName(
                '${comp['name'] ?? ''}',
                entry.name,
              ),
            },
          )
          .toList();
    }

    final low = entry.name.trim().toLowerCase();
    List<DishComponentSpec>? matched;
    for (final item in _templates) {
      if (item.$1(low)) {
        matched = item.$2;
        break;
      }
    }

    if (matched != null && matched.isNotEmpty) {
      final sg = math.max(
        matched.fold<double>(0.0, (s, e) => s + e.grams),
        1.0,
      );
      final sc = math.max(
        matched.fold<double>(0.0, (s, e) => s + e.calories),
        1.0,
      );
      final sp = math.max(
        matched.fold<double>(0.0, (s, e) => s + e.proteinG),
        0.1,
      );
      final sf = math.max(
        matched.fold<double>(0.0, (s, e) => s + e.fatG),
        0.1,
      );
      final sb = math.max(
        matched.fold<double>(0.0, (s, e) => s + e.carbsG),
        0.1,
      );
      return [
        for (final spec in matched)
          {
            'name': spec.name,
            'grams': math.max(5, (spec.grams / sg * g).round()),
            'calories': math.max(1, (spec.calories / sc * cal).round()),
            'protein_g': double.parse((spec.proteinG / sp * p).toStringAsFixed(1)),
            'fat_g': double.parse((spec.fatG / sf * f).toStringAsFixed(1)),
            'carbs_g': double.parse((spec.carbsG / sb * c).toStringAsFixed(1)),
          },
      ];
    }

    return [
      {
        'name': entry.name,
        'grams': g,
        'calories': cal.round(),
        'protein_g': p,
        'fat_g': f,
        'carbs_g': c,
      },
    ];
  }
}

