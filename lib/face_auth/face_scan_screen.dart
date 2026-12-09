import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'face_ai_service.dart';
import 'firebase_face_repo.dart';

class FaceScanScreen extends StatefulWidget {
  const FaceScanScreen({super.key});

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen> {
  final _aiService = FaceAIService();
  final _repo = FirebaseFaceRepo();
  final _picker = ImagePicker();

  bool _isScanning = false;
  FaceUserModel? _matchedUser;
  double? _similarityScore;
  String? _statusMessage;

  Future<void> _scanFace(ImageSource source) async {
    final XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _matchedUser = null;
        _statusMessage =
            'Không thể truy cập ${source == ImageSource.camera ? 'camera' : 'thư viện ảnh'}: ${e.message ?? e.code}';
      });
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _matchedUser = null;
        _statusMessage = 'Lỗi chọn ảnh: $e';
      });
      return;
    }
    if (picked == null) return;

    setState(() {
      _isScanning = true;
      _matchedUser = null;
      _statusMessage = 'Đang đối chiếu dữ liệu với Server...';
    });

    try {
      // 1. Trích xuất vector từ khuôn mặt vừa quét
      final ({List<double>? vector, String? error}) result;
      try {
        result = await _aiService.extractFaceVector(
          File(picked.path),
          requireStraightFace: false,
        );
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isScanning = false;
          _statusMessage = 'Lỗi xử lý AI khuôn mặt: $e';
        });
        return;
      }

      if (result.error != null || result.vector == null) {
        if (!mounted) return;
        setState(() {
          _isScanning = false;
          _statusMessage = result.error;
        });
        return;
      }

      // 2. Kéo danh sách vector đã đăng ký trên Firebase Firestore về
      final users = await _repo.getAllUsers();
      if (users.isEmpty) {
        setState(() {
          _isScanning = false;
          _statusMessage = 'Server chưa có dữ liệu khuôn mặt nào!';
        });
        return;
      }

      // 3. Tìm người có độ tương đồng cao nhất
      FaceUserModel? bestMatch;
      double bestScore = -1.0;

      for (final user in users) {
        final score = _aiService.cosineSimilarity(result.vector!, user.vector);
        if (score > bestScore) {
          bestScore = score;
          bestMatch = user;
        }
      }

      // Ngưỡng xác thực chuẩn của MobileFaceNet (Cosine >= 0.72)
      setState(() {
        _isScanning = false;
        if (bestMatch != null && bestScore >= 0.72) {
          _matchedUser = bestMatch;
          _similarityScore = bestScore;
          _statusMessage = null;
        } else {
          _matchedUser = null;
          _statusMessage =
              'Không khớp với bất kỳ ai trên hệ thống! (Độ khớp cao nhất: ${(bestScore * 100).toStringAsFixed(1)}%)';
        }
      });
    } catch (e) {
      setState(() {
        _isScanning = false;
        _statusMessage = 'Lỗi kết nối Server: $e';
      });
    }
  }

  @override
  void dispose() {
    _aiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Quét xác thực khuôn mặt')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1A73E8).withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: const Color(0xFF1A73E8).withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.qr_code_scanner_rounded,
                    size: 56,
                    color: Color(0xFF1A73E8),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Đưa khuôn mặt vào khung camera để tra cứu thông tin trực tuyến',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _isScanning
                            ? null
                            : () => _scanFace(ImageSource.camera),
                        icon: const Icon(Icons.camera_front_rounded),
                        label: const Text('Quét bằng Camera'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: _isScanning
                            ? null
                            : () => _scanFace(ImageSource.gallery),
                        icon: const Icon(Icons.image_search_rounded),
                        label: const Text('Chọn ảnh'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            if (_isScanning)
              const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Đang trích xuất đặc trưng & truy vấn Server...'),
                ],
              ),

            if (_statusMessage != null && !_isScanning)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: Colors.red.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

            // Thẻ thông tin cá nhân hiện ra khi quét khớp
            if (_matchedUser != null && !_isScanning)
              Card(
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 28,
                            backgroundColor: Colors.green,
                            child: Icon(
                              Icons.verified_user_rounded,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'XÁC THỰC THÀNH CÔNG',
                                  style: TextStyle(
                                    color: Colors.green,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  _matchedUser!.fullName,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 28),
                      _infoRow(
                        Icons.cake_rounded,
                        'Ngày sinh',
                        _matchedUser!.dob,
                      ),
                      const SizedBox(height: 10),
                      _infoRow(
                        Icons.badge_rounded,
                        'MSSV / Mã định danh',
                        _matchedUser!.studentId,
                      ),
                      const SizedBox(height: 10),
                      _infoRow(
                        Icons.analytics_rounded,
                        'Độ chính xác khớp',
                        '${((_similarityScore ?? 0) * 100).toStringAsFixed(1)}%',
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 20, color: const Color(0xFF1A73E8)),
        const SizedBox(width: 10),
        Text('$label: ', style: const TextStyle(color: Colors.grey)),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
      ],
    );
  }
}
