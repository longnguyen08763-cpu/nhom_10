# Tài liệu hướng dẫn – Ứng dụng Nhóm 10 (Google ML Kit & Smart AI)

Tài liệu này hướng dẫn nhanh cách cài đặt, tích hợp **Google ML Kit** và sử dụng đầy đủ các chức năng trong ứng dụng Flutter của **Nhóm 10**.

---

## 1. Yêu cầu môi trường

- **Flutter SDK** hỗ trợ Dart `^3.14.0`
- **Android SDK** với `minSdk >= 23` (Android 6.0 trở lên) hoặc **iOS**
- Một **điện thoại Android thật** (khuyên dùng để thử Camera, Micro, GPS mượt nhất) hoặc **máy ảo Android (Emulator)** có kết nối Internet
- **Gemini API Key** (dùng cho 2 tính năng Trợ lý AI giọng nói và Dịch ngôn ngữ AI; các tính năng Google ML Kit vẫn chạy bình thường khi không có key)

---

## 2. Hướng dẫn tải mã nguồn & chạy ứng dụng

### Bước 1: Tải mã nguồn về máy
```bash
git clone https://github.com/longnguyen08763-cpu/nhom_10.git
cd nhom_10
flutter pub get
```

### Bước 2: Mở thiết bị chạy thử
- **Cách 1 (Khuyên dùng):** Cắm điện thoại Android thật qua cáp USB (đã bật *Gỡ lỗi USB / USB Debugging*).
- **Cách 2 (Máy ảo):** Khởi chạy máy ảo bằng lệnh:
  ```bash
  flutter emulators --launch <emulator_id>
  ```

### Bước 3: Chạy ứng dụng
Chạy kèm biến môi trường `--dart-define` để truyền Gemini API Key (tránh lưu cứng khóa API trong mã nguồn công khai):
```bash
flutter run --dart-define=GEMINI_API_KEY=YOUR_GEMINI_API_KEY
```

> **Mẹo:** Nếu chạy bằng lệnh `flutter run` thông thường chưa truyền key, bạn vẫn có thể mở biểu tượng **Tài khoản** ở góc phải trên cùng màn hình chính (**Thông tin cá nhân**) để dán Gemini API Key lưu cục bộ trên máy.

---

## 3. Hướng dẫn tích hợp Google ML Kit trong Flutter

Dự án sử dụng 4 gói độc lập của Google ML Kit trong `pubspec.yaml`:

| Gói thư viện | Chức năng trong ứng dụng |
| :--- | :--- |
| `google_mlkit_text_recognition` | Đọc chữ từ ảnh (OCR), hỗ trợ 5 bộ ký tự |
| `google_mlkit_barcode_scanning` | Quét mã vạch 1D và mã QR 2D |
| `google_mlkit_face_detection` | Phát hiện khuôn mặt, đo góc nghiêng đầu ($\le 18^\circ$) |
| `google_mlkit_selfie_segmentation` | Tách người khỏi hậu cảnh để ghép nền xanh ảnh thẻ 3×4 |

### Cấu hình nền tảng bắt buộc
- **Android (`android/app/build.gradle.kts`):** Đặt `minSdk = maxOf(flutter.minSdkVersion, 23)` và `multiDexEnabled = true`.
- **Android (`android/app/src/main/AndroidManifest.xml`):**
  - Cấp các quyền: `CAMERA`, `INTERNET`, `RECORD_AUDIO`, `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`.
  - Khai báo tải sẵn mô hình ML Kit:
    ```xml
    <meta-data
        android:name="com.google.mlkit.vision.DEPENDENCIES"
        android:value="ocr,face,barcode" />
    ```
- **iOS (`ios/Runner/Info.plist`):** Khai báo mô tả quyền Camera (`NSCameraUsageDescription`) và Thư viện ảnh (`NSPhotoLibraryUsageDescription`).

### Quy trình 4 bước gọi API chuẩn trong code
Mọi tính năng ML Kit trong thư mục `lib/services/` đều tuân theo cùng vòng đời:
1. Tạo ảnh đầu vào `InputImage.fromFilePath(path)` (ảnh tĩnh) hoặc `InputImage.fromBytes(...)` (luồng Camera chuẩn `NV21`).
2. Khởi tạo bộ xử lý (`TextRecognizer`, `BarcodeScanner`, `FaceDetector`, `SelfieSegmenter`).
3. Gọi `await detector.processImage(inputImage)` để lấy kết quả & tọa độ `boundingBox`.
4. Gọi `await detector.close()` trong `dispose()` để giải phóng bộ nhớ gốc.

---

## 4. Hướng dẫn sử dụng 8 chức năng chính

1. **Trợ lý AI điều hành bằng giọng nói (nút Micro dưới cùng):**
   - Nhấn **Ra lệnh cho AI** và nói tiếng Việt tự nhiên (ví dụ: *"Chỉ đường về nhà"*, *"Tách nền ảnh thẻ"*, *"Quét khuôn mặt"*, *"Dịch sang tiếng Anh..."*).
   - Gemini AI dùng **Function Calling** tự chọn và mở đúng màn hình chức năng tương ứng.
2. **Thông tin cá nhân (biểu tượng tài khoản góc phải trên):**
   - Nhập Họ tên, Ngày sinh, SĐT, Địa chỉ nhà (lưu cục bộ bằng `SharedPreferences`) để trợ lý AI ghi nhớ và hỗ trợ lệnh *"Chỉ đường về nhà"*.
3. **Bản đồ chỉ đường (OpenStreetMap):**
   - Tự lấy vị trí GPS hiện tại, hỗ trợ bấm tìm nhanh **Quán ăn, Cà phê, Trà sữa, Cây xăng, Bệnh viện, Siêu thị** xung quanh và vẽ lộ trình ngắn nhất.
4. **Tạo ảnh thẻ 3×4 (Tách nền xanh):**
   - Chọn hoặc chụp ảnh chân dung → ML Kit tự tách nền sang màu xanh chuẩn (`RGB 0, 114, 188`), làm mịn da nhẹ và tự căn khung khuôn mặt cắt chuẩn tỷ lệ 3×4 ($600 \times 800$ px).
5. **Dịch ngôn ngữ AI:**
   - Nhập văn bản, chọn ngôn ngữ nguồn (hoặc tự nhận diện) và ngôn ngữ đích (Việt, Anh, Nhật, Hàn, Trung, Pháp) → bấm **Dịch ngay**.
6. **Đăng ký & Quét xác thực khuôn mặt (Firebase Cloud Firestore):**
   - **Đăng ký:** Chụp ảnh nhìn thẳng (góc nghiêng $\le 18^\circ$), nhập Họ tên, Ngày sinh, MSSV → mô hình `MobileFaceNet` trích xuất vector 192 chiều lưu lên Firestore (`users`).
   - **Quét xác thực:** Chụp/chọn ảnh mặt cần kiểm tra → hệ thống tính độ tương đồng **Cosine**, đạt ngưỡng **$\ge 72\%$** sẽ hiển thị thẻ xác thực thành công.
7. **Quét văn bản (OCR):**
   - Chụp ảnh hoặc chọn ảnh có chữ → ứng dụng trích xuất chữ **offline**, vẽ khung Bounding Box đánh số từng khối (bật/tắt được), đổi 5 bộ ký tự ở góc trên và sao chép nhanh.
8. **Quét mã vạch & QR Code:**
   - Hỗ trợ **2 chế độ**: **Từ ảnh / Chụp ảnh** (khoanh khung vị trí mã) và **Camera trực tiếp** (bật Flash, đổi camera trước/sau).
   - Tự động bóc tách thông tin thông minh: Wi-Fi (SSID, mật khẩu, bảo mật), URL, Email, SĐT, SMS, tọa độ GPS.
9. **Giọng nói thành văn bản:**
   - Nhấn nút Micro và đọc tiếng Việt (`vi_VN`), văn bản hiển thị trực tiếp theo thời gian thực kèm nút sao chép / xóa nhanh.

---

## 5. Xử lý nhanh một số lỗi thường gặp

| Tình huống | Cách xử lý |
| :--- | :--- |
| Chạy trên Windows / Web không quét được ML Kit | Google ML Kit chỉ hỗ trợ **Android & iOS**. Hãy chạy trên điện thoại thật hoặc máy ảo Android. |
| Lỗi `Chưa có Gemini API Key` | Truyền key bằng `--dart-define=GEMINI_API_KEY=...` khi chạy hoặc nhập trực tiếp trong mục **Thông tin cá nhân**. |
| Lỗi build Kotlin cache trên Windows khi project ở ổ `D:` | Dự án đã cấu hình sẵn `kotlin.incremental=false` trong `android/gradle.properties` để khắc phục. |
| Không lấy được GPS trên máy ảo | Bật Location trong cài đặt máy ảo Android và đặt tọa độ giả lập (Extended Controls → Location). |
