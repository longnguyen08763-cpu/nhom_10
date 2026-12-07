import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Structured output returned by [TextRecognitionService].
class RecognizedTextResult {
  const RecognizedTextResult({
    required this.fullText,
    required this.blocks,
    required this.processingTime,
    required this.script,
  });

  final String fullText;
  final List<TextBlock> blocks;
  final Duration processingTime;
  final TextRecognitionScript script;

  bool get isEmpty => fullText.trim().isEmpty;

  int get lineCount =>
      blocks.fold<int>(0, (sum, block) => sum + block.lines.length);

  int get wordCount {
    final trimmed = fullText.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  int get characterCount => fullText.trim().length;
}

/// Service wrapping Google ML Kit's [TextRecognizer].
class TextRecognitionService {
  TextRecognitionService({
    TextRecognitionScript initialScript = TextRecognitionScript.latin,
  }) : _currentScript = initialScript,
       _textRecognizer = TextRecognizer(script: initialScript);

  TextRecognitionScript _currentScript;
  TextRecognizer _textRecognizer;

  TextRecognitionScript get currentScript => _currentScript;

  static String scriptLabel(TextRecognitionScript script) {
    switch (script) {
      case TextRecognitionScript.latin:
        return 'Latin (Tiếng Việt / Anh)';
      case TextRecognitionScript.chinese:
        return 'Tiếng Trung';
      case TextRecognitionScript.japanese:
        return 'Tiếng Nhật';
      case TextRecognitionScript.korean:
        return 'Tiếng Hàn';
      case TextRecognitionScript.devanagiri:
        return 'Devanagari';
    }
  }

  /// Switches the active recognition script and recreates the underlying recognizer.
  Future<void> setScript(TextRecognitionScript script) async {
    if (_currentScript == script) return;
    await _textRecognizer.close();
    _currentScript = script;
    _textRecognizer = TextRecognizer(script: script);
  }

  /// Recognizes text from an image file on disk.
  Future<RecognizedTextResult> recognizeFromFilePath(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    final stopwatch = Stopwatch()..start();
    final recognizedText = await _textRecognizer.processImage(inputImage);
    stopwatch.stop();

    return RecognizedTextResult(
      fullText: recognizedText.text,
      blocks: recognizedText.blocks,
      processingTime: stopwatch.elapsed,
      script: _currentScript,
    );
  }

  /// Releases native ML Kit resources.
  Future<void> dispose() async {
    await _textRecognizer.close();
  }
}
