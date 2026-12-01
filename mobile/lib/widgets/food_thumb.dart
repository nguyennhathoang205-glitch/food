import 'package:flutter/material.dart';

import '../services/offline_service.dart' show OfflineFoods;

/// Anh thu nho cua mon an / trai cay, lay tu `assets/food_thumbs/<classId>.jpg`.
/// Khong co anh thi hien icon thay the, nen app khong loi khi thieu anh.
class FoodThumb extends StatelessWidget {
  final int classId;
  final double size;

  const FoodThumb({super.key, required this.classId, this.size = 48});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.25);

    return ClipRRect(
      borderRadius: radius,
      child: Image.asset(
        'assets/food_thumbs/$classId.jpg',
        width: size,
        height: size,
        fit: BoxFit.cover,
        cacheWidth: (size * 3).round(),
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFFECFDF5),
            borderRadius: radius,
          ),
          child: Icon(
            Icons.restaurant_rounded,
            size: size * 0.5,
            color: const Color(0xFF10B981),
          ),
        ),
      ),
    );
  }
}

/// Anh xa dong bo (zero async delay) tu ten thanh phan / nguyen lieu sang anh asset rieng.
class IngredientPhotoResolver {
  static const List<(List<String> keys, String asset)> _rules = [
    (['cơm trắng', 'gạo tấm', 'cơm nấu', 'cơm rang'], 'assets/ing_thumbs/com_trang.jpg'),
    (['gạo nếp'], 'assets/food_thumbs/57.jpg'),
    (['bì heo', 'bì lợn', 'trộn thính'], 'assets/ing_thumbs/bi_heo.jpg'),
    (['chả trứng'], 'assets/ing_thumbs/cha_trung.jpg'),
    (['chả giò', 'nem rán'], 'assets/ing_thumbs/cha_gio.jpg'),
    (['chả lụa', 'chả bò', 'chả cốm', 'chả cá', 'chả quế'], 'assets/ing_thumbs/cha_lua.jpg'),
    (['trứng ốp la', 'trứng gà ốp'], 'assets/ing_thumbs/trung_op_la.jpg'),
    (['trứng vịt', 'trứng cút', 'trứng luộc', 'trứng gà luộc', 'trứng kho'], 'assets/ing_thumbs/trung_luoc.jpg'),
    (['trứng'], 'assets/ing_thumbs/trung_chien.jpg'),
    (['sườn nướng', 'heo nướng', 'chả heo nướng', 'nạc nọng'], 'assets/ing_thumbs/suon_nuong.jpg'),
    (['bắp bò', 'nạm', 'gân hầm', 'thịt bò'], 'assets/ing_thumbs/thit_bo.jpg'),
    (['chân giò', 'giò heo', 'heo luộc'], 'assets/ing_thumbs/gio_heo.jpg'),
    (['thịt băm', 'mộc nhĩ'], 'assets/ing_thumbs/nhan_thit_bam.jpg'),
    (['ba chỉ', 'thịt kho', 'xá xíu', 'lạp xưởng'], 'assets/ing_thumbs/thit_ba_chi.jpg'),
    (['thịt gà', 'gà xé'], 'assets/ing_thumbs/thit_ga.jpg'),
    (['thịt', 'đạm chính'], 'assets/ing_thumbs/suon_nuong.jpg'),
    (['tôm'], 'assets/ing_thumbs/tom_luoc.jpg'),
    (['riêu cua', 'cua đồng'], 'assets/ing_thumbs/rieu_cua.jpg'),
    (['đậu hũ', 'đậu phụ'], 'assets/ing_thumbs/dau_hu.jpg'),
    (['đậu xanh'], 'assets/ing_thumbs/dau_xanh.jpg'),
    (['đồ chua', 'ngâm chua'], 'assets/ing_thumbs/do_chua.jpg'),
    (['dưa leo', 'dưa chuột'], 'assets/ing_thumbs/dua_leo.jpg'),
    (['cà rốt', 'đậu hà lan'], 'assets/ing_thumbs/ca_rot_rau_cu.jpg'),
    (['bánh phở'], 'assets/ing_thumbs/banh_pho.jpg'),
    (['bún'], 'assets/ing_thumbs/bun_tuoi.jpg'),
    (['hủ tiếu', 'sợi mì', 'mì quảng', 'miến', 'bánh canh'], 'assets/ing_thumbs/soi_mi.jpg'),
    (['vỏ bánh mì'], 'assets/ing_thumbs/vo_banh_mi.jpg'),
    (['bột gạo nghệ'], 'assets/ing_thumbs/vo_banh_xeo.jpg'),
    (['lá bánh bột gạo'], 'assets/food_thumbs/2.jpg'),
    (['bột năng'], 'assets/ing_thumbs/bot_nang_banh_loc.jpg'),
    (['bánh tráng nướng', 'đậu phộng'], 'assets/ing_thumbs/banh_trang_nuong.jpg'),
    (['bánh tráng'], 'assets/ing_thumbs/banh_trang.jpg'),
    (['pate', 'sốt bơ'], 'assets/ing_thumbs/pate.jpg'),
    (['nước dùng', 'nước nhân', 'nước sốt', 'nước kho'], 'assets/ing_thumbs/nuoc_dung.jpg'),
    (['hành phi', 'mỡ hành'], 'assets/ing_thumbs/hanh_phi.jpg'),
    (['nước mắm', 'nước chấm', 'tương chấm', 'mắm nêm', 'mắm tôm'], 'assets/ing_thumbs/nuoc_mam.jpg'),
    (['giá đỗ', 'giá trụng', 'rau sống', 'rau cải', 'cải xanh', 'rau muống', 'rau thơm', 'kinh giới', 'hoa chuối', 'xà lách', 'rau củ', 'rau'], 'assets/ing_thumbs/rau_song.jpg'),
  ];

  /// Tra ve duong dan asset anh rieng cho thanh phan / mon an, hoac null neu chua co.
  static String? assetForName(String rawName) {
    final low = rawName.trim().toLowerCase();
    if (low.isEmpty) return null;
    for (final rule in _rules) {
      for (final k in rule.$1) {
        if (low.contains(k)) return rule.$2;
      }
    }
    final classId = OfflineFoods.matchClassIdSync(rawName);
    if (classId != null) {
      return 'assets/food_thumbs/$classId.jpg';
    }
    return null;
  }
}

/// Hien thi anh rieng cho tung thanh phan mon an tu `IngredientPhotoResolver`.
class IngredientThumb extends StatelessWidget {
  final String name;
  final double size;
  final IconData fallbackIcon;
  final Color fallbackColor;

  const IngredientThumb({
    super.key,
    required this.name,
    this.size = 44,
    this.fallbackIcon = Icons.restaurant_rounded,
    this.fallbackColor = const Color(0xFF10B981),
  });

  @override
  Widget build(BuildContext context) {
    final asset = IngredientPhotoResolver.assetForName(name);
    final radius = BorderRadius.circular(size * 0.25);

    if (asset != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => _fallback(radius),
        ),
      );
    }
    return _fallback(radius);
  }

  Widget _fallback(BorderRadius radius) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: fallbackColor.withValues(alpha: 0.12),
      borderRadius: radius,
    ),
    child: Icon(
      fallbackIcon,
      size: size * 0.52,
      color: fallbackColor,
    ),
  );
}
