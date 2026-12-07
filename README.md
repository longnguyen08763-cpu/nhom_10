# Nhóm 10 - Nhận diện văn bản với Google ML Kit

Ứng dụng Flutter minh họa tính năng **Nhận diện văn bản (Text Recognition / OCR)** sử dụng thư viện `google_mlkit_text_recognition`.

## Tính năng chính
- **Chụp ảnh** trực tiếp từ camera hoặc **chọn ảnh** từ thư viện (`image_picker`).
- **Nhận diện văn bản offline** ngay trên thiết bị bằng `google_mlkit_text_recognition`.
- **Hỗ trợ nhiều bộ ký tự**: Latin (Tiếng Việt / Tiếng Anh), Tiếng Trung, Tiếng Nhật, Tiếng Hàn, Devanagari.
- **Hiển thị khung nhận diện (Bounding Box)** trực quan đè lên ảnh gốc (có thể bật/tắt).
- **Xem kết quả theo 2 chế độ**:
  - Toàn bộ văn bản trích xuất được (hỗ trợ bôi đen và sao chép nhanh).
  - Chi tiết từng khối văn bản (TextBlock), số dòng, ngôn ngữ nhận diện và nút sao chép từng khối.
- **Thống kê**: số khối, số dòng, số từ và thời gian xử lý (ms).

## Cấu trúc mã nguồn
- `lib/main.dart`: Khởi tạo ứng dụng Material 3.
- `lib/services/text_recognition_service.dart`: Lớp dịch vụ bọc `TextRecognizer` của Google ML Kit.
- `lib/widgets/text_bounding_box_painter.dart`: `CustomPainter` vẽ khung nhận diện văn bản lên ảnh.
- `lib/screens/text_recognition_screen.dart`: Giao diện chính của ứng dụng.

## Cách chạy ứng dụng
> **Lưu ý:** Google ML Kit chỉ hỗ trợ chạy trên **Android** (API 21+) và **iOS**.

```bash
flutter pub get
flutter run
```
