import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../auth_http.dart' as http;

import '../../core/app_colors.dart';
import '../../core/app_config.dart';
import '../../core/app_session.dart';
import '../../core/meal_breakdown.dart';
import '../../core/meal_slot.dart';
import '../../models/models.dart';
import '../../services/offline_service.dart'
    show OfflineFood, OfflineFoods, isNetworkError;
import '../../services/offline_warnings.dart';
import '../../services/on_device_detector.dart';
import '../../label_scanner.dart'
    show NutritionLabelScannerView, BarcodeScannerView, buildDiseaseBreakdown;
import '../../widgets/food_thumb.dart';
import '../../widgets/meal_slot_picker.dart';
import '../../widgets/offline_food_picker.dart';
import '../../widgets/pro_smart_sheets.dart';
import '../../widgets/food_3d_scanner_sheet.dart';
import '../community/teach_food_screen.dart';
import '../explore/food_explorer_hub.dart';
import '../feedback_dialog.dart';

// ============================================================
// SCAN
// ============================================================

class ScanScreen extends StatefulWidget {
  final Future<void> Function(MealEntry) onAddMeal;
  final double dailyGoal;
  final int initialScanMode;
  final String? initialMealSlot;

  // Bao cho FoodScanShell biet ket qua /detect moi nhat, de FloatingHelpButton
  // co ngu canh (mon an + dinh duong vua quet) khi nguoi dung mo chat AI.
  final ValueChanged<Map<String, dynamic>>? onScanResult;

  const ScanScreen({
    super.key,
    required this.onAddMeal,
    this.dailyGoal = 2000,
    this.initialScanMode = 0,
    this.initialMealSlot,
    this.onScanResult,
  });

  static Future<void> open(
    BuildContext context, {
    required Future<void> Function(MealEntry) onAddMeal,
    double dailyGoal = 2000,
    int initialScanMode = 0,
    String? initialMealSlot,
    ValueChanged<Map<String, dynamic>>? onScanResult,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: AppColors.background,
          body: ScanScreen(
            onAddMeal: onAddMeal,
            dailyGoal: dailyGoal,
            initialScanMode: initialScanMode,
            initialMealSlot: initialMealSlot,
            onScanResult: onScanResult,
          ),
        ),
      ),
    );
  }

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  int scanMode = 0; // 0: Mon an, 1: Nhan dinh duong, 2: Ma vach

  Future<void> _onAddFromScanner(
    String name,
    double calories,
    double protein,
    double fat,
    double carbs,
    int portionG, [
    Uint8List? imageBytes,
  ]) async {
    // Dong hop chon bua thi KHONG luu (truoc day tu luu vao 'Ăn phụ').
    final mealType = await pickMealSlot(context);
    if (mealType == null) {
      return;
    }

    await widget.onAddMeal(
      MealEntry(
        name: name,
        mealType: mealType,
        time: DateTime.now(),
        portionG: portionG,
        calories: calories,
        proteinG: protein,
        fatG: fat,
        carbsG: carbs,
        thumb: MealEntry.makeThumbnailBase64(imageBytes ?? selectedImageBytes),
      ),
    );
  }

  Widget _buildModeTab(int index, String title, IconData icon) {
    final selected = scanMode == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => scanMode = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? primary : const Color(0xFF7F8A85),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? primary : const Color(0xFF7F8A85),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSizeChip(String label, double factor) {
    final selected = (portionSizeFactor - factor).abs() < 0.05;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => portionSizeFactor = factor),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? primaryLight : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? primary : const Color(0xFFE2E8F0),
              width: selected ? 1.4 : 1.0,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? primaryDark : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModifierChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? primary : const Color(0xFFE2E8F0),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? primaryDark : const Color(0xFF475569),
          ),
        ),
      ),
    );
  }

  Uint8List? selectedImageBytes;

  ui.Image? decodedImage;

  List<Detection> detections = [];

  TotalNutrition? totalNutrition;

  final ImagePicker picker = ImagePicker();

  bool loading = false;

  bool forceOfflineMode = false;

  String? errorMessage;

  // Goi y mon (class id) do AI chay tren may khi mat mang.
  List<int> offlineSuggestions = [];
  // Do tin cay (0..1) tuong ung offlineSuggestions.
  List<double> offlineScores = [];

  // Ten mon an CHINH do Gemini Vision nhan dien tren toan bo tam anh (backend
  // tra ve trong field "main_dish"), khong gioi han trong 68 class YOLO da
  // train - vi du se ra dung "Bun thit nuong" thay vi phai chon class gan
  // giong nhat. Null neu backend chua ho tro hoac Gemini bi loi/het quota.
  String? geminiMainDish;

  // Danh sach nguyen lieu nhin thay trong anh, cung do Gemini Vision phan
  // tich - thay the cho viec dung ten box YOLO lam "thanh phan" (vi YOLO
  // hay tach 1 to/mam thanh nhieu "mon" rieng sai lech, xem comment backend).
  List<String> ingredients = [];

  // 'gemini' neu dinh duong tong lay tu uoc tinh cua Gemini (dang tin cay
  // hon vi hieu ca mon, khong bi gioi han 68 class), 'yolo' neu phai
  // fallback ve tong cong YOLO (Gemini loi/het quota).
  String nutritionSource = 'yolo';

  // So "phan an" nguoi dung chon khi them vao nhat ky - nhan voi dinh
  // duong goc (1 phan = dung nhu uoc tinh cho ca tam anh) de ra tong cuoi.
  int servings = 1;

  // Co to/dia: Nho (0.7x), Vua (1.0x), Lon/Dac biet (1.3x).
  double portionSizeFactor = 1.0;

  // Tuy chinh thuc te cua nguoi Viet: It com/bun, Bo nuoc beo/mo, Them thit/dam.
  bool modLessCarb = false;
  bool modLessFat = false;
  bool modExtraProtein = false;

  // Khoi luong tong uoc tinh (gram) cua phan an trong anh.
  int estimatedWeightG = 0;

  // Canh bao di ung / benh ly tra ve tu backend (level: red | orange).
  List<Map<String, String>> warnings = [];

  // Phan tich 6 nhom benh ly lam sang tra ve tu /detect.
  List<dynamic> diseaseBreakdown = [];

  // Ket qua khop mon cong dong da day qua vector CLIP 512 chieu (neu co).
  Map<String, dynamic>? communityMatch;

  // Du lieu ban do the tich & chieu sau 3D (Depth Mesh & Voxel Breakdown).
  Map<String, dynamic>? volume3DData;

  // Cac thanh phan nguoi dung bo tich / vuot xoa (khong an hoac khong co tren dia).
  final Set<String> excludedIngredients = {};

  // Danh sach thanh phan chi tiet tu backend (name, subtitle, grams, calories, protein_g, fat_g, carbs_g, fiber_g).
  List<Map<String, dynamic>> serverIngredientItems = [];

  // Ghi de cua nguoi dung khi bam nut ⇆ tren tung thanh phan (doi ten hoac chinh so gram).
  final Map<String, Map<String, dynamic>> customIngredientOverrides = {};

  // Cac thanh phan phu nguoi dung bam nut "+ Them thanh phan" bo sung vao dia an.
  final List<Map<String, dynamic>> extraIngredientItems = [];

  // Khung bua an chon san ngay tren thanh tieu de (VD: "Bữa tối · 30/11 ▼") de luu 1 cham.
  String selectedMealSlot = MealSlot.forTime(DateTime.now());

  // He so dieu chinh khau phan cho tung mon YOLO nhan dien tren mam com.
  List<double> detectionScales = [];

  bool get hasScanResult =>
      detections.isNotEmpty ||
      (geminiMainDish != null && geminiMainDish!.isNotEmpty) ||
      communityMatch != null ||
      (totalNutrition != null && totalNutrition!.calories > 0);

  @override
  void initState() {
    super.initState();
    scanMode = widget.initialScanMode.clamp(0, 2);
    if (widget.initialMealSlot != null && widget.initialMealSlot!.isNotEmpty) {
      selectedMealSlot = widget.initialMealSlot!;
    }
    OfflineHealth.sync(AppConfig.baseUrl, AppSession.currentUserKey);
    OfflineFoods.loadAllSearchable().then((_) {
      if (mounted) setState(() {});
    });
    _loadOfflineModePref();
  }

  Future<void> _loadOfflineModePref() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool('offline_scan_mode_v1') ?? false;
      if (mounted && saved != forceOfflineMode) {
        setState(() => forceOfflineMode = saved);
      }
    } catch (_) {}
  }

  Future<void> _toggleOfflineMode(bool v) async {
    setState(() => forceOfflineMode = v);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('offline_scan_mode_v1', v);
    } catch (_) {}
  }

  // Mo man hinh ket qua offline (AI tren may + canh bao tu ho so luu san).
  Future<void> _openOfflinePicker() async {
    final meal = await showOfflineFoodPicker(
      context,
      suggestedIds: offlineSuggestions,
      suggestedScores: offlineScores,
    );
    if (meal != null) {
      await widget.onAddMeal(meal);
    }
  }

  /// Mo man hinh chi tiet dinh duong cua 1 thanh phan (giong ung dung tham
  /// khao): donut macro, tieu hao bang the thao, o nhap khau phan + don vi.
  /// Bam nut o day = cap nhat so gram cua thanh phan do trong dia an.
  Future<void> _openIngredientDetail(Map<String, dynamic> comp) async {
    final key = '${comp['key'] ?? comp['name']}';
    final g = math.max(1, ((comp['grams'] as num?)?.toDouble() ?? 100).round());
    final per = 100.0 / g;
    double perHundred(String k) =>
        (((comp[k] as num?)?.toDouble() ?? 0) * per);
    final compName = '${comp['name']}';
    final isWholeDish =
        compName.trim().toLowerCase() == mainDishDisplayName.trim().toLowerCase();
    final compAsset = IngredientPhotoResolver.assetForName(compName);
    final matchedId = isWholeDish
        ? OfflineFoods.matchClassIdSync(mainDishDisplayName)
        : OfflineFoods.matchClassIdSync(compName);
    final item = ExplorerFoodItem(
      id: 'scan_$key',
      title: compName,
      category: 'food',
      classId: matchedId,
      assetPath: compAsset,
      imageBytes: isWholeDish ? selectedImageBytes : null,
      baseGrams: 100,
      calories: perHundred('calories'),
      proteinG: perHundred('protein_g'),
      fatG: perHundred('fat_g'),
      carbsG: perHundred('carbs_g'),
    );
    await showFoodNutritionDetailSheet(
      context,
      item: item,
      initialMealSlot: selectedMealSlot,
      userWeightKg: 65,
      confirmLabel: 'Cập nhật thành phần',
      onAddMeal: (entry) async {
        if (!mounted) return;
        setState(() {
          customIngredientOverrides[key] = {
            'name': '${comp['name']}',
            'subtitle': '${comp['subtitle'] ?? ''}',
            'grams': entry.portionG,
            'calories': entry.calories.round(),
            'protein_g': entry.proteinG,
            'fat_g': entry.fatG,
            'carbs_g': entry.carbsG,
          };
        });
      },
    );
  }

  Widget _warningTile(Map<String, String> w) {
    final red = w['level'] == 'red';
    final color = red ? const Color(0xFFD32F2F) : const Color(0xFFB8860B);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            red ? Icons.dangerous_rounded : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              w['message'] ?? '',
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  // Gom canh bao: muc "Can tranh" (red - di ung/nguy co cao) luon hien day du;
  // muc "Luu y" (orange) chi hien khi chua co bang 6 nhom benh ly chi tiet
  // (diseaseBreakdown) de khong bi lap 2 hop canh bao tren cung 1 man hinh.
  Widget buildWarnings() {
    final reds = warnings.where((w) => w['level'] == 'red').toList();
    final oranges = diseaseBreakdown.isNotEmpty
        ? const <Map<String, String>>[]
        : warnings.where((w) => w['level'] != 'red').toList();
    if (reds.isEmpty && oranges.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      children: [
        ...reds.map(_warningTile),
        if (oranges.length == 1) _warningTile(oranges.first),
        if (oranges.length > 1)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFB8860B).withValues(alpha: 0.08),
              border: Border.all(color: const Color(0xFFB8860B)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                leading: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFB8860B),
                ),
                title: Text(
                  'Cần lưu ý (${oranges.length})',
                  style: const TextStyle(
                    color: Color(0xFFB8860B),
                    fontWeight: FontWeight.w800,
                  ),
                ),
                childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                children: oranges.map(_warningTile).toList(),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> pickImage(ImageSource source) async {
    final image = await picker.pickImage(source: source, imageQuality: 90);

    if (image == null) {
      return;
    }

    final bytes = await image.readAsBytes();

    final codec = await ui.instantiateImageCodec(bytes);

    final frame = await codec.getNextFrame();

    setState(() {
      selectedImageBytes = bytes;

      decodedImage = frame.image;

      detections = [];

      totalNutrition = null;

      errorMessage = null;

      geminiMainDish = null;

      ingredients = [];

      nutritionSource = 'yolo';

      servings = 1;
      portionSizeFactor = 1.0;
      modLessCarb = false;
      modLessFat = false;
      modExtraProtein = false;

      warnings = [];

      diseaseBreakdown = [];
      communityMatch = null;
      volume3DData = null;
      excludedIngredients.clear();
      serverIngredientItems = [];
      customIngredientOverrides.clear();
      extraIngredientItems.clear();
    });
  }

  Future<bool> _runOnDeviceOfflineDetect() async {
    final imgBytes = selectedImageBytes;
    if (imgBytes == null || !OnDeviceDetector.isSupported) return false;

    try {
      final foods = await OfflineFoods.load();
      final foodById = <int, OfflineFood>{for (final f in foods) f.classId: f};
      final local = await OnDeviceDetector.detect(imgBytes);
      if (local.isEmpty) {
        if (mounted) {
          setState(() {
            offlineSuggestions = [];
            offlineScores = [];
          });
        }
        return false;
      }

      final imgW = (decodedImage?.width ?? 640).toDouble();
      final imgH = (decodedImage?.height ?? 640).toDouble();
      final builtDetections = <Detection>[];
      final suggIds = <int>[];
      final suggScores = <double>[];
      final matchedFoods = <OfflineFood>[];

      double sumCal = 0;
      double sumPro = 0;
      double sumFat = 0;
      double sumCarb = 0;
      int sumGrams = 0;

      for (final od in local) {
        final f = foodById[od.classId];
        if (f == null) continue;
        if (!suggIds.contains(f.classId)) {
          suggIds.add(f.classId);
          suggScores.add(od.score);
        }
        matchedFoods.add(f);
        sumCal += f.calories;
        sumPro += f.proteinG;
        sumFat += f.fatG;
        sumCarb += f.carbsG;
        sumGrams += f.portionG;

        builtDetections.add(
          Detection(
            classId: f.classId,
            nameVi: f.nameVi,
            nameEn: '',
            category: f.classId >= 1000 ? 'fruit' : 'food',
            confidence: od.score,
            portionG: f.portionG,
            nutrition: Nutrition(
              calories: f.calories,
              proteinG: f.proteinG,
              fatG: f.fatG,
              carbsG: f.carbsG,
            ),
            box: Rect.fromLTRB(
              od.x1 * imgW,
              od.y1 * imgH,
              od.x2 * imgW,
              od.y2 * imgH,
            ),
          ),
        );
      }

      if (builtDetections.isEmpty) return false;

      final profile = await OfflineHealth.load() ?? const <String, List<String>>{};
      final seenWarn = <String>{};
      final builtWarnings = <Map<String, String>>[];
      for (final f in matchedFoods) {
        for (final w in OfflineHealth.check(profile, f, 1.0)) {
          if (seenWarn.add(w.message)) {
            builtWarnings.add({'level': w.level, 'message': w.message});
          }
        }
      }

      if (!mounted) return false;
      setState(() {
        detections = builtDetections;
        detectionScales = List<double>.filled(builtDetections.length, 1.0);
        totalNutrition = TotalNutrition(
          calories: double.parse(sumCal.toStringAsFixed(1)),
          proteinG: double.parse(sumPro.toStringAsFixed(1)),
          fatG: double.parse(sumFat.toStringAsFixed(1)),
          carbsG: double.parse(sumCarb.toStringAsFixed(1)),
        );
        estimatedWeightG = sumGrams;
        warnings = builtWarnings;
        nutritionSource = 'offline_ai';
        offlineSuggestions = suggIds.take(3).toList();
        offlineScores = suggScores.take(3).toList();
        errorMessage = null;
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> detect() async {
    if (selectedImageBytes == null) {
      return;
    }

    setState(() {
      loading = true;

      detections = [];

      errorMessage = null;

      geminiMainDish = null;

      ingredients = [];

      nutritionSource = 'yolo';

      servings = 1;
      portionSizeFactor = 1.0;
      modLessCarb = false;
      modLessFat = false;
      modExtraProtein = false;

      warnings = [];

      diseaseBreakdown = [];
      communityMatch = null;
      excludedIngredients.clear();
      serverIngredientItems = [];
      customIngredientOverrides.clear();
      extraIngredientItems.clear();
      selectedMealSlot = MealSlot.forTime(DateTime.now());
    });

    try {
      if (forceOfflineMode) {
        final ok = await _runOnDeviceOfflineDetect();
        if (!ok && mounted) {
          setState(() {
            errorMessage =
                'AI trên máy chưa chắc chắn món này (nằm ngoài 88 món cơ bản) — bạn chọn nhanh từ kho 150+ món lưu trên máy nhé.';
          });
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openOfflinePicker();
          });
        }
        return;
      }

      final request = http.MultipartRequest(
        'POST',

        Uri.parse('${AppConfig.baseUrl}/detect'),
      );

      request.fields['user_key'] = AppSession.currentUserKey;

      request.files.add(
        http.MultipartFile.fromBytes(
          'image',

          selectedImageBytes!,

          filename: 'photo.jpg',
        ),
      );

      // Server cho Gemini toi 18s + YOLO/3D (~2-4s) + upload anh camera:
      // cho toi da 28s de tranh cat nham khi mang hoi cham, het han moi fallback offline.
      final streamed = await request.send().timeout(const Duration(seconds: 28));

      final response = await http.Response.fromStream(streamed);

      if (response.statusCode != 200) {
        throw Exception('Server ${response.statusCode}');
      }

      final data = jsonDecode(response.body);

      final List<dynamic> raw = data['detections'];

      final rawMainDish = data['main_dish'];

      final rawIngredients = data['ingredients'];

      setState(() {
        detections = raw.map((item) => Detection.fromJson(item)).toList();
        detectionScales = List<double>.filled(detections.length, 1.0);

        totalNutrition = TotalNutrition.fromJson(data['total_nutrition']);

        geminiMainDish =
            (rawMainDish is String && rawMainDish.trim().isNotEmpty)
            ? rawMainDish.trim()
            : null;

        ingredients = rawIngredients is List
            ? rawIngredients.map((e) => e.toString()).toList()
            : [];

        final rawItemized = data['ingredient_items'];
        serverIngredientItems = rawItemized is List
            ? rawItemized
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .toList()
            : [];

        nutritionSource = (data['nutrition_source'] as String?) ?? 'yolo';

        final rawWarnings = data['warnings'];
        final rawBreakdown = data['disease_breakdown'];

        estimatedWeightG = (data['estimated_weight_g'] as num?)?.round() ?? 0;

        warnings = rawWarnings is List
            ? rawWarnings
                  .map<Map<String, String>>(
                    (e) => {
                      'level': e['level'].toString(),
                      'message': e['message'].toString(),
                    },
                  )
                  .toList()
            : [];

        diseaseBreakdown = rawBreakdown is List ? rawBreakdown : [];
        final rawComm = data['community_match'];
        communityMatch = rawComm is Map
            ? Map<String, dynamic>.from(rawComm)
            : null;
        final rawVol3D = data['volume_3d'];
        volume3DData = rawVol3D is Map
            ? Map<String, dynamic>.from(rawVol3D)
            : null;
      });

      // Gui ket qua scan nay cho FoodScanShell de lam ngu canh cho chat AI.
      widget.onScanResult?.call(data);
      OfflineHealth.sync(AppConfig.baseUrl, AppSession.currentUserKey);
    } catch (e) {
      final isNetErr = isNetworkError(e);
      if (isNetErr) {
        final ok = await _runOnDeviceOfflineDetect();
        if (ok) return;
      }
      if (!mounted) return;
      setState(() {
        errorMessage = isNetErr
            ? 'Đang mất mạng/sóng yếu và ảnh ngoài 88 món TFLite — chạm bên dưới để chọn nhanh từ 150+ món trên máy.'
            : 'Không nhận diện được.\n$e';
      });
      if (isNetErr) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openOfflinePicker();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  // Tong dinh duong goc (chua tru cac thanh phan bi bo tich) de chia ty le
  // cho tung thanh phan trong ingredientNutritionBreakdown.
  TotalNutrition get _baseScaledTotal {
    if (totalNutrition == null) {
      return TotalNutrition(calories: 0, proteinG: 0, fatG: 0, carbsG: 0);
    }

    final factor = servings.toDouble() * portionSizeFactor;
    final hasCustomScales =
        detections.isNotEmpty &&
        detectionScales.length == detections.length &&
        detectionScales.any((s) => (s - 1.0).abs() > 0.01);

    double baseC = totalNutrition!.calories * factor;
    double baseP = totalNutrition!.proteinG * factor;
    double baseF = totalNutrition!.fatG * factor;
    double baseCb = totalNutrition!.carbsG * factor;

    if (hasCustomScales) {
      baseC = 0;
      baseP = 0;
      baseF = 0;
      baseCb = 0;
      for (int i = 0; i < detections.length; i++) {
        final s = detectionScales[i] * factor;
        if (s <= 0) continue;
        baseC += (detections[i].nutrition.calories ?? 0) * s;
        baseP += (detections[i].nutrition.proteinG ?? 0) * s;
        baseF += (detections[i].nutrition.fatG ?? 0) * s;
        baseCb += (detections[i].nutrition.carbsG ?? 0) * s;
      }
    }

    final finalP = baseP * (modExtraProtein ? 1.25 : 1.0);
    final finalF = baseF * (modLessFat ? 0.70 : 1.0);
    final finalCb = baseCb * (modLessCarb ? 0.75 : 1.0);

    final deltaKcal =
        (finalP - baseP) * 4.0 +
        (finalF - baseF) * 9.0 +
        (finalCb - baseCb) * 4.0;
    final finalC = math.max(0.0, baseC + deltaKcal);

    return TotalNutrition(
      calories: finalC,
      proteinG: finalP,
      fatG: finalF,
      carbsG: finalCb,
    );
  }

  // Dinh duong tong nhan voi so "phan an", co to/dia, cac tuy chon cach an
  // thuc te va tru di cac thanh phan nguoi dung bo tich / sua gram / them mon phu.
  TotalNutrition get scaledTotal {
    final base = _baseScaledTotal;
    if (excludedIngredients.isEmpty &&
        customIngredientOverrides.isEmpty &&
        extraIngredientItems.isEmpty) {
      return base;
    }
    final comps = ingredientNutritionBreakdown;
    double c = 0, p = 0, f = 0, cb = 0;
    for (final comp in comps) {
      final name = '${comp['name']}';
      if (excludedIngredients.contains(name)) continue;
      c += (comp['calories'] as num).toDouble();
      p += (comp['protein_g'] as num).toDouble();
      f += (comp['fat_g'] as num).toDouble();
      cb += (comp['carbs_g'] as num).toDouble();
    }
    return TotalNutrition(
      calories: c,
      proteinG: double.parse(p.toStringAsFixed(1)),
      fatG: double.parse(f.toStringAsFixed(1)),
      carbsG: double.parse(cb.toStringAsFixed(1)),
    );
  }

  // Chon "mon chinh" de hien thi noi bat o tren cung: la detection co
  // confidence cao nhat trong tam anh. Cac detection con lai (bun, rau,
  // nuoc cham...) duoc coi la "thanh phan" cua mam com, hien ben duoi.
  int? get mainDishIndex {
    if (detections.isEmpty) {
      return null;
    }

    int best = 0;

    for (int i = 1; i < detections.length; i++) {
      if (detections[i].confidence > detections[best].confidence) {
        best = i;
      }
    }

    return best;
  }

  String get mainDishName {
    final index = mainDishIndex;

    if (index == null) {
      return '';
    }

    return detections[index].nameVi;
  }

  // Ten hien thi tren banner: uu tien ten tu Gemini Vision (nhan dien dung
  // ten mon thuc te, khong gioi han 68 class YOLO), fallback ve ten thanh
  // phan co confidence cao nhat cua YOLO neu Gemini chua tra ve duoc.
  String get mainDishDisplayName {
    if (geminiMainDish != null && geminiMainDish!.isNotEmpty) {
      return geminiMainDish!;
    }
    if (mainDishName.isNotEmpty) {
      return mainDishName;
    }
    if (communityMatch != null && communityMatch!['name_vi'] != null) {
      return communityMatch!['name_vi'].toString();
    }
    return '';
  }

  // Phan biet mon nuoc (pho, bun, mien, hu tieu, canh, lau, sup, chao) voi
  // mon kho / com dia de hien thi nhan tuy chinh phu hop ngu canh.
  bool get isSoupOrNoodleDish {
    final low = mainDishDisplayName.toLowerCase();
    const soupKeywords = [
      'phở',
      'bún',
      'miến',
      'mì ',
      'mì quảng',
      'mì cay',
      'mì gói',
      'hủ tiếu',
      'bánh canh',
      'lẩu',
      'canh',
      'súp',
      'cháo',
      'bò kho',
    ];
    return soupKeywords.any((k) => low.contains(k));
  }

  // Danh sach thanh phan hien thi: neu backend/Gemini co tra ve ingredients thi
  // dung truc tiep; neu fallback YOLO chua co ingredients thi tu suy luan cac
  // thanh phan dac trung cua mon an Viet Nam de luon hien day du.
  List<String> get effectiveIngredients {
    if (ingredients.isNotEmpty) {
      return ingredients
          .map((x) => MealBreakdownHelper.sanitizeComponentName(x, mainDishDisplayName))
          .toList();
    }
    final fromTemplates = MealBreakdownHelper.defaultIngredientNames(
      mainDishDisplayName,
    );
    if (fromTemplates.isNotEmpty) {
      return fromTemplates;
    }
    if (detections.length > 1) {
      return detections.map((d) => d.nameVi).toSet().toList();
    }
    if (mainDishDisplayName.isNotEmpty) {
      return const [
        'Phần tinh bột / nền món',
        'Phần đạm chính',
        'Rau & gia vị ăn kèm',
      ];
    }
    return const [];
  }

  // Phan bo dinh duong chi tiet cho tung thanh phan trong mon an (cong lai
  // khop 100% voi _baseScaledTotal va tong so gram hien tai, ho tro sua gram ⇆ va them +).
  List<Map<String, dynamic>> get ingredientNutritionBreakdown {
    final total = _baseScaledTotal;
    final scaleFactor = servings.toDouble() * portionSizeFactor;
    final baseGrams = estimatedWeightG > 0 ? estimatedWeightG : 350;
    final totalGrams = (baseGrams * scaleFactor).round();

    List<Map<String, dynamic>> baseList = [];

    if (serverIngredientItems.isNotEmpty) {
      final rawCalSum = serverIngredientItems.fold<double>(
        0.0,
        (acc, e) => acc + ((e['calories'] as num?)?.toDouble() ?? 0.0),
      );
      final calRatio = rawCalSum > 0 ? (total.calories / rawCalSum) : scaleFactor;
      for (final item in serverIngredientItems) {
        final origName = '${item['name'] ?? 'Thành phần'}';
        final baseG = math.max(
          5,
          (((item['grams'] as num?)?.toDouble() ?? 40.0) * scaleFactor).round(),
        );
        final baseCal = math.max(
          2,
          (((item['calories'] as num?)?.toDouble() ?? 30.0) * calRatio).round(),
        );
        final baseP = double.parse(
          (((item['protein_g'] as num?)?.toDouble() ?? 1.0) * calRatio)
              .toStringAsFixed(1),
        );
        final baseF = double.parse(
          (((item['fat_g'] as num?)?.toDouble() ?? 0.5) * calRatio)
              .toStringAsFixed(1),
        );
        final baseC = double.parse(
          (((item['carbs_g'] as num?)?.toDouble() ?? 3.0) * calRatio)
              .toStringAsFixed(1),
        );
        baseList.add({
          'key': origName,
          'name': origName,
          'subtitle': '${item['subtitle'] ?? ''}'.trim(),
          'grams': baseG,
          'calories': baseCal,
          'protein_g': baseP,
          'fat_g': baseF,
          'carbs_g': baseC,
        });
      }
    } else {
      final items = effectiveIngredients;
      if (items.isEmpty && extraIngredientItems.isEmpty) return const [];

      final weights = <Map<String, dynamic>>[];
      for (final raw in items) {
        final s = raw.toLowerCase();
        if (s.contains('cơm') ||
            s.contains('bún') ||
            s.contains('phở') ||
            s.contains('mì') ||
            s.contains('hủ tiếu') ||
            s.contains('bánh tráng') ||
            s.contains('vỏ bánh') ||
            s.contains('tinh bột')) {
          weights.add({
            'g': 0.42,
            'cal': 0.36,
            'p': 0.14,
            'f': 0.08,
            'c': 0.76,
            'sub': 'Tinh bột chính',
          });
        } else if (s.contains('sườn') ||
            s.contains('thịt') ||
            s.contains('bò') ||
            s.contains('gà') ||
            s.contains('tôm') ||
            s.contains('cá') ||
            s.contains('đạm')) {
          weights.add({
            'g': 0.24,
            'cal': 0.30,
            'p': 0.52,
            'f': 0.36,
            'c': 0.04,
            'sub': 'Nguồn đạm chính, chế biến chín',
          });
        } else if (s.contains('trứng') ||
            s.contains('chả') ||
            s.contains('đậu hũ') ||
            s.contains('pate')) {
          weights.add({
            'g': 0.14,
            'cal': 0.16,
            'p': 0.22,
            'f': 0.24,
            'c': 0.05,
            'sub': 'Đạm & chất béo phụ',
          });
        } else if (s.contains('bì') ||
            s.contains('mỡ') ||
            s.contains('sốt') ||
            s.contains('đậu phộng')) {
          weights.add({
            'g': 0.08,
            'cal': 0.12,
            'p': 0.08,
            'f': 0.26,
            'c': 0.05,
            'sub': 'Bì thính / gia vị béo',
          });
        } else if (s.contains('rau') ||
            s.contains('dưa') ||
            s.contains('đồ chua') ||
            s.contains('giá') ||
            s.contains('hành')) {
          weights.add({
            'g': 0.10,
            'cal': 0.04,
            'p': 0.03,
            'f': 0.02,
            'c': 0.07,
            'sub': s.contains('đồ chua')
                ? 'Cà rốt, củ cải, giấm, đường, muối'
                : 'Rau củ & chất xơ tươi',
          });
        } else {
          weights.add({
            'g': 0.12,
            'cal': 0.10,
            'p': 0.10,
            'f': 0.10,
            'c': 0.10,
            'sub': 'Thành phần đi kèm',
          });
        }
      }

      double sumKey(String k) =>
          weights.fold(0.0, (acc, e) => acc + ((e[k] as num?)?.toDouble() ?? 0.1));

      final sumG = math.max(sumKey('g'), 0.01);
      final sumCal = math.max(sumKey('cal'), 0.01);
      final sumP = math.max(sumKey('p'), 0.01);
      final sumF = math.max(sumKey('f'), 0.01);
      final sumC = math.max(sumKey('c'), 0.01);

      for (int i = 0; i < items.length; i++) {
        final w = weights[i];
        baseList.add({
          'key': items[i],
          'name': items[i],
          'subtitle': '${w['sub'] ?? ''}',
          'grams': math.max(5, (totalGrams * ((w['g'] as double) / sumG)).round()),
          'calories':
              math.max(5, (total.calories * ((w['cal'] as double) / sumCal)).round()),
          'protein_g': double.parse(
            (total.proteinG * ((w['p'] as double) / sumP)).toStringAsFixed(1),
          ),
          'fat_g': double.parse(
            (total.fatG * ((w['f'] as double) / sumF)).toStringAsFixed(1),
          ),
          'carbs_g': double.parse(
            (total.carbsG * ((w['c'] as double) / sumC)).toStringAsFixed(1),
          ),
        });
      }
    }

    // Ap dung ghi de cua nguoi dung (khi bam nut ⇆ sua gram hoac doi mon)
    final result = <Map<String, dynamic>>[];
    for (final item in baseList) {
      final key = '${item['key']}';
      final override = customIngredientOverrides[key];
      if (override != null) {
        final origG = math.max((item['grams'] as num).toDouble(), 1.0);
        final newG = ((override['grams'] as num?)?.toDouble() ?? origG).round();
        final ratio = (override['cal_per_g'] != null)
            ? 1.0
            : (newG / origG);
        final customCal = override['calories'] != null
            ? (override['calories'] as num).round()
            : math.max(1, ((item['calories'] as num).toDouble() * ratio).round());
        result.add({
          ...item,
          'name': '${override['name'] ?? item['name']}',
          'subtitle': '${override['subtitle'] ?? item['subtitle']}',
          'grams': newG,
          'calories': customCal,
          'protein_g': double.parse(
            (((override['protein_g'] ?? item['protein_g']) as num).toDouble() *
                    (override['protein_g'] != null ? 1.0 : ratio))
                .toStringAsFixed(1),
          ),
          'fat_g': double.parse(
            (((override['fat_g'] ?? item['fat_g']) as num).toDouble() *
                    (override['fat_g'] != null ? 1.0 : ratio))
                .toStringAsFixed(1),
          ),
          'carbs_g': double.parse(
            (((override['carbs_g'] ?? item['carbs_g']) as num).toDouble() *
                    (override['carbs_g'] != null ? 1.0 : ratio))
                .toStringAsFixed(1),
          ),
        });
      } else {
        result.add(item);
      }
    }

    for (final extra in extraIngredientItems) {
      result.add(Map<String, dynamic>.from(extra));
    }
    return result;
  }

  // Loi khuyen can bang dinh duong doi thuong, than thien cho mon vua quet
  String get practicalMealBalanceTip {
    final low = mainDishDisplayName.toLowerCase();
    if (low.contains('cơm tấm') ||
        low.contains('cơm sườn') ||
        low.contains('cơm gà') ||
        low.contains('cơm chiên')) {
      return 'Đĩa cơm giàu đạm và tinh bột nhưng ít chất xơ (~2g) — bạn nên ăn kèm hết phần dưa leo, đồ chua hoặc gọi thêm 1 chén canh rau, và rưới lượng nước mắm vừa phải.';
    }
    if (isSoupOrNoodleDish) {
      return 'Món nước thường tập trung nhiều muối và chất béo ở phần nước lèo — bạn nên trụng thêm giá đỗ/rau sống để tăng chất xơ và hạn chế húp cạn nước dùng.';
    }
    if (low.contains('bánh mì')) {
      return 'Bánh mì tiện lợi nhưng ít rau tươi — nên ăn kèm dưa leo, đồ chua trong ổ bánh và uống thêm nước lọc hoặc sữa hạt không đường.';
    }
    if (low.contains('bánh xèo') ||
        low.contains('chả giò') ||
        low.contains('bún đậu')) {
      return 'Món có thành phần chiên giòn — nên cuốn kèm thật nhiều xà lách, rau thơm để chất xơ giúp giảm hấp thu dầu mỡ và cân bằng vị giác.';
    }
    return 'Mẹo cân bằng bữa ăn: Ăn phần rau củ và chất đạm trước phần tinh bột giúp no lâu hơn và giữ năng lượng ổn định suốt buổi.';
  }

  String get calorieCalculationHint {
    final baseGrams = estimatedWeightG > 0 ? estimatedWeightG : 250;
    final currentGrams = (baseGrams * servings * portionSizeFactor).round();
    final cal = scaledTotal.calories.round();
    final kcalPer100g = currentGrams > 0
        ? ((cal / currentGrams) * 100).round()
        : 250;
    if (nutritionSource == 'gemini') {
      return 'Ước tính bởi FoodScan AI cho khẩu phần ~$currentGrams g (~$kcalPer100g kcal/100g) · Chỉnh gram ở thanh trượt bên dưới';
    }
    if (nutritionSource == 'offline_ai') {
      return 'AI TFLite trên máy (Offline) · Khẩu phần ~$currentGrams g (~$kcalPer100g kcal/100g) · Không cần mạng';
    }
    return 'Tính theo chuẩn ~$kcalPer100g kcal/100g × khẩu phần ~$currentGrams g · Chỉnh gram ở thanh trượt bên dưới';
  }

  String get _shortMealSlotHeaderLabel {
    final now = DateTime.now();
    final dm =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    final shortSlot = selectedMealSlot
        .replaceFirst('Bữa sáng', 'Sáng')
        .replaceFirst('Bữa trưa', 'Trưa')
        .replaceFirst('Bữa tối', 'Tối')
        .replaceFirst('Ăn phụ', 'Phụ');
    return '$shortSlot $dm';
  }

  Future<void> _showEditIngredientSheet(Map<String, dynamic> comp) async {
    final key = '${comp['key'] ?? comp['name']}';
    final currentName = '${comp['name']}';
    final currentSub = '${comp['subtitle'] ?? ''}';
    final currentG = ((comp['grams'] as num?)?.toDouble() ?? 50.0).clamp(
      5.0,
      600.0,
    );
    final currentCal = ((comp['calories'] as num?)?.toDouble() ?? 50.0);
    final calPerG = currentG > 0 ? (currentCal / currentG) : 1.5;

    final nameCtrl = TextEditingController(text: currentName);
    double tempGrams = currentG;

    const quickSwaps = [
      ('Cơm gạo lứt', 'Giàu chất xơ, GI thấp', 1.15, 0.03, 0.01, 0.24),
      ('Ức gà áp chảo', 'Đạm nạc ít béo', 1.65, 0.31, 0.036, 0.0),
      ('Trứng gà luộc', 'Không dùng dầu chiên', 1.55, 0.13, 0.11, 0.01),
      ('Rau luộc thập cẩm', 'Bổ sung chất xơ, ít calo', 0.35, 0.02, 0.003, 0.06),
      ('Đậu hũ trắng hấp', 'Đạm thực vật thanh đạm', 0.85, 0.09, 0.045, 0.02),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final previewCal = (tempGrams * calPerG).round();
            return Padding(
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
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: primaryLight,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.swap_horiz_rounded,
                          color: primaryDark,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Chỉnh định lượng / Đổi thành phần',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: 'Tên thành phần',
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Khối lượng: ${tempGrams.round()}g',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: accent,
                        ),
                      ),
                      Text(
                        '~$previewCal kcal',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: primaryDark,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: tempGrams.clamp(5.0, 600.0),
                    min: 5,
                    max: 600,
                    divisions: 119,
                    activeColor: primary,
                    onChanged: (v) => setModalState(() => tempGrams = v),
                  ),
                  const Text(
                    'Đổi nhanh sang thành phần lành mạnh hơn:',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: quickSwaps.map((sw) {
                      return ActionChip(
                        backgroundColor: const Color(0xFFF0FDF4),
                        side: const BorderSide(color: Color(0xFFA7F3D0)),
                        label: Text(
                          '⇆ ${sw.$1}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: primaryDark,
                          ),
                        ),
                        onPressed: () {
                          final g = tempGrams.round();
                          setState(() {
                            customIngredientOverrides[key] = {
                              'name': sw.$1,
                              'subtitle': sw.$2,
                              'grams': g,
                              'calories': (g * sw.$3).round(),
                              'protein_g': double.parse(
                                (g * sw.$4).toStringAsFixed(1),
                              ),
                              'fat_g': double.parse(
                                (g * sw.$5).toStringAsFixed(1),
                              ),
                              'carbs_g': double.parse(
                                (g * sw.$6).toStringAsFixed(1),
                              ),
                              'cal_per_g': sw.$3,
                            };
                          });
                          Navigator.pop(ctx);
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          customIngredientOverrides[key] = {
                            'name': nameCtrl.text.trim().isNotEmpty
                                ? nameCtrl.text.trim()
                                : currentName,
                            'subtitle': currentSub,
                            'grams': tempGrams.round(),
                          };
                        });
                        Navigator.pop(ctx);
                      },
                      child: const Text(
                        'Lưu thay đổi thành phần',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showAddExtraIngredientSheet() async {
    final nameCtrl = TextEditingController();
    final gramCtrl = TextEditingController(text: '100');
    final calCtrl = TextEditingController(text: '120');

    const presets = [
      ('Canh rau ngót / cải', 'Nước canh thanh mát', 150, 35, 2.2, 0.8, 4.5),
      ('Cơm trắng thêm', 'Gạo tẻ nấu chín', 100, 130, 2.7, 0.3, 28.2),
      ('Trứng gà ốp la', 'Chiên vừa dầu', 50, 95, 6.2, 7.0, 0.5),
      ('Đồ chua & dưa leo thêm', 'Giàu chất xơ, giảm ngấy', 50, 18, 0.4, 0.1, 3.8),
      ('Chả lụa / nem nướng', 'Ăn kèm', 50, 115, 9.5, 7.5, 2.0),
      ('Trà đá / Nước lọc', 'Không đường', 250, 0, 0.0, 0.0, 0.0),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) {
        return Padding(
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
              const Text(
                '+ Thêm thành phần vào đĩa ăn',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Chọn nhanh món ăn kèm hoặc tự nhập định lượng:',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: presets.map((p) {
                  return ActionChip(
                    backgroundColor: const Color(0xFFECFDF5),
                    side: const BorderSide(color: Color(0xFFA7F3D0)),
                    label: Text(
                      '+ ${p.$1} (${p.$3}g · ${p.$4}kcal)',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: primaryDark,
                      ),
                    ),
                    onPressed: () {
                      setState(() {
                        extraIngredientItems.add({
                          'key': '${p.$1}_${DateTime.now().millisecondsSinceEpoch}',
                          'name': p.$1,
                          'subtitle': p.$2,
                          'grams': p.$3,
                          'calories': p.$4,
                          'protein_g': p.$5,
                          'fat_g': p.$6,
                          'carbs_g': p.$7,
                        });
                      });
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Tên thành phần tự nhập',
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
                        labelText: 'Số gram (g)',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: calCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Calo (kcal)',
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () {
                    final nm = nameCtrl.text.trim();
                    if (nm.isEmpty) return;
                    final g = int.tryParse(gramCtrl.text.trim()) ?? 100;
                    final cal = int.tryParse(calCtrl.text.trim()) ?? 100;
                    setState(() {
                      extraIngredientItems.add({
                        'key': '${nm}_${DateTime.now().millisecondsSinceEpoch}',
                        'name': nm,
                        'subtitle': 'Thành phần bổ sung',
                        'grams': g,
                        'calories': cal,
                        'protein_g': double.parse((cal * 0.05).toStringAsFixed(1)),
                        'fat_g': double.parse((cal * 0.03).toStringAsFixed(1)),
                        'carbs_g': double.parse((cal * 0.12).toStringAsFixed(1)),
                      });
                    });
                    Navigator.pop(ctx);
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Thêm vào danh sách thành phần',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // Them CA mon (theo bua da chon tren thanh tieu de Tối 30/11 ▼) vao nhat ky
  // kem danh sach tung thanh phan con de Xem chi tiet bua an tren Trang chu.
  Future<void> addWholeDishToMeal() async {
    if (totalNutrition == null) {
      return;
    }

    final meal = selectedMealSlot.isNotEmpty
        ? selectedMealSlot
        : MealSlot.forTime(DateTime.now());

    final nutrition = scaledTotal;

    final activeComponents = ingredientNutritionBreakdown
        .where((c) => !excludedIngredients.contains('${c['name']}'))
        .map((c) => Map<String, dynamic>.from(c))
        .toList();

    final sumCompGrams = activeComponents.fold<int>(
      0,
      (acc, c) => acc + ((c['grams'] as num?)?.toInt() ?? 0),
    );

    final estimatedGramsPerServing =
        estimatedWeightG > 0 ? estimatedWeightG : 350;
    final adjustedGrams = sumCompGrams > 0
        ? sumCompGrams
        : (estimatedGramsPerServing * servings * portionSizeFactor).round();

    await widget.onAddMeal(
      MealEntry(
        name: mainDishDisplayName.isNotEmpty ? mainDishDisplayName : 'Món ăn',
        mealType: meal,
        time: DateTime.now(),
        portionG: adjustedGrams,
        calories: nutrition.calories,
        proteinG: nutrition.proteinG,
        fatG: nutrition.fatG,
        carbsG: nutrition.carbsG,
        thumb: MealEntry.makeThumbnailBase64(selectedImageBytes),
        components: activeComponents,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),

          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),

                  child: Row(
                    children: [
                      if (Navigator.of(context).canPop()) ...[
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Quay lại',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 19,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF10B981), Color(0xFF059669)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.restaurant_menu_rounded,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Quét món AI',
                              style: TextStyle(
                                color: accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 20,
                              ),
                            ),
                            const Text(
                              'Chụp món ăn, nhãn bao bì hoặc mã vạch 🥗',
                              style: TextStyle(
                                color: Color(0xFF047857),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Chọn bữa ăn sẽ lưu',
                        onSelected: (v) => setState(() => selectedMealSlot = v),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        itemBuilder: (_) => MealSlot.all
                            .map(
                              (slot) => PopupMenuItem<String>(
                                value: slot,
                                child: Row(
                                  children: [
                                    Icon(
                                      slot == selectedMealSlot
                                          ? Icons.radio_button_checked_rounded
                                          : Icons.radio_button_off_rounded,
                                      size: 16,
                                      color: slot == selectedMealSlot
                                          ? primary
                                          : const Color(0xFF94A3B8),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      slot,
                                      style: TextStyle(
                                        fontWeight: slot == selectedMealSlot
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _shortMealSlotHeaderLabel,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.arrow_drop_down_rounded,
                                color: Color(0xFF34D399),
                                size: 18,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEBE6DC),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        _buildModeTab(0, 'Món ăn', Icons.restaurant_rounded),
                        _buildModeTab(1, 'Nhãn bao bì', Icons.document_scanner_rounded),
                        _buildModeTab(2, 'Mã vạch', Icons.qr_code_scanner_rounded),
                      ],
                    ),
                  ),
                ),
              ),

              if (scanMode == 1)
                SliverToBoxAdapter(
                  child: NutritionLabelScannerView(
                    baseUrl: AppConfig.baseUrl,
                    userKey: AppSession.currentUserKey,
                    onAddMeal: _onAddFromScanner,
                  ),
                ),

              if (scanMode == 2)
                SliverToBoxAdapter(
                  child: BarcodeScannerView(
                    baseUrl: AppConfig.baseUrl,
                    userKey: AppSession.currentUserKey,
                    onAddMeal: _onAddFromScanner,
                  ),
                ),

              if (scanMode == 0) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),

                  child: HeroImageBlock(
                    image: decodedImage,

                    detections: detections,

                    onCamera: () {
                      pickImage(ImageSource.camera);
                    },

                    onGallery: () {
                      pickImage(ImageSource.gallery);
                    },
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 34, 20, 0),

                  child: Column(
                    children: [
                      AnalyzeButton(
                        loading: loading,

                        enabled: selectedImageBytes != null && !loading,

                        isOfflineMode: forceOfflineMode,

                        onTap: detect,
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: forceOfflineMode
                              ? const Color(0xFFECFDF5)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: forceOfflineMode
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              forceOfflineMode
                                  ? Icons.offline_bolt_rounded
                                  : Icons.wifi_off_rounded,
                              size: 18,
                              color: forceOfflineMode
                                  ? primaryDark
                                  : const Color(0xFF64748B),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Chế độ Offline (AI trên máy)',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: accent,
                                    ),
                                  ),
                                  Text(
                                    'Không cần 3G/4G · Quét tức thì từ 88 món TFLite + kho 150+ món',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch.adaptive(
                              value: forceOfflineMode,
                              activeTrackColor: primary,
                              onChanged: _toggleOfflineMode,
                            ),
                          ],
                        ),
                      ),
                      if (!hasScanResult) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => showSmartMenuAdvisorSheet(
                                  context,
                                  dailyGoal: widget.dailyGoal,
                                  onAddMeal: widget.onAddMeal,
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: primaryDark,
                                  side: const BorderSide(
                                    color: Color(0xFFA7F3D0),
                                  ),
                                  backgroundColor: const Color(0xFFECFDF5),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Quét Menu Quán',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => showFridgeToMealSheet(
                                  context,
                                  dailyGoal: widget.dailyGoal,
                                  onAddMeal: widget.onAddMeal,
                                ),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFC2410C),
                                  side: const BorderSide(
                                    color: Color(0xFFFED7AA),
                                  ),
                                  backgroundColor: const Color(0xFFFFF7ED),
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.soup_kitchen_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Gợi Ý Nguyên Liệu',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              if (errorMessage != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _openOfflinePicker,
                          icon: const Icon(Icons.offline_pin_rounded, size: 18),
                          label: const Text(
                            'Chọn / Tìm món trong 150+ món trên máy (Offline)',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Hien ket qua nhan dien theo dung thu tu nguoi dung muon doc:
              // 1) Mon an chinh la gi, 2) Tong dinh duong, 3) Canh bao ca nhan (neu co).
              if (hasScanResult)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),

                    child: MainDishBanner(
                      name: mainDishDisplayName.isNotEmpty
                          ? mainDishDisplayName
                          : 'Món ăn nhận diện',

                      confidence: mainDishIndex != null
                          ? detections[mainDishIndex!].confidence
                          : 0.95,

                      componentCount: detections.length,

                      fromGemini: nutritionSource == 'gemini' &&
                          geminiMainDish != null &&
                          geminiMainDish!.isNotEmpty,

                      isOffline: nutritionSource == 'offline_ai',

                      imageBytes: selectedImageBytes,

                      matchedClassId: mainDishIndex != null
                          ? detections[mainDishIndex!].classId
                          : OfflineFoods.matchClassIdSync(mainDishDisplayName),
                    ),
                  ),
                ),

              if (hasScanResult && nutritionSource == 'offline_ai')
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: OutlinedButton.icon(
                      onPressed: _openOfflinePicker,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFB45309),
                        backgroundColor: const Color(0xFFFFFBEB),
                        side: const BorderSide(color: Color(0xFFFDE68A)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: Text(
                        (mainDishIndex != null &&
                                detections[mainDishIndex!].confidence < 0.45)
                            ? 'Độ tin cậy thấp (${(detections[mainDishIndex!].confidence * 100).round()}%) · Chạm để chọn đúng món từ 150+ món'
                            : 'Chưa đúng món? Chọn từ 150+ món lưu trên máy (Offline)',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),

              if (communityMatch != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFECFDF5),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF6EE7B7)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.groups_rounded,
                            color: primaryDark,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Khớp món Cộng đồng đã dạy (CLIP): ${communityMatch!['name_vi']} '
                              '(${(((communityMatch!['similarity'] as num?)?.toDouble() ?? 0.85) * 100).toStringAsFixed(1)}%)',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: primaryDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              if (hasScanResult)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        NutritionSummary(
                          nutrition: scaledTotal,
                          calculationHint: calorieCalculationHint,
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final nut = scaledTotal;
                              final activeComps = ingredientNutritionBreakdown
                                  .where(
                                    (c) => !excludedIngredients.contains(
                                      '${c['name']}',
                                    ),
                                  )
                                  .map(
                                    (c) => {
                                      'name': '${c['name']}',
                                      'amount': '${c['grams']}g',
                                      'kcal': c['calories'],
                                    },
                                  )
                                  .toList();
                              final g =
                                  ((estimatedWeightG > 0
                                              ? estimatedWeightG
                                              : 350) *
                                          servings *
                                          portionSizeFactor)
                                      .round();
                              showFoodNutritionDetailSheet(
                                context,
                                item: ExplorerFoodItem(
                                  id: 'scanned_dish',
                                  title: mainDishDisplayName.isNotEmpty
                                      ? mainDishDisplayName
                                      : 'Món ăn vừa quét',
                                  category: 'food',
                                  classId: mainDishIndex != null
                                      ? detections[mainDishIndex!].classId
                                      : OfflineFoods.matchClassIdSync(
                                          mainDishDisplayName,
                                        ),
                                  imageBytes: selectedImageBytes,
                                  baseGrams: g,
                                  calories: nut.calories,
                                  proteinG: nut.proteinG,
                                  fatG: nut.fatG,
                                  carbsG: nut.carbsG,
                                  ingredients: activeComps,
                                ),
                                initialMealSlot: selectedMealSlot,
                                userWeightKg: 65.0,
                                onAddMeal: widget.onAddMeal,
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryDark,
                              backgroundColor: const Color(0xFFECFDF5),
                              side: const BorderSide(color: Color(0xFF6EE7B7)),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            icon: const Icon(
                              Icons.directions_run_rounded,
                              size: 18,
                            ),
                            label: Text(
                              'Xem đầy đủ Vi chất & 5 môn tiêu hao ${scaledTotal.calories.round()} Kcal →',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(0xFFCBD5E1),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Row(
                                children: [
                                  Icon(
                                    Icons.tune_rounded,
                                    size: 16,
                                    color: primaryDark,
                                  ),
                                  SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      'TÙY CHỈNH KHẨU PHẦN & CÁCH ĂN THỰC TẾ',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                        color: primaryDark,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    const Text(
                                      'Số phần ăn:',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: accent,
                                      ),
                                    ),
                                    const Spacer(),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: servings > 1
                                          ? () => setState(() => servings -= 1)
                                          : null,
                                      icon: const Icon(
                                        Icons.remove_circle_outline_rounded,
                                        size: 20,
                                      ),
                                    ),
                                    Text(
                                      '$servings phần',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: servings < 10
                                          ? () => setState(() => servings += 1)
                                          : null,
                                      icon: const Icon(
                                        Icons.add_circle_outline_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    _buildSizeChip('Nhỏ (70%)', 0.7),
                                    const SizedBox(width: 8),
                                    _buildSizeChip('Vừa (100%)', 1.0),
                                    const SizedBox(width: 8),
                                    _buildSizeChip('Lớn (130%)', 1.3),
                                  ],
                                ),
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: const Color(0xFFE2E8F0),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.pan_tool_alt_rounded,
                                          size: 15,
                                          color: primaryDark,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Khẩu phần: ~${((estimatedWeightG > 0 ? estimatedWeightG : 350) * servings * portionSizeFactor).round()}g (${(portionSizeFactor * 100).round()}%)',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color: accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        trackHeight: 4,
                                        thumbShape:
                                            const RoundSliderThumbShape(
                                          enabledThumbRadius: 7,
                                        ),
                                        overlayShape:
                                            const RoundSliderOverlayShape(
                                          overlayRadius: 14,
                                        ),
                                      ),
                                      child: Slider(
                                        value: portionSizeFactor.clamp(0.5, 1.8),
                                        min: 0.5,
                                        max: 1.8,
                                        divisions: 13,
                                        activeColor: primary,
                                        onChanged: (v) => setState(
                                          () => portionSizeFactor =
                                              (v * 10).round() / 10.0,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '✋ Quy đổi trực quan: ${VietnamesePortionHelper.describe(((estimatedWeightG > 0 ? estimatedWeightG : 350) * servings * portionSizeFactor).round())}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF047857),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: () async {
                                          final baseNut = totalNutrition ??
                                              TotalNutrition(
                                                calories: 500,
                                                proteinG: 25,
                                                fatG: 18,
                                                carbsG: 65,
                                              );
                                          final res3d =
                                              await showFood3DVolumeScannerSheet(
                                                context,
                                                dishName:
                                                    mainDishDisplayName
                                                        .isNotEmpty
                                                    ? mainDishDisplayName
                                                    : 'Món ăn',
                                                ingredients:
                                                    effectiveIngredients,
                                                baseNutrition: baseNut,
                                                baseWeightG:
                                                    estimatedWeightG > 0
                                                    ? estimatedWeightG
                                                    : 250,
                                                imageBytes: selectedImageBytes,
                                                initialVolume3D: volume3DData,
                                              );
                                          if (res3d != null && mounted) {
                                            setState(() {
                                              estimatedWeightG =
                                                  res3d.totalWeightG;
                                              portionSizeFactor = 1.0;
                                              servings = 1;
                                              totalNutrition = TotalNutrition(
                                                calories: res3d.totalCalories
                                                    .toDouble(),
                                                proteinG: res3d.proteinG,
                                                fatG: res3d.fatG,
                                                carbsG: res3d.carbsG,
                                              );
                                            });
                                          }
                                        },
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: const Color(
                                            0xFF0F172A,
                                          ),
                                          foregroundColor: const Color(
                                            0xFF6EE7B7,
                                          ),
                                          side: const BorderSide(
                                            color: Color(0xFF10B981),
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 9,
                                            horizontal: 10,
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.view_in_ar_rounded,
                                          size: 17,
                                          color: Color(0xFF34D399),
                                        ),
                                        label: const Text(
                                          '📐 Đo Khẩu Phần 3D theo cỡ Tô/Đĩa ngoài đời (Đĩa 22cm · Tô 18cm · Chén 11cm)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _buildModifierChip(
                                    label: isSoupOrNoodleDish
                                        ? '🍜 Ít bún/phở (-25% Carb)'
                                        : '🍚 Ít cơm (-25% Carb)',
                                    selected: modLessCarb,
                                    onTap: () => setState(
                                      () => modLessCarb = !modLessCarb,
                                    ),
                                  ),
                                  _buildModifierChip(
                                    label: isSoupOrNoodleDish
                                        ? '🥣 Không húp nước béo (-30% Béo)'
                                        : '🥗 Bỏ mỡ hành / da mỡ (-30% Béo)',
                                    selected: modLessFat,
                                    onTap: () => setState(
                                      () => modLessFat = !modLessFat,
                                    ),
                                  ),
                                  _buildModifierChip(
                                    label: '🥩 Thêm đạm (+25% Đạm)',
                                    selected: modExtraProtein,
                                    onTap: () => setState(
                                      () => modExtraProtein = !modExtraProtein,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    if (modLessCarb && modLessFat) {
                                      modLessCarb = false;
                                      modLessFat = false;
                                    } else {
                                      modLessCarb = true;
                                      modLessFat = true;
                                    }
                                  });
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: (modLessCarb && modLessFat)
                                          ? const [
                                              Color(0xFF059669),
                                              Color(0xFF047857),
                                            ]
                                          : const [
                                              Color(0xFFEFF6FF),
                                              Color(0xFFECFDF5),
                                            ],
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: (modLessCarb && modLessFat)
                                          ? const Color(0xFF059669)
                                          : const Color(0xFF93C5FD),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        (modLessCarb && modLessFat)
                                            ? Icons.verified_rounded
                                            : Icons.auto_fix_high_rounded,
                                        size: 16,
                                        color: (modLessCarb && modLessFat)
                                            ? Colors.white
                                            : const Color(0xFF1D4ED8),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          (modLessCarb && modLessFat)
                                              ? 'Đã bật Chế độ Ăn Lành Mạnh (Giảm Tinh bột & Mỡ bão hòa) · Bấm để hoàn tác'
                                              : '✨ 1-Chạm Tối ưu Sức khỏe (Healthy Swap: Giảm ~25% Calo, Mỡ & GL)',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: (modLessCarb && modLessFat)
                                                ? Colors.white
                                                : const Color(0xFF1E3A8A),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0xFFA7F3D0),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.eco_rounded,
                                size: 18,
                                color: primaryDark,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Gợi ý cân bằng bữa ăn thực tế',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w900,
                                        color: primaryDark,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      practicalMealBalanceTip,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        height: 1.35,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF065F46),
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
                ),

              if (warnings.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: buildWarnings(),
                  ),
                ),

              if (diseaseBreakdown.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: buildDiseaseBreakdown(diseaseBreakdown),
                  ),
                ),

              // Danh sach & phan tich dinh duong chi tiet tung thanh phan trong mon an
              if (ingredientNutritionBreakdown.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: primaryLight,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.restaurant_menu_rounded,
                                  size: 18,
                                  color: primaryDark,
                                ),
                              ),
                              const SizedBox(width: 10),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Chi tiết từng thành phần trên đĩa',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      'Vuốt sang trái để xóa · Bấm ⇆ để sửa gram hoặc đổi món',
                                      style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (excludedIngredients.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () => setState(
                                    () => excludedIngredients.clear(),
                                  ),
                                  icon: const Icon(
                                    Icons.undo_rounded,
                                    size: 14,
                                  ),
                                  label: Text(
                                    'Khôi phục (${excludedIngredients.length})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ...ingredientNutritionBreakdown
                              .where(
                                (comp) => !excludedIngredients.contains(
                                  '${comp['name']}',
                                ),
                              )
                              .map((comp) {
                                final name = '${comp['name']}';
                                final subtitle = '${comp['subtitle'] ?? ''}'.trim();
                                final grams = comp['grams'];
                                final kcal = comp['calories'];
                                final pG = (comp['protein_g'] as num).toDouble();
                                final fG = (comp['fat_g'] as num).toDouble();
                                final cG = (comp['carbs_g'] as num).toDouble();
                                Color dotColor = const Color(0xFF10B981); // Carb/Rau
                                IconData leadIcon = Icons.rice_bowl_rounded;
                                if (pG >= cG && pG >= fG) {
                                  dotColor = const Color(0xFF22C55E);
                                  leadIcon = Icons.kebab_dining_rounded;
                                } else if (fG > pG && fG > 5) {
                                  dotColor = const Color(0xFFF59E0B);
                                  leadIcon = Icons.egg_alt_rounded;
                                } else if (cG > 15) {
                                  dotColor = const Color(0xFFEAB308);
                                  leadIcon = Icons.rice_bowl_rounded;
                                } else {
                                  dotColor = const Color(0xFFEC4899);
                                  leadIcon = Icons.eco_rounded;
                                }

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Dismissible(
                                    key: ValueKey('ing_${comp['key'] ?? name}'),
                                    direction: DismissDirection.endToStart,
                                    onDismissed: (_) {
                                      setState(() {
                                        excludedIngredients.add(name);
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          behavior: SnackBarBehavior.floating,
                                          duration: const Duration(seconds: 2),
                                          content: Text(
                                            'Đã bớt "$name" (-$kcal kcal)',
                                          ),
                                          action: SnackBarAction(
                                            label: 'Hoàn tác',
                                            onPressed: () {
                                              if (mounted) {
                                                setState(() {
                                                  excludedIngredients.remove(name);
                                                });
                                              }
                                            },
                                          ),
                                        ),
                                      );
                                    },
                                    background: Container(
                                      alignment: Alignment.centerRight,
                                      padding: const EdgeInsets.only(right: 18),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEF4444),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.delete_outline_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          SizedBox(width: 4),
                                          Text(
                                            'Xóa món này',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: () => _openIngredientDetail(comp),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 11,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(16),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                            width: 1.2,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            IngredientThumb(
                                              name: name,
                                              size: 44,
                                              fallbackIcon: leadIcon,
                                              fallbackColor: dotColor,
                                            ),
                                            const SizedBox(width: 11),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Flexible(
                                                        child: Text(
                                                          name,
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.w900,
                                                            fontSize: 13.5,
                                                            color: accent,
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
                                                  if (subtitle.isNotEmpty) ...[
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      subtitle,
                                                      style: const TextStyle(
                                                        fontSize: 11,
                                                        color: Color(0xFF64748B),
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                  const SizedBox(height: 4),
                                                  Row(
                                                    children: [
                                                      Container(
                                                        width: 8,
                                                        height: 8,
                                                        decoration: BoxDecoration(
                                                          color: dotColor,
                                                          shape: BoxShape.circle,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 6),
                                                      Text(
                                                        '${grams}g, ${kcal}kcal',
                                                        style: const TextStyle(
                                                          fontSize: 12,
                                                          fontWeight:
                                                              FontWeight.w800,
                                                          color: Color(
                                                            0xFF334155,
                                                          ),
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Flexible(
                                                        child: Text(
                                                          '(Đạm ${pG}g · Béo ${fG}g · Carb ${cG}g)',
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                          style: const TextStyle(
                                                            fontSize: 10.5,
                                                            color: Color(
                                                              0xFF64748B,
                                                            ),
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            InkWell(
                                              onTap: () =>
                                                  _showEditIngredientSheet(comp),
                                              borderRadius: BorderRadius.circular(
                                                999,
                                              ),
                                              child: Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFCBD5E1,
                                                    ),
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.swap_horiz_rounded,
                                                  size: 18,
                                                  color: Color(0xFF475569),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                          const SizedBox(height: 4),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _showAddExtraIngredientSheet,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryDark,
                                backgroundColor: const Color(0xFFF0FDF4),
                                side: const BorderSide(
                                  color: Color(0xFF86EFAC),
                                  width: 1.2,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                              ),
                              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                              label: const Text(
                                '+ Thêm thành phần vào đĩa (Canh, cơm thêm, nước uống...)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Bang chinh khau phan tung mon YOLO nhan dien tren anh
              if (detections.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Các món nhận diện trên ảnh (Tùy chỉnh khẩu phần)',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...List.generate(detections.length, (idx) {
                          final d = detections[idx];
                          final scale = idx < detectionScales.length
                              ? detectionScales[idx]
                              : 1.0;
                          if (scale <= 0) return const SizedBox.shrink();
                          final baseG = d.portionG ?? 150;
                          final scaledG = (baseG * scale).round();
                          final scaledCal =
                              ((d.nutrition.calories ?? 0) * scale).round();
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: d.confidenceColor,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        d.nameVi,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: accent,
                                        ),
                                      ),
                                      Text(
                                        '~$scaledG g · $scaledCal kcal (${(d.confidence * 100).round()}%)',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Giảm / Xóa món này',
                                  onPressed: () {
                                    setState(() {
                                      detectionScales[idx] = (scale - 0.5)
                                          .clamp(0.0, 5.0);
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.remove_circle_outline_rounded,
                                    size: 18,
                                  ),
                                ),
                                Text(
                                  '${scale.toStringAsFixed(1)}x',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Tăng khẩu phần',
                                  onPressed: () {
                                    setState(() {
                                      detectionScales[idx] = (scale + 0.5)
                                          .clamp(0.5, 5.0);
                                    });
                                  },
                                  icon: const Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 18,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: 'Lưu riêng món này vào bữa ăn',
                                  color: primary,
                                  onPressed: () => _onAddFromScanner(
                                    d.nameVi,
                                    (d.nutrition.calories ?? 0) * scale,
                                    (d.nutrition.proteinG ?? 0) * scale,
                                    (d.nutrition.fatG ?? 0) * scale,
                                    (d.nutrition.carbsG ?? 0) * scale,
                                    scaledG,
                                  ),
                                  icon: const Icon(
                                    Icons.bookmark_add_outlined,
                                    size: 19,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

              if (hasScanResult)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),

                    child: SizedBox(
                      height: 54,

                      width: double.infinity,

                      child: FilledButton.icon(
                        onPressed: addWholeDishToMeal,

                        icon: const Icon(Icons.add_rounded),

                        label: Text(
                          'Thêm vào nhật ký ($_shortMealSlotHeaderLabel)',

                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),

                        style: FilledButton.styleFrom(
                          backgroundColor: primary,

                          foregroundColor: Colors.white,

                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

              if (hasScanResult)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: SizedBox(
                      height: 48,
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final dishName = geminiMainDish ?? (detections.isNotEmpty ? detections.first.nameVi : 'Món ăn');
                          final conf = detections.isNotEmpty ? detections.first.confidence : 0.8;
                          final classId = detections.isNotEmpty ? detections.first.classId : null;
                          Map<String, dynamic>? bbox;
                          if (detections.isNotEmpty) {
                            final b = detections.first.box;
                            bbox = {'x1': b.left, 'y1': b.top, 'x2': b.right, 'y2': b.bottom};
                          }
                          final correctedName = await FeedbackDialog.show(
                            context,
                            userKey: AppSession.currentUserKey,
                            predictedName: dishName,
                            predictedClassId: classId,
                            confidence: conf,
                            imageBytes: selectedImageBytes,
                            boundingBox: bbox,
                            baseUrl: AppConfig.baseUrl,
                          );
                          if (correctedName != null &&
                              correctedName.trim().isNotEmpty &&
                              mounted) {
                            setState(() {
                              geminiMainDish = correctedName.trim();
                              ingredients = [];
                              excludedIngredients.clear();
                            });
                          }
                        },
                        icon: const Icon(Icons.school_outlined, size: 18, color: Color(0xFFD97706)),
                        label: const Text(
                          'AI nhận diện chưa đúng? Góp ý sửa nhãn',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                            fontSize: 13,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFFBEB),
                          side: const BorderSide(color: Color(0xFFFDE68A), width: 1.2),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ),
                  ),
                ),

              if (hasScanResult && selectedImageBytes != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: SizedBox(
                      height: 46,
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          TeachFoodScreen.open(
                            context,
                            initialImage: selectedImageBytes,
                            initialName: mainDishDisplayName,
                          );
                        },
                        icon: const Icon(
                          Icons.add_photo_alternate_rounded,
                          size: 18,
                          color: primaryDark,
                        ),
                        label: const Text(
                          'Món đặc sản mới? Dạy AI bằng ảnh này (CLIP Few-shot)',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: primaryDark,
                            fontSize: 12.5,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFECFDF5),
                          side: const BorderSide(
                            color: Color(0xFFA7F3D0),
                            width: 1.2,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],

              const SliverToBoxAdapter(child: SizedBox(height: 100)),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SCAN UI
// ============================================================

class HeroImageBlock extends StatelessWidget {
  final ui.Image? image;

  final List<Detection> detections;

  final VoidCallback onCamera;

  final VoidCallback onGallery;

  const HeroImageBlock({
    super.key,
    required this.image,
    required this.detections,
    required this.onCamera,
    required this.onGallery,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,

      children: [
        AspectRatio(
          aspectRatio: 1.05,

          child: Container(
            clipBehavior: Clip.antiAlias,

            decoration: BoxDecoration(
              color: Colors.white,

              borderRadius: BorderRadius.circular(28),
            ),

            child: image == null
                ? Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFFF8FAFC),
                          primaryLight.withValues(alpha: 0.35),
                        ],
                      ),
                    ),
                    child: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: primary.withValues(alpha: 0.20),
                                  blurRadius: 20,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.camera_enhance_rounded,
                              color: primary,
                              size: 44,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Chụp hoặc tải ảnh món ăn',
                            style: GoogleFonts.plusJakartaSans(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'AI Vision sẽ tự động nhận diện và tính dinh dưỡng',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              color: const Color(0xFF64748B),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : CustomPaint(
                    painter: DetectionPainter(
                      image: image!,
                      detections: detections,
                    ),
                  ),
          ),
        ),

        Positioned(
          right: 14,

          bottom: -22,

          child: Row(
            children: [
              FloatingActionButton.small(
                heroTag: 'gallery',

                backgroundColor: Colors.white,

                foregroundColor: primaryDark,

                onPressed: onGallery,

                child: const Icon(Icons.photo_library_rounded),
              ),

              const SizedBox(width: 8),

              FloatingActionButton(
                heroTag: 'camera',

                backgroundColor: primary,

                foregroundColor: Colors.white,

                onPressed: onCamera,

                child: const Icon(Icons.camera_alt_rounded),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AnalyzeButton extends StatelessWidget {
  final bool loading;
  final bool enabled;
  final bool isOfflineMode;

  final VoidCallback onTap;

  const AnalyzeButton({
    super.key,
    required this.loading,
    required this.enabled,
    this.isOfflineMode = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 56,

      width: double.infinity,

      child: FilledButton.icon(
        onPressed: enabled ? onTap : null,

        icon: loading
            ? const SizedBox(
                width: 18,

                height: 18,

                child: CircularProgressIndicator(
                  color: Colors.white,

                  strokeWidth: 2,
                ),
              )
            : Icon(
                isOfflineMode
                    ? Icons.offline_bolt_rounded
                    : Icons.auto_awesome_rounded,
              ),

        label: Text(
          loading
              ? 'Đang phân tích...'
              : (isOfflineMode
                    ? 'Quét Offline trên máy (không cần mạng)'
                    : 'Nhận diện món ăn'),
        ),

        style: FilledButton.styleFrom(
          backgroundColor: isOfflineMode ? const Color(0xFF0F766E) : primary,

          foregroundColor: Colors.white,

          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// MAIN DISH BANNER
// ============================================================
//
// Hien thi noi bat "mon an chinh la gi" ngay sau khi quet xong, truoc khi
// di vao chi tiet tung thanh phan dinh duong - dung thu tu nguoi dung
// muon doc: 1) Day la mon gi, 2) Thanh phan dinh duong nhu the nao.
class MainDishBanner extends StatelessWidget {
  final String name;
  final double confidence;
  final int componentCount;

  // True neu "name" den tu Gemini Vision nhan dien toan anh (chinh xac hon,
  // khong gioi han 68 class YOLO). False neu phai fallback ve ten thanh
  // phan co confidence cao nhat cua YOLO (Gemini loi/het quota).
  final bool fromGemini;
  final bool isOffline;
  final Uint8List? imageBytes;
  final int? matchedClassId;

  const MainDishBanner({
    super.key,
    required this.name,
    required this.confidence,
    required this.componentCount,
    this.fromGemini = false,
    this.isOffline = false,
    this.imageBytes,
    this.matchedClassId,
  });

  Widget _buildLeadingPhoto(BuildContext context) {
    if (imageBytes != null && imageBytes!.isNotEmpty) {
      return GestureDetector(
        onTap: () {
          showDialog<void>(
            context: context,
            builder: (ctx) => Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(20),
              child: Stack(
                alignment: Alignment.topRight,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.memory(
                      imageBytes!,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Material(
                      color: Colors.black54,
                      shape: const CircleBorder(),
                      child: IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        child: Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: primary.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14.5),
            child: Image.memory(
              imageBytes!,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
        ),
      );
    }

    if (matchedClassId != null && matchedClassId! >= 0) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: 0.3),
            width: 1.4,
          ),
        ),
        child: FoodThumb(classId: matchedClassId!, size: 60),
      );
    }

    if (IngredientPhotoResolver.assetForName(name) != null) {
      return Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: primary.withValues(alpha: 0.3),
            width: 1.4,
          ),
        ),
        child: IngredientThumb(name: name, size: 60),
      );
    }

    return Container(
      width: 50,
      height: 50,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [primary, primaryDark],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: const Icon(Icons.restaurant_rounded, color: Colors.white, size: 26),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildLeadingPhoto(context),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: primaryLight,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'MÓN ĂN NHẬN DIỆN ĐƯỢC',
                    style: TextStyle(
                      color: primaryDark,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  name,
                  style: GoogleFonts.plusJakartaSans(
                    color: accent,
                    fontWeight: FontWeight.w900,
                    fontSize: 20,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (fromGemini) '✨ FoodScan AI Vision',
                    if (isOffline) '⚡ AI TFLite trên máy (Offline)',
                    if (!fromGemini) 'Độ tin cậy ${(confidence * 100).round()}%',
                    if (componentCount > 1) '$componentCount thành phần trong mâm',
                  ].join(' · '),
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NutritionSummary extends StatelessWidget {
  final TotalNutrition nutrition;
  final String? calculationHint;

  const NutritionSummary({
    super.key,
    required this.nutrition,
    this.calculationHint,
  });

  @override
  Widget build(BuildContext context) {
    final carbCal = math.max(0.0, nutrition.carbsG * 4.0);
    final proCal = math.max(0.0, nutrition.proteinG * 4.0);
    final fatCal = math.max(0.0, nutrition.fatG * 9.0);
    final totalMacroCal = math.max(carbCal + proCal + fatCal, 1.0);

    final carbPct = ((carbCal / totalMacroCal) * 100).round();
    final proPct = ((proCal / totalMacroCal) * 100).round();
    final fatPct = math.max(0, 100 - carbPct - proPct);

    // Danh gia Diem suc khoe (Tốt / Bình thường / Cần hạn chế)
    String healthStatus = 'Cân bằng tốt';
    Color healthColor = const Color(0xFF059669);
    Color healthBg = const Color(0xFFECFDF5);
    if (fatPct > 40 || nutrition.calories > 900) {
      healthStatus = 'Bình thường (Năng lượng cao)';
      healthColor = const Color(0xFFB45309);
      healthBg = const Color(0xFFFFFBEB);
    } else if (proPct >= 22 && fatPct <= 32) {
      healthStatus = 'Tốt · Giàu đạm cân đối';
      healthColor = const Color(0xFF047857);
      healthBg = const Color(0xFFECFDF5);
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Kết quả phân tích:',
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
                  color: primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Tỷ lệ Năng lượng Macro',
                  style: TextStyle(
                    color: primaryDark,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Vong tron Donut 3 mau (Carbs / Protein / Fat) + % nang luong
          Row(
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CustomPaint(
                      size: const Size(108, 108),
                      painter: _MacroDonutPainter(
                        carbRatio: carbCal / totalMacroCal,
                        proteinRatio: proCal / totalMacroCal,
                        fatRatio: fatCal / totalMacroCal,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          nutrition.calories.toStringAsFixed(0),
                          style: GoogleFonts.plusJakartaSans(
                            color: accent,
                            fontWeight: FontWeight.w900,
                            fontSize: 23,
                            height: 1.05,
                          ),
                        ),
                        const Text(
                          'Kcal',
                          style: TextStyle(
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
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
                    _MacroPctRow(
                      color: const Color(0xFF10B981),
                      label: 'Carbs:',
                      grams: '${nutrition.carbsG.toStringAsFixed(0)}g',
                      pct: '$carbPct%',
                    ),
                    const SizedBox(height: 10),
                    _MacroPctRow(
                      color: const Color(0xFFEF4444),
                      label: 'Protein:',
                      grams: '${nutrition.proteinG.toStringAsFixed(0)}g',
                      pct: '$proPct%',
                    ),
                    const SizedBox(height: 10),
                    _MacroPctRow(
                      color: const Color(0xFFF59E0B),
                      label: 'Fat:',
                      grams: '${nutrition.fatG.toStringAsFixed(0)}g',
                      pct: '$fatPct%',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: healthBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: healthColor.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: healthColor),
                const SizedBox(width: 8),
                const Text(
                  'Điểm sức khỏe',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
                const Spacer(),
                Text(
                  healthStatus,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: healthColor,
                  ),
                ),
              ],
            ),
          ),
          if (calculationHint != null && calculationHint!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calculate_outlined,
                    size: 14,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      calculationHint!,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          _MealQualityBadgeBar(nutrition: nutrition),
        ],
      ),
    );
  }
}

class _MacroPctRow extends StatelessWidget {
  final Color color;
  final String label;
  final String grams;
  final String pct;

  const _MacroPctRow({
    required this.color,
    required this.label,
    required this.grams,
    required this.pct,
  });

  @override
  Widget build(BuildContext context) {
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
            fontSize: 13.5,
            color: accent,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          grams,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 13.5,
            color: Color(0xFF64748B),
          ),
        ),
        const Spacer(),
        Text(
          pct,
          style: const TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 13.5,
            color: accent,
          ),
        ),
      ],
    );
  }
}

class _MacroDonutPainter extends CustomPainter {
  final double carbRatio;
  final double proteinRatio;
  final double fatRatio;

  _MacroDonutPainter({
    required this.carbRatio,
    required this.proteinRatio,
    required this.fatRatio,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 12) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const strokeW = 11.0;

    final bgPaint = Paint()
      ..color = const Color(0xFFF1F5F9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;
    canvas.drawCircle(center, radius, bgPaint);

    final segments = [
      (carbRatio, const Color(0xFF10B981)),
      (proteinRatio, const Color(0xFFEF4444)),
      (fatRatio, const Color(0xFFF59E0B)),
    ];

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      final sweep = (seg.$1 * 2 * math.pi).clamp(0.0, 2 * math.pi);
      if (sweep <= 0.01) continue;
      final paint = Paint()
        ..color = seg.$2
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _MacroDonutPainter old) =>
      old.carbRatio != carbRatio ||
      old.proteinRatio != proteinRatio ||
      old.fatRatio != fatRatio;
}

class _MealQualityBadgeBar extends StatelessWidget {
  final TotalNutrition nutrition;

  const _MealQualityBadgeBar({required this.nutrition});

  @override
  Widget build(BuildContext context) {
    final cal = math.max(nutrition.calories, 1.0);
    final pRatio = (nutrition.proteinG * 4.0) / cal;
    final fRatio = (nutrition.fatG * 9.0) / cal;

    // Tinh diem Nutri-Score (A -> E) dua tren do can bang Macro & nang luong
    int score = 75;
    if (pRatio >= 0.20) score += 12;
    if (pRatio < 0.10) score -= 12;
    if (fRatio > 0.42) score -= 18;
    if (fRatio > 0.35) score -= 8;
    if (nutrition.calories > 850) score -= 15;
    if (nutrition.calories <= 600 && pRatio >= 0.18) score += 8;

    String grade = 'B';
    String gradeDesc = 'Cân bằng tốt';
    if (score >= 85) {
      grade = 'A';
      gradeDesc = 'Rất cân bằng';
    } else if (score >= 70) {
      grade = 'B';
      gradeDesc = 'Cân bằng tốt';
    } else if (score >= 55) {
      grade = 'C';
      gradeDesc = 'Trung bình';
    } else if (score >= 40) {
      grade = 'D';
      gradeDesc = 'Nhiều béo/calo';
    } else {
      grade = 'E';
      gradeDesc = 'Năng lượng cao';
    }

    // Tinh Tai luong Duong huyet uoc tinh (Glycemic Load - GL) co tinh hieu ung
    // dem cua Dam va Beo lam cham toc do lam rong da day.
    final macroSum = nutrition.carbsG + nutrition.proteinG + nutrition.fatG + 1.0;
    final bufferFactor =
        1.0 - ((nutrition.proteinG + nutrition.fatG) / macroSum) * 0.25;
    final gl = (nutrition.carbsG * 0.55 * bufferFactor).round();

    String glLabel = 'GL Thấp ($gl)';
    Color glColor = const Color(0xFF059669);
    String tip = 'Ổn định đường huyết sau ăn.';
    if (gl > 22) {
      glLabel = 'GL Cao ($gl)';
      glColor = const Color(0xFFD97706);
      tip = 'Mẹo: Ăn rau và đạm trước tinh bột giúp giảm ~20% đỉnh đường huyết.';
    } else if (gl >= 12) {
      glLabel = 'GL Vừa ($gl)';
      glColor = const Color(0xFF0284C7);
      tip = 'Mức tăng đường huyết vừa phải, phù hợp bữa chính.';
    }

    const grades = ['A', 'B', 'C', 'D', 'E'];
    const gradeColors = {
      'A': Color(0xFF038141),
      'B': Color(0xFF85BB2F),
      'C': Color(0xFFFECB02),
      'D': Color(0xFFEE8100),
      'E': Color(0xFFE63E11),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wrap thay cho Row: 4 thanh phan co do rong co dinh, man hinh hep
          // (khung dien thoai ~400px) thi Row bi tran phai. Wrap tu xuong dong.
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'NUTRI-SCORE',
                style: TextStyle(
                  color: Color(0xFF6EE7B7),
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                  letterSpacing: 0.6,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: grades.map((g) {
                  final active = g == grade;
                  final c = gradeColors[g]!;
                  return Container(
                    margin: const EdgeInsets.only(right: 3),
                    width: active ? 24 : 18,
                    height: active ? 24 : 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? c : c.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(active ? 7 : 5),
                      border: active
                          ? Border.all(color: Colors.white, width: 1.8)
                          : null,
                    ),
                    child: Text(
                      g,
                      style: TextStyle(
                        color: g == 'C' && active
                            ? const Color(0xFF0F172A)
                            : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: active ? 12 : 9.5,
                      ),
                    ),
                  );
                }).toList(),
              ),
              Text(
                gradeDesc,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: glColor.withValues(alpha: 0.6)),
                ),
                child: Text(
                  glLabel,
                  style: const TextStyle(
                    color: Color(0xFFFDE68A),
                    fontWeight: FontWeight.w900,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.tips_and_updates_rounded,
                size: 14,
                color: Color(0xFF34D399),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  tip,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFFA7F3D0),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.directions_run_rounded,
                  size: 14,
                  color: Color(0xFF93C5FD),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tiêu hao tương đương: ~${math.max((cal / 10).round(), 3)}p chạy bộ · ~${math.max((cal / 5.5).round(), 5)}p đi bộ nhanh · ~${math.max((cal / 8).round(), 4)}p đạp xe',
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFFDBEAFE),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryMacro extends StatelessWidget {
  final String title;
  final double value;
  final Color color;
  final Color bgColor;

  const SummaryMacro({
    super.key,
    required this.title,
    required this.value,
    this.color = primary,
    this.bgColor = const Color(0xFFF1F5F9),
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.15)),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '${value.toStringAsFixed(1)}g',
              style: GoogleFonts.plusJakartaSans(
                color: accent,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Mot "chip" hien thi 1 nguyen lieu/thanh phan trong mon (do Gemini Vision
// liet ke) - chi mang tinh tham khao, khong co dinh duong rieng.
class IngredientChip extends StatelessWidget {
  final String label;

  const IngredientChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: primary.withValues(alpha: 0.18)),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          const Icon(Icons.circle, size: 6, color: primary),

          const SizedBox(width: 6),

          Text(
            label,

            style: const TextStyle(
              color: accent,

              fontWeight: FontWeight.w700,

              fontSize: 12.5,
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: Colors.white,

        borderRadius: BorderRadius.circular(22),
      ),

      child: Column(
        children: [
          Icon(icon, size: 40, color: primary),

          const SizedBox(height: 10),

          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),

          const SizedBox(height: 5),

          Text(
            subtitle,

            textAlign: TextAlign.center,

            style: TextStyle(color: accent.withValues(alpha: 0.45), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PAINTERS
// ============================================================

class DetectionPainter extends CustomPainter {
  final ui.Image image;

  final List<Detection> detections;

  DetectionPainter({required this.image, required this.detections});

  @override
  void paint(Canvas canvas, Size size) {
    final imageWidth = image.width.toDouble();

    final imageHeight = image.height.toDouble();

    final scale = math.max(size.width / imageWidth, size.height / imageHeight);

    final displayWidth = imageWidth * scale;

    final displayHeight = imageHeight * scale;

    final offsetX = (size.width - displayWidth) / 2;

    final offsetY = (size.height - displayHeight) / 2;

    canvas.save();

    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawImageRect(
      image,

      Rect.fromLTWH(0, 0, imageWidth, imageHeight),

      Rect.fromLTWH(offsetX, offsetY, displayWidth, displayHeight),

      Paint(),
    );

    for (final detection in detections) {
      final boxArea =
          (detection.box.right - detection.box.left).abs() *
          (detection.box.bottom - detection.box.top).abs();
      final imgArea = math.max(imageWidth * imageHeight, 1.0);
      // Neu chi co 1 box bao trum > 72% buc anh (toan dia com/to pho), khong ve
      // khung vien sat mep anh bi bo goc cat lem.
      if (detections.length == 1 && (boxArea / imgArea) > 0.72) {
        continue;
      }

      final rect = Rect.fromLTRB(
        (offsetX + detection.box.left * scale).clamp(6.0, size.width - 6.0),
        (offsetY + detection.box.top * scale).clamp(6.0, size.height - 6.0),
        (offsetX + detection.box.right * scale).clamp(6.0, size.width - 6.0),
        (offsetY + detection.box.bottom * scale).clamp(6.0, size.height - 6.0),
      );

      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(12)),
        Paint()
          ..color = detection.confidenceColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8,
      );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant DetectionPainter old) {
    return old.image != image || old.detections != detections;
  }
}