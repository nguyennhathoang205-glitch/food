import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../core/explorer_catalog_data.dart' show foldVietnameseText;
import '../models/models.dart';
import '../services/offline_service.dart';
import '../services/offline_warnings.dart';
import 'food_thumb.dart';
import 'meal_slot_picker.dart';

/// Man hinh ket qua khi KHONG CO MANG: AI chay tren may goi y mon (da chon san mon
/// co diem cao nhat), hien kcal + canh bao di ung/benh ly tu ho so da luu tren may,
/// cho chinh khau phan roi tra ve [MealEntry] de luu bua (tu dong dong bo khi co mang).
///
/// [suggestedScores] (tuy chon) la do tin cay 0..1 tuong ung tung id trong [suggestedIds].
Future<MealEntry?> showOfflineFoodPicker(
  BuildContext context, {
  List<int> suggestedIds = const [],
  List<double> suggestedScores = const [],
}) {
  return showModalBottomSheet<MealEntry>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _OfflineFoodSheet(
      suggestedIds: suggestedIds,
      suggestedScores: suggestedScores,
    ),
  );
}

class _OfflineFoodSheet extends StatefulWidget {
  final List<int> suggestedIds;
  final List<double> suggestedScores;

  const _OfflineFoodSheet({
    this.suggestedIds = const [],
    this.suggestedScores = const [],
  });

  @override
  State<_OfflineFoodSheet> createState() => _OfflineFoodSheetState();
}

class _OfflineFoodSheetState extends State<_OfflineFoodSheet> {
  List<OfflineFood> _all = [];
  String _query = '';
  OfflineFood? _selected;
  double _scale = 1.0;
  bool _loaded = false;
  Map<String, List<String>>? _profile;
  bool _profileLoaded = false;

  OfflineFood? _byId(int id) {
    for (final f in _all) {
      if (f.classId == id) return f;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();

    OfflineHealth.load().then((p) {
      if (!mounted) return;
      setState(() {
        _profile = p;
        _profileLoaded = true;
      });
    });

    OfflineFoods.loadAllSearchable().then((foods) {
      if (!mounted) return;
      setState(() {
        _all = List<OfflineFood>.of(foods)
          ..sort((a, b) => a.nameVi.compareTo(b.nameVi));
        _loaded = true;
        for (final id in widget.suggestedIds) {
          final hit = _byId(id);
          if (hit != null) {
            _selected = hit;
            break;
          }
        }
      });
    });
  }

  Future<void> _save() async {
    final f = _selected;
    if (f == null) return;
    final slot = await pickMealSlot(context);
    if (slot == null || !mounted) return;
    Navigator.pop(
      context,
      MealEntry(
        name: f.nameVi,
        mealType: slot,
        time: DateTime.now(),
        portionG: (f.portionG * _scale).round(),
        calories: f.calories * _scale,
        proteinG: f.proteinG * _scale,
        fatG: f.fatG * _scale,
        carbsG: f.carbsG * _scale,
      ),
    );
  }

  // Top goi y (toi da 3) de bam doi mon nhanh.
  Widget _suggestionChips() {
    final chips = <Widget>[];

    for (var i = 0; i < widget.suggestedIds.length && chips.length < 3; i++) {
      final food = _byId(widget.suggestedIds[i]);
      if (food == null) continue;

      final score = i < widget.suggestedScores.length
          ? ' ${(widget.suggestedScores[i] * 100).round()}%'
          : '';
      final on = _selected?.classId == food.classId;

      chips.add(
        ChoiceChip(
          label: Text('${food.nameVi}$score'),
          selected: on,
          onSelected: (_) => setState(() {
            _selected = food;
            _scale = 1.0;
          }),
        ),
      );
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '🤖 AI trên máy nhận diện (đã chọn sẵn món đầu tiên, bạn có thể đổi):',
            style: TextStyle(fontSize: 11, color: Color(0xFF047857)),
          ),
          const SizedBox(height: 4),
          Wrap(spacing: 8, runSpacing: 0, children: chips),
        ],
      ),
    );
  }

  Widget _warningTile(OfflineWarning w) {
    final red = w.level == 'red';
    final color = red ? const Color(0xFFD32F2F) : const Color(0xFFB45309);
    final bg = red ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            red ? Icons.dangerous_rounded : Icons.warning_amber_rounded,
            color: color,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              w.message,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _warnings(OfflineFood sel) {
    final profile = _profile;

    if (!_profileLoaded) return const SizedBox.shrink();

    if (profile == null) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 6),
        child: Text(
          'Chưa có hồ sơ sức khỏe lưu trên máy. Hãy mở app khi có mạng một lần '
          'để đồng bộ, lần sau offline vẫn có cảnh báo dị ứng.',
          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
        ),
      );
    }

    final list = OfflineHealth.check(profile, sel, _scale);
    final hasProfile = profile.values.any((v) => v.isNotEmpty);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 130),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...list.map(_warningTile),
            if (list.isEmpty && hasProfile)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'Không có cảnh báo nào từ hồ sơ sức khỏe của bạn.',
                  style: TextStyle(fontSize: 11, color: Color(0xFF047857)),
                ),
              ),
            if (hasProfile)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  OfflineHealth.disclaimer,
                  style: TextStyle(fontSize: 10, color: Color(0xFF64748B)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = foldVietnameseText(_query);
    final shown = q.isEmpty
        ? _all
        : _all.where((f) => foldVietnameseText(f.nameVi).contains(q)).toList();
    final sel = _selected;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.82,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  const Icon(Icons.cloud_off_rounded, color: Color(0xFFB45309)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Chế độ offline · AI & kho ${_all.length} món trên máy',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 14.5,
                            color: accent,
                          ),
                        ),
                        const Text(
                          'Lưu ngay không cần 3G/4G, tự đồng bộ khi có mạng lại',
                          style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
              child: TextField(
                decoration: InputDecoration(
                  hintText: 'Tìm món khác (vd: cơm tấm, phở...)',
                  prefixIcon: const Icon(Icons.search_rounded),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (_loaded) _suggestionChips(),
            Expanded(
              child: !_loaded
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: shown.length,
                      itemBuilder: (_, i) {
                        final f = shown[i];
                        final on = sel?.nameVi == f.nameVi &&
                            sel?.classId == f.classId;
                        return ListTile(
                          dense: true,
                          selected: on,
                          selectedTileColor: const Color(0xFFECFDF5),
                          leading: IngredientThumb(name: f.nameVi, size: 44),
                          title: Text(
                            f.nameVi,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${f.calories.round()} kcal · ${f.portionG} g/phần',
                          ),
                          trailing: on
                              ? const Icon(Icons.check_circle_rounded,
                                  color: primary)
                              : null,
                          onTap: () => setState(() {
                            _selected = f;
                            _scale = 1.0;
                          }),
                        );
                      },
                    ),
            ),
            if (sel != null)
              Container(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _warnings(sel),
                    Text(
                      '${sel.nameVi}: ${(sel.calories * _scale).round()} kcal · '
                      '${(sel.portionG * _scale).round()} g',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Đạm ${(sel.proteinG * _scale).round()}g · '
                      'Béo ${(sel.fatG * _scale).round()}g · '
                      'Tinh bột ${(sel.carbsG * _scale).round()}g '
                      '(khẩu phần ước tính theo phần chuẩn, chỉnh bằng thanh trượt)',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    Slider(
                      value: _scale,
                      min: 0.5,
                      max: 2.0,
                      divisions: 6,
                      label: '${(_scale * 100).round()}%',
                      onChanged: (v) => setState(() => _scale = v),
                    ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _save,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Thêm vào bữa'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
