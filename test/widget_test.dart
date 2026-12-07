import 'package:flutter_test/flutter_test.dart';

import 'package:nhom_10/main.dart';

void main() {
  testWidgets('Text recognition screen renders initial controls', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const TextRecognitionApp());

    expect(find.text('Nhận diện văn bản'), findsOneWidget);
    expect(find.text('Google ML Kit OCR'), findsOneWidget);
    expect(find.text('Chưa có ảnh nào được chọn'), findsOneWidget);
    expect(find.text('Chụp ảnh'), findsOneWidget);
    expect(find.text('Thư viện'), findsOneWidget);
  });
}
