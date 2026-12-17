import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'config/app_config.dart';
import 'face_auth/face_register_screen.dart';
import 'face_auth/face_scan_screen.dart';
import 'firebase_options.dart';
import 'screens/barcode_scanner_screen.dart';
import 'screens/id_photo_screen.dart';
import 'screens/osm_navigation_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/text_recognition_screen.dart';
import 'screens/translate_screen.dart';
import 'screens/voice_to_text_screen.dart';
import 'services/ai_orchestrator.dart';
import 'services/local_profile_service.dart';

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

class HomeMenuScreen extends StatefulWidget {
  const HomeMenuScreen({super.key, this.firebaseInitError});

  final String? firebaseInitError;

  @override
  State<HomeMenuScreen> createState() => _HomeMenuScreenState();
}

class _HomeMenuScreenState extends State<HomeMenuScreen> {
  AiOrchestrator? _aiOrchestrator;
  String? _orchestratorApiKey;
  final SpeechToText _speechToText = SpeechToText();

  bool _isListening = false;
  bool _isProcessingAi = false;
  String _recognizedSpeech = '';
  String _aiStatusMessage = 'Nhấn nút Mic bên dưới để ra lệnh bằng giọng nói';

  @override
  void initState() {
    super.initState();
    _initSpeechSafely();
  }

  Future<void> _initSpeechSafely() async {
    try {
      await _speechToText.initialize();
    } catch (_) {
      // Ignore on platforms/tests where speech plugin is unavailable.
    }
  }

  @override
  void dispose() {
    _speechToText.cancel();
    super.dispose();
  }

  Future<void> _toggleVoiceCommand() async {
    if (_isProcessingAi) return;

    if (_isListening) {
      await _speechToText.stop();
      if (!mounted) return;
      setState(() => _isListening = false);
      if (_recognizedSpeech.trim().isNotEmpty) {
        await _handleAiCommand(_recognizedSpeech);
      }
      return;
    }

    bool available = false;
    try {
      available = await _speechToText.initialize();
    } catch (_) {
      available = false;
    }
    if (!mounted) return;
    if (!available) {
      _showAlert(
        'Lỗi Micro',
        'Không thể khởi động Micro. Vui lòng cấp quyền trong Cài đặt.',
      );
      return;
    }

    setState(() {
      _isListening = true;
      _recognizedSpeech = '';
      _aiStatusMessage = 'Đang nghe lệnh của bạn...';
    });

    await _speechToText.listen(
      listenOptions: SpeechListenOptions(localeId: 'vi_VN'),
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _recognizedSpeech = result.recognizedWords;
        });
        if (result.finalResult && _recognizedSpeech.trim().isNotEmpty) {
          setState(() => _isListening = false);
          _handleAiCommand(_recognizedSpeech);
        }
      },
    );
  }

  Future<void> _handleAiCommand(String commandText) async {
    final apiKey = await AppConfig.resolveGeminiApiKey();
    if (!mounted) return;
    if (!AppConfig.isValidGeminiKey(apiKey)) {
      _showAlert(
        'Chưa có Gemini API Key',
        'Vui lòng chạy/build kèm --dart-define=GEMINI_API_KEY=... hoặc nhập key trong mục Thông tin cá nhân.',
      );
      return;
    }

    if (_aiOrchestrator == null || _orchestratorApiKey != apiKey) {
      _aiOrchestrator = AiOrchestrator(apiKey);
      _orchestratorApiKey = apiKey;
    }

    setState(() {
      _isProcessingAi = true;
      _aiStatusMessage = 'AI đang phân tích: "$commandText"...';
    });

    try {
      final result = await _aiOrchestrator!.processCommand(commandText);
      if (!mounted) return;

      setState(() {
        _isProcessingAi = false;
        _aiStatusMessage = result.message;
      });

      switch (result.action) {
        case AppActionType.navigateHome:
          final profile = await LocalProfileService.loadProfile();
          if (!mounted) return;
          if (!profile.hasHomeAddress) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Chưa có địa chỉ nhà. Vui lòng nhập thông tin cá nhân trước!',
                ),
              ),
            );
            final saved = await Navigator.push<bool>(
              context,
              MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
            );
            if (saved == true && mounted) {
              final updatedProfile = await LocalProfileService.loadProfile();
              if (updatedProfile.hasHomeAddress && mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OsmNavigationScreen(
                      destinationAddress: updatedProfile.homeAddress,
                    ),
                  ),
                );
              }
            }
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OsmNavigationScreen(
                  destinationAddress: profile.homeAddress,
                ),
              ),
            );
          }
          break;

        case AppActionType.navigateToPlace:
          final dest = result.parameter ?? '';
          if (dest.isNotEmpty) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => OsmNavigationScreen(destinationAddress: dest),
              ),
            );
          }
          break;

        case AppActionType.openIdPhoto:
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const IdPhotoScreen()),
          );
          break;

        case AppActionType.openFaceScan:
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const FaceScanScreen()),
          );
          break;

        case AppActionType.openTranslate:
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  TranslateScreen(initialText: result.parameter ?? ''),
            ),
          );
          break;

        case AppActionType.openProfileEdit:
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
          );
          break;

        case AppActionType.answerQuestion:
          _showAlert('Trợ lý AI', result.message);
          break;

        case AppActionType.unknownCommand:
          _showAlert('AI không hiểu lệnh', result.message);
          break;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessingAi = false;
        _aiStatusMessage = 'Có lỗi xảy ra khi gọi AI.';
      });
      _showAlert('Lỗi kết nối AI', 'Không thể xử lý lệnh lúc này: $e');
    }
  }

  void _showAlert(String title, String content) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(content),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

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
        actions: [
          IconButton(
            tooltip: 'Thông tin cá nhân (AI ghi nhớ)',
            icon: const Icon(Icons.account_circle_rounded, size: 28),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ProfileSetupScreen()),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          // Khung hiển thị trạng thái AI & câu lệnh vừa nói
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1A73E8), Color(0xFF4285F4)],
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                Icon(
                  _isListening ? Icons.graphic_eq : Icons.auto_awesome,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Trợ lý điều hành AI',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _recognizedSpeech.isNotEmpty && _isListening
                            ? '"$_recognizedSpeech"'
                            : _aiStatusMessage,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          if (widget.firebaseInitError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(
                'Không thể khởi tạo Firebase: ${widget.firebaseInitError}',
                style: TextStyle(color: Colors.red.shade900, fontSize: 13),
              ),
            ),
          ],

          _buildMenuCard(
            context: context,
            title: 'Bản đồ chỉ đường (OpenStreetMap)',
            subtitle: 'Tìm đường ngắn nhất về nhà hoặc địa điểm bất kỳ',
            icon: Icons.map_rounded,
            color: const Color(0xFF00897B),
            page: const OsmNavigationScreen(destinationAddress: ''),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Tạo ảnh thẻ 3x4 (Tách nền xanh)',
            subtitle: 'Tự động tách nền, làm mịn da & cân sáng studio',
            icon: Icons.portrait_rounded,
            color: const Color(0xFF0288D1),
            page: const IdPhotoScreen(),
          ),
          const SizedBox(height: 12),
          _buildMenuCard(
            context: context,
            title: 'Dịch ngôn ngữ AI',
            subtitle: 'Dịch đa ngôn ngữ tự nhiên chuẩn ngữ cảnh',
            icon: Icons.translate_rounded,
            color: const Color(0xFF5E35B1),
            page: const TranslateScreen(),
          ),
          const SizedBox(height: 12),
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
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _toggleVoiceCommand,
        backgroundColor: _isListening ? Colors.red : const Color(0xFF1A73E8),
        foregroundColor: Colors.white,
        icon: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded),
        label: Text(
          _isListening
              ? 'Đang nghe... (Bấm để dừng)'
              : (_isProcessingAi ? 'AI đang xử lý...' : 'Ra lệnh cho AI'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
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
