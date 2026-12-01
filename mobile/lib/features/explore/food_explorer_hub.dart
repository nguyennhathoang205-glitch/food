import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/app_colors.dart';
import '../../core/meal_slot.dart';
import '../../models/models.dart';
import '../../services/offline_service.dart';
import '../../widgets/food_thumb.dart';
import '../../widgets/pro_smart_sheets.dart' show VietnamesePortionHelper;
import '../community/recipe_compose_screen.dart';
import '../community/teach_food_screen.dart';

// ============================================================
// DATA MODEL CHO KHO THUC PHAM / CONG THUC / THUC DON COMBO
// ============================================================

class ExplorerFoodItem {
  final String id;
  final String title;
  final String category; // 'food' | 'recipe' | 'menu'
  final int? classId;
  final String? assetPath;
  final Uint8List? imageBytes;
  final int baseGrams;
  final double calories;
  final double proteinG;
  final double fatG;
  final double carbsG;
  final double fiberG;
  final double sodiumMg;
  final double sugarG;
  final double purineMg;
  final int glycemicIndex;
  final String sourceNote;
  final List<Map<String, dynamic>> ingredients; // [{name, grams, unit, kcal}]
  final List<String> steps; // ['B1: ...', 'B2: ...']
  final bool isCustom;

  const ExplorerFoodItem({
    required this.id,
    required this.title,
    required this.category,
    this.classId,
    this.assetPath,
    this.imageBytes,
    required this.baseGrams,
    required this.calories,
    required this.proteinG,
    required this.fatG,
    required this.carbsG,
    this.fiberG = 2.2,
    this.sodiumMg = 320,
    this.sugarG = 3.5,
    this.purineMg = 65,
    this.glycemicIndex = 52,
    this.sourceNote =
        'Số liệu chuẩn hóa theo Viện Dinh Dưỡng Quốc Gia Việt Nam (NIN) & USDA',
    this.ingredients = const [],
    this.steps = const [],
    this.isCustom = false,
  });

  bool get isHighProtein =>
      calories > 0 && ((proteinG * 4.0) / calories) >= 0.24;
  bool get isLowCarb => calories > 0 && ((carbsG * 4.0) / calories) <= 0.35;
  bool get isLowFat => calories > 0 && ((fatG * 9.0) / calories) <= 0.25;
  bool get isHighFiber => fiberG >= 3.5;
  bool get isLowGL => ((carbsG * glycemicIndex) / 100.0) <= 14.0;
}

// Danh sach Cong thuc nau an Viet Nam chuan dinh duong (chi tiet nguyen lieu song + B1..B4)
const List<ExplorerFoodItem> kBuiltInVietnameseRecipes = [
  ExplorerFoodItem(
    id: 'rc_ca_basa_kho',
    title: 'Cơm cá basa kho tộ',
    category: 'recipe',
    classId: 18,
    baseGrams: 100,
    calories: 124,
    proteinG: 8.58,
    fatG: 1.45,
    carbsG: 19.07,
    fiberG: 2.8,
    sodiumMg: 340,
    sugarG: 2.4,
    purineMg: 72,
    glycemicIndex: 50,
    sourceNote:
        'Số liệu chuẩn hóa theo Viện Dinh Dưỡng Quốc Gia Việt Nam (NIN) & Máy tính dinh dưỡng FoodScan AI',
    ingredients: [
      {'name': 'Cá basa, 100% nạc, sống', 'amount': '150g', 'kcal': 123},
      {'name': 'Gạo lứt trắng nấu cơm', 'amount': '80g', 'kcal': 290},
      {'name': 'Rau muống tươi luộc kèm', 'amount': '100g', 'kcal': 21},
      {'name': 'Nước dừa tươi kho cá', 'amount': '80ml', 'kcal': 15},
      {'name': 'Đường mía thô, phên', 'amount': '2.5g', 'kcal': 9},
      {'name': 'Hành tím băm', 'amount': '10g', 'kcal': 7},
      {'name': 'Tỏi ta đập dập', 'amount': '5g', 'kcal': 7},
      {'name': 'Nước mắm cá truyền thống (giàu đạm)', 'amount': '8ml', 'kcal': 5},
      {'name': 'Hạt tiêu đen xay', 'amount': '1.25g', 'kcal': 5},
      {'name': 'Nước màu cốt dừa', 'amount': '0.75g', 'kcal': 2},
      {'name': 'Hành lá thái nhỏ', 'amount': '3g', 'kcal': 1},
      {'name': 'Quả ớt cay đỏ (sừng, hiểm)', 'amount': '1g', 'kcal': 1},
      {'name': 'Củ gừng non thái sợi', 'amount': '3g', 'kcal': 0},
    ],
    steps: [
      'B1: Rửa cá basa với nước muối pha loãng và gừng để khử mùi tanh, sau đó thấm khô. Ướp cá với hành tím, tỏi, nước mắm, nước màu dừa và tiêu trong khoảng 15 - 20 phút.',
      'B2: Cho cá và nước ướp vào nồi đất. Thêm nước lọc hoặc nước dừa tươi (khoảng 1/2 bát con). Đun lửa lớn cho sôi bùng lên, sau đó hạ lửa nhỏ liu riu.',
      'B3: Kho đến khi nước sốt sệt lại, thịt cá săn chắc và thấm vị. Cho thêm gừng sợi, hành lá và ớt vào rồi tắt bếp.',
      'B4: Hấp hoặc luộc rau xanh trong lúc chờ kho cá. Xới cơm gạo lứt ra bát, dùng kèm với cá kho nóng hổi và rau luộc để cân bằng đường huyết.',
    ],
  ),
  ExplorerFoodItem(
    id: 'rc_com_bi_cha_trung',
    title: 'Cơm bì chả trứng Sài Gòn',
    category: 'recipe',
    classId: 22,
    baseGrams: 100,
    calories: 157,
    proteinG: 9.4,
    fatG: 5.2,
    carbsG: 18.2,
    fiberG: 1.9,
    sodiumMg: 390,
    sugarG: 3.1,
    purineMg: 68,
    glycemicIndex: 58,
    ingredients: [
      {'name': 'Cơm tấm nấu chín', 'amount': '180g', 'kcal': 234},
      {'name': 'Thịt nạc vai heo ướp nướng', 'amount': '85g', 'kcal': 195},
      {'name': 'Chả trứng hấp (trứng, miến, mộc nhĩ)', 'amount': '50g', 'kcal': 78},
      {'name': 'Bì heo thái sợi trộn thính gạo', 'amount': '30g', 'kcal': 56},
      {'name': 'Đồ chua cà rốt & củ cải ngâm', 'amount': '35g', 'kcal': 27},
      {'name': 'Dưa leo thái lát & cà chua', 'amount': '40g', 'kcal': 8},
      {'name': 'Mỡ hành & nước mắm pha loãng', 'amount': '15ml', 'kcal': 28},
    ],
    steps: [
      'B1: Ướp thịt heo với tỏi, sả băm, chút mật ong và nước mắm trong 30 phút rồi nướng áp chảo hoặc nồi chiên không dầu ở 190°C.',
      'B2: Đánh trứng gà với thịt băm, miến ngâm mềm, mộc nhĩ thái chỉ, hấp cách thủy 20 phút rồi phết lòng đỏ trứng lên mặt.',
      'B3: Bày cơm tấm ra đĩa, xếp thịt nướng, chả trứng, bì thính, dưa leo và đồ chua xung quanh.',
      'B4: Rưới lượng nhỏ nước mắm chua ngọt vừa ăn để kiểm soát lượng Natri.',
    ],
  ),
  ExplorerFoodItem(
    id: 'rc_com_ga_luoc_hoi_an',
    title: 'Cơm gà xé phay rau răm',
    category: 'recipe',
    classId: 20,
    baseGrams: 100,
    calories: 148,
    proteinG: 11.8,
    fatG: 3.6,
    carbsG: 17.1,
    fiberG: 2.4,
    sodiumMg: 290,
    sugarG: 1.8,
    purineMg: 75,
    glycemicIndex: 52,
    ingredients: [
      {'name': 'Ức & đùi gà ta bỏ da luộc chín', 'amount': '120g', 'kcal': 198},
      {'name': 'Cơm nấu nước luộc gà nghệ', 'amount': '160g', 'kcal': 215},
      {'name': 'Hành tây, rau răm, đu đủ bào', 'amount': '60g', 'kcal': 22},
      {'name': 'Nước cốt chanh, tỏi ớt & gừng', 'amount': '15ml', 'kcal': 8},
      {'name': 'Nước canh gà hành ngò', 'amount': '150ml', 'kcal': 25},
    ],
    steps: [
      'B1: Luộc gà cùng gừng đập dập và chút nghệ tươi cho thơm, vớt ra để nguội rồi xé phay vừa ăn.',
      'B2: Dùng nước luộc gà đã hớt bớt váng mỡ để nấu cơm giúp hạt cơm bóng đẹp mà không ngấy.',
      'B3: Trộn thịt gà xé với hành tây ngâm đá, rau răm, chút nước cốt chanh và tiêu.',
      'B4: Ăn kèm đu đủ bào, dưa leo và chén canh nước luộc gà thanh ngọt.',
    ],
  ),
  ExplorerFoodItem(
    id: 'rc_canh_chua_ca_loc',
    title: 'Canh chua cá lóc miền Nam',
    category: 'recipe',
    classId: 15,
    baseGrams: 100,
    calories: 68,
    proteinG: 7.5,
    fatG: 1.8,
    carbsG: 5.4,
    fiberG: 3.8,
    sodiumMg: 310,
    sugarG: 3.2,
    purineMg: 60,
    glycemicIndex: 35,
    ingredients: [
      {'name': 'Cá lóc đồng cắt khoanh', 'amount': '150g', 'kcal': 145},
      {'name': 'Bạc hà (dọc mùng), đậu bắp, giá đỗ', 'amount': '140g', 'kcal': 36},
      {'name': 'Cà chua & thơm (dứa) chín', 'amount': '80g', 'kcal': 32},
      {'name': 'Me vắt lấy nước cốt', 'amount': '15g', 'kcal': 18},
      {'name': 'Ngò om, ngò gai & ớt sừng', 'amount': '10g', 'kcal': 3},
    ],
    steps: [
      'B1: Làm sạch cá lóc, chần sơ qua nước sôi để khử tanh.',
      'B2: Nấu sôi nước với nước cốt me và thơm, cho cá lóc vào nấu chín rồi vớt bọt.',
      'B3: Cho cà chua, đậu bắp, bạc hà và giá đỗ vào nấu thêm 2-3 phút cho rau giữ độ giòn và vitamin.',
      'B4: Rắc ngò om, ngò gai lên trên và dùng nóng cùng cơm.',
    ],
  ),
  ExplorerFoodItem(
    id: 'rc_bo_xao_nam_ot_chuong',
    title: 'Bò xào nấm & ớt chuông',
    category: 'recipe',
    classId: 12,
    baseGrams: 100,
    calories: 121,
    proteinG: 10.6,
    fatG: 4.5,
    carbsG: 9.5,
    fiberG: 4.2,
    sodiumMg: 270,
    sugarG: 2.6,
    purineMg: 82,
    glycemicIndex: 38,
    ingredients: [
      {'name': 'Thịt thăn bò thái mỏng', 'amount': '110g', 'kcal': 165},
      {'name': 'Nấm đùi gà & nấm hương tươi', 'amount': '100g', 'kcal': 38},
      {'name': 'Ớt chuông xanh đỏ & hành tây', 'amount': '90g', 'kcal': 28},
      {'name': 'Dầu ô liu / dầu cải áp chảo', 'amount': '5ml', 'kcal': 42},
      {'name': 'Tỏi băm, dầu hào ít muối & tiêu', 'amount': '10g', 'kcal': 12},
    ],
    steps: [
      'B1: Ướp thịt bò với tỏi băm, tiêu và 1 thìa cà phê dầu hào trong 10 phút.',
      'B2: Phi thơm tỏi với lượng dầu tối thiểu, xào nhanh thịt bò trên lửa lớn 1-2 phút cho tái mềm rồi trút ra đĩa.',
      'B3: Cho nấm và ớt chuông vào đảo chín tới, sau đó trút thịt bò vào đảo đều 30 giây rồi tắt bếp.',
      'B4: Dùng nóng với cơm trắng hoặc cơm gạo lứt.',
    ],
  ),
];

// Danh sach Thuc don Combo Mam com Viet (nhu Anh 2)
const List<ExplorerFoodItem> kBuiltInVietnameseMenuCombos = [
  ExplorerFoodItem(
    id: 'mn_bo_ham_com_rau_ep',
    title: 'Bò hầm cà chua - Cơm trắng - Rau xào - Nước ép',
    category: 'menu',
    classId: 22,
    baseGrams: 620,
    calories: 518,
    proteinG: 31.5,
    fatG: 12.8,
    carbsG: 68.4,
    fiberG: 6.5,
    sodiumMg: 480,
    sugarG: 7.2,
    purineMg: 95,
    glycemicIndex: 52,
    ingredients: [
      {'name': 'Bò hầm cà chua & cà rốt mềm', 'amount': '180g', 'kcal': 215},
      {'name': 'Cơm trắng (1 chén vừa)', 'amount': '150g', 'kcal': 195},
      {'name': 'Rau cải ngọt xào tỏi ít dầu', 'amount': '120g', 'kcal': 58},
      {'name': 'Dưa leo & cà chua bi tráng miệng', 'amount': '50g', 'kcal': 12},
      {'name': 'Nước ép cam / bưởi nguyên chất không đường', 'amount': '120ml', 'kcal': 38},
    ],
    steps: [
      'B1: Hầm thịt bò nạc vai với cà chua, cà rốt và hành tây trong 35 phút cho mềm ngọt tự nhiên.',
      'B2: Xào nhanh rau cải trên lửa lớn với tỏi đập dập và 1/2 thìa dầu thực vật.',
      'B3: Ăn phần rau xào và thịt bò hầm trước, dùng cơm trắng sau để giảm tốc độ hấp thu đường huyết.',
      'B4: Uống nước ép trái cây tươi không đường sau bữa ăn 15 phút để bổ sung Vitamin C giúp tăng hấp thu sắt.',
    ],
  ),
  ExplorerFoodItem(
    id: 'mn_bo_kho_gao_lut_trai_cay',
    title: 'Bò kho su su - Cơm gạo lứt - Trái cây',
    category: 'menu',
    classId: 20,
    baseGrams: 450,
    calories: 503,
    proteinG: 32.0,
    fatG: 13.5,
    carbsG: 62.0,
    fiberG: 7.8,
    sodiumMg: 450,
    sugarG: 5.5,
    purineMg: 88,
    glycemicIndex: 44,
    ingredients: [
      {'name': 'Thịt bắp bò kho gừng sả', 'amount': '130g', 'kcal': 210},
      {'name': 'Su su & cà rốt hầm kèm', 'amount': '100g', 'kcal': 38},
      {'name': 'Cơm gạo lứt dẻo', 'amount': '140g', 'kcal': 215},
      {'name': 'Thanh long / ổi tráng miệng', 'amount': '80g', 'kcal': 40},
    ],
    steps: [
      'B1: Kho bắp bò với sả cây, gừng, quế hồi và su su cắt khúc vừa ăn.',
      'B2: Kết hợp cùng cơm gạo lứt giàu chất xơ giúp no lâu và kiểm soát tải lượng đường huyết (GL thấp).',
      'B3: Tráng miệng với ổi hoặc thanh long giàu chất xơ hòa tan.',
    ],
  ),
  ExplorerFoodItem(
    id: 'mn_ca_basa_kho_com_rau_muong',
    title: 'Cá basa kho tiêu - Canh rau - Cơm - Trái cây',
    category: 'menu',
    classId: 18,
    baseGrams: 450,
    calories: 487,
    proteinG: 29.8,
    fatG: 11.2,
    carbsG: 65.5,
    fiberG: 5.9,
    sodiumMg: 420,
    sugarG: 4.8,
    purineMg: 74,
    glycemicIndex: 48,
    ingredients: [
      {'name': 'Cá basa kho tiêu nồi đất', 'amount': '130g', 'kcal': 185},
      {'name': 'Canh rau ngót / rau muống nấu tôm', 'amount': '120g', 'kcal': 42},
      {'name': 'Cơm trắng / gạo lứt', 'amount': '140g', 'kcal': 225},
      {'name': 'Bưởi da xanh tráng miệng', 'amount': '60g', 'kcal': 35},
    ],
    steps: [
      'B1: Kho cá basa với tiêu đen, gừng và nước dừa tươi cho thấm vị.',
      'B2: Nấu canh rau xanh thanh mát giúp bổ sung nước và chất xơ.',
      'B3: Kết hợp cùng cơm và vài múi bưởi tráng miệng.',
    ],
  ),
  ExplorerFoodItem(
    id: 'mn_bo_xao_ca_tim_gao_lut',
    title: 'Bò xào cà tím - Cơm gạo lứt - Rau - Trái cây',
    category: 'menu',
    classId: 12,
    baseGrams: 550,
    calories: 504,
    proteinG: 28.5,
    fatG: 12.0,
    carbsG: 69.0,
    fiberG: 8.2,
    sodiumMg: 390,
    sugarG: 6.0,
    purineMg: 80,
    glycemicIndex: 42,
    ingredients: [
      {'name': 'Thịt bò xào cà tím & tía tô', 'amount': '180g', 'kcal': 210},
      {'name': 'Cơm gạo lứt hạt tròn', 'amount': '150g', 'kcal': 215},
      {'name': 'Bắp cải & bông cải xanh luộc', 'amount': '120g', 'kcal': 42},
      {'name': 'Dưa hấu / táo tráng miệng', 'amount': '100g', 'kcal': 37},
    ],
    steps: [
      'B1: Cà tím áp chảo mềm rồi xào nhanh với thịt bò, tỏi và lá tía tô.',
      'B2: Dùng kèm bông cải luộc và cơm gạo lứt giúp tối ưu lượng chất xơ >8g cho bữa chính.',
    ],
  ),
  ExplorerFoodItem(
    id: 'mn_uc_ga_khoai_lang_salad',
    title: 'Ức gà áp chảo - Khoai lang mật - Salad bơ trứng',
    category: 'menu',
    classId: 25,
    baseGrams: 420,
    calories: 465,
    proteinG: 38.5,
    fatG: 14.2,
    carbsG: 45.0,
    fiberG: 7.4,
    sodiumMg: 290,
    sugarG: 5.2,
    purineMg: 78,
    glycemicIndex: 40,
    ingredients: [
      {'name': 'Ức gà phi lê áp chảo thảo mộc', 'amount': '140g', 'kcal': 225},
      {'name': 'Khoai lang hấp nguyên vỏ', 'amount': '120g', 'kcal': 105},
      {'name': 'Salad xà lách, cà chua bi & bơ sáp', 'amount': '110g', 'kcal': 85},
      {'name': '1/2 quả trứng gà luộc', 'amount': '50g', 'kcal': 50},
    ],
    steps: [
      'B1: Áp chảo ức gà với chút tiêu, hương thảo và dầu ô liu trong 4 phút mỗi mặt.',
      'B2: Hấp chín khoai lang và trộn salad rau xanh với bơ sáp cắt hạt lựu.',
    ],
  ),
];

// ============================================================
// MAN CHI TIET MON AN / CONG THUC / THUC DON CHUYEN SAU (ANH 1, 4, 5, 6)
// ============================================================

Future<void> showFoodNutritionDetailSheet(
  BuildContext context, {
  required ExplorerFoodItem item,
  required String initialMealSlot,
  required double userWeightKg,
  required Future<void> Function(MealEntry) onAddMeal,
  bool isFavorite = false,
  VoidCallback? onToggleFavorite,
  String? confirmLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _FoodNutritionDetailSheet(
      item: item,
      initialMealSlot: initialMealSlot,
      userWeightKg: userWeightKg,
      onAddMeal: onAddMeal,
      isFavorite: isFavorite,
      onToggleFavorite: onToggleFavorite,
      confirmLabel: confirmLabel,
    ),
  );
}

class _FoodNutritionDetailSheet extends StatefulWidget {
  final ExplorerFoodItem item;
  final String initialMealSlot;
  final double userWeightKg;
  final Future<void> Function(MealEntry) onAddMeal;
  final bool isFavorite;
  final VoidCallback? onToggleFavorite;
  final String? confirmLabel;

  const _FoodNutritionDetailSheet({
    required this.item,
    required this.initialMealSlot,
    required this.userWeightKg,
    required this.onAddMeal,
    this.isFavorite = false,
    this.onToggleFavorite,
    this.confirmLabel,
  });

  @override
  State<_FoodNutritionDetailSheet> createState() =>
      _FoodNutritionDetailSheetState();
}

class _FoodNutritionDetailSheetState extends State<_FoodNutritionDetailSheet> {
  late String _mealSlot;
  late TextEditingController _amountCtrl;
  String _unit = 'gram'; // 'gram' | 'chén (~200g)' | 'tô/đĩa (~350g)' | 'miếng (~85g)' | 'phần'
  double _amountValue = 100;
  bool _showFullMicronutrients = false;
  late bool _fav;

  static const Map<String, double> _unitToGrams = {
    'gram': 1.0,
    'chén (~200g)': 200.0,
    'tô / đĩa (~350g)': 350.0,
    'miếng / khúc (~85g)': 85.0,
    'phần tiêu chuẩn': 0.0, // 0 => dung baseGrams
  };

  @override
  void initState() {
    super.initState();
    _mealSlot = widget.initialMealSlot;
    _fav = widget.isFavorite;
    _amountValue = widget.item.baseGrams.toDouble();
    _amountCtrl = TextEditingController(text: '${widget.item.baseGrams}');
    OfflineFoods.load().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  int get _effectiveGrams {
    final factor = _unitToGrams[_unit] ?? 1.0;
    if (factor <= 0) {
      return math.max(5, (_amountValue * widget.item.baseGrams).round());
    }
    return math.max(5, (_amountValue * factor).round());
  }

  double get _scaleRatio =>
      _effectiveGrams / math.max(widget.item.baseGrams, 1);

  String get _shortMealSlotHeader {
    final now = DateTime.now();
    final dm =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    final s = _mealSlot
        .replaceFirst('Bữa sáng', 'Sáng')
        .replaceFirst('Bữa trưa', 'Trưa')
        .replaceFirst('Bữa tối', 'Tối')
        .replaceFirst('Ăn phụ', 'Phụ');
    return '$s $dm';
  }

  int _exerciseMinutes(double met, double kcal) {
    if (kcal <= 0) return 0;
    final w = math.max(widget.userWeightKg, 45.0);
    // Kcal/phut = (MET * 3.5 * weightKg) / 200
    final kcalPerMin = (met * 3.5 * w) / 200.0;
    return math.max(1, (kcal / math.max(kcalPerMin, 1.0)).round());
  }

  void _showVisualPortionGuide() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        const guides = [
          ('🍚 1 chén (bát) cơm lưng', '~150g - 180g', 'Bằng 1 nắm tay người lớn'),
          ('🥩 1 miếng thịt / cá chuẩn', '~85g - 100g', 'Bằng 1 lòng bàn tay (không tính ngón)'),
          ('🥬 1 đĩa rau luộc / salad', '~100g - 120g', 'Bằng 2 bàn tay chụm lại'),
          ('🍜 1 tô phở / bún tiêu chuẩn', '~380g - 450g', 'Tô sứ cỡ vừa 18cm'),
          ('🥄 1 muỗng canh nước mắm / dầu', '~10ml - 15ml', 'Bằng 1 đốt ngón cái'),
        ];
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.straighten_rounded, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '📏 Ước tính khẩu phần trực quan kiểu Việt Nam',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Khẩu phần đang chọn (~$_effectiveGrams g): ${VietnamesePortionHelper.describe(_effectiveGrams)}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 12),
              ...guides.map(
                (g) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.$1,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                                color: AppColors.accent,
                              ),
                            ),
                            Text(
                              g.$3,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          g.$2,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                            color: AppColors.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ratio = _scaleRatio;
    final cal = widget.item.calories * ratio;
    final pro = widget.item.proteinG * ratio;
    final fat = widget.item.fatG * ratio;
    final carb = widget.item.carbsG * ratio;
    final fiber = widget.item.fiberG * ratio;
    final sodium = widget.item.sodiumMg * ratio;
    final sugar = widget.item.sugarG * ratio;
    final purine = widget.item.purineMg * ratio;
    final gl = ((carb * widget.item.glycemicIndex) / 100.0).round();

    final carbCal = math.max(0.0, carb * 4.0);
    final proCal = math.max(0.0, pro * 4.0);
    final fatCal = math.max(0.0, fat * 9.0);
    final totalMacroCal = math.max(carbCal + proCal + fatCal, 1.0);
    final carbPct = ((carbCal / totalMacroCal) * 100).round();
    final proPct = ((proCal / totalMacroCal) * 100).round();
    final fatPct = math.max(0, 100 - carbPct - proPct);

    // 5 mon tieu hao Kcal (Đi bộ MET 3.5, Chạy bộ MET 9.5, Nhảy dây MET 11.8, Bơi lội MET 6.0, Đạp xe MET 7.8)
    final walkMin = _exerciseMinutes(3.5, cal);
    final runMin = _exerciseMinutes(9.5, cal);
    final ropeMin = _exerciseMinutes(11.8, cal);
    final swimMin = _exerciseMinutes(6.0, cal);
    final bikeMin = _exerciseMinutes(7.8, cal);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.92,
      minChildSize: 0.65,
      maxChildSize: 0.96,
      builder: (ctx, scrollCtrl) {
        return Column(
          children: [
            // Thanh tieu de: < | Trưa 30/11 ▼ | ❤️
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                  ),
                  const Spacer(),
                  PopupMenuButton<String>(
                    onSelected: (v) => setState(() => _mealSlot = v),
                    itemBuilder: (_) => MealSlot.all
                        .map(
                          (slot) => PopupMenuItem<String>(
                            value: slot,
                            child: Text(
                              slot,
                              style: TextStyle(
                                fontWeight: slot == _mealSlot
                                    ? FontWeight.w900
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _shortMealSlotHeader,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.arrow_drop_down_rounded,
                            color: Color(0xFF34D399),
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Yêu thích',
                    onPressed: () {
                      setState(() => _fav = !_fav);
                      widget.onToggleFavorite?.call();
                    },
                    icon: Icon(
                      _fav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _fav
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                children: [
                  // Header mon an + tich xanh + nguon NIN/USDA
                  Row(
                    children: [
                      Builder(
                        builder: (photoCtx) {
                          final rawBytes = widget.item.imageBytes;
                          if (rawBytes != null && rawBytes.isNotEmpty) {
                            return GestureDetector(
                              onTap: () {
                                showDialog<void>(
                                  context: photoCtx,
                                  builder: (dCtx) => Dialog(
                                    backgroundColor: Colors.transparent,
                                    insetPadding: const EdgeInsets.all(20),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: Image.memory(
                                        rawBytes,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(alpha: 0.35),
                                    width: 1.4,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(14.5),
                                  child: Image.memory(
                                    rawBytes,
                                    width: 58,
                                    height: 58,
                                    fit: BoxFit.cover,
                                    gaplessPlayback: true,
                                  ),
                                ),
                              ),
                            );
                          }
                          if (widget.item.assetPath != null) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset(
                                widget.item.assetPath!,
                                width: 58,
                                height: 58,
                                fit: BoxFit.cover,
                              ),
                            );
                          }
                          final resolvedClassId =
                              widget.item.classId ??
                              OfflineFoods.matchClassIdSync(widget.item.title);
                          if (resolvedClassId != null) {
                            return FoodThumb(classId: resolvedClassId, size: 58);
                          }
                          final ingAsset = IngredientPhotoResolver.assetForName(
                            widget.item.title,
                          );
                          if (ingAsset != null) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Image.asset(
                                ingAsset,
                                width: 58,
                                height: 58,
                                fit: BoxFit.cover,
                              ),
                            );
                          }
                          return Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: const Icon(
                              Icons.restaurant_rounded,
                              color: AppColors.primaryDark,
                              size: 26,
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.item.title,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                const Icon(
                                  Icons.verified_rounded,
                                  color: Color(0xFF3B82F6),
                                  size: 18,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  size: 13,
                                  color: Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    widget.item.sourceNote,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Color(0xFF64748B),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // THE 1: GIA TRI DINH DUONG + XEM THONG TIN DAY DU ↓
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Giá trị dinh dưỡng',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w900,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            SizedBox(
                              width: 104,
                              height: 104,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CustomPaint(
                                    size: const Size(104, 104),
                                    painter: _DetailDonutPainter(
                                      carbRatio: carbCal / totalMacroCal,
                                      proteinRatio: proCal / totalMacroCal,
                                      fatRatio: fatCal / totalMacroCal,
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        '${cal.round()}',
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 22,
                                          fontWeight: FontWeight.w900,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                      const Text(
                                        'Kcal',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                children: [
                                  _detailMacroLine(
                                    const Color(0xFF10B981),
                                    'Carbs:',
                                    '${carb.toStringAsFixed(2)}g',
                                    '$carbPct%',
                                  ),
                                  const SizedBox(height: 10),
                                  _detailMacroLine(
                                    const Color(0xFFEF4444),
                                    'Chất đạm:',
                                    '${pro.toStringAsFixed(2)}g',
                                    '$proPct%',
                                  ),
                                  const SizedBox(height: 10),
                                  _detailMacroLine(
                                    const Color(0xFFF59E0B),
                                    'Chất béo:',
                                    '${fat.toStringAsFixed(2)}g',
                                    '$fatPct%',
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Center(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(
                              () => _showFullMicronutrients =
                                  !_showFullMicronutrients,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _showFullMicronutrients
                                        ? 'Thu gọn thông tin dinh dưỡng ↑'
                                        : 'Xem thông tin dinh dưỡng đầy đủ ↓',
                                    style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (_showFullMicronutrients) ...[
                          const Divider(height: 18),
                          _microRow('Chất xơ (Fiber)', '${fiber.toStringAsFixed(1)} g', 'Khuyến nghị 25-30g/ngày'),
                          _microRow('Đường tổng (Sugars)', '${sugar.toStringAsFixed(1)} g', sugar > 15 ? 'Cần lưu ý nếu tiểu đường' : 'Mức an toàn'),
                          _microRow('Natri (Muối khoáng)', '${sodium.round()} mg', sodium > 600 ? 'Đậm vị (Huyết áp cần lưu ý)' : 'Vừa phải'),
                          _microRow('Nhân Purine (Gout)', '~${purine.round()} mg', purine > 120 ? 'Trung bình - Cao' : 'Thấp (<100mg)'),
                          _microRow('Chỉ số Đường huyết (GI / GL)', 'GI ${widget.item.glycemicIndex} · GL $gl', gl <= 12 ? 'GL Thấp (Ổn định)' : 'GL Trung bình'),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // THE 2: LAM THE NAO DE TIEU HAO X KCAL? (5 MON VAN DONG - ANH 1)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Làm thế nào để tiêu hao ${cal.round()} Kcal?',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _burnSportItem(
                              Icons.directions_walk_rounded,
                              'Đi bộ',
                              '$walkMin phút',
                            ),
                            _burnSportItem(
                              Icons.directions_run_rounded,
                              'Chạy bộ',
                              '$runMin phút',
                            ),
                            _burnSportItem(
                              Icons.sports_gymnastics_rounded,
                              'Nhảy dây',
                              '$ropeMin phút',
                            ),
                            _burnSportItem(
                              Icons.pool_rounded,
                              'Bơi lội',
                              '$swimMin phút',
                            ),
                            _burnSportItem(
                              Icons.directions_bike_rounded,
                              'Đạp xe',
                              '$bikeMin phút',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // THE 3: NGUYEN LIEU CHI TIET (ANH 4 & 5)
                  if (widget.item.ingredients.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.item.category == 'menu'
                                ? 'Thành phần trong Thực đơn (${widget.item.ingredients.length})'
                                : 'Nguyên liệu (${widget.item.ingredients.length})',
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...widget.item.ingredients.map((ing) {
                            final baseIngKcal =
                                ((ing['kcal'] as num?)?.toDouble() ?? 10.0);
                            final scaledIngKcal = (baseIngKcal * ratio).round();
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${ing['name']}, ${ing['amount']}',
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$scaledIngKcal kcal',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.accent,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],

                  // THE 4: HUONG DAN CHE BIEN B1..B4 (ANH 6)
                  if (widget.item.steps.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Hướng dẫn chế biến & thưởng thức',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: AppColors.accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          ...widget.item.steps.map(
                            (st) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                st,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  height: 1.45,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // DAY CO DINH: KICH THUOC KHAU PHAN (SO LUONG | DON VI ▼) + 📏 UOC TINH + THEM VAO BUA
            Container(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(context).viewInsets.bottom + 18,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                border: const Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Kích thước khẩu phần',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFFCBD5E1),
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amountCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: AppColors.accent,
                            ),
                            onChanged: (v) {
                              final parsed = double.tryParse(
                                v.replaceAll(',', '.'),
                              );
                              if (parsed != null && parsed > 0) {
                                setState(() => _amountValue = parsed);
                              }
                            },
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: const Color(0xFFCBD5E1),
                        ),
                        const SizedBox(width: 12),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _unit,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                              color: AppColors.primaryDark,
                            ),
                            items: _unitToGrams.keys
                                .map(
                                  (u) => DropdownMenuItem<String>(
                                    value: u,
                                    child: Text(u),
                                  ),
                                )
                                .toList(),
                            onChanged: (newUnit) {
                              if (newUnit == null) return;
                              setState(() {
                                _unit = newUnit;
                                if (newUnit == 'gram') {
                                  _amountValue = widget.item.baseGrams
                                      .toDouble();
                                  _amountCtrl.text = '${widget.item.baseGrams}';
                                } else {
                                  _amountValue = 1.0;
                                  _amountCtrl.text = '1';
                                }
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _showVisualPortionGuide,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.straighten_rounded,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Ước tính (~$_effectiveGrams g · ${VietnamesePortionHelper.describe(_effectiveGrams)})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: Color(0xFF64748B),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () async {
                        final comps = widget.item.ingredients
                            .map(
                              (ing) => {
                                'name': '${ing['name']} (${ing['amount']})',
                                'grams':
                                    (_effectiveGrams /
                                            math.max(
                                              widget.item.ingredients.length,
                                              1,
                                            ))
                                        .round(),
                                'calories':
                                    (((ing['kcal'] as num?)?.toDouble() ?? 10) *
                                            ratio)
                                        .round(),
                                'protein_g': double.parse(
                                  (pro /
                                          math.max(
                                            widget.item.ingredients.length,
                                            1,
                                          ))
                                      .toStringAsFixed(1),
                                ),
                                'fat_g': double.parse(
                                  (fat /
                                          math.max(
                                            widget.item.ingredients.length,
                                            1,
                                          ))
                                      .toStringAsFixed(1),
                                ),
                                'carbs_g': double.parse(
                                  (carb /
                                          math.max(
                                            widget.item.ingredients.length,
                                            1,
                                          ))
                                      .toStringAsFixed(1),
                                ),
                              },
                            )
                            .toList();

                        await widget.onAddMeal(
                          MealEntry(
                            name: widget.item.title,
                            mealType: _mealSlot,
                            time: DateTime.now(),
                            portionG: _effectiveGrams,
                            calories: double.parse(cal.toStringAsFixed(1)),
                            proteinG: double.parse(pro.toStringAsFixed(1)),
                            fatG: double.parse(fat.toStringAsFixed(1)),
                            carbsG: double.parse(carb.toStringAsFixed(1)),
                            components: comps,
                          ),
                        );
                        if (context.mounted) {
                          Navigator.pop(context);
                        }
                      },
                      child: Text(
                        widget.confirmLabel != null &&
                                widget.confirmLabel!.trim().isNotEmpty
                            ? '${widget.confirmLabel} (${cal.round()} kcal)'
                            : 'Thêm vào ${_mealSlot.toLowerCase()} (${cal.round()} kcal)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _detailMacroLine(
    Color color,
    String label,
    String grams,
    String pct,
  ) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3.5),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 13,
            color: AppColors.accent,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          grams,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: Color(0xFF64748B),
          ),
        ),
        const Spacer(),
        Text(
          pct,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 13,
            color: AppColors.accent,
          ),
        ),
      ],
    );
  }

  Widget _microRow(String name, String value, String note) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.accent,
                  ),
                ),
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: AppColors.primaryDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _burnSportItem(IconData icon, String sport, String minutes) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFF86EFAC)),
          ),
          child: Icon(icon, color: AppColors.primaryDark, size: 24),
        ),
        const SizedBox(height: 6),
        Text(
          sport,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
        Text(
          minutes,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: AppColors.primaryDark,
          ),
        ),
      ],
    );
  }
}

class _DetailDonutPainter extends CustomPainter {
  final double carbRatio;
  final double proteinRatio;
  final double fatRatio;

  _DetailDonutPainter({
    required this.carbRatio,
    required this.proteinRatio,
    required this.fatRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 12) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const strokeW = 10.5;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = const Color(0xFFE2E8F0)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );

    final segs = [
      (carbRatio, const Color(0xFF10B981)),
      (proteinRatio, const Color(0xFFEF4444)),
      (fatRatio, const Color(0xFFF59E0B)),
    ];
    double start = -math.pi / 2;
    for (final s in segs) {
      final sweep = (s.$1 * 2 * math.pi).clamp(0.0, 2 * math.pi);
      if (sweep <= 0.01) continue;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = s.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeW,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DetailDonutPainter old) =>
      old.carbRatio != carbRatio ||
      old.proteinRatio != proteinRatio ||
      old.fatRatio != fatRatio;
}

// ============================================================
// TRUNG TAM KHAM PHA: THUC PHAM · CONG THUC · THUC DON · TAO MOI (ANH 2, 3, 8..11)
// ============================================================

class FoodExplorerHubScreen extends StatefulWidget {
  final String initialCategory; // 'food' | 'recipe' | 'menu' | 'create'
  final String initialMealSlot;
  final double userWeightKg;
  final Future<void> Function(MealEntry) onAddMeal;

  const FoodExplorerHubScreen({
    super.key,
    this.initialCategory = 'food',
    required this.initialMealSlot,
    this.userWeightKg = 65.0,
    required this.onAddMeal,
  });

  static Future<void> open(
    BuildContext context, {
    String initialCategory = 'food',
    String? initialMealSlot,
    double userWeightKg = 65.0,
    required Future<void> Function(MealEntry) onAddMeal,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FoodExplorerHubScreen(
          initialCategory: initialCategory,
          initialMealSlot: initialMealSlot ?? MealSlot.forTime(DateTime.now()),
          userWeightKg: userWeightKg,
          onAddMeal: onAddMeal,
        ),
      ),
    );
  }

  @override
  State<FoodExplorerHubScreen> createState() => _FoodExplorerHubScreenState();
}

class _FoodExplorerHubScreenState extends State<FoodExplorerHubScreen> {
  late String _category; // 'food' | 'recipe' | 'menu' | 'create'
  late String _mealSlot;
  String _query = '';
  int _subTab = 0; // 0: Gần đây / Tất cả, 1: Yêu thích, 2: Của tôi
  String _nutrientFilter = 'all'; // 'all' | 'protein' | 'low_carb' | 'low_fat' | 'fiber' | 'low_gl'

  List<ExplorerFoodItem> _offlineFoods = [];
  final Set<String> _favoriteIds = {'rc_ca_basa_kho', 'mn_bo_ham_com_rau_ep'};
  final List<ExplorerFoodItem> _customItems = [];
  final List<ExplorerFoodItem> _trayCart = []; // Khay gom mon (🍽️ X o goc phai)

  @override
  void initState() {
    super.initState();
    _category = widget.initialCategory;
    _mealSlot = widget.initialMealSlot;
    _loadOfflineFoods();
  }

  Future<void> _loadOfflineFoods() async {
    final list = await OfflineFoods.load();
    if (!mounted) return;
    setState(() {
      _offlineFoods = list
          .map(
            (f) => ExplorerFoodItem(
              id: 'food_${f.classId}',
              title: f.nameVi,
              category: 'food',
              classId: f.classId,
              baseGrams: f.portionG,
              calories: f.calories,
              proteinG: f.proteinG,
              fatG: f.fatG,
              carbsG: f.carbsG,
              fiberG: f.classId >= 1000 ? 3.8 : 2.1,
            ),
          )
          .toList();
    });
  }

  String get _shortMealSlotHeader {
    final now = DateTime.now();
    final dm =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    final s = _mealSlot
        .replaceFirst('Bữa sáng', 'Sáng')
        .replaceFirst('Bữa trưa', 'Trưa')
        .replaceFirst('Bữa tối', 'Tối')
        .replaceFirst('Ăn phụ', 'Phụ');
    return '$s $dm';
  }

  List<ExplorerFoodItem> get _filteredItems {
    List<ExplorerFoodItem> source;
    if (_category == 'recipe') {
      source = [
        ...kBuiltInVietnameseRecipes,
        ..._customItems.where((x) => x.category == 'recipe'),
      ];
    } else if (_category == 'menu') {
      source = [
        ...kBuiltInVietnameseMenuCombos,
        ..._customItems.where((x) => x.category == 'menu'),
      ];
    } else {
      source = [
        ..._offlineFoods,
        ..._customItems.where((x) => x.category == 'food'),
      ];
    }

    if (_subTab == 1) {
      source = source.where((x) => _favoriteIds.contains(x.id)).toList();
    } else if (_subTab == 2) {
      source = source.where((x) => x.isCustom).toList();
    }

    if (_query.trim().isNotEmpty) {
      final q = _query.trim().toLowerCase();
      source = source
          .where((x) => x.title.toLowerCase().contains(q))
          .toList();
    }

    switch (_nutrientFilter) {
      case 'protein':
        source = source.where((x) => x.isHighProtein).toList();
        break;
      case 'low_carb':
        source = source.where((x) => x.isLowCarb).toList();
        break;
      case 'low_fat':
        source = source.where((x) => x.isLowFat).toList();
        break;
      case 'fiber':
        source = source.where((x) => x.isHighFiber).toList();
        break;
      case 'low_gl':
        source = source.where((x) => x.isLowGL).toList();
        break;
    }
    return source;
  }

  Future<void> _showCreateCustomDialog(String type) async {
    final titleCtrl = TextEditingController();
    final gramCtrl = TextEditingController(text: type == 'menu' ? '450' : '150');
    final calCtrl = TextEditingController(text: type == 'menu' ? '480' : '220');
    final proCtrl = TextEditingController(text: '18');
    final fatCtrl = TextEditingController(text: '8');
    final carbCtrl = TextEditingController(text: '32');
    final stepCtrl = TextEditingController();

    final label = type == 'recipe'
        ? 'Công thức nấu ăn'
        : (type == 'menu' ? 'Thực đơn Combo' : 'Thực phẩm mới');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '➕ Tạo mới $label',
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w900,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: InputDecoration(
                labelText: 'Tên $label',
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: gramCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Khối lượng (g)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: calCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Năng lượng (kcal)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: proCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Đạm (g)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: fatCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Béo (g)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: carbCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Carb (g)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (type != 'food') ...[
              const SizedBox(height: 8),
              TextField(
                controller: stepCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Ghi chú thành phần / Hướng dẫn nấu',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  final title = titleCtrl.text.trim();
                  if (title.isEmpty) return;
                  final created = ExplorerFoodItem(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    title: title,
                    category: type,
                    baseGrams: int.tryParse(gramCtrl.text.trim()) ?? 150,
                    calories: double.tryParse(calCtrl.text.trim()) ?? 220,
                    proteinG: double.tryParse(proCtrl.text.trim()) ?? 15,
                    fatG: double.tryParse(fatCtrl.text.trim()) ?? 8,
                    carbsG: double.tryParse(carbCtrl.text.trim()) ?? 25,
                    isCustom: true,
                    steps: stepCtrl.text.trim().isNotEmpty
                        ? ['B1: ${stepCtrl.text.trim()}']
                        : const [],
                  );
                  setState(() {
                    _customItems.insert(0, created);
                    _category = type;
                    _subTab = 2; // Chuyen sang tab Cua toi
                  });
                  Navigator.pop(ctx);
                },
                child: Text(
                  'Lưu vào mục Của tôi ($label)',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveEntireTray() async {
    if (_trayCart.isEmpty) return;
    for (final item in _trayCart) {
      await widget.onAddMeal(
        MealEntry(
          name: item.title,
          mealType: _mealSlot,
          time: DateTime.now(),
          portionG: item.baseGrams,
          calories: item.calories,
          proteinG: item.proteinG,
          fatG: item.fatG,
          carbsG: item.carbsG,
        ),
      );
    }
    if (!mounted) return;
    final count = _trayCart.length;
    setState(() => _trayCart.clear());
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.primaryDark,
        content: Text('🍽️ Đã lưu $count món trong khay vào $_mealSlot!'),
      ),
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;
    final trayKcal = _trayCart.fold<double>(0, (s, e) => s + e.calories);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        centerTitle: true,
        title: PopupMenuButton<String>(
          onSelected: (v) => setState(() => _mealSlot = v),
          itemBuilder: (_) => MealSlot.all
              .map(
                (slot) => PopupMenuItem<String>(
                  value: slot,
                  child: Text(
                    slot,
                    style: TextStyle(
                      fontWeight: slot == _mealSlot
                          ? FontWeight.w900
                          : FontWeight.w600,
                    ),
                  ),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _shortMealSlotHeader,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.arrow_drop_down_rounded,
                  color: Color(0xFF34D399),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
        actions: [
          // Khay gom mon an 🍽️ X o goc phai tren cung (nhu Anh 8..11)
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: InkWell(
              onTap: _trayCart.isEmpty ? null : _saveEntireTray,
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _trayCart.isNotEmpty
                          ? const Color(0xFFFFF7ED)
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _trayCart.isNotEmpty
                            ? const Color(0xFFFB923C)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Icon(
                      Icons.room_service_rounded,
                      color: _trayCart.isNotEmpty
                          ? const Color(0xFFEA580C)
                          : const Color(0xFF64748B),
                      size: 22,
                    ),
                  ),
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: _trayCart.isNotEmpty
                            ? AppColors.primary
                            : const Color(0xFF94A3B8),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${_trayCart.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _trayCart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0F172A),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '🍽️ Khay đã chọn: ${_trayCart.length} món',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            'Tổng cộng: ${trayKcal.round()} kcal · Bấm để lưu vào $_mealSlot',
                            style: const TextStyle(
                              color: Color(0xFF6EE7B7),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _saveEntireTray,
                      child: const Text(
                        'Lưu cả khay',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Column(
            children: [
              // 4 O DANH MUC VUONG LON TREN DAU (Thực phẩm · Công thức · Thực đơn · Tạo mới)
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _buildTopCategorySquare(
                          keyId: 'food',
                          label: 'Thực phẩm',
                          icon: Icons.ramen_dining_rounded,
                          bg: const Color(0xFFFCE7F3),
                          fg: const Color(0xFFDB2777),
                        ),
                        const SizedBox(width: 10),
                        _buildTopCategorySquare(
                          keyId: 'recipe',
                          label: 'Công thức',
                          icon: Icons.menu_book_rounded,
                          bg: const Color(0xFFFFEDD5),
                          fg: const Color(0xFFEA580C),
                        ),
                        const SizedBox(width: 10),
                        _buildTopCategorySquare(
                          keyId: 'menu',
                          label: 'Thực đơn',
                          icon: Icons.bento_rounded,
                          bg: const Color(0xFFFEF9C3),
                          fg: const Color(0xFFCA8A04),
                        ),
                        const SizedBox(width: 10),
                        _buildTopCategorySquare(
                          keyId: 'create',
                          label: 'Tạo mới',
                          icon: Icons.add_box_rounded,
                          bg: const Color(0xFFDCFCE7),
                          fg: const Color(0xFF16A34A),
                        ),
                      ],
                    ),
                    if (_category != 'create') ...[
                      const SizedBox(height: 12),
                      // Thanh tim kiem
                      TextField(
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          hintText: _category == 'recipe'
                              ? 'Tìm kiếm công thức (VD: Cá basa kho, Cơm gà...)'
                              : (_category == 'menu'
                                    ? 'Tìm kiếm thực đơn combo (VD: Bò kho, Gạo lứt...)'
                                    : 'Tìm kiếm thực phẩm (VD: Phở, Cơm tấm, Chuối...)'),
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF94A3B8),
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.primaryDark,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: const BorderSide(
                              color: Color(0xFFE2E8F0),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // 3 Tab: Gần đây | Yêu thích | Của tôi
                      Row(
                        children: [
                          _buildSubTabBtn(0, 'Gần đây (${items.length})'),
                          _buildSubTabBtn(1, '♡ Yêu thích (${_favoriteIds.length})'),
                          _buildSubTabBtn(2, '👤 Của tôi (${_customItems.length})'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Bo loc Dinh duong & Benh ly
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _buildFilterChip('all', 'Tất cả'),
                            _buildFilterChip('protein', '💪 Giàu đạm'),
                            _buildFilterChip('low_carb', '🌾 Ít carbs'),
                            _buildFilterChip('low_fat', '🥑 Ít béo'),
                            _buildFilterChip('fiber', '🥦 Giàu xơ'),
                            _buildFilterChip('low_gl', '🩸 GL Thấp (Tiểu đường)'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // NOI DUNG DANH SACH HOAC MAN TAO MOI (ANH 11)
              Expanded(
                child: _category == 'create'
                    ? _buildCreateNewSection()
                    : (items.isEmpty
                          ? _buildEmptyExplorerState()
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                              itemCount: items.length,
                              itemBuilder: (ctx, i) {
                                final item = items[i];
                                return _buildExplorerCard(item);
                              },
                            )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopCategorySquare({
    required String keyId,
    required String label,
    required IconData icon,
    required Color bg,
    required Color fg,
  }) {
    final selected = _category == keyId;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _category = keyId),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? bg : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? fg : const Color(0xFFE2E8F0),
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: fg, size: 24),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                  color: selected ? fg : AppColors.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubTabBtn(int idx, String title) {
    final active = _subTab == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _subTab = idx),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: active ? AppColors.primary : const Color(0xFFE2E8F0),
                width: active ? 2.4 : 1.0,
              ),
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: active ? FontWeight.w900 : FontWeight.w600,
              color: active ? AppColors.primaryDark : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String keyId, String label) {
    final active = _nutrientFilter == keyId;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => setState(() => _nutrientFilter = keyId),
        selectedColor: AppColors.primaryLight,
        backgroundColor: const Color(0xFFF8FAFC),
        labelStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: active ? FontWeight.w900 : FontWeight.w700,
          color: active ? AppColors.primaryDark : const Color(0xFF475569),
        ),
      ),
    );
  }

  Widget _buildExplorerCard(ExplorerFoodItem item) {
    final subCountText = item.ingredients.isNotEmpty
        ? (item.category == 'menu'
              ? '${item.ingredients.length} thành phần, '
              : '${item.ingredients.length} nguyên liệu, ')
        : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => showFoodNutritionDetailSheet(
          context,
          item: item,
          initialMealSlot: _mealSlot,
          userWeightKg: widget.userWeightKg,
          onAddMeal: widget.onAddMeal,
          isFavorite: _favoriteIds.contains(item.id),
          onToggleFavorite: () {
            setState(() {
              if (_favoriteIds.contains(item.id)) {
                _favoriteIds.remove(item.id);
              } else {
                _favoriteIds.add(item.id);
              }
            });
          },
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            children: [
              Builder(
                builder: (_) {
                  final resolvedId =
                      item.classId ?? OfflineFoods.matchClassIdSync(item.title);
                  if (resolvedId != null) {
                    return FoodThumb(classId: resolvedId, size: 52);
                  }
                  return IngredientThumb(name: item.title, size: 52);
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: Color(0xFF3B82F6),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: item.isHighProtein
                                ? const Color(0xFFEF4444)
                                : const Color(0xFFF59E0B),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '$subCountText${item.baseGrams}g, ${item.calories.round()} kcal',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () {
                  setState(() => _trayCart.add(item));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 1),
                      content: Text(
                        'Đã thêm "${item.title}" vào khay bữa ăn (🍽️ ${_trayCart.length})',
                      ),
                    ),
                  );
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF94A3B8),
                      width: 1.4,
                    ),
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 20,
                    color: AppColors.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreateNewSection() {
    Widget bigCreateCard({
      required IconData icon,
      required Color color,
      required Color bg,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFCBD5E1), width: 1.2),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(height: 10),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        bigCreateCard(
          icon: Icons.ramen_dining_rounded,
          color: const Color(0xFF16A34A),
          bg: const Color(0xFFDCFCE7),
          title: 'Tạo mới thực phẩm',
          subtitle: 'Tự thêm món ăn riêng của bạn hoặc dạy AI nhận diện bằng ảnh (CLIP)',
          onTap: () => _showCreateCustomDialog('food'),
        ),
        bigCreateCard(
          icon: Icons.menu_book_rounded,
          color: const Color(0xFFEA580C),
          bg: const Color(0xFFFFEDD5),
          title: 'Tạo mới công thức',
          subtitle: 'Thiết lập nguyên liệu sống, gia vị và các bước nấu B1..B4',
          onTap: () => _showCreateCustomDialog('recipe'),
        ),
        bigCreateCard(
          icon: Icons.bento_rounded,
          color: const Color(0xFFCA8A04),
          bg: const Color(0xFFFEF9C3),
          title: 'Tạo mới thực đơn',
          subtitle: 'Kết hợp nhiều món thành 1 Combo bữa ăn hoàn chỉnh',
          onTap: () => _showCreateCustomDialog('menu'),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => TeachFoodScreen.open(context),
                icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                label: const Text(
                  'Dạy AI bằng ảnh (CLIP)',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RecipeComposeScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.public_rounded, size: 16),
                label: const Text(
                  'Đăng Sổ tay Cộng đồng',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmptyExplorerState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.rocket_launch_rounded,
              size: 56,
              color: AppColors.primary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Chưa có món nào trong bộ lọc này',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => setState(() {
                _subTab = 0;
                _nutrientFilter = 'all';
                _query = '';
              }),
              child: const Text(
                'Khám phá ngay',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
