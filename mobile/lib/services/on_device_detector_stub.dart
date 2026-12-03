import 'dart:typed_data';

class OnDeviceDetection {
  final int classId;
  final double score;
  final double x1;
  final double y1;
  final double x2;
  final double y2;

  const OnDeviceDetection(
    this.classId,
    this.score, {
    this.x1 = 0.08,
    this.y1 = 0.08,
    this.x2 = 0.92,
    this.y2 = 0.92,
  });
}

class OnDeviceDetector {
  /// Web khong chay duoc TFLite.
  static bool get isSupported => false;

  static Future<List<OnDeviceDetection>> detect(Uint8List imageBytes) async =>
      const [];
}

