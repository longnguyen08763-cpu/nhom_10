import '../services/local_profile_service.dart';

/// Cấu hình ứng dụng nhận biến môi trường lúc build/chạy qua `--dart-define`.
class AppConfig {
  static const String geminiApiKeyFromEnv = String.fromEnvironment(
    'GEMINI_API_KEY',
  );

  static const String geminiModel = String.fromEnvironment(
    'GEMINI_MODEL',
    defaultValue: 'gemini-3.5-flash-lite',
  );

  static bool isValidGeminiKey(String? key) {
    final trimmed = key?.trim() ?? '';
    return trimmed.isNotEmpty &&
        trimmed != 'YOUR_GEMINI_API_KEY' &&
        trimmed != 'YOUR_GEMINI_API_KEY_HERE';
  }

  /// Lấy Gemini API Key: ưu tiên key gắn lúc build (`--dart-define=GEMINI_API_KEY=...`),
  /// nếu chưa có sẽ fallback sang key người dùng tự nhập trong Hồ sơ cá nhân.
  static Future<String> resolveGeminiApiKey() async {
    if (isValidGeminiKey(geminiApiKeyFromEnv)) {
      return geminiApiKeyFromEnv.trim();
    }
    final savedKey = await LocalProfileService.loadGeminiApiKey();
    if (isValidGeminiKey(savedKey)) {
      return savedKey.trim();
    }
    return '';
  }
}
