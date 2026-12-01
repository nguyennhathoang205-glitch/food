# FoodScan AI — Hệ Thống Nhận Diện Món Ăn, Phân Tích Dinh Dưỡng & Cảnh Báo Y Khoa Cá Nhân Hóa

**FoodScan AI** là ứng dụng di động & web (**Flutter + Python Flask + Dual-YOLO26 + TFLite On-Device + CLIP 512-dim Few-Shot + Gemini Vision + Supabase pgvector**) hỗ trợ nhận diện món ăn Việt Nam, trái cây, nhãn dinh dưỡng bao bì, mã vạch sản phẩm và phiếu xét nghiệm máu để bóc tách thành phần chi tiết, tính toán năng lượng (Calo, Đạm, Béo, Tinh bột, Chất xơ), chấm điểm Nutri-Score / Glycemic Load (GL), tính chỉ số cơ thể BMI (chuẩn WHO châu Á) – BMR – TDEE và cảnh báo bệnh lý nền theo thời gian thực.

---

## Tổng quan Tính năng Chính

### 1. Nhận diện Đa mô hình & Chế độ Offline (On-Device AI)
- **YOLO26s Food Detector (`food_detector_yolo26.pt`)**: Nhận diện 68 món ăn Việt Nam phổ biến (Phở, Bún bò Huế, Cơm tấm, Bánh mì, Gỏi cuốn...) với `mAP@50 = 79.6%`.
- **YOLO26s Fruit Detector (`fruit_detector.pt`)**: Nhận diện 20 loại trái cây nhiệt đới (Táo, Bơ, Chuối, Thanh long, Sầu riêng, Xoài, Bưởi, Dưa hấu...) với `mAP@50 = 79.5%`.
- **On-Device Offline TFLite (`OnDeviceDetector`)**: Tự động chuyển sang chạy cả 2 model `food_detector.tflite` (68 món ăn) và `fruit_detector.tflite` (20 trái cây) ngay trên điện thoại khi bật chế độ máy bay hoặc mất mạng (hỗ trợ cả tensor đầu vào `NCHW` và `NHWC`). Bữa ăn lưu vào hàng đợi cục bộ (`OfflineMealQueue`) và tự động đồng bộ lại lên server khi có mạng.
- **Gemini Vision Holistic Dish Analysis**: Phân tích toàn cảnh mâm cơm/món ăn ngoài tập train, bóc tách từng thành phần nguyên liệu chi tiết (`ingredient_items`: gram, kcal, đạm, béo, carb), ước lượng khối lượng (`estimated_weight_g`) và tổng dinh dưỡng.

### 2. Phân tích 6 Nhóm Bệnh lý Lâm sàng & Cảnh báo Dị ứng
- Đánh giá mức độ **Phù hợp / Cần hạn chế / Nguy cơ cao** trên cả 3 chế độ quét (**Món ăn**, **Nhãn bao bì Nutrition Facts**, **Mã vạch OpenFoodFacts**) đối với 6 nhóm bệnh:
  - Tăng huyết áp & Tim mạch (Natri)
  - Bệnh Gout & Axit Uric (Nhân Purine)
  - Mỡ máu & Xơ vữa động mạch (Chất béo bão hòa)
  - Tiểu đường type 2 (Đường & Tinh bột / Tải lượng đường huyết GL)
  - Bệnh Thận mạn (Áp lực lọc Natri & Đạm)
  - Dạ dày & Tiêu hóa (Gia vị chua/cay, đồ chiên, chất kích thích)
- **Quét Phiếu Xét Nghiệm Máu AI OCR (`POST /api/health/scan-medical`)**: Đọc ảnh phiếu xét nghiệm sinh hóa (Glucose, HbA1c, Cholesterol, Triglyceride, Acid Uric, Creatinine...), tự phát hiện bệnh lý nền và đồng bộ 1 chạm vào hồ sơ sức khỏe cá nhân.

### 3. Giao diện Tối giản, Bóc tách Thành phần & Trung tâm Nhập liệu (`+`)
- **Trang chủ tập trung (`HomeScreen`)**:
  - Theo dõi chuỗi ngày (streak), lịch tiến độ 7 ngày gần nhất và banner cảnh báo ngưỡng BMR/TDEE cá nhân hóa theo giới tính & tuổi.
  - Thẻ Calo & 4 Macro (Carb, Chất đạm, Chất béo, Chất xơ) kèm bộ chọn chế độ ăn (*Cân Bằng, Giảm cân Low-Carb, Tăng cơ Giàu Đạm, Kiểm soát Tiểu đường*).
  - **Nhật ký ăn uống 4 buổi** (*Sáng / Trưa / Tối / Phụ*) kèm bảng **Chi tiết bữa ăn** bóc tách từng nguyên liệu con (bấm vào từng dòng để xem chi tiết vi chất, 5 môn tiêu hao kcal, đổi đơn vị `gram / chén / tô / miếng` và chỉnh khẩu phần trực tiếp).
  - Theo dõi lượng nước uống hằng ngày (tự nhắc bù `+250 ml` khi ăn món đậm vị) và cập nhật nhanh cân nặng.
- **Nút dấu cộng (`+` Quick Add Hub)**: Gom toàn bộ 6 phương thức nhập/quét (*Kho Món & Thực đơn, Nhập nhiều món bằng chữ AI NLP, Nhập thủ công nhanh, Quét mã vạch, Quét thực phẩm Camera AI, Quét nhãn dinh dưỡng*) và các công cụ AI (*Tạo thực phẩm, Công thức nấu, Thực đơn Combo, Thực đơn 7 ngày & Danh sách đi chợ, Quét Menu Quán, Tủ Lạnh Gợi Ý, So sánh 2 món, Mâm cơm gia đình, Dạy AI món mới*).
- **Hồ sơ cá nhân & Sức khỏe (`ProfileScreen`)**: Hiển thị thang đo **BMI chuẩn WHO châu Á** kèm khoảng cân nặng lý tưởng, bộ tính **BMR/TDEE Mifflin–St Jeor**, khai báo **Nam/Nữ & Tuổi**, và quản lý thẻ **Dị ứng / Bệnh lý nền** tách nhóm rõ ràng.

### 4. Cộng đồng, Thống kê & Trợ lý AI
- **Cộng đồng Dạy AI Món Mới (`TeachFoodScreen` + `community_foods.py`)**: Chụp 1–5 ảnh món mới $\rightarrow$ trích xuất vector **CLIP 512 chiều (`clip-ViT-B-32`)** lưu Supabase `pgvector`, nhận diện ngay ở lần quét sau không cần train lại YOLO.
- **Chia Khẩu phần Mâm Cơm Gia Đình (`FamilyMealScreen`)** & **Sổ tay Công thức Cộng đồng (`RecipesScreen`)**.
- **Trợ lý AI Chat Agent (`ChatAssistantSheet`)** tư vấn theo ngữ cảnh món vừa quét & nhật ký trong ngày.
- **Thống kê 7 ngày (`StatisticsScreen`)**: Biểu đồ Calo 7 ngày, dự báo biến thiên cân nặng 30 ngày, 4 huy hiệu tuần, bảng đối chiếu thực nghiệm `YOLOv8s Baseline` vs `YOLO26s Food`, và xuất báo cáo `.CSV`.

---

## Cấu trúc Thư mục Chính

```text
food-clean/
├── backend/                  # Flask API, YOLO26s, CLIP, Gemini Vision, Dockerfile cho Hugging Face Space
├── mobile/                   # Ứng dụng Flutter (iOS / Android / Web)
│   ├── assets/
│   │   ├── foods_offline.json    # Dữ liệu dinh dưỡng 88 món dùng khi offline
│   │   ├── food_thumbs/          # Ảnh thu nhỏ món ăn & trái cây
│   │   └── models/               # food_detector.tflite & fruit_detector.tflite
│   └── lib/
├── tools/                    # Script tiện ích (make_food_thumbs.py, deploy_hf.py)
├── .github/workflows/        # CI kiểm thử tự động Backend & Flutter
├── codemagic.yaml            # Workflow build file .ipa iOS không ký
└── run_dev.ps1               # Script chạy nhanh Backend + Flutter Web trên Windows
```

---

## Hướng dẫn Cài đặt & Chạy Dự án

### 1. Khởi tạo Cơ sở dữ liệu Supabase
Chạy toàn bộ file [`backend/supabase_stage3_migration.sql`](backend/supabase_stage3_migration.sql) trong **Supabase SQL Editor** để tạo các bảng dữ liệu và hàm vector RPC `match_community_foods`.

### 2. Backend (Flask + YOLO26 + CLIP + Gemini + Supabase)
Tạo file `backend/.env` từ mẫu [`backend/.env.example`](backend/.env.example) (`SUPABASE_URL`, `SUPABASE_KEY`, `GEMINI_API_KEY`), sau đó chạy:
```bash
cd backend
python seed_foods.py   # (Chạy 1 lần để nạp 68 món cơ sở lên bảng foods)
python app.py
```
Chạy toàn bộ kiểm thử Backend:
```bash
cd backend
python -m unittest discover -s . -p "test_*.py" -v
```

### 3. Mobile / Web (Flutter)
```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```
Hoặc chạy đồng thời Backend và Flutter Web trên Windows bằng:
```powershell
powershell -ExecutionPolicy Bypass -File .\run_dev.ps1
```

---

## Giới hạn hiện tại & Hướng phát triển
- Danh sách thành phần chi tiết (`components`) hiện được tính và cho phép chỉnh sửa/cập nhật ngay trong phiên làm việc của app; có thể bổ sung thêm cột `components jsonb` trên bảng `meal_logs` của Supabase ở giai đoạn tiếp theo để đồng bộ lâu dài từng thành phần phụ qua các lần tải lại.
- Thông tin **Giới tính** và **Tuổi** phục vụ tính BMR/TDEE hiện lưu cục bộ trên thiết bị (`SharedPreferences`), có thể mở rộng đồng bộ lên bảng `profiles` trên Supabase khi nâng cấp schema.
