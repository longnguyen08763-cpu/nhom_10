import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

import 'face_ai_service.dart';
import 'firebase_face_repo.dart';

class FaceRegisterScreen extends StatefulWidget {
  const FaceRegisterScreen({super.key});

  @override
  State<FaceRegisterScreen> createState() => _FaceRegisterScreenState();
}

class _FaceRegisterScreenState extends State<FaceRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _mssvCtrl = TextEditingController();

  final _aiService = FaceAIService();
  final _repo = FirebaseFaceRepo();
  final _picker = ImagePicker();

  File? _selectedImage;
  bool _isLoading = false;

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        preferredCameraDevice: CameraDevice.front,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (picked != null && mounted) {
        setState(() => _selectedImage = File(picked.path));
      }
    } on PlatformException catch (e) {
      if (!mounted) return;
      _showMsg(
        'Không thể truy cập ${source == ImageSource.camera ? 'camera' : 'thư viện ảnh'}: ${e.message ?? e.code}',
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;
      _showMsg('Lỗi chọn ảnh: $e', isError: true);
    }
  }

  Future<void> _submitRegistration() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedImage == null) {
      _showMsg('Vui lòng chụp hoặc chọn ảnh khuôn mặt!', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Trích xuất vector khuôn mặt bằng AI
      final ({List<double>? vector, String? error}) result;
      try {
        result = await _aiService.extractFaceVector(_selectedImage!);
      } catch (e) {
        if (!mounted) return;
        _showMsg('Lỗi xử lý AI khuôn mặt: $e', isError: true);
        return;
      }

      if (result.error != null || result.vector == null) {
        if (!mounted) return;
        _showMsg(result.error ?? 'Lỗi xử lý khuôn mặt', isError: true);
        return;
      }

      // 2. Đẩy thông tin + vector lên Firebase Firestore
      await _repo.registerUser(
        fullName: _nameCtrl.text,
        dob: _dobCtrl.text,
        studentId: _mssvCtrl.text,
        vector: result.vector!,
      );

      if (!mounted) return;
      _showMsg('Đăng ký khuôn mặt lên Server thành công!');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      _showMsg('Lỗi kết nối Server: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showMsg(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _mssvCtrl.dispose();
    _aiService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đăng ký khuôn mặt Online')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              // Khung xem trước ảnh khuôn mặt
              Container(
                width: 180,
                height: 180,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.grey.shade200,
                  border: Border.all(color: const Color(0xFF1A73E8), width: 3),
                  image: _selectedImage != null
                      ? DecorationImage(
                          image: FileImage(_selectedImage!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _selectedImage == null
                    ? const Icon(
                        Icons.face_retouching_natural,
                        size: 72,
                        color: Colors.grey,
                      )
                    : null,
              ),
              const SizedBox(height: 16),

              // 2 nút chụp camera hoặc chọn thư viện (tiện test trên máy ảo)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_rounded),
                    label: const Text('Chụp mặt'),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_rounded),
                    label: const Text('Thư viện'),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Họ và tên',
                  prefixIcon: Icon(Icons.person_outline),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nhập họ và tên' : null,
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _dobCtrl,
                decoration: const InputDecoration(
                  labelText: 'Ngày tháng năm sinh (VD: 15/08/2005)',
                  prefixIcon: Icon(Icons.cake_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nhập ngày sinh' : null,
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _mssvCtrl,
                decoration: const InputDecoration(
                  labelText: 'Mã số sinh viên / Chức vụ',
                  prefixIcon: Icon(Icons.badge_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Nhập MSSV' : null,
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  onPressed: _isLoading ? null : _submitRegistration,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.cloud_upload_rounded),
                  label: Text(
                    _isLoading
                        ? 'Đang mã hóa & lưu Server...'
                        : 'Lưu lên Server',
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
