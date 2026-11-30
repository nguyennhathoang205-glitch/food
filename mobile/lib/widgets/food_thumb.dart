import 'package:flutter/material.dart';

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
