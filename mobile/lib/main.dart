import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'auth_http.dart' as http;

import 'chat_assistant.dart';
import 'login_screen.dart';
import 'services/offline_service.dart';
import 'phone_frame_wrapper.dart';
import 'core/app_colors.dart';
import 'core/app_config.dart';
import 'core/app_session.dart';
import 'models/models.dart';
import 'features/home/home_screen.dart';
import 'features/scan/scan_screen.dart';
import 'features/stats/statistics_screen.dart';
import 'features/journal/journal_screen.dart';
import 'features/profile/profile_screen.dart';
import 'features/smart_meal_dialog.dart';
import 'features/explore/food_explorer_hub.dart';
import 'features/community/family_meal_screen.dart';
import 'features/community/teach_food_screen.dart';
import 'core/meal_slot.dart';
import 'home_extras.dart' show WaterTrackerCard;
import 'more_extras.dart' show showManualAddSheet;
import 'widgets/pro_smart_sheets.dart'
    show
        SaltyMealHydrationHelper,
        showSmartMenuAdvisorSheet,
        showFridgeToMealSheet;

void main() {
  runApp(const FoodScanApp());
}

// ============================================================
// CONFIG & SESSION
// ============================================================

const Color primary = AppColors.primary;
const Color primaryDark = AppColors.primaryDark;
const Color primaryLight = AppColors.primaryLight;
const Color accent = AppColors.accent;
const Color background = AppColors.background;
const Color gold = AppColors.gold;

String backendBaseUrl = AppConfig.baseUrl;

String get currentUserKey => AppSession.currentUserKey;
set currentUserKey(String v) => AppSession.currentUserKey = v;

VoidCallback? get appLogout => AppSession.appLogout;
set appLogout(VoidCallback? v) => AppSession.appLogout = v;

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool loading = true;

  @override
  void initState() {
    super.initState();
    appLogout = _logout;
    _init();
  }

  Future<void> _init() async {
    await http.AuthSession.load();
    if (http.AuthSession.token != null) {
      try {
        final r = await http
            .get(Uri.parse('$backendBaseUrl/api/auth/me'))
            .timeout(const Duration(seconds: 4));
        if (r.statusCode == 401) {
          await http.AuthSession.clear();
        }
      } catch (_) {}
    }
    if (http.AuthSession.userId != null) {
      currentUserKey = http.AuthSession.userId!;
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _logout() async {
    await http.AuthSession.clear();
    currentUserKey = 'demo-user';
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (http.AuthSession.token == null) {
      return LoginScreen(
        baseUrl: backendBaseUrl,
        onAuthed: () {
          currentUserKey = http.AuthSession.userId!;
          setState(() {});
        },
      );
    }
    return FoodScanShell(key: ValueKey(currentUserKey));
  }
}

// Android Emulator:
// const String backendBaseUrl =
//     'http://10.0.2.2:5000';

// ============================================================
// APP
// ============================================================

class FoodScanApp extends StatelessWidget {
  const FoodScanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FoodScan AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primary,
          surface: Colors.white,
        ),
        scaffoldBackgroundColor: background,
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 1,
          iconTheme: const IconThemeData(color: accent),
          titleTextStyle: GoogleFonts.plusJakartaSans(
            color: accent,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      builder: (context, child) => PhoneFrameWrapper(child: child ?? const SizedBox()),
      home: const AuthGate(),
    );
  }
}

// ============================================================
// MODELS (Clean Architecture)
// Extracted to lib/models/models.dart:
// - Nutrition, TotalNutrition
// - Detection
// - FoodOption
// - UserProfile
// - MealEntry
// ============================================================

// ============================================================
// API
// ============================================================

class ApiService {
  static Future<UserProfile> getProfile() async {
    final response = await http.get(
      Uri.parse('$backendBaseUrl/api/profile/$currentUserKey'),
    );

    if (response.statusCode != 200) {
      throw Exception('Không tải được hồ sơ');
    }

    final data = jsonDecode(response.body);

    return UserProfile.fromJson(data['profile']);
  }

  static Future<UserProfile> saveProfile(UserProfile profile) async {
    final response = await http.post(
      Uri.parse('$backendBaseUrl/api/profile/$currentUserKey'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(profile.toJson()),
    );

    if (response.statusCode != 200) {
      throw Exception('Không lưu được hồ sơ');
    }

    final data = jsonDecode(response.body);

    return UserProfile.fromJson(data['profile']);
  }

  static Future<List<MealEntry>> getMeals() async {
    final response = await http.get(
      Uri.parse('$backendBaseUrl/api/meals/$currentUserKey'),
    );

    if (response.statusCode != 200) {
      throw Exception('Không tải được nhật ký');
    }

    final data = jsonDecode(response.body);

    final List<dynamic> raw = data['meals'] ?? [];

    return raw.map((item) => MealEntry.fromJson(item)).toList();
  }

  static Future<MealEntry> addMeal(MealEntry meal) async {
    final response = await http.post(
      Uri.parse('$backendBaseUrl/api/meals'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(meal.toJson(currentUserKey)),
    );

    if (response.statusCode != 200) {
      throw Exception('Không lưu được bữa ăn');
    }

    final data = jsonDecode(response.body);

    return MealEntry.fromJson(data['meal']);
  }

  static Future<void> deleteMeal(int id) async {
    final response = await http.delete(
      Uri.parse('$backendBaseUrl/api/meals/$id'),
    );

    if (response.statusCode != 200) {
      throw Exception('Không xóa được món');
    }
  }

  static Future<MealEntry> updateMeal(MealEntry meal) async {
    final response = await http.put(
      Uri.parse('$backendBaseUrl/api/meals/${meal.id}'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(meal.toJson(currentUserKey)),
    );

    if (response.statusCode != 200) {
      throw Exception('Không cập nhật được món');
    }

    final data = jsonDecode(response.body);
    return MealEntry.fromJson(data['meal']);
  }

  static Future<List<FoodOption>> getFoods() async {
    final response = await http.get(Uri.parse('$backendBaseUrl/api/foods'));

    if (response.statusCode != 200) {
      throw Exception('Không tải được danh sách món');
    }

    final data = jsonDecode(response.body);

    final List<dynamic> raw = data['foods'] ?? [];

    return raw.map((item) => FoodOption.fromJson(item)).toList();
  }

  static Future<void> sendFeedback({
    required Detection prediction,
    required FoodOption corrected,
  }) async {
    final response = await http.post(
      Uri.parse('$backendBaseUrl/api/feedback'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_key': currentUserKey,

        'predicted_class_id': prediction.classId,

        'predicted_name': prediction.nameVi,

        'predicted_confidence': prediction.confidence,

        'corrected_class_id': corrected.id,

        'corrected_name': corrected.nameVi,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Không gửi được phản hồi');
    }
  }

  static Future<Map<String, List<String>>> getHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$backendBaseUrl/api/health/$currentUserKey'),
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final h = data['health'] as Map<String, dynamic>? ?? {};
        final allergies = (h['allergies'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
        final conditions = (h['conditions'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList();
        return {'allergies': allergies, 'conditions': conditions};
      }
    } catch (_) {}
    return {'allergies': [], 'conditions': []};
  }
}

// ============================================================
// MAIN SHELL
// ============================================================

class FoodScanShell extends StatefulWidget {
  const FoodScanShell({super.key});

  @override
  State<FoodScanShell> createState() => _FoodScanShellState();
}

class _FoodScanShellState extends State<FoodScanShell> {
  int selectedIndex = 0;

  UserProfile profile = UserProfile.empty();

  List<MealEntry> mealEntries = [];

  List<String> userAllergies = [];

  List<String> userConditions = [];

  bool loading = true;

  // Ket qua /detect gan nhat, dung lam ngu canh cho tro ly chat AI.
  Map<String, dynamic>? lastScanContext;

  void setLastScanContext(Map<String, dynamic> data) {
    setState(() {
      lastScanContext = data;
    });
  }

  @override
  void initState() {
    super.initState();

    loadData();
  }

  Future<void> loadData() async {
    setState(() {
      loading = true;
    });

    try {
      final results = await Future.wait([
        ApiService.getProfile(),
        ApiService.getMeals(),
        ApiService.getHealth(),
      ]);

      if (!mounted) {
        return;
      }

      final health = results[2] as Map<String, List<String>>;

      setState(() {
        profile = withAccountName(results[0] as UserProfile);
        mealEntries = results[1] as List<MealEntry>;
        userAllergies = health['allergies'] ?? [];
        userConditions = health['conditions'] ?? [];
        loading = false;
      });

      syncOfflineMeals();
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tải được dữ liệu từ backend.')),
      );
    }
  }

  /// Ho so moi tao tren server mang ten mac dinh "Nguoi dung Food Scan" ->
  /// hien ten tai khoan da dang ky thay vi ten chung chung.
  UserProfile withAccountName(UserProfile p) {
    final accountName = (http.AuthSession.name ?? '').trim();
    final isDefault = p.displayName.trim().isEmpty ||
        p.displayName == 'Người dùng Food Scan';
    if (isDefault && accountName.isNotEmpty) {
      return p.copyWith(displayName: accountName);
    }
    return p;
  }

  // Lam moi im lang (khong hien spinner toan man hinh) - dung cho keo-de-lam-moi.
  Future<void> refreshData() async {
    try {
      final results = await Future.wait([
        ApiService.getProfile(),
        ApiService.getMeals(),
        ApiService.getHealth(),
      ]);

      if (!mounted) {
        return;
      }

      final health = results[2] as Map<String, List<String>>;

      setState(() {
        profile = withAccountName(results[0] as UserProfile);
        mealEntries = results[1] as List<MealEntry>;
        userAllergies = health['allergies'] ?? [];
        userConditions = health['conditions'] ?? [];
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không làm mới được dữ liệu.')),
      );
    }
  }

  Future<void> addMeal(MealEntry meal) async {
    try {
      final rawSaved = await ApiService.addMeal(meal);
      final saved = MealEntry(
        id: rawSaved.id,
        name: rawSaved.name,
        mealType: rawSaved.mealType,
        time: rawSaved.time,
        portionG: rawSaved.portionG,
        calories: rawSaved.calories,
        proteinG: rawSaved.proteinG,
        fatG: rawSaved.fatG,
        carbsG: rawSaved.carbsG,
        thumb: rawSaved.thumb ?? meal.thumb,
        components: rawSaved.components.isNotEmpty
            ? rawSaved.components
            : meal.components,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        mealEntries.insert(0, saved);
      });

      final waterTip = SaltyMealHydrationHelper.isSaltyOrSavory(saved.name)
          ? ' · 💧 Món đậm vị: nhớ uống bù ~250ml nước!'
          : '';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: accent,
          content: Text('Đã thêm ${saved.name} vào ${saved.mealType}$waterTip'),
        ),
      );
      syncOfflineMeals();
    } catch (e) {
      if (!mounted) {
        return;
      }

      if (isNetworkError(e)) {
        await OfflineMealQueue.enqueue(meal.toJson(AppSession.currentUserKey));
        if (!mounted) {
          return;
        }
        setState(() {
          mealEntries.insert(0, meal);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            backgroundColor: const Color(0xFFB45309),
            content: Text(
              'Không có mạng - đã lưu "${meal.name}" trên máy, sẽ tự đồng bộ khi có mạng.',
            ),
          ),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Không lưu được bữa ăn. Máy chủ từ chối lưu, thử lại sau.'),
        ),
      );
    }
  }

  /// Gui cac bua da luu offline len may chu (goi khi mo app hoac co mang lai).
  Future<void> syncOfflineMeals() async {
    final synced = await OfflineMealQueue.flush((m) async {
      final res = await http.post(
        Uri.parse('$backendBaseUrl/api/meals'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(m),
      );
      return res.statusCode == 200;
    });
    if (synced > 0 && mounted) {
      await loadData();
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: accent,
          content: Text('Đã đồng bộ $synced bữa ăn lưu offline.'),
        ),
      );
    }
  }
  Future<void> removeMeal(MealEntry meal) async {
    if (meal.id == null) {
      return;
    }

    try {
      await ApiService.deleteMeal(meal.id!);

      if (!mounted) {
        return;
      }

      setState(() {
        mealEntries.removeWhere((e) => e.id == meal.id);
      });
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Không xóa được món.')));
    }
  }

  Future<void> updateMeal(MealEntry meal) async {
    if (meal.id == null) {
      return;
    }

    try {
      final rawSaved = await ApiService.updateMeal(meal);
      final saved = MealEntry(
        id: rawSaved.id,
        name: rawSaved.name,
        mealType: rawSaved.mealType,
        time: rawSaved.time,
        portionG: rawSaved.portionG,
        calories: rawSaved.calories,
        proteinG: rawSaved.proteinG,
        fatG: rawSaved.fatG,
        carbsG: rawSaved.carbsG,
        thumb: rawSaved.thumb ?? meal.thumb,
        components: meal.components,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        final idx = mealEntries.indexWhere((e) => e.id == meal.id);
        if (idx != -1) {
          mealEntries[idx] = saved;
        }
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: primary,
          content: Text('Đã cập nhật "${saved.name}" (${saved.portionG}g)'),
        ),
      );
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không cập nhật được bữa ăn.')),
      );
    }
  }

  Future<void> saveProfile(UserProfile value) async {
    try {
      final saved = await ApiService.saveProfile(value);

      if (!mounted) {
        return;
      }

      setState(() {
        profile = withAccountName(saved);
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu hồ sơ.')));
    } catch (_) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Không lưu được hồ sơ.')));
    }
  }

  void _showQuickAddHub([String? preselectedSlot]) {
    final targetSlot = preselectedSlot ?? MealSlot.forTime(DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        Widget grid3x2Card({
          required IconData icon,
          required Color color,
          required Color bg,
          required Color border,
          required String label,
          required VoidCallback onTap,
        }) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
              child: Container(
                height: 92,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border, width: 1.2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, color: color, size: 26),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        color: color,
                        height: 1.15,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        Widget otherToolBtn({
          required IconData icon,
          required Color color,
          required Color bg,
          required String label,
          required VoidCallback onTap,
        }) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                Navigator.pop(ctx);
                onTap();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(icon, color: color, size: 17),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Hôm nay bạn ăn gì? ($targetSlot)',
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w900,
                        color: accent,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // LUOI 3x2 (6 PHUONG THUC NHAP & QUET MON CHINH)
              Row(
                children: [
                  grid3x2Card(
                    icon: Icons.search_rounded,
                    color: const Color(0xFF0F766E),
                    bg: const Color(0xFFF0FDFA),
                    border: const Color(0xFF99F6E4),
                    label: 'Nhập món ăn\n& Thực đơn',
                    onTap: () => FoodExplorerHubScreen.open(
                      context,
                      initialCategory: 'food',
                      initialMealSlot: targetSlot,
                      userWeightKg: profile.weightKg ?? 65.0,
                      onAddMeal: addMeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  grid3x2Card(
                    icon: Icons.keyboard_alt_rounded,
                    color: const Color(0xFF6D28D9),
                    bg: const Color(0xFFF5F3FF),
                    border: const Color(0xFFDDD6FE),
                    label: 'Nhập nhiều\nmón bằng chữ',
                    onTap: () => SmartMealDialog.show(
                      context,
                      userKey: AppSession.currentUserKey,
                      baseUrl: AppConfig.baseUrl,
                      onMealSaved: refreshData,
                    ),
                  ),
                  const SizedBox(width: 10),
                  grid3x2Card(
                    icon: Icons.edit_note_rounded,
                    color: const Color(0xFF1D4ED8),
                    bg: const Color(0xFFEFF6FF),
                    border: const Color(0xFFBFDBFE),
                    label: 'Nhập thủ công\nnhanh',
                    onTap: () => showManualAddSheet(
                      context,
                      baseUrl: AppConfig.baseUrl,
                      onAdd: ({
                        required name,
                        required mealType,
                        required portionG,
                        required calories,
                        required proteinG,
                        required fatG,
                        required carbsG,
                      }) => addMeal(
                        MealEntry(
                          name: name,
                          mealType: mealType,
                          time: DateTime.now(),
                          portionG: portionG,
                          calories: calories,
                          proteinG: proteinG,
                          fatG: fatG,
                          carbsG: carbsG,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  grid3x2Card(
                    icon: Icons.qr_code_scanner_rounded,
                    color: const Color(0xFFB45309),
                    bg: const Color(0xFFFFFBEB),
                    border: const Color(0xFFFDE68A),
                    label: 'Quét mã\nvạch sản phẩm',
                    onTap: () => ScanScreen.open(
                      context,
                      onAddMeal: addMeal,
                      dailyGoal: profile.dailyGoal,
                      initialScanMode: 2,
                      initialMealSlot: targetSlot,
                      onScanResult: setLastScanContext,
                    ),
                  ),
                  const SizedBox(width: 10),
                  grid3x2Card(
                    icon: Icons.center_focus_strong_rounded,
                    color: const Color(0xFF047857),
                    bg: const Color(0xFFECFDF5),
                    border: const Color(0xFFA7F3D0),
                    label: 'Quét thực phẩm\nCamera AI',
                    onTap: () => ScanScreen.open(
                      context,
                      onAddMeal: addMeal,
                      dailyGoal: profile.dailyGoal,
                      initialScanMode: 0,
                      initialMealSlot: targetSlot,
                      onScanResult: setLastScanContext,
                    ),
                  ),
                  const SizedBox(width: 10),
                  grid3x2Card(
                    icon: Icons.document_scanner_rounded,
                    color: const Color(0xFFBE123C),
                    bg: const Color(0xFFFFF1F2),
                    border: const Color(0xFFFECDD3),
                    label: 'Quét nhãn\ndinh dưỡng',
                    onTap: () => ScanScreen.open(
                      context,
                      onAddMeal: addMeal,
                      dailyGoal: profile.dailyGoal,
                      initialScanMode: 1,
                      initialMealSlot: targetSlot,
                      onScanResult: setLastScanContext,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Công cụ & Tiện ích AI',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  otherToolBtn(
                    icon: Icons.ramen_dining_rounded,
                    color: const Color(0xFF16A34A),
                    bg: const Color(0xFFDCFCE7),
                    label: 'Tạo thực phẩm',
                    onTap: () => FoodExplorerHubScreen.open(
                      context,
                      initialCategory: 'create',
                      initialMealSlot: targetSlot,
                      userWeightKg: profile.weightKg ?? 65.0,
                      onAddMeal: addMeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  otherToolBtn(
                    icon: Icons.menu_book_rounded,
                    color: const Color(0xFFEA580C),
                    bg: const Color(0xFFFFEDD5),
                    label: 'Công thức nấu',
                    onTap: () => FoodExplorerHubScreen.open(
                      context,
                      initialCategory: 'recipe',
                      initialMealSlot: targetSlot,
                      userWeightKg: profile.weightKg ?? 65.0,
                      onAddMeal: addMeal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  otherToolBtn(
                    icon: Icons.bento_rounded,
                    color: const Color(0xFFCA8A04),
                    bg: const Color(0xFFFEF9C3),
                    label: 'Thực đơn Combo',
                    onTap: () => FoodExplorerHubScreen.open(
                      context,
                      initialCategory: 'menu',
                      initialMealSlot: targetSlot,
                      userWeightKg: profile.weightKg ?? 65.0,
                      onAddMeal: addMeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  otherToolBtn(
                    icon: Icons.calendar_month_rounded,
                    color: const Color(0xFF059669),
                    bg: const Color(0xFFECFDF5),
                    label: 'Thực đơn 7 ngày',
                    onTap: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      showDragHandle: true,
                      backgroundColor: Colors.white,
                      shape: const RoundedRectangleBorder(
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                      ),
                      builder: (_) => WeeklyMealPlanSheet(
                        dailyGoal: profile.dailyGoal,
                        onAddMeal: addMeal,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  otherToolBtn(
                    icon: Icons.restaurant_menu_rounded,
                    color: const Color(0xFF0D9488),
                    bg: const Color(0xFFF0FDFA),
                    label: 'Quét Menu Quán',
                    onTap: () => showSmartMenuAdvisorSheet(
                      context,
                      dailyGoal: profile.dailyGoal,
                      onAddMeal: addMeal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  otherToolBtn(
                    icon: Icons.soup_kitchen_rounded,
                    color: const Color(0xFFEA580C),
                    bg: const Color(0xFFFFF7ED),
                    label: 'Gợi Ý Nguyên Liệu',
                    onTap: () => showFridgeToMealSheet(
                      context,
                      dailyGoal: profile.dailyGoal,
                      onAddMeal: addMeal,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  otherToolBtn(
                    icon: Icons.balance_rounded,
                    color: const Color(0xFF7C3AED),
                    bg: const Color(0xFFF5F3FF),
                    label: 'So sánh 2 món',
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (_) => const FoodComparisonDialog(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  otherToolBtn(
                    icon: Icons.local_drink_rounded,
                    color: const Color(0xFF0284C7),
                    bg: const Color(0xFFE0F2FE),
                    label: 'Uống +250ml nước',
                    onTap: () async {
                      bool ok = false;
                      try {
                        final res = await http.post(
                          Uri.parse(
                            '$backendBaseUrl/api/water/${AppSession.currentUserKey}',
                          ),
                          headers: {'Content-Type': 'application/json'},
                          body: jsonEncode({'ml': 250}),
                        );
                        ok = res.statusCode == 200;
                      } catch (_) {
                        ok = false;
                      }
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: ok
                                ? const Color(0xFF0284C7)
                                : const Color(0xFFEF4444),
                            content: Text(
                              ok
                                  ? '💧 Đã cộng +250 ml nước uống hôm nay!'
                                  : 'Không lưu được lượng nước, thử lại khi có mạng.',
                            ),
                          ),
                        );
                        if (ok) {
                          WaterTrackerCard.refreshSignal.value++;
                          refreshData();
                        }
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  otherToolBtn(
                    icon: Icons.groups_rounded,
                    color: const Color(0xFF7C3AED),
                    bg: const Color(0xFFEDE9FE),
                    label: 'Mâm cơm gia đình',
                    onTap: () => FamilyMealScreen.open(context),
                  ),
                  const SizedBox(width: 10),
                  otherToolBtn(
                    icon: Icons.auto_awesome_rounded,
                    color: primaryDark,
                    bg: primaryLight,
                    label: 'Dạy AI món mới',
                    onTap: () => TeachFoodScreen.open(context),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: primary)),
      );
    }

    final pages = [
      HomeScreen(
        entries: mealEntries,
        profile: profile,
        userAllergies: userAllergies,
        userConditions: userConditions,
        onScan: () => _showQuickAddHub(),
        onQuickAddHub: _showQuickAddHub,
        onDeleteMeal: removeMeal,
        onUpdateMeal: updateMeal,

        onJournal: () {
          setState(() {
            selectedIndex = 2;
          });
        },

        onRefresh: refreshData,

        onSaveProfile: saveProfile,

        onOpenProfile: () {
          setState(() {
            selectedIndex = 3;
          });
        },

        onManualAdd:
            ({
              required name,
              required mealType,
              required portionG,
              required calories,
              required proteinG,
              required fatG,
              required carbsG,
            }) => addMeal(
              MealEntry(
                name: name,
                mealType: mealType,
                time: DateTime.now(),
                portionG: portionG,
                calories: calories,
                proteinG: proteinG,
                fatG: fatG,
                carbsG: carbsG,
              ),
            ),
      ),

      StatisticsScreen(
        entries: mealEntries,
        profile: profile,
        onAddMeal: addMeal,
        onSaveProfile: saveProfile,
      ),

      JournalScreen(
        entries: mealEntries,
        onDelete: removeMeal,
        onEdit: updateMeal,
        onReLog: addMeal,
      ),

      ProfileScreen(
        profile: profile,
        onSave: saveProfile,
        onHealthChanged: refreshData,
      ),
    ];

    final safeSelectedIndex = selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      body: Stack(
        children: [
          IndexedStack(index: safeSelectedIndex, children: pages),

          FloatingHelpButton(
            backendBaseUrl: backendBaseUrl,
            scanContext: lastScanContext,
            onMealsChanged: refreshData,
          ),
        ],
      ),

      bottomNavigationBar: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 28,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Row(
                children: [
                  Expanded(
                    child: NavigationBar(
                      height: 68,
                      selectedIndex: safeSelectedIndex,
                      backgroundColor: Colors.white,
                      indicatorColor: primary.withValues(alpha: 0.16),
                      onDestinationSelected: (index) {
                        setState(() {
                          selectedIndex = index;
                        });
                      },
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(
                            Icons.home_rounded,
                            color: primaryDark,
                          ),
                          label: 'Trang chủ',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.insights_rounded),
                          selectedIcon: Icon(
                            Icons.insights_rounded,
                            color: primaryDark,
                          ),
                          label: 'Thống kê',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.book_outlined),
                          selectedIcon: Icon(
                            Icons.book_rounded,
                            color: primaryDark,
                          ),
                          label: 'Nhật ký',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.person_outline),
                          selectedIcon: Icon(
                            Icons.person_rounded,
                            color: primaryDark,
                          ),
                          label: 'Hồ sơ',
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 10, left: 4),
                    child: Tooltip(
                      message: 'Thêm nhanh (+): Quét món, Ghi chữ, Thủ công, Tiện ích AI...',
                      child: InkWell(
                        onTap: _showQuickAddHub,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFF059669)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: primary.withValues(alpha: 0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
