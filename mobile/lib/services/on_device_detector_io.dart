import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class OnDeviceDetection {
  final int classId;
  final double score;
  final double x1; // toa do chuan hoa 0..1 theo anh goc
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

class LetterboxMeta {
  final int origW;
  final int origH;
  final double newW;
  final double newH;
  final double padX;
  final double padY;
  final int targetW;
  final int targetH;

  const LetterboxMeta({
    required this.origW,
    required this.origH,
    required this.newW,
    required this.newH,
    required this.padX,
    required this.padY,
    required this.targetW,
    required this.targetH,
  });
}

class _PreprocessedFrame {
  final Uint8List inputBytes;
  final LetterboxMeta meta;

  const _PreprocessedFrame({required this.inputBytes, required this.meta});
}

/// Chay model YOLO (da xuat sang TFLite) truc tiep tren iOS/Android.
/// Ho tro dong thoi ca 2 model:
/// - assets/models/food_detector.tflite (68 mon an Viet, classId 0..67)
/// - assets/models/fruit_detector.tflite (20 loai trai cay, classId 1000..1019)
class OnDeviceDetector {
  static const _foodModelAsset = 'assets/models/food_detector.tflite';
  static const _fruitModelAsset = 'assets/models/fruit_detector.tflite';
  static const _fruitIdOffset = 1000;
  static const _scoreThreshold = 0.26;
  static const _sameClassIouThreshold = 0.48;
  static const _crossClassIouThreshold = 0.72;
  static const _maxDetections = 6;

  static Interpreter? _foodInterpreter;
  static IsolateInterpreter? _foodIsolate;
  static bool _foodFailed = false;

  static Interpreter? _fruitInterpreter;
  static IsolateInterpreter? _fruitIsolate;
  static bool _fruitFailed = false;

  static bool get isSupported => true;

  static Future<(Interpreter, IsolateInterpreter)?> _ensureFood() async {
    if (_foodInterpreter != null && _foodIsolate != null) {
      return (_foodInterpreter!, _foodIsolate!);
    }
    if (_foodFailed) return null;
    try {
      final opts = InterpreterOptions()..threads = 4;
      final interp = await Interpreter.fromAsset(_foodModelAsset, options: opts);
      final iso = await IsolateInterpreter.create(
        address: interp.address,
        debugName: 'FoodTfliteIsolate',
      );
      _foodInterpreter = interp;
      _foodIsolate = iso;
      return (interp, iso);
    } catch (_) {
      _foodFailed = true;
      return null;
    }
  }

  static Future<(Interpreter, IsolateInterpreter)?> _ensureFruit() async {
    if (_fruitInterpreter != null && _fruitIsolate != null) {
      return (_fruitInterpreter!, _fruitIsolate!);
    }
    if (_fruitFailed) return null;
    try {
      final opts = InterpreterOptions()..threads = 4;
      final interp = await Interpreter.fromAsset(_fruitModelAsset, options: opts);
      final iso = await IsolateInterpreter.create(
        address: interp.address,
        debugName: 'FruitTfliteIsolate',
      );
      _fruitInterpreter = interp;
      _fruitIsolate = iso;
      return (interp, iso);
    } catch (_) {
      _fruitFailed = true;
      return null;
    }
  }

  static LetterboxMeta computeLetterboxMeta(
    int origW,
    int origH,
    int targetW,
    int targetH,
  ) {
    final safeW = math.max(1, origW);
    final safeH = math.max(1, origH);
    final scale = math.min(targetW / safeW, targetH / safeH);
    final newW = math.max(1.0, (safeW * scale).roundToDouble());
    final newH = math.max(1.0, (safeH * scale).roundToDouble());
    final padX = (targetW - newW) / 2.0;
    final padY = (targetH - newH) / 2.0;
    return LetterboxMeta(
      origW: safeW,
      origH: safeH,
      newW: newW,
      newH: newH,
      padX: padX,
      padY: padY,
      targetW: targetW,
      targetH: targetH,
    );
  }

  static _PreprocessedFrame? _preprocessInIsolate(
    Uint8List imageBytes,
    int targetW,
    int targetH,
    bool isNchw,
  ) {
    final rawDecoded = img.decodeImage(imageBytes);
    if (rawDecoded == null) return null;
    // Xoay anh theo EXIF de khop 100% voi ui.instantiateImageCodec tren iPhone/Android.
    final decoded = img.bakeOrientation(rawDecoded);

    final meta = computeLetterboxMeta(
      decoded.width,
      decoded.height,
      targetW,
      targetH,
    );
    final resized = img.copyResize(
      decoded,
      width: meta.newW.round(),
      height: meta.newH.round(),
      interpolation: img.Interpolation.linear,
    );
    final padX = meta.padX.round();
    final padY = meta.padY.round();
    final resW = resized.width;
    final resH = resized.height;

    final floatInput = Float32List(targetW * targetH * 3);
    final planeSize = targetW * targetH;
    const padVal = 114.0 / 255.0;

    if (isNchw) {
      floatInput.fillRange(0, floatInput.length, padVal);
      for (var y = 0; y < resH; y++) {
        final dstY = padY + y;
        if (dstY < 0 || dstY >= targetH) continue;
        for (var x = 0; x < resW; x++) {
          final dstX = padX + x;
          if (dstX < 0 || dstX >= targetW) continue;
          final p = resized.getPixel(x, y);
          final idx = dstY * targetW + dstX;
          floatInput[idx] = p.rNormalized.toDouble();
          floatInput[planeSize + idx] = p.gNormalized.toDouble();
          floatInput[2 * planeSize + idx] = p.bNormalized.toDouble();
        }
      }
    } else {
      floatInput.fillRange(0, floatInput.length, padVal);
      for (var y = 0; y < resH; y++) {
        final dstY = padY + y;
        if (dstY < 0 || dstY >= targetH) continue;
        for (var x = 0; x < resW; x++) {
          final dstX = padX + x;
          if (dstX < 0 || dstX >= targetW) continue;
          final p = resized.getPixel(x, y);
          final base = (dstY * targetW + dstX) * 3;
          floatInput[base] = p.rNormalized.toDouble();
          floatInput[base + 1] = p.gNormalized.toDouble();
          floatInput[base + 2] = p.bNormalized.toDouble();
        }
      }
    }

    return _PreprocessedFrame(
      inputBytes: floatInput.buffer.asUint8List(),
      meta: meta,
    );
  }

  /// Giai ma tensor dau ra YOLO ([1, C, N] hoac [1, N, C]) sang danh sach
  /// [OnDeviceDetection] voi toa do chuan hoa 0..1 tren anh goc.
  static List<OnDeviceDetection> decodeYoloOutput(
    Float32List flatOut,
    List<int> outShape,
    LetterboxMeta meta, {
    int idOffset = 0,
    double scoreThreshold = _scoreThreshold,
    double sameClassIou = _sameClassIouThreshold,
    double crossClassIou = _crossClassIouThreshold,
    int maxDetections = _maxDetections,
  }) {
    if (outShape.length < 3) return const [];
    final dim1 = outShape[1];
    final dim2 = outShape[2];
    final channelFirst = dim1 < dim2;
    final channels = channelFirst ? dim1 : dim2;
    final anchors = channelFirst ? dim2 : dim1;
    final numClasses = channels - 4;
    if (numClasses <= 0 || flatOut.length < channels * anchors) {
      return const [];
    }

    double at(int c, int n) =>
        channelFirst ? flatOut[c * anchors + n] : flatOut[n * channels + c];

    // Phat hien don vi toa do (0..1 hay 0..640 pixel)
    var maxCoord = 0.0;
    final probeCount = math.min(anchors, 40);
    for (var n = 0; n < probeCount; n++) {
      for (var k = 0; k < 4; k++) {
        final v = at(k, n).abs();
        if (v > maxCoord) maxCoord = v;
      }
    }
    final isPixelCoords = maxCoord > 2.0;

    final cands = <OnDeviceDetection>[];
    for (var n = 0; n < anchors; n++) {
      var best = -1;
      var bestScore = 0.0;
      for (var c = 0; c < numClasses; c++) {
        final s = at(4 + c, n);
        if (s > bestScore) {
          bestScore = s;
          best = c;
        }
      }
      if (best < 0 || bestScore < scoreThreshold) continue;

      final cx = isPixelCoords ? at(0, n) : at(0, n) * meta.targetW;
      final cy = isPixelCoords ? at(1, n) : at(1, n) * meta.targetH;
      final bw = isPixelCoords ? at(2, n) : at(2, n) * meta.targetW;
      final bh = isPixelCoords ? at(3, n) : at(3, n) * meta.targetH;

      final x1 = (((cx - bw / 2.0) - meta.padX) / meta.newW).clamp(0.0, 1.0);
      final y1 = (((cy - bh / 2.0) - meta.padY) / meta.newH).clamp(0.0, 1.0);
      final x2 = (((cx + bw / 2.0) - meta.padX) / meta.newW).clamp(0.0, 1.0);
      final y2 = (((cy + bh / 2.0) - meta.padY) / meta.newH).clamp(0.0, 1.0);
      if (x2 - x1 < 0.02 || y2 - y1 < 0.02) continue;

      cands.add(
        OnDeviceDetection(
          best + idOffset,
          bestScore,
          x1: x1,
          y1: y1,
          x2: x2,
          y2: y2,
        ),
      );
    }

    return applyNms(
      cands,
      sameClassIou: sameClassIou,
      crossClassIou: crossClassIou,
      maxDetections: maxDetections,
    );
  }

  static List<OnDeviceDetection> applyNms(
    List<OnDeviceDetection> candidates, {
    double sameClassIou = _sameClassIouThreshold,
    double crossClassIou = _crossClassIouThreshold,
    int maxDetections = _maxDetections,
  }) {
    final sorted = List<OnDeviceDetection>.of(candidates)
      ..sort((a, b) => b.score.compareTo(a.score));
    final kept = <OnDeviceDetection>[];
    for (final c in sorted) {
      final cArea = math.max(1e-6, (c.x2 - c.x1) * (c.y2 - c.y1));
      final conflict = kept.any((k) {
        final ov = _iou(k, c);
        if (k.classId == c.classId && ov >= sameClassIou) return true;
        if (ov >= crossClassIou) return true;

        // Loai bo box con nam gon ben trong to/dia chinh (>= 65% dien tich box con nam trong k)
        // de tranh mieng ca rot/thit trong to bo kho bi tach thanh mon rieng nhan 3-4x calo.
        final kArea = math.max(1e-6, (k.x2 - k.x1) * (k.y2 - k.y1));
        if (cArea < kArea * 0.40) {
          final ix = math.max(0.0, math.min(k.x2, c.x2) - math.max(k.x1, c.x1));
          final iy = math.max(0.0, math.min(k.y2, c.y2) - math.max(k.y1, c.y1));
          if ((ix * iy) / cArea >= 0.65) return true;
        }
        return false;
      });
      if (!conflict) {
        kept.add(c);
        if (kept.length >= maxDetections) break;
      }
    }
    return kept;
  }

  static Future<List<OnDeviceDetection>> _runSingleModel(
    Interpreter interp,
    IsolateInterpreter iso,
    _PreprocessedFrame frame, {
    required int idOffset,
    double scoreThreshold = _scoreThreshold,
  }) async {
    final outShape = interp.getOutputTensor(0).shape;
    if (outShape.length < 3) return const [];
    final outLen = outShape.fold<int>(1, (a, b) => a * b);
    final outFlat = Float32List(outLen);
    await iso.run(frame.inputBytes, outFlat.buffer);
    return decodeYoloOutput(
      outFlat,
      outShape,
      frame.meta,
      idOffset: idOffset,
      scoreThreshold: scoreThreshold,
    );
  }

  /// Trong tai giua model mon an (0..67) va model trai cay (1000..1019) giong backend:
  /// - Tranh truong hop thit/nuoc dung trong to bun bo, thit kho bi fruit_detector nhan nham la Dua/Vai.
  /// - Tranh truong hop qua tao do (1000) bi food_detector nhan nham la Ot chuong (45).
  static List<OnDeviceDetection> combineFoodAndFruit(
    List<OnDeviceDetection> foodDets,
    List<OnDeviceDetection> fruitDets,
  ) {
    final filteredFoods = <OnDeviceDetection>[];
    for (final fd in foodDets) {
      if (fd.classId == 45 &&
          fruitDets.any((fr) => fr.score >= 0.55 && _iou(fd, fr) >= 0.45)) {
        continue;
      }
      filteredFoods.add(fd);
    }

    final confidentDishes =
        filteredFoods.where((d) => d.score >= 0.55).toList();
    final keptFruits = <OnDeviceDetection>[];
    for (final fr in fruitDets) {
      if (confidentDishes.isNotEmpty) {
        if (fr.score < 0.80) continue;
        final frArea = math.max(1e-6, (fr.x2 - fr.x1) * (fr.y2 - fr.y1));
        final insideDish = confidentDishes.any((d) {
          final ix = math.max(0.0, math.min(d.x2, fr.x2) - math.max(d.x1, fr.x1));
          final iy = math.max(0.0, math.min(d.y2, fr.y2) - math.max(d.y1, fr.y1));
          return (ix * iy) / frArea > 0.35;
        });
        if (insideDish) continue;
      }
      keptFruits.add(fr);
    }

    return applyNms([...filteredFoods, ...keptFruits]);
  }

  static Future<List<OnDeviceDetection>> detect(Uint8List imageBytes) async {
    final foodPair = await _ensureFood();
    final fruitPair = await _ensureFruit();
    if (foodPair == null && fruitPair == null) return const [];

    final refInterp = foodPair?.$1 ?? fruitPair!.$1;
    final inShape = refInterp.getInputTensor(0).shape;
    final isNchw = inShape.length == 4 && inShape[1] == 3 && inShape[3] != 3;
    final targetH = isNchw ? inShape[2] : inShape[1];
    final targetW = isNchw ? inShape[3] : inShape[2];

    final frame = await Isolate.run(
      () => _preprocessInIsolate(imageBytes, targetW, targetH, isNchw),
    );
    if (frame == null) return const [];

    var foodDets = const <OnDeviceDetection>[];
    if (foodPair != null) {
      try {
        foodDets = await _runSingleModel(
          foodPair.$1,
          foodPair.$2,
          frame,
          idOffset: 0,
        );
      } catch (_) {}
    }

    var fruitDets = const <OnDeviceDetection>[];
    if (fruitPair != null) {
      try {
        // Neu model fruit khac kich thuoc hoac thu tu channel, tien xu ly lai cho khop.
        final fShape = fruitPair.$1.getInputTensor(0).shape;
        final fNchw = fShape.length == 4 && fShape[1] == 3 && fShape[3] != 3;
        final fH = fNchw ? fShape[2] : fShape[1];
        final fW = fNchw ? fShape[3] : fShape[2];
        final fruitFrame = (fW == targetW && fH == targetH && fNchw == isNchw)
            ? frame
            : await Isolate.run(
                () => _preprocessInIsolate(imageBytes, fW, fH, fNchw),
              );
        if (fruitFrame != null) {
          fruitDets = await _runSingleModel(
            fruitPair.$1,
            fruitPair.$2,
            fruitFrame,
            idOffset: _fruitIdOffset,
            scoreThreshold: 0.50,
          );
        }
      } catch (_) {}
    }

    return combineFoodAndFruit(foodDets, fruitDets);
  }

  static double _iou(OnDeviceDetection a, OnDeviceDetection b) {
    final ix = math.max(0.0, math.min(a.x2, b.x2) - math.max(a.x1, b.x1));
    final iy = math.max(0.0, math.min(a.y2, b.y2) - math.max(a.y1, b.y1));
    final inter = ix * iy;
    final ua =
        (a.x2 - a.x1) * (a.y2 - a.y1) + (b.x2 - b.x1) * (b.y2 - b.y1) - inter;
    return ua <= 0 ? 0 : inter / ua;
  }
}

