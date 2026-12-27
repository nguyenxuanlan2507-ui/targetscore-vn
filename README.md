# TargetScore VN — Ứng dụng Chấm điểm Bia bắn Giấy 100% Ngoại tuyến

**TargetScore VN** là ứng dụng di động Flutter phục vụ kiểm tra lỗ đạn, đếm số viên, chấm điểm và phân tích đạn đạo huấn luyện trên bia bắn giấy bằng cách chụp ảnh ở cự ly gần (1–2 mét) sau mỗi lượt bắn nhiều viên (3, 5, 10 viên...).

- **Hoạt động 100% OFFLINE trên thao trường:** không gọi API cloud, không yêu cầu Internet lúc chụp, chấm điểm, lưu lịch sử hay xuất báo cáo.
- **Chụp cặp ảnh TRƯỚC (Baseline) và SAU (After):** loại bỏ lỗ cũ đã vá, vết rách giấy, mắt gỗ và bóng khung bia.
- **Human-in-the-loop:** người chấm luôn kiểm duyệt, thêm/kéo/xoá/tách lỗ chồng và bấm **Chốt & Lưu Bảng Điểm** trước khi lượt bắn chuyển sang trạng thái `VERIFIED`.
- **Kiến trúc AI linh hoạt (`BulletHoleDetector`):** chạy thật ngay bằng pipeline OpenCV cổ điển; sẵn sàng gắn model **YOLOv8n / YOLOv11n (`.tflite`)** do bạn tự huấn luyện (**không kèm file model giả**).

---

## 1. Kiến trúc & Cây thư mục (Clean Architecture)

```text
c:\DuAn_Biatapban\
├─ pubspec.yaml                           # Phụ thuộc + khai báo module OpenCV (dartcv4)
├─ assets/
│  ├─ templates/
│  │  ├─ concentric_default.json          # Bia vòng tròn đồng tâm mặc định (thử nghiệm)
│  │  └─ polygon_reference.json           # Bia đa giác mẫu tham khảo — cần hiệu chuẩn
│  ├─ presets/calibers.json               # 6 cỡ đạn chuẩn + tuỳ chỉnh mm
│  └─ fonts/                              # Roboto Regular/Bold (tiếng Việt cho PDF offline)
├─ tools/
│  └─ generate_synthetic_targets.py       # Script Python sinh bộ ảnh bia giả lập 8 kịch bản
├─ lib/
│  ├─ main.dart                           # Khởi tạo app + giới hạn ImageCache (80 MB)
│  ├─ app.dart                            # MaterialApp + GoRouter
│  ├─ core/
│  │  ├─ constants/vi_strings.dart        # Chuỗi giao diện tiếng Việt
│  │  ├─ error/app_failure.dart           # Ngoại lệ nghiệp vụ có thông điệp tiếng Việt
│  │  └─ geometry/                        # Point2D, PolygonMath (signed distance, area)
│  ├─ domain/                             # Thuần Dart (không phụ thuộc Flutter)
│  │  ├─ entities/                        # TargetTemplate, BulletHole, ShootingSession...
│  │  ├─ scoring/                         # ScoringEngine (Inward Gauging / Center), RoundAnalyzer
│  │  ├─ ballistics/                      # GroupStatistics (MPI, ES), AngularUnits (MOA/MIL), SightCorrection
│  │  ├─ detection/                       # Interface BulletHoleDetector, DetectionInput/Tuning
│  │  └─ repositories/                    # Giao diện Repository
│  ├─ data/
│  │  ├─ db/                              # AppDatabase (Drift SQLite, bật PRAGMA foreign_keys)
│  │  ├─ repositories/                    # Drift & Template repositories
│  │  ├─ templates/                       # Parser/validator JSON mẫu bia & cỡ đạn
│  │  ├─ storage/                         # ImageStorageService (nén preview 1280px), AppSettings
│  │  ├─ export/                          # ReportExportService (CSV UTF-8 BOM + PDF tiếng Việt)
│  │  ├─ vision/                          # Pipeline 6 bước trong Isolate + MatScope + Renderer + QC
│  │  └─ detectors/                       # CvBulletHoleDetector (chạy thật) & TfliteBulletHoleDetector
│  └─ presentation/
│     ├─ providers/                       # Riverpod 3 providers
│     ├─ controllers/                     # HitlEditorController (thêm/kéo/xoá/tách thời gian thực)
│     ├─ utils/vi_formatters.dart         # Định dạng hướng lệch MPI, click, đối chiếu số viên
│     └─ screens/                         # Home, Session, GuidedCapture, CornerAdjust, ResultReview,
│                                         # Shooters, Templates, Settings
└─ test/                                  # Unit, Vision benchmark & Widget tests
```

---

## 2. Yêu cầu môi trường & Hướng dẫn Build Android APK

### 2.1. Yêu cầu môi trường phát triển
- **Flutter SDK:** `>= 3.44` (đã kiểm chứng trên Flutter `3.50.4` / Dart `3.14.4`).
- **Android Studio / Android SDK:**
  - `compileSdk` theo Flutter hiện hành, **`minSdk = 24`** (Android 7.0 trở lên, đã cấu hình trong `android/app/build.gradle.kts`).
  - **Android NDK** và **CMake** (cài trong *Android Studio → SDK Manager → SDK Tools → NDK (Side by side) & CMake*).
- **JDK:** Java 17.
- **Kết nối Internet CHỈ CẦN cho lần build đầu tiên** (để `dartcv4` tải mã nguồn/binary OpenCV và `flutter_litert` tải runtime). Sau khi ra file APK, ứng dụng chạy **100% offline**.

### 2.2. Các lệnh kiểm tra & Build APK
```bash
# 1. Lấy thư viện
flutter pub get

# 2. Sinh mã Drift SQLite (chỉ cần chạy lại khi sửa lib/data/db/tables.dart)
dart run build_runner build

# 3. Phân tích tĩnh & chạy toàn bộ unit/vision/widget test
flutter analyze
flutter test

# 4. Build Android APK (khuyến nghị tách theo ABI để giảm dung lượng APK)
flutter build apk --release --split-per-abi
```
File APK cho hầu hết điện thoại Android hiện nay nằm tại:
`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

> **Lưu ý cấu hình OpenCV (`pubspec.yaml`):**
> `dartcv4` mặc định chỉ biên dịch `imgcodecs` và `imgproc`. Dự án đã khai báo sẵn `hooks.user_defines.dartcv4.include_modules` gồm `imgcodecs`, `imgproc`, `calib3d`, `features2d`, `flann`, `objdetect`, `video`, `aruco` để ORB, RANSAC Homography, ECC và ArUco hoạt động đầy đủ. **Không xoá khối `hooks:` này.**

### 2.3. Chống tràn RAM (OOM) trên thiết bị Android tầm trung
- Ảnh camera độ phân giải cao (12–48 MP) được tự động thu nhỏ cạnh dài tối đa `3000 px` khi giải mã và giải phóng ngay bản gốc sau khi nắn phẳng (`MatScope.release`).
- Toàn bộ `cv.Mat`, `cv.Vec*`, `ORB`, `BFMatcher`, `ArucoDetector` đều được quản lý trong `MatScope` và gọi `dispose()` trong khối `finally` bên trong `Isolate.run`.
- `ImageStorageService` tự động tạo bản `*_preview.jpg` (cạnh dài tối đa `1280 px`, chất lượng 80%) cho màn hình lịch sử; `main.dart` giới hạn `imageCache` tối đa `80 MB / 60 ảnh`.

### 2.4. Sẵn sàng cho iOS
Quyền `NSCameraUsageDescription` và `NSPhotoLibraryUsageDescription` (tiếng Việt) đã được thêm vào `ios/Runner/Info.plist`. Để build iOS cần máy macOS + Xcode:
```bash
flutter build ios --release
```

---

## 3. Hướng dẫn Đo thực tế & Tạo Mẫu bia JSON (Bia số 4, Bia số 7...)

Ứng dụng **không tự bịa kích thước milimét chính thức** của bất kỳ loại bia quân sự nào. File `assets/templates/polygon_reference.json` chỉ minh hoạ cấu trúc và mang nhãn `"Mẫu tham khảo - cần hiệu chuẩn số đo thực"`.

### 3.1. Quy ước hệ toạ độ mẫu bia
- Đơn vị: **milimét (`mm`)**.
- Gốc toạ độ `(0, 0)`: đặt tại **tâm vòng 10** (hoặc điểm ngắm trung tâm của bia).
- Trục **`x` dương sang PHẢI**, trục **`y` dương hướng LÊN TRÊN** (để hiển thị *Lệch Phải / Cao* trực quan).
- `width_mm`, `height_mm`: chiều rộng và chiều cao **tờ giấy / bảng bia** dùng để căn 4 góc khi nắn phẳng.
- `origin_offset_mm`: vị trí của tâm `(0, 0)` so với **tâm hình học của tờ giấy** (ví dụ nếu tâm vòng 10 cao hơn tâm tờ giấy 100 mm thì đặt `{"x": 0.0, "y": 100.0}`).

### 3.2. Cách đo bia số 4 hoặc bia số 7 bằng thước
1. Trải phẳng tờ bia thật trên mặt bàn, đo chính xác chiều rộng `width_mm` và chiều cao `height_mm` của khung tờ bia (tính theo 4 góc sẽ căn hoặc gắn 4 mã ArUco).
2. Đánh dấu tâm hình học tờ giấy và tâm vòng 10 → đo hiệu toạ độ để điền `origin_offset_mm`.
3. Từ tâm vòng 10 `(0, 0)`, đo các đỉnh của từng vùng điểm (vùng 10, vùng 9, vùng 8, vùng hình người...) theo chiều kim đồng hồ hoặc ngược chiều kim đồng hồ:
   - Nếu bia là vòng tròn đồng tâm → chọn `"type": "CONCENTRIC"`, điền mảng `"rings"` (`score`, `radius_mm`) và tuỳ chọn `"inner_ten_radius_mm"`.
   - Nếu vùng điểm có dạng đa giác / hình ngực / thân người → chọn `"type": "POLYGON"`, điền mảng `"zones"` gồm `label`, `score` và `polygon_mm: [[x1, y1], [x2, y2], ...]`.
4. Đặt `"requires_calibration": false` và `"calibration_note": null` sau khi đã đo kiểm thực tế.
5. Mở ứng dụng → biểu tượng **Mẫu bia** (góc trên phải) → bấm **Nhập mẫu JSON** → dán nội dung JSON (đổi trường `"id"` duy nhất, ví dụ `"bia_so_4_don_vi"`) → bấm **Kiểm tra & Lưu**. Bộ kiểm tra sẽ tự báo lỗi tiếng Việt nếu thiếu trường, đa giác suy biến hoặc bán kính sai thứ tự.

### 3.3. Tùy chọn gắn 4 mã ArUco ở 4 góc bảng bia
Để tăng độ ổn định khi chụp ngoài thao trường nắng gắt hoặc bóng đổ che mép giấy:
- In 4 mã ArUco thuộc bộ từ điển `DICT_4X4_50` với ID **`0` (Trên-Trái), `1` (Trên-Phải), `2` (Dưới-Phải), `3` (Dưới-Trái)**.
- Dán cố định vào 4 góc bảng bia cách mép đều nhau `margin_mm`, cạnh mã `marker_size_mm`, rồi bật `"aruco": { "enabled": true, ... }` trong JSON mẫu bia.

---

## 4. Kiểm thử bằng Bộ ảnh Bia Giả lập (Python)

Thư mục `tools/` chứa script sinh cặp ảnh TRƯỚC/SAU (`3000 × 2250 px`) với 8 kịch bản khó: `easy`, `perspective`, `lighting`, `hard_shadow`, `old_holes`, `close_holes`, `overlap`, `miss`.

```bash
# Cài phụ thuộc Python
pip install numpy opencv-python

# Sinh 16 ca ảnh giả lập vào tools/synthetic_out/
python tools/generate_synthetic_targets.py --out tools/synthetic_out --per-scenario 2 --seed 7

# Chạy benchmark thật của pipeline OpenCV Dart trong Isolate
flutter test test/vision/pipeline_test.dart -r expanded
```

**Kết quả đo thực tế trên 16 ca giả lập (seed 7, cỡ đạn 5.56 mm):**
- **Precision:** `100.0%` (0 dương tính giả)
- **Recall:** `97.8%` (90/92; 2 cặp sát nhau trong `close_holes` được gom và gắn cờ `SUSPECTED_OVERLAP` để người chấm tách)
- **Sai số tâm trung bình:** `0.65 mm`
- **Phát hiện chồng lỗ (`SUSPECTED_OVERLAP`):** `2/2` (`100%`)
- **Thời gian xử lý:** `~0.80 giây/ca` (ca bóng đổ cứng cứu bằng `orb_raw`: `~1.36 giây`)

---

## 5. Lộ trình Huấn luyện & Tích hợp Edge AI thật (YOLOv8n / YOLOv11n → `.tflite`)

Adapter AI đã được cài đặt sẵn tại `lib/data/detectors/tflite_bullet_hole_detector.dart` (sử dụng `flutter_litert`, kế thừa chính thức của `tflite_flutter`). Dưới đây là quy trình huấn luyện model thật để nâng độ chính xác trong trường hợp lỗ chồng phức tạp, giấy rách toạc hoặc không có ảnh TRƯỚC:

### Bước 1 — Thu thập & chuẩn bị dữ liệu thực tế
- Chụp ít nhất **300–500 ảnh bia thật** sau khi đã nắn phẳng (hoặc xuất từ ảnh `rectified.jpg` của ứng dụng), đa dạng điều kiện: nắng gắt, âm u, bóng cây, vòng đen, nền trắng, nhiều cỡ đạn (`5.56`, `7.62`, `9mm`), có cả lỗ chồng nhau và miếng vá cũ.
- Chia tập dữ liệu theo **buổi bắn** (tránh trùng cùng tờ bia giữa train và val): `75% train / 15% val / 10% test`.

### Bước 2 — Gán nhãn trên CVAT hoặc Roboflow
- Tạo dự án Object Detection với 1 lớp duy nhất (hoặc 2 lớp nếu muốn phân biệt riêng):
  - Class `0`: `bullet_hole` (khung hình vuông ôm sát viền từng lỗ đạn, **kể cả khi 2 lỗ chồng nhau hãy vẽ 2 khung riêng cho từng tâm lỗ**).
- Xuất bộ nhãn định dạng **YOLOv8 / Ultralytics** (`images/` + `labels/*.txt` + `data.yaml`).

### Bước 3 — Huấn luyện YOLOv8n hoặc YOLOv11n
```bash
pip install ultralytics

# Huấn luyện YOLOv11n (hoặc thay yolo11n.pt bằng yolov8n.pt)
# Dùng imgsz=640 (nhanh trên di động) hoặc 960 (phát hiện lỗ đạn rất nhỏ tốt hơn)
yolo detect train \
  data=path/to/data.yaml \
  model=yolo11n.pt \
  imgsz=640 \
  epochs=100 \
  batch=16 \
  mosaic=0.5 \
  scale=0.3 \
  hsv_v=0.4 \
  project=runs/targetscore \
  name=bullet_yolo11n
```
*Mẹo thao trường:* lỗ đạn nhỏ so với toàn tờ bia (`~15–40 px` trên ảnh `640×640`), vì vậy nên giữ ảnh nắn phẳng sắc nét, tránh downscale quá nhỏ và cân nhắc `imgsz=960` nếu bắn trên bia lớn (`500×700 mm`).

### Bước 4 — Xuất sang `.tflite`
```bash
# Xuất FP16 (khuyến nghị: dung lượng ~5–6 MB, độ chính xác gần như giữ nguyên)
yolo export model=runs/targetscore/bullet_yolo11n/weights/best.pt format=tflite imgsz=640 half=True

# Hoặc INT8 (nhanh hơn trên CPU di động, cần tập đại diện data.yaml)
yolo export model=runs/targetscore/bullet_yolo11n/weights/best.pt format=tflite imgsz=640 int8=True data=path/to/data.yaml
```
Kiểm tra định dạng tensor:
- **Input:** `[1, N, N, 3]` (`float32`, giá trị `0..1`, RGB, letterbox nền `114`).
- **Output:** `[1, 4 + C, anchors]` (ví dụ `[1, 5, 8400]` với 1 lớp `bullet_hole` — `TfliteBulletHoleDetector.decodeYoloOutput` tự nhận biết cả toạ độ chuẩn hoá `[0..1]` lẫn pixel `[0..N]` và chạy NMS tích hợp sẵn).

### Bước 5 — Gắn vào ứng dụng TargetScore VN
1. Chép file `best_float16.tflite` vào bộ nhớ điện thoại (ví dụ `/storage/emulated/0/Download/bullet_yolo11n.tflite`).
2. Mở ứng dụng → **Cài đặt** → mục **Bộ phát hiện lỗ đạn** → chọn **Edge AI (.tflite)**.
3. Nhập đường dẫn tới file `.tflite` và nhấn biểu tượng **Lưu** (ứng dụng sẽ tự báo xanh khi tìm thấy file hợp lệ).
4. Từ lượt bắn kế tiếp, pipeline vẫn giữ nguyên bước nắn phẳng 4 góc và giao diện kiểm duyệt HITL, nhưng bước phát hiện lỗ đạn sẽ chạy trực tiếp bằng model YOLO `.tflite` của bạn hoàn toàn offline.

---

## 6. Công thức Đạn đạo & Ghi chú Huấn luyện
- **Inward Gauging (Liếm vạch):** viên đạn bán kính $r = d_{\text{caliber}} / 2$ được tính vào vùng điểm cao hơn khi khoảng cách có dấu từ tâm lỗ tới vùng $\le r$.
- **Điểm chạm trung bình (MPI):** $(\bar{x}, \bar{y})$ tính bằng `mm` / `cm` so với tâm vòng 10.
- **Độ chụm (Extreme Spread):** khoảng cách lớn nhất giữa 2 tâm lỗ đạn (`cm` / `mm`).
- **Quy đổi góc phương vị theo cự ly `distance_m`:**
  - $1\text{ MIL} = 10\text{ cm}$ tại $100\text{ m}$ ($\times \text{distance\_m}/100$).
  - $1\text{ MOA} = 2.9089\text{ cm}$ tại $100\text{ m}$ ($\times \text{distance\_m}/100$).
- **Gợi ý chỉnh thước ngắm:** tính ngược hướng lệch MPI theo thông số click người dùng nhập (`0.1 MIL/click`, `1/4 MOA/click`, `cm/100m`). Mọi gợi ý đều hiển thị nhãn **"Thông số tham khảo huấn luyện"**.
