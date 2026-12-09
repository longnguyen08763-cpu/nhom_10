import 'package:flutter_test/flutter_test.dart';

import 'package:nhom_10/main.dart';

void main() {
  testWidgets('Home menu renders all 5 feature cards', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    expect(find.text('Ứng dụng Nhóm 10'), findsOneWidget);
    expect(find.text('Đăng ký khuôn mặt (Server)'), findsOneWidget);
    expect(find.text('Quét xác thực khuôn mặt'), findsOneWidget);
    expect(find.text('Quét văn bản (OCR)'), findsOneWidget);
    expect(find.text('Quét mã vạch & QR'), findsOneWidget);
    expect(find.text('Giọng nói thành văn bản'), findsOneWidget);
  });

  testWidgets('Navigating to TextRecognitionScreen renders OCR controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    await tester.tap(find.text('Quét văn bản (OCR)'));
    await tester.pumpAndSettle();

    expect(find.text('Nhận diện văn bản'), findsOneWidget);
    expect(find.text('Google ML Kit OCR'), findsOneWidget);
    expect(find.text('Chưa có ảnh nào được chọn'), findsOneWidget);
    expect(find.text('Chụp ảnh'), findsOneWidget);
    expect(find.text('Thư viện'), findsOneWidget);
  });

  testWidgets('Navigating to BarcodeScannerScreen renders barcode controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    await tester.tap(find.text('Quét mã vạch & QR'));
    await tester.pumpAndSettle();

    expect(find.text('Quét mã vạch & QR'), findsOneWidget);
    expect(find.text('Google ML Kit Barcode'), findsOneWidget);
    expect(find.text('Từ ảnh / Chụp ảnh'), findsOneWidget);
    expect(find.text('Camera trực tiếp'), findsOneWidget);
    expect(find.text('Chụp ảnh mã'), findsOneWidget);
    expect(find.text('Chọn từ thư viện'), findsOneWidget);
  });
}
