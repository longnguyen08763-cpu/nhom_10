# Ứng dụng Nhóm 10 - Smart AI & Google ML Kit

Ứng dụng Flutter tích hợp các tính năng AI & thị giác máy tính sử dụng **Google ML Kit**, **TensorFlow Lite** và **Firebase Cloud Firestore**.

## Các chức năng chính
1. **Đăng ký khuôn mặt (Server)**: Trích xuất vector 192 chiều bằng `google_mlkit_face_detection` + `MobileFaceNet (TFLite)` và lưu hồ sơ lên Firebase Firestore.
2. **Quét xác thực khuôn mặt**: Nhận diện khuôn mặt online và tra cứu thông tin cá nhân theo thời gian thực.
3. **Quét văn bản (OCR)**: Nhận diện văn bản từ hình ảnh (`google_mlkit_text_recognition`), hỗ trợ nhiều bộ ký tự, vẽ khung bounding box và sao chép nhanh.
4. **Quét mã vạch & QR Code**:
   - Hỗ trợ cả **2 chế độ**: **Quét từ ảnh / Chụp ảnh** (có vẽ khung bounding box) và **Camera trực tiếp (Live)** (bật/tắt đèn Flash, đổi camera trước/sau).
   - Nhận diện mọi chuẩn mã thông dụng (`QR Code`, `EAN-13`, `EAN-8`, `UPC-A/E`, `Code 128`, `Code 39/93`, `PDF417`, `Data Matrix`, `Aztec`...).
   - Tự động phân tích nội dung thông minh (Wi-Fi SSID/mật khẩu, URL, Email, SĐT, SMS, tọa độ GPS, mã sản phẩm...) và sao chép nhanh.
5. **Giọng nói thành văn bản**: Nhận diện giọng nói tiếng Việt (`speech_to_text`).

## Cách chạy ứng dụng
> **Lưu ý:** Các tính năng Google ML Kit và Camera hoạt động trên **Android** (API 23+) và **iOS**.

```bash
flutter pub get
flutter run
```
