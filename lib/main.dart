import 'package:flutter/material.dart';

import 'screens/text_recognition_screen.dart';
import 'screens/voice_to_text_screen.dart';

void main() {
  runApp(const Nhom10App());
}

class Nhom10App extends StatelessWidget {
  const Nhom10App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Nhóm 10 - Smart AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A73E8)),
        useMaterial3: true,
      ),
      home: const HomeMenuScreen(),
    );
  }
}

class HomeMenuScreen extends StatelessWidget {
  const HomeMenuScreen({super.key});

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
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _buildMenuCard(
              context: context,
              title: 'Quét văn bản (OCR)',
              subtitle: 'Chụp ảnh hoặc chọn ảnh để trích xuất chữ',
              icon: Icons.document_scanner_rounded,
              color: const Color(0xFF1A73E8),
              page: const TextRecognitionScreen(),
            ),
            const SizedBox(height: 14),
            _buildMenuCard(
              context: context,
              title: 'Giọng nói thành văn bản',
              subtitle: 'Nói tiếng Việt để tự động gõ ra chữ',
              icon: Icons.mic_rounded,
              color: const Color(0xFFEA4335),
              page: const VoiceToTextScreen(),
            ),
          ],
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
