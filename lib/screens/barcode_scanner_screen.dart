import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/barcode_scanner_service.dart';
import '../widgets/barcode_bounding_box_painter.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final BarcodeScannerService _scannerService;

  // 0 = Quét từ ảnh / Chụp ảnh, 1 = Camera trực tiếp (Live)
  int _scanMode = 0;

  // State cho chế độ ảnh tĩnh
  String? _imagePath;
  Size? _imageSize;
  bool _showBoundingBoxes = true;

  // State cho chế độ Live Camera
  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;
  CameraController? _cameraController;
  bool _isInitializingCamera = false;
  bool _isStreamingFrame = false;
  bool _isLivePaused = false;
  bool _isTorchOn = false;

  // Kết quả chung
  BarcodeScanResult? _result;
  bool _isProcessing = false;
  String? _errorMessage;

  bool get _isMobilePlatform {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  @override
  void initState() {
    super.initState();
    _scannerService = BarcodeScannerService();
  }

  @override
  void dispose() {
    _disposeCamera();
    _scannerService.dispose();
    super.dispose();
  }

  Future<void> _switchMode(int mode) async {
    if (_scanMode == mode) return;
    setState(() {
      _scanMode = mode;
      _errorMessage = null;
      _result = null;
    });

    if (mode == 1) {
      await _startLiveCamera();
    } else {
      await _disposeCamera();
    }
  }

  Future<void> _startLiveCamera() async {
    if (!_isMobilePlatform) {
      setState(() {
        _errorMessage =
            'Google ML Kit chỉ hỗ trợ quét trực tiếp trên Android hoặc iOS.';
      });
      return;
    }

    setState(() {
      _isInitializingCamera = true;
      _errorMessage = null;
      _isLivePaused = false;
      _isTorchOn = false;
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
        final backIndex = _cameras.indexWhere(
          (c) => c.lensDirection == CameraLensDirection.back,
        );
        if (backIndex != -1) {
          _selectedCameraIndex = backIndex;
        }
      }

      if (_cameras.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isInitializingCamera = false;
          _errorMessage = 'Không tìm thấy camera nào trên thiết bị.';
        });
        return;
      }

      await _disposeCamera();

      final camera = _cameras[_selectedCameraIndex];
      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );

      _cameraController = controller;
      await controller.initialize();
      await controller.startImageStream(_processCameraFrame);

      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _errorMessage = 'Không thể khởi động camera: $e';
      });
    }
  }

  Future<void> _disposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    _isStreamingFrame = false;
    _isTorchOn = false;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          await controller.stopImageStream();
        }
      } catch (_) {}
      await controller.dispose();
    }
  }

  Future<void> _processCameraFrame(CameraImage image) async {
    final controller = _cameraController;
    if (controller == null ||
        !controller.value.isInitialized ||
        _isStreamingFrame ||
        _isLivePaused) {
      return;
    }

    _isStreamingFrame = true;
    try {
      final inputImage = BarcodeScannerService.cameraImageToInputImage(
        image: image,
        camera: _cameras[_selectedCameraIndex],
        deviceOrientation: controller.value.deviceOrientation,
      );
      if (inputImage == null) return;

      final scanResult = await _scannerService.scanFromInputImage(inputImage);
      if (!mounted || _isLivePaused) return;

      if (scanResult.barcodes.isNotEmpty) {
        HapticFeedback.mediumImpact();
        setState(() {
          _result = scanResult;
          _isLivePaused = true;
        });
      }
    } catch (_) {
      // Bỏ qua lỗi frame đơn lẻ khi camera đang lấy nét/chuyển cảnh
    } finally {
      _isStreamingFrame = false;
    }
  }

  Future<void> _toggleTorch() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    try {
      final next = !_isTorchOn;
      await controller.setFlashMode(next ? FlashMode.torch : FlashMode.off);
      if (!mounted) return;
      setState(() => _isTorchOn = next);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Camera này không hỗ trợ đèn Flash.')),
      );
    }
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2 || _isInitializingCamera) return;
    _selectedCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _startLiveCamera();
  }

  void _resumeLiveScan() {
    setState(() {
      _result = null;
      _isLivePaused = false;
    });
  }

  Future<Size> _getImageSize(String path) async {
    final bytes = await File(path).readAsBytes();
    final completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, completer.complete);
    final decoded = await completer.future;
    final size = Size(decoded.width.toDouble(), decoded.height.toDouble());
    decoded.dispose();
    return size;
  }

  Future<void> _pickAndScanImage(ImageSource source) async {
    if (!_isMobilePlatform) {
      setState(() {
        _errorMessage =
            'Google ML Kit chỉ hỗ trợ chạy trên thiết bị Android hoặc iOS.';
      });
      return;
    }

    try {
      final pickedFile = await _imagePicker.pickImage(
        source: source,
        imageQuality: 95,
      );
      if (pickedFile == null) return;

      final imageSize = await _getImageSize(pickedFile.path);
      setState(() {
        _imagePath = pickedFile.path;
        _imageSize = imageSize;
        _result = null;
        _errorMessage = null;
        _isProcessing = true;
      });

      final result = await _scannerService.scanFromFilePath(pickedFile.path);
      if (!mounted) return;

      if (result.barcodes.isNotEmpty) {
        HapticFeedback.lightImpact();
      }
      setState(() {
        _result = result;
        _isProcessing = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage =
            'Không thể truy cập ${source == ImageSource.camera ? 'camera' : 'thư viện ảnh'}: ${e.message ?? e.code}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Lỗi khi quét mã vạch: $e';
      });
    }
  }

  void _clearImageResult() {
    setState(() {
      _imagePath = null;
      _imageSize = null;
      _result = null;
      _errorMessage = null;
      _isProcessing = false;
    });
  }

  Future<void> _copyText(String text, {String? label}) async {
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label ?? 'Đã sao chép nội dung mã vào bộ nhớ tạm'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Quét mã vạch & QR'),
            Text(
              'Google ML Kit Barcode',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          if (_scanMode == 0 && _imagePath != null)
            IconButton(
              tooltip: 'Xóa ảnh và kết quả',
              onPressed: _isProcessing ? null : _clearImageResult,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!_isMobilePlatform) _buildPlatformNotice(colorScheme),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment<int>(
                    value: 0,
                    icon: Icon(Icons.image_search_rounded),
                    label: Text('Từ ảnh / Chụp ảnh'),
                  ),
                  ButtonSegment<int>(
                    value: 1,
                    icon: Icon(Icons.qr_code_scanner_rounded),
                    label: Text('Camera trực tiếp'),
                  ),
                ],
                selected: {_scanMode},
                onSelectionChanged: (selection) => _switchMode(selection.first),
              ),
              const SizedBox(height: 16),
              if (_scanMode == 0) ...[
                _buildStaticImageCard(colorScheme),
                const SizedBox(height: 16),
                _buildImageActionButtons(),
              ] else ...[
                _buildLiveCameraCard(colorScheme),
              ],
              if (_errorMessage != null) ...[
                const SizedBox(height: 16),
                _buildErrorCard(colorScheme),
              ],
              if (_isProcessing) ...[
                const SizedBox(height: 16),
                _buildLoadingCard(colorScheme),
              ],
              if (!_isProcessing && _result != null) ...[
                const SizedBox(height: 20),
                _buildResultSection(colorScheme, _result!),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlatformNotice(ColorScheme colorScheme) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: colorScheme.onTertiaryContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Lưu ý: Google ML Kit hoạt động trên Android và iOS. Hãy chạy ứng dụng trên máy ảo hoặc điện thoại thật để quét mã.',
              style: TextStyle(
                color: colorScheme.onTertiaryContainer,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStaticImageCard(ColorScheme colorScheme) {
    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            height: 270,
            width: double.infinity,
            color: colorScheme.surfaceContainerLow,
            child: _imagePath == null
                ? _buildEmptyImagePlaceholder(colorScheme)
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(File(_imagePath!), fit: BoxFit.contain),
                      if (_showBoundingBoxes &&
                          _result != null &&
                          _imageSize != null)
                        CustomPaint(
                          painter: BarcodeBoundingBoxPainter(
                            barcodes: _result!.barcodes,
                            imageSize: _imageSize!,
                            boxColor: const Color(0xFFF29900),
                          ),
                        ),
                    ],
                  ),
          ),
          if (_imagePath != null &&
              _result != null &&
              _result!.barcodes.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.4,
                ),
                border: Border(
                  top: BorderSide(color: colorScheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.crop_free_rounded,
                    size: 18,
                    color: Color(0xFFF29900),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Hiển thị khung vị trí mã vạch',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  Switch(
                    value: _showBoundingBoxes,
                    onChanged: (value) {
                      setState(() => _showBoundingBoxes = value);
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyImagePlaceholder(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF29900).withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.qr_code_2_rounded,
              size: 46,
              color: Color(0xFFF29900),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Chưa có ảnh mã vạch / QR Code',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Hỗ trợ QR Code, EAN-13, EAN-8, UPC, Code 128, Code 39, PDF417, Data Matrix, Aztec...',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageActionButtons() {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _isProcessing
                ? null
                : () => _pickAndScanImage(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_rounded),
            label: const Text('Chụp ảnh mã'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: _isProcessing
                ? null
                : () => _pickAndScanImage(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_rounded),
            label: const Text('Chọn từ thư viện'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLiveCameraCard(ColorScheme colorScheme) {
    final controller = _cameraController;

    return Card(
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Container(
            height: 320,
            width: double.infinity,
            color: Colors.black,
            child: _isInitializingCamera
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 12),
                        Text(
                          'Đang mở camera...',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  )
                : (controller == null || !controller.value.isInitialized)
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.videocam_off_rounded,
                            color: Colors.white70,
                            size: 42,
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'Camera chưa sẵn sàng',
                            style: TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.tonalIcon(
                            onPressed: _startLiveCamera,
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Thử mở lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: controller.value.previewSize?.height ?? 1,
                            height: controller.value.previewSize?.width ?? 1,
                            child: CameraPreview(controller),
                          ),
                        ),
                      ),
                      // Khung ngắm mã vạch ở giữa
                      Center(
                        child: Container(
                          width: 220,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _isLivePaused
                                  ? Colors.greenAccent
                                  : const Color(0xFFF29900),
                              width: 3,
                            ),
                          ),
                        ),
                      ),
                      // Thanh trạng thái nhỏ phía dưới khung camera
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            _isLivePaused
                                ? 'Đã bắt được mã! Bấm "Quét tiếp" để quét mã khác.'
                                : 'Đưa mã vạch hoặc QR Code vào khung ngắm...',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: colorScheme.surfaceContainerLow,
            child: Row(
              children: [
                IconButton.filledTonal(
                  tooltip: _isTorchOn ? 'Tắt đèn Flash' : 'Bật đèn Flash',
                  onPressed: _toggleTorch,
                  icon: Icon(
                    _isTorchOn
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded,
                  ),
                ),
                const SizedBox(width: 8),
                if (_cameras.length > 1)
                  IconButton.filledTonal(
                    tooltip: 'Đổi camera trước / sau',
                    onPressed: _flipCamera,
                    icon: const Icon(Icons.cameraswitch_rounded),
                  ),
                const Spacer(),
                if (_isLivePaused)
                  FilledButton.icon(
                    onPressed: _resumeLiveScan,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('Quét tiếp'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _errorMessage!,
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard(ColorScheme colorScheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        child: Column(
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Đang nhận diện mã vạch / QR Code...',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultSection(
    ColorScheme colorScheme,
    BarcodeScanResult result,
  ) {
    if (result.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 40,
                color: colorScheme.outline,
              ),
              const SizedBox(height: 10),
              Text(
                'Không tìm thấy mã vạch hoặc QR Code nào trong ảnh.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildStatChip(
              icon: Icons.qr_code_rounded,
              label: 'Phát hiện ${result.barcodes.length} mã',
              colorScheme: colorScheme,
            ),
            _buildStatChip(
              icon: Icons.timer_outlined,
              label: '${result.processingTime.inMilliseconds} ms',
              colorScheme: colorScheme,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...List.generate(result.barcodes.length, (index) {
          return _buildBarcodeCard(
            colorScheme: colorScheme,
            barcode: result.barcodes[index],
            index: index,
          );
        }),
      ],
    );
  }

  Widget _buildStatChip({
    required IconData icon,
    required String label,
    required ColorScheme colorScheme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colorScheme.secondaryContainer.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: colorScheme.onSecondaryContainer),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSecondaryContainer,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarcodeCard({
    required ColorScheme colorScheme,
    required Barcode barcode,
    required int index,
  }) {
    final content = barcode.displayValue ?? barcode.rawValue ?? '';
    final formatName = BarcodeScannerService.formatLabel(barcode.format);
    final typeName = BarcodeScannerService.typeLabel(barcode.type);
    final details = BarcodeScannerService.extractDetails(barcode);

    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: const Color(0xFFF29900),
                  foregroundColor: Colors.white,
                  child: Text(
                    '${index + 1}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF29900).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    formatName,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFB06D00),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    typeName,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: content.isEmpty
                      ? null
                      : () => _copyText(content),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Sao chép'),
                ),
              ],
            ),
            const Divider(height: 20),
            const Text(
              'Giá trị mã:',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              content.isEmpty ? '(Mã không chứa văn bản hiển thị)' : content,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: details.map((item) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.label}: ',
                            style: TextStyle(
                              fontSize: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Expanded(
                            child: SelectableText(
                              item.value,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _copyText(
                              item.value,
                              label: 'Đã sao chép ${item.label}',
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Icon(
                                Icons.copy_rounded,
                                size: 15,
                                color: colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
