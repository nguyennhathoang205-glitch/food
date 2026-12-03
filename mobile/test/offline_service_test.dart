import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mobile/services/offline_service.dart';
import 'package:mobile/services/on_device_detector_io.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('isNetworkError nhan dien loi mang', () {
    expect(isNetworkError(Exception('SocketException: failed')), isTrue);
    expect(isNetworkError(Exception('Failed to fetch')), isTrue);
    expect(isNetworkError(Exception('Failed host lookup: example.com')), isTrue);
    expect(isNetworkError(Exception('HandshakeException: Connection terminated')), isTrue);
    expect(isNetworkError(Exception('Khong luu duoc')), isFalse);
  });

  test('OfflineMealQueue: luu offline roi dong bo, loi thi giu lai', () async {
    await OfflineMealQueue.enqueue({'food_name': 'Com tam', 'calories': 750});
    await OfflineMealQueue.enqueue({'food_name': 'Pho', 'calories': 450});
    expect(await OfflineMealQueue.count(), 2);

    // Mon dau gui thanh cong, mon sau van loi -> con lai 1.
    final synced = await OfflineMealQueue.flush(
      (m) async => m['food_name'] == 'Com tam',
    );
    expect(synced, 1);
    expect(await OfflineMealQueue.count(), 1);

    final synced2 = await OfflineMealQueue.flush((m) async => true);
    expect(synced2, 1);
    expect(await OfflineMealQueue.count(), 0);
  });

  test('foods_offline.json nap duoc 88 mon', () async {
    final foods = await OfflineFoods.load();
    expect(foods.length, 88);
    expect(foods.every((f) => f.calories > 0), isTrue);
  });

  test('loadAllSearchable gom duoc 150+ mon & cong thuc offline', () async {
    final all = await OfflineFoods.loadAllSearchable();
    expect(all.length, greaterThanOrEqualTo(150));
    expect(
      all.any((f) => f.nameVi.toLowerCase().contains('ramen')),
      isTrue,
    );
    expect(
      all.any((f) => f.nameVi.toLowerCase().contains('trà sữa')),
      isTrue,
    );
  });

  test('YOLO TFLite decoder chuyen chinh xac letterbox portrait & NMS', () {
    // Anh doc chup iPhone 1080x1440 -> letterbox 640x640:
    // scale = 640/1440 = 0.4444 -> newW = 480, newH = 640, padX = 80, padY = 0.
    final meta = OnDeviceDetector.computeLetterboxMeta(1080, 1440, 640, 640);
    expect(meta.newW, closeTo(480, 1));
    expect(meta.newH, closeTo(640, 1));
    expect(meta.padX, closeTo(80, 1));
    expect(meta.padY, closeTo(0, 1));

    // Tao tensor [1, 72, 80] (NCHW channel-first giống food_detector.tflite [1, 72, 8400])
    const anchors = 80;
    const channels = 72;
    final flat = Float32List(channels * anchors);

    void setAnchor(
      int a,
      double cx,
      double cy,
      double bw,
      double bh,
      int cls,
      double score,
    ) {
      flat[0 * anchors + a] = cx;
      flat[1 * anchors + a] = cy;
      flat[2 * anchors + a] = bw;
      flat[3 * anchors + a] = bh;
      flat[(4 + cls) * anchors + a] = score;
    }

    // Anchor 0: Pho bo (class 46), giua anh (cx=0.5, cy=0.5 -> 320,320), box chiem toan vung noi dung 480x640
    setAnchor(0, 0.5, 0.5, 480 / 640, 1.0, 46, 0.42);
    // Anchor 1: box trung lap cua class 46 voi score thap hon -> NMS phai loai bo
    setAnchor(1, 0.51, 0.5, 470 / 640, 0.98, 46, 0.34);
    // Anchor 2: Ngoai nguong (< 0.26) -> bi loai
    setAnchor(2, 0.2, 0.2, 0.2, 0.2, 12, 0.20);
    // Anchor 3: Mon thu 2 tren mam (Trai cay offset 1000, o goc phai)
    setAnchor(3, 0.75, 0.75, 0.2, 0.2, 10, 0.65);

    final dets = OnDeviceDetector.decodeYoloOutput(
      flat,
      const [1, channels, anchors],
      meta,
    );
    expect(dets.length, 2);
    expect(dets[0].classId, 10);
    expect(dets[0].score, closeTo(0.65, 1e-4));
    expect(dets[1].classId, 46);
    expect(dets[1].score, closeTo(0.42, 1e-4));
    // Box cua class 46 sau khi khu letterbox padX=80, newW=480 phai trai ~0..1 tren anh goc
    expect(dets[1].x1, closeTo(0.0, 0.02));
    expect(dets[1].x2, closeTo(1.0, 0.02));
    expect(dets[1].y1, closeTo(0.0, 0.02));
    expect(dets[1].y2, closeTo(1.0, 0.02));
  });

  test('combineFoodAndFruit uu tien Bun bo thay vi Dua va Tao thay vi Ot chuong', () {
    final bunBoVsDua = OnDeviceDetector.combineFoodAndFruit(
      [const OnDeviceDetection(12, 0.629, x1: 0.1, y1: 0.1, x2: 0.9, y2: 0.9)],
      [const OnDeviceDetection(1016, 0.711, x1: 0.12, y1: 0.12, x2: 0.88, y2: 0.88)],
    );
    expect(bunBoVsDua.length, 1);
    expect(bunBoVsDua.first.classId, 12);

    final taoVsOtChuong = OnDeviceDetector.combineFoodAndFruit(
      [const OnDeviceDetection(45, 0.806, x1: 0.1, y1: 0.1, x2: 0.9, y2: 0.9)],
      [const OnDeviceDetection(1000, 0.719, x1: 0.1, y1: 0.1, x2: 0.9, y2: 0.9)],
    );
    expect(taoVsOtChuong.length, 1);
    expect(taoVsOtChuong.first.classId, 1000);

    // Box con nam gon trong to bo kho (carrot/topping) phai bi loai bo de khong nhan 4x calo,
    // trong khi 2 dia khac nhau nam canh nhau van duoc giu lai.
    final nestedAndSeparate = OnDeviceDetector.applyNms([
      const OnDeviceDetection(8, 0.89, x1: 0.45, y1: 0.10, x2: 0.95, y2: 0.90),
      const OnDeviceDetection(20, 0.86, x1: 0.72, y1: 0.36, x2: 0.88, y2: 0.56),
      const OnDeviceDetection(20, 0.76, x1: 0.50, y1: 0.15, x2: 0.65, y2: 0.30),
      const OnDeviceDetection(25, 0.72, x1: 0.02, y1: 0.05, x2: 0.40, y2: 0.55),
    ]);
    expect(nestedAndSeparate.length, 2);
    expect(nestedAndSeparate[0].classId, 8);
    expect(nestedAndSeparate[1].classId, 25);
  });
}

