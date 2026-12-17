import 'package:shared_preferences/shared_preferences.dart';

class UserProfile {
  final String fullName;
  final String dob;
  final String phone;
  final String homeAddress;

  UserProfile({
    required this.fullName,
    required this.dob,
    required this.phone,
    required this.homeAddress,
  });

  bool get hasHomeAddress => homeAddress.trim().isNotEmpty;
  bool get isComplete =>
      fullName.trim().isNotEmpty &&
      dob.trim().isNotEmpty &&
      phone.trim().isNotEmpty &&
      homeAddress.trim().isNotEmpty;
}

class LocalProfileService {
  static const _kName = 'user_full_name';
  static const _kDob = 'user_dob';
  static const _kPhone = 'user_phone';
  static const _kAddress = 'user_home_address';
  static const _kGeminiApiKey = 'gemini_api_key';

  static Future<UserProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    return UserProfile(
      fullName: prefs.getString(_kName) ?? '',
      dob: prefs.getString(_kDob) ?? '',
      phone: prefs.getString(_kPhone) ?? '',
      homeAddress: prefs.getString(_kAddress) ?? '',
    );
  }

  static Future<void> saveProfile(UserProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kName, profile.fullName.trim());
    await prefs.setString(_kDob, profile.dob.trim());
    await prefs.setString(_kPhone, profile.phone.trim());
    await prefs.setString(_kAddress, profile.homeAddress.trim());
  }

  static Future<String> loadGeminiApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kGeminiApiKey) ?? '';
  }

  static Future<void> saveGeminiApiKey(String apiKey) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = apiKey.trim();
    if (trimmed.isEmpty) {
      await prefs.remove(_kGeminiApiKey);
    } else {
      await prefs.setString(_kGeminiApiKey, trimmed);
    }
  }
}
