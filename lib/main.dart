import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import 'face_auth/face_register_screen.dart';
import 'face_auth/face_scan_screen.dart';
import 'firebase_options.dart';
import 'screens/barcode_scanner_screen.dart';
import 'screens/text_recognition_screen.dart';
import 'screens/voice_to_text_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? firebaseInitError;
  try {
    final options = DefaultFirebaseOptions.currentPlatformOrNull;
    if (options != null) {
      await Firebase.initializeApp(options: options);
    } else {
      await Firebase.initializeApp();
    }
  } catch (e, stackTrace) {
    firebaseInitError = e.toString();
    debugPrint('Firebase initialization failed: $e\n$stackTrace');
  }
  runApp(Nhom10App(firebaseInitError: firebaseInitError));
}

class Nhom10App extends StatelessWidget {
  const Nhom10App({super.key, this.firebaseInitError});

  final String? firebaseInitError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nhóm 10 - Smart AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      home: HomeMenuScreen(firebaseInitError: firebaseInitError),
    );
  }
}

class HomeMenuScreen extends StatelessWidget {
  const HomeMenuScreen({super.key, this.firebaseInitError});

  final String? firebaseInitError;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        title: const Text(
          'Ứng dụng Nhóm 10',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (firebaseInitError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                'Không thể khởi tạo Firebase: $firebaseInitError',
                style: TextStyle(color: Colors.red.shade900, fontSize: 13),
              ),
            ),
          ],
          _buildMenuCard(
            context: context,
            title: 'Đăng ký khuôn mặt (Server)',
            subtitle: 'Chụp mặt & lưu hồ sơ cá nhân lên Cloud',
            icon: Icons.person_add_alt_1_rounded,
            color: const Color(0xFF0F9D58),
            page: const FaceRegisterScreen(),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Quét xác thực khuôn mặt',
            subtitle: 'Nhận diện khuôn mặt online & hiển thị thông tin',
            icon: Icons.face_unlock_rounded,
            color: const Color(0xFFEA4335),
            page: const FaceScanScreen(),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Quét văn bản (OCR)',
            subtitle: 'Trích xuất chữ từ hình ảnh bằng Google ML Kit',
            icon: Icons.document_scanner_rounded,
            color: const Color(0xFF1A73E8),
            page: const TextRecognitionScreen(),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Quét mã vạch & QR',
            subtitle: 'Nhận diện mã vạch, QR Code trực tiếp & từ ảnh',
            icon: Icons.qr_code_scanner_rounded,
            color: const Color(0xFFF29900),
            page: const BarcodeScannerScreen(),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Giọng nói thành văn bản',
            subtitle: 'Nói tiếng Việt để tự động gõ ra chữ',
            icon: Icons.mic_rounded,
            color: const Color(0xFF9334E6),
            page: const VoiceToTextScreen(),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Widget page,
  }) {
    return Card(
      elevation: 2,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 30),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(subtitle, style: const TextStyle(fontSize: 13)),
        ),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 18),
        onTap: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => page));
        },
      ),
    );
  }
}
