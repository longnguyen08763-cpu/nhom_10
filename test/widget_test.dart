import 'package:flutter_test/flutter_test.dart';

import 'package:nhom_10/main.dart';

void main() {
  Future<void> scrollToText(WidgetTester tester, String text) async {
    await tester.scrollUntilVisible(find.text(text), 200);
    await tester.pumpAndSettle();
  }

  testWidgets('Home menu renders all 8 feature cards', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    expect(find.text('Ứng dụng Nhóm 10'), findsOneWidget);
    expect(find.text('Trợ lý điều hành AI'), findsOneWidget);

    for (final title in const [
      'Bản đồ chỉ đường (OpenStreetMap)',
      'Tạo ảnh thẻ 3x4 (Tách nền xanh)',
      'Dịch ngôn ngữ AI',
      'Đăng ký khuôn mặt (Server)',
      'Quét xác thực khuôn mặt',
      'Quét văn bản (OCR)',
      'Quét mã vạch & QR',
      'Giọng nói thành văn bản',
    ]) {
      await scrollToText(tester, title);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('Navigating to TextRecognitionScreen renders OCR controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    await scrollToText(tester, 'Quét văn bản (OCR)');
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

    await scrollToText(tester, 'Quét mã vạch & QR');
    await tester.tap(find.text('Quét mã vạch & QR'));
    await tester.pumpAndSettle();

    expect(find.text('Quét mã vạch & QR'), findsOneWidget);
    expect(find.text('Google ML Kit Barcode'), findsOneWidget);
    expect(find.text('Từ ảnh / Chụp ảnh'), findsOneWidget);
    expect(find.text('Camera trực tiếp'), findsOneWidget);
    expect(find.text('Chụp ảnh mã'), findsOneWidget);
    expect(find.text('Chọn từ thư viện'), findsOneWidget);
  });

  testWidgets('Navigating to IdPhotoScreen and TranslateScreen works', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const Nhom10App());

    await scrollToText(tester, 'Tạo ảnh thẻ 3x4 (Tách nền xanh)');
    await tester.tap(find.text('Tạo ảnh thẻ 3x4 (Tách nền xanh)'));
    await tester.pumpAndSettle();
    expect(find.text('Tạo ảnh thẻ 3x4 AI'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await scrollToText(tester, 'Dịch ngôn ngữ AI');
    await tester.tap(find.text('Dịch ngôn ngữ AI'));
    await tester.pumpAndSettle();
    expect(find.text('Dịch ngôn ngữ AI'), findsOneWidget);
    expect(find.text('Dịch ngay'), findsOneWidget);
  });
}
