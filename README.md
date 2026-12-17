# Ứng dụng Nhóm 10 – Tìm hiểu Google ML Kit & Smart AI trên Flutter

Ứng dụng di động Flutter tích hợp bộ công cụ **Google ML Kit** (xử lý On-device) kết hợp **TensorFlow Lite (MobileFaceNet)**, **Firebase Cloud Firestore**, **OpenStreetMap** và **Trợ lý AI Gemini**.

---

## Thành phần nộp bài (Nhóm 10)

| STT | Nội dung | Đường dẫn |
| :-: | :--- | :--- |
| 1 | **Source code Flutter** | Toàn bộ mã nguồn trong thư mục [`lib/`](lib/), [`android/`](android/), [`ios/`](ios/), [`assets/`](assets/) |
| 2 | **Slide thuyết trình** | [`docs/Slide_Thuyet_Trinh_Nhom10.pdf`](docs/Slide_Thuyet_Trinh_Nhom10.pdf) |
| 3 | **Tài liệu hướng dẫn** | [`docs/TAI_LIEU_HUONG_DAN.md`](docs/TAI_LIEU_HUONG_DAN.md) |
| 4 | **Video Demo trên YouTube** | 👉 **[Xem Video Demo tại đây](https://www.youtube.com/watch?v=Kbb68sn1CW0)** |

---

## Các chức năng chính trong ứng dụng

- **Trợ lý AI điều hành bằng giọng nói:** Kết hợp `speech_to_text` và Gemini AI (**Function Calling**) để nghe lệnh tiếng Việt và tự động mở đúng chức năng hoặc trả lời thông tin cá nhân lưu cục bộ (`SharedPreferences`).
- **Tạo ảnh thẻ 3×4 tự động:** Dùng `google_mlkit_selfie_segmentation` + `google_mlkit_face_detection` tách nền xanh chuẩn, làm mịn da nhẹ và tự căn khung cắt tỷ lệ 3×4 ($600 \times 800$ px).
- **Đăng ký & Quét xác thực khuôn mặt:** `google_mlkit_face_detection` kiểm tra góc mặt ($\le 18^\circ$) + `MobileFaceNet` (TFLite) trích xuất vector 192 chiều + đối chiếu độ tương đồng **Cosine** ($\ge 72\%$) trên **Firebase Cloud Firestore**.
- **Quét văn bản từ ảnh (OCR):** `google_mlkit_text_recognition` chạy offline, hỗ trợ 5 bộ ký tự, vẽ khung `CustomPainter` đánh số từng khối văn bản và sao chép nhanh.
- **Quét mã vạch & QR Code:** `google_mlkit_barcode_scanning` hỗ trợ cả ảnh tĩnh (vẽ khung) lẫn **Camera trực tiếp** (Flash, đổi camera, tự tách SSID/mật khẩu Wi-Fi, URL, SĐT, GPS...).
- **Bản đồ chỉ đường (OpenStreetMap):** `flutter_map` + `geolocator` tìm địa điểm xung quanh (quán ăn, cà phê, cây xăng, bệnh viện...) và vẽ đường đi ngắn nhất miễn phí.
- **Dịch ngôn ngữ AI & Giọng nói thành văn bản:** Dịch đa ngôn ngữ tự nhiên (6 ngôn ngữ) bằng Gemini và chuyển giọng nói tiếng Việt (`vi_VN`) thành chữ theo thời gian thực.

---

## Chạy nhanh ứng dụng

> Xem hướng dẫn cài đặt và sử dụng chi tiết tại [`docs/TAI_LIEU_HUONG_DAN.md`](docs/TAI_LIEU_HUONG_DAN.md).

```bash
flutter pub get
flutter run --dart-define=GEMINI_API_KEY=YOUR_GEMINI_API_KEY
```
