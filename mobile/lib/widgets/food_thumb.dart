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

/// Anh xa dong bo (zero async delay) tu ten thanh phan / nguyen lieu / mon an sang anh asset rieng.
/// Tach 3 tang:
/// 1) `_rawNoodleOrShellRules`: nguyen lieu so che de tranh nham voi mon to (vd: "Banh pho tuoi" != "Pho bo").
/// 2) `_dishRules`: uu tien khop MON AN hoan chinh (vd: "Bun bo than nac" -> to bun bo, khong phai bun trang).
/// 3) `OfflineFoods.matchClassIdSync`: 88 mon dataset goc.
/// 4) `_ingredientRules`: nguyen lieu don le / do cham / rau cu.
class IngredientPhotoResolver {
  static const List<(List<String> keys, String asset)> _rawPartRules = [
    (['vỏ bánh mì'], 'assets/ing_thumbs/vo_banh_mi.jpg'),
    (['bánh phở tươi', 'bánh phở khô'], 'assets/ing_thumbs/banh_pho.jpg'),
    (['sợi hủ tiếu', 'sợi mì vàng', 'sợi mì quảng', 'sợi miến'], 'assets/ing_thumbs/soi_mi.jpg'),
    (['bún tươi', 'bún lá', 'bún khô'], 'assets/ing_thumbs/bun_tuoi.jpg'),
    (['bột gạo pha', 'bột gạo nghệ'], 'assets/ing_thumbs/vo_banh_xeo.jpg'),
    (['lá bánh bột gạo'], 'assets/food_thumbs/2.jpg'),
    (['bột năng'], 'assets/ing_thumbs/bot_nang_banh_loc.jpg'),
    (['bánh tráng nướng', 'đậu phộng'], 'assets/ing_thumbs/banh_trang_nuong.jpg'),
    (['bánh tráng'], 'assets/ing_thumbs/banh_trang.jpg'),
  ];

  static const List<(List<String> keys, String asset)> _dishRules = [
    (['cà phê'], 'assets/menu_thumbs/ca_phe_sua_da.jpg'),
    (['trà sữa'], 'assets/menu_thumbs/tra_sua.jpg'),
    (['matcha'], 'assets/menu_thumbs/matcha_latte.jpg'),
    (['nước ép cam', 'nước ép'], 'assets/menu_thumbs/nuoc_ep_cam.jpg'),
    (['sinh tố'], 'assets/menu_thumbs/sinh_to_bo.jpg'),
    (['sữa chua'], 'assets/menu_thumbs/sua_chua.jpg'),
    (['sữa đậu nành'], 'assets/menu_thumbs/sua_dau_nanh.jpg'),
    (['sữa tươi'], 'assets/menu_thumbs/sua_tuoi.jpg'),
    (['cháo yến mạch', 'yến mạch'], 'assets/menu_thumbs/yen_mach.jpg'),
    (['cơm tấm'], 'assets/food_thumbs/26.jpg'),
    (['bánh mì ốp la'], 'assets/menu_thumbs/banh_mi_op_la.jpg'),
    (['bánh mì'], 'assets/food_thumbs/18.jpg'),
    (['bánh bao'], 'assets/menu_thumbs/banh_bao.jpg'),
    (['bánh giò'], 'assets/menu_thumbs/banh_gio.jpg'),
    (['bánh bèo'], 'assets/menu_thumbs/banh_beo.jpg'),
    (['bánh cuốn'], 'assets/food_thumbs/2.jpg'),
    (['bánh xèo'], 'assets/food_thumbs/7.jpg'),
    (['gỏi cuốn'], 'assets/food_thumbs/33.jpg'),
    (['chả giò', 'nem rán'], 'assets/food_thumbs/23.jpg'),
    (['nem chua'], 'assets/menu_thumbs/nem_chua_ran.jpg'),
    (['phở gà'], 'assets/menu_thumbs/pho_ga.jpg'),
    (['phở bò', 'phở '], 'assets/food_thumbs/46.jpg'),
    (['bún bò'], 'assets/food_thumbs/12.jpg'),
    (['bún chả', 'bún thịt nướng', 'bún thịt heo nướng'], 'assets/food_thumbs/13.jpg'),
    (['bún đậu'], 'assets/food_thumbs/14.jpg'),
    (['bún riêu'], 'assets/food_thumbs/22.jpg'),
    (['bún mọc'], 'assets/food_thumbs/62.jpg'),
    (['bún mắm'], 'assets/food_thumbs/15.jpg'),
    (['bún cá'], 'assets/menu_thumbs/ca_dieu_hong_hap.jpg'),
    (['mì quảng'], 'assets/food_thumbs/60.jpg'),
    (['hủ tiếu'], 'assets/food_thumbs/36.jpg'),
    (['bánh canh cua'], 'assets/food_thumbs/58.jpg'),
    (['bánh canh'], 'assets/food_thumbs/0.jpg'),
    (['cao lầu'], 'assets/food_thumbs/59.jpg'),
    (['ramen'], 'assets/menu_thumbs/ramen.jpg'),
    (['mì ý', 'spaghetti'], 'assets/menu_thumbs/mi_y_bo_bam.jpg'),
    (['kimbap'], 'assets/menu_thumbs/kimbap.jpg'),
    (['sushi'], 'assets/menu_thumbs/sushi.jpg'),
    (['miến gà', 'miến trộn', 'miến măng'], 'assets/menu_thumbs/mien_ga.jpg'),
    (['lẩu thái'], 'assets/food_thumbs/39.jpg'),
    (['súp cua'], 'assets/food_thumbs/67.jpg'),
    (['xôi nếp', 'xôi xéo', 'xôi gà', 'xôi gấc'], 'assets/food_thumbs/57.jpg'),
    (['cá diêu hồng', 'cá lóc hấp', 'cá thu hấp', 'cá phi lê hấp', 'cá hấp'], 'assets/menu_thumbs/ca_dieu_hong_hap.jpg'),
    (['cá thu sốt cà', 'cá sốt cà'], 'assets/food_thumbs/17.jpg'),
    (['cá kho', 'cá basa kho', 'cá basa áp chảo'], 'assets/menu_thumbs/ca_kho_to.jpg'),
    (['cá hồi'], 'assets/menu_thumbs/ca_hoi_nuong.jpg'),
    (['canh chua'], 'assets/menu_thumbs/canh_chua.jpg'),
    (['khổ qua', 'mướp đắng'], 'assets/food_thumbs/37.jpg'),
    (['đậu hũ sốt cà', 'đậu hũ nhồi thịt sốt cà', 'đậu phụ sốt cà'], 'assets/menu_thumbs/dau_hu_sot_ca.jpg'),
    (['đậu hũ sốt nấm', 'đậu hũ non', 'đậu hũ nhồi thịt'], 'assets/ing_thumbs/dau_hu.jpg'),
    (['sườn xào chua ngọt'], 'assets/menu_thumbs/suon_xao_chua_ngot.jpg'),
    (['sườn heo non', 'sườn nướng'], 'assets/food_thumbs/54.jpg'),
    (['thịt kho tàu', 'thịt kho trứng'], 'assets/food_thumbs/53.jpg'),
    (['gà rang', 'gà kho gừng'], 'assets/menu_thumbs/ga_rang_gung.jpg'),
    (['gà luộc lá', 'thịt gà luộc', 'gà nướng mật ong', 'cơm gà'], 'assets/food_thumbs/63.jpg'),
    (['ức gà'], 'assets/menu_thumbs/uc_ga_ap_chao.jpg'),
    (['bò kho'], 'assets/food_thumbs/20.jpg'),
    (['bò xào'], 'assets/menu_thumbs/bo_xao_nam.jpg'),
    (['bò lúc lắc', 'bò thăn cuộn', 'bò cuộn', 'bít tết', 'steak'], 'assets/menu_thumbs/bo_bit_tet.jpg'),
    (['salad'], 'assets/menu_thumbs/salad_uc_ga.jpg'),
    (['bắp cải'], 'assets/menu_thumbs/bap_cai_luoc.jpg'),
    (['rau muống xào'], 'assets/menu_thumbs/rau_muong_xao.jpg'),
    (['canh cải'], 'assets/menu_thumbs/canh_cai_ngot.jpg'),
    (['canh bí', 'súp bí đỏ'], 'assets/menu_thumbs/canh_bi_do.jpg'),
    (['cháo sườn', 'cháo đậu xanh', 'cháo cá', 'cháo '], 'assets/menu_thumbs/chao_suon.jpg'),
    (['thịt thăn heo', 'thịt nạc thăn'], 'assets/ing_thumbs/gio_heo.jpg'),
    (['khoai lang'], 'assets/menu_thumbs/khoai_lang.jpg'),
    (['trứng gà luộc'], 'assets/ing_thumbs/trung_luoc.jpg'),
    (['trứng cuộn'], 'assets/ing_thumbs/trung_chien.jpg'),
    (['tôm tươi rim'], 'assets/ing_thumbs/tom_luoc.jpg'),
    (['khoai tây chiên'], 'assets/food_thumbs/38.jpg'),
    (['bắp ngọt', 'ngô luộc', 'bắp luộc'], 'assets/menu_thumbs/bap_ngo.jpg'),
    (['vịt lộn'], 'assets/menu_thumbs/trung_vit_lon.jpg'),
    (['ổi'], 'assets/ing_thumbs/oi.jpg'),
    (['táo xanh', 'táo đỏ', 'quả táo'], 'assets/food_thumbs/1000.jpg'),
    (['cam tươi', 'cam vàng', 'quả cam'], 'assets/food_thumbs/1013.jpg'),
    (['quả lê', 'trái lê', 'lê tươi'], 'assets/food_thumbs/1015.jpg'),
    (['đu đủ'], 'assets/ing_thumbs/du_du.jpg'),
    (['bưởi'], 'assets/ing_thumbs/buoi.jpg'),
  ];

  static const List<(List<String> keys, String asset)> _ingredientRules = [
    (['cá basa', 'cá lóc'], 'assets/menu_thumbs/ca_kho_to.jpg'),
    (['cải ngọt', 'rau cải'], 'assets/menu_thumbs/canh_cai_ngot.jpg'),
    (['bí xanh', 'bí đỏ'], 'assets/menu_thumbs/canh_bi_do.jpg'),
    (['cà chua', 'tương cà'], 'assets/ing_thumbs/ca_chua.jpg'),
    (['nước dừa'], 'assets/ing_thumbs/nuoc_dua.jpg'),
    (['chanh'], 'assets/ing_thumbs/chanh_tuoi.jpg'),
    (['khoai tây'], 'assets/ing_thumbs/khoai_tay.jpg'),
    (['bắp mỹ', 'bắp non'], 'assets/menu_thumbs/bap_ngo.jpg'),
    (['măng tây'], 'assets/ing_thumbs/mang_tay.jpg'),
    (['bông cải'], 'assets/food_thumbs/10.jpg'),
    (['nấm đùi gà', 'nấm hương', 'nấm đông cô', 'nấm rơm', 'nấm'], 'assets/ing_thumbs/nam_tuoi.jpg'),
    (['dứa', 'thơm'], 'assets/food_thumbs/1016.jpg'),
    (['cơm trắng', 'cơm gạo lứt', 'gạo lứt', 'gạo tẻ', 'gạo tấm', 'cơm nấu', 'cơm rang'], 'assets/ing_thumbs/com_trang.jpg'),
    (['gạo nếp'], 'assets/food_thumbs/57.jpg'),
    (['bì heo', 'bì lợn', 'trộn thính'], 'assets/ing_thumbs/bi_heo.jpg'),
    (['chả trứng'], 'assets/ing_thumbs/cha_trung.jpg'),
    (['chả lụa', 'chả bò', 'chả cốm', 'chả cá', 'chả quế'], 'assets/ing_thumbs/cha_lua.jpg'),
    (['trứng ốp la', 'trứng gà ốp'], 'assets/ing_thumbs/trung_op_la.jpg'),
    (['trứng vịt', 'trứng cút', 'trứng luộc', 'trứng gà luộc', 'trứng kho'], 'assets/ing_thumbs/trung_luoc.jpg'),
    (['trứng'], 'assets/ing_thumbs/trung_chien.jpg'),
    (['sườn nướng', 'sườn non', 'sườn heo', 'heo nướng', 'chả heo nướng', 'nạc nọng'], 'assets/ing_thumbs/suon_nuong.jpg'),
    (['bắp bò', 'nạm', 'gân hầm', 'thịt bò'], 'assets/ing_thumbs/thit_bo.jpg'),
    (['chân giò', 'giò heo', 'heo luộc'], 'assets/ing_thumbs/gio_heo.jpg'),
    (['thịt băm', 'mộc nhĩ'], 'assets/ing_thumbs/nhan_thit_bam.jpg'),
    (['ba chỉ', 'xá xíu', 'lạp xưởng'], 'assets/ing_thumbs/thit_ba_chi.jpg'),
    (['thịt gà', 'đùi gà', 'gà ta', 'gà xé'], 'assets/ing_thumbs/thit_ga.jpg'),
    (['thịt', 'đạm chính'], 'assets/ing_thumbs/suon_nuong.jpg'),
    (['tôm'], 'assets/ing_thumbs/tom_luoc.jpg'),
    (['riêu cua', 'cua đồng'], 'assets/ing_thumbs/rieu_cua.jpg'),
    (['đậu hũ', 'đậu phụ'], 'assets/ing_thumbs/dau_hu.jpg'),
    (['đậu xanh', 'đậu cô ve'], 'assets/ing_thumbs/dau_xanh.jpg'),
    (['đồ chua', 'ngâm chua', 'me vắt'], 'assets/ing_thumbs/do_chua.jpg'),
    (['dưa leo', 'dưa chuột'], 'assets/ing_thumbs/dua_leo.jpg'),
    (['cà rốt', 'đậu hà lan'], 'assets/ing_thumbs/ca_rot_rau_cu.jpg'),
    (['bánh phở'], 'assets/ing_thumbs/banh_pho.jpg'),
    (['bún'], 'assets/ing_thumbs/bun_tuoi.jpg'),
    (['miến', 'sợi mì'], 'assets/ing_thumbs/soi_mi.jpg'),
    (['pate', 'sốt bơ', 'dầu ô liu'], 'assets/ing_thumbs/pate.jpg'),
    (['nước dùng', 'nước nhân', 'nước sốt', 'nước kho', 'sả', 'hoa hồi'], 'assets/ing_thumbs/nuoc_dung.jpg'),
    (['hành phi', 'mỡ hành', 'hành tím', 'hành ngò', 'tỏi', 'tiêu'], 'assets/ing_thumbs/hanh_phi.jpg'),
    (['nước mắm', 'nước chấm', 'tương chấm', 'mắm nêm', 'mắm tôm'], 'assets/ing_thumbs/nuoc_mam.jpg'),
    (['giá đỗ', 'giá trụng', 'rau sống', 'cải xanh', 'rau muống', 'rau thơm', 'kinh giới', 'hoa chuối', 'xà lách', 'rau củ', 'rau'], 'assets/ing_thumbs/rau_song.jpg'),
  ];

  static String? _matchList(
    String low,
    List<(List<String> keys, String asset)> rules,
  ) {
    for (final rule in rules) {
      for (final k in rule.$1) {
        if (low.contains(k)) return rule.$2;
      }
    }
    return null;
  }

  /// Tra ve duong dan asset anh rieng cho thanh phan / mon an, hoac null neu chua co.
  static String? assetForName(String rawName) {
    final low = rawName.trim().toLowerCase();
    if (low.isEmpty) return null;

    final rawHit = _matchList(low, _rawPartRules);
    if (rawHit != null) return rawHit;

    final dishHit = _matchList(low, _dishRules);
    if (dishHit != null) return dishHit;

    final classId = OfflineFoods.matchClassIdSync(rawName);
    if (classId != null) {
      return 'assets/food_thumbs/$classId.jpg';
    }

    return _matchList(low, _ingredientRules);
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
