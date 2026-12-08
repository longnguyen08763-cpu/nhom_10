import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../services/text_recognition_service.dart';
import '../widgets/text_bounding_box_painter.dart';

class TextRecognitionScreen extends StatefulWidget {
  const TextRecognitionScreen({super.key});

  @override
  State<TextRecognitionScreen> createState() => _TextRecognitionScreenState();
}

class _TextRecognitionScreenState extends State<TextRecognitionScreen> {
  final ImagePicker _imagePicker = ImagePicker();
  late final TextRecognitionService _recognitionService;

  String? _imagePath;
  Size? _imageSize;
  RecognizedTextResult? _result;
  bool _isProcessing = false;
  bool _showBoundingBoxes = true;
  int _selectedResultTab = 0;
  String? _errorMessage;

  bool get _isMobilePlatform {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  @override
  void initState() {
    super.initState();
    _recognitionService = TextRecognitionService();
  }

  @override
  void dispose() {
    _recognitionService.dispose();
    super.dispose();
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

  Future<void> _pickAndRecognize(ImageSource source) async {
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
      if (!mounted) return;
      setState(() {
        _imagePath = pickedFile.path;
        _imageSize = imageSize;
        _result = null;
        _errorMessage = null;
        _isProcessing = true;
      });

      await _runRecognition(pickedFile.path);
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
        _errorMessage = 'Đã xảy ra lỗi: $e';
      });
    }
  }

  Future<void> _runRecognition(String path) async {
    try {
      final result = await _recognitionService.recognizeFromFilePath(path);
      if (!mounted) return;
      setState(() {
        _result = result;
        _isProcessing = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Lỗi khi nhận diện văn bản: $e';
      });
    }
  }

  Future<void> _changeScript(TextRecognitionScript script) async {
    try {
      await _recognitionService.setScript(script);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
        _errorMessage = 'Không thể chuyển bộ ký tự nhận diện: $e';
      });
      return;
    }
    if (!mounted) return;
    setState(() {});

    if (_imagePath != null && _isMobilePlatform) {
      setState(() {
        _isProcessing = true;
        _errorMessage = null;
      });
      await _runRecognition(_imagePath!);
    }
  }

  void _clearAll() {
    setState(() {
      _imagePath = null;
      _imageSize = null;
      _result = null;
      _errorMessage = null;
      _isProcessing = false;
      _selectedResultTab = 0;
    });
  }

  Future<void> _copyText(String text, {String? label}) async {
    if (text.trim().isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(label ?? 'Đã sao chép văn bản vào bộ nhớ tạm'),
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
            Text('Nhận diện văn bản'),
            Text(
              'Google ML Kit OCR',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<TextRecognitionScript>(
            tooltip: 'Chọn bộ ký tự nhận diện',
            icon: const Icon(Icons.translate_rounded),
            initialValue: _recognitionService.currentScript,
            onSelected: _changeScript,
            itemBuilder: (context) => TextRecognitionScript.values
                .map(
                  (script) => PopupMenuItem<TextRecognitionScript>(
                    value: script,
                    child: Row(
                      children: [
                        Icon(
                          script == _recognitionService.currentScript
                              ? Icons.check_circle_rounded
                              : Icons.circle_outlined,
                          size: 18,
                          color: script == _recognitionService.currentScript
                              ? colorScheme.primary
                              : colorScheme.outline,
                        ),
                        const SizedBox(width: 10),
                        Text(TextRecognitionService.scriptLabel(script)),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
          if (_imagePath != null)
            IconButton(
              tooltip: 'Xóa ảnh và kết quả',
              onPressed: _isProcessing ? null : _clearAll,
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
              _buildScriptBanner(colorScheme),
              const SizedBox(height: 12),
              _buildImageCard(colorScheme),
              const SizedBox(height: 16),
              _buildActionButtons(),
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
              'Lưu ý: Google ML Kit hoạt động trên Android và iOS. Hãy chạy ứng dụng trên máy ảo hoặc thiết bị thật để nhận diện ảnh.',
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

  Widget _buildScriptBanner(ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.language_rounded, size: 18, color: colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Bộ ký tự: ${TextRecognitionService.scriptLabel(_recognitionService.currentScript)}',
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
            ),
          ),
          if (_result != null)
            Text(
              '${_result!.processingTime.inMilliseconds} ms',
              style: TextStyle(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImageCard(ColorScheme colorScheme) {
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
            height: 280,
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
                          painter: TextBoundingBoxPainter(
                            blocks: _result!.blocks,
                            imageSize: _imageSize!,
                            boxColor: colorScheme.primary,
                          ),
                        ),
                    ],
                  ),
          ),
          if (_imagePath != null && _result != null && _result!.blocks.isNotEmpty)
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
                  Icon(
                    Icons.crop_free_rounded,
                    size: 18,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Hiển thị khung nhận diện văn bản',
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
              color: colorScheme.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.document_scanner_outlined,
              size: 44,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Chưa có ảnh nào được chọn',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            'Chụp ảnh hoặc chọn ảnh có chứa văn bản từ thư viện để trích xuất nội dung bằng Google ML Kit.',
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

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: _isProcessing
                ? null
                : () => _pickAndRecognize(ImageSource.camera),
            icon: const Icon(Icons.camera_alt_rounded),
            label: const Text('Chụp ảnh'),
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
                : () => _pickAndRecognize(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_rounded),
            label: const Text('Thư viện'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ),
      ],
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
          Icon(Icons.error_outline_rounded, color: colorScheme.onErrorContainer),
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
              'Đang nhận diện văn bản...',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultSection(
    ColorScheme colorScheme,
    RecognizedTextResult result,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildStatChip(
              icon: Icons.view_agenda_outlined,
              label: '${result.blocks.length} khối',
              colorScheme: colorScheme,
            ),
            _buildStatChip(
              icon: Icons.short_text_rounded,
              label: '${result.lineCount} dòng',
              colorScheme: colorScheme,
            ),
            _buildStatChip(
              icon: Icons.text_fields_rounded,
              label: '${result.wordCount} từ',
              colorScheme: colorScheme,
            ),
            _buildStatChip(
              icon: Icons.timer_outlined,
              label: '${result.processingTime.inMilliseconds} ms',
              colorScheme: colorScheme,
            ),
          ],
        ),
        const SizedBox(height: 14),
        SegmentedButton<int>(
          segments: [
            const ButtonSegment<int>(
              value: 0,
              icon: Icon(Icons.notes_rounded),
              label: Text('Văn bản đầy đủ'),
            ),
            ButtonSegment<int>(
              value: 1,
              icon: const Icon(Icons.layers_outlined),
              label: Text('Chi tiết khối (${result.blocks.length})'),
            ),
          ],
          selected: {_selectedResultTab},
          onSelectionChanged: (selection) {
            setState(() => _selectedResultTab = selection.first);
          },
        ),
        const SizedBox(height: 12),
        if (_selectedResultTab == 0)
          _buildFullTextCard(colorScheme, result)
        else
          _buildBlocksList(colorScheme, result),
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

  Widget _buildFullTextCard(
    ColorScheme colorScheme,
    RecognizedTextResult result,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kết quả nhận diện',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  onPressed: result.isEmpty
                      ? null
                      : () => _copyText(result.fullText),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Sao chép'),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 6),
            if (result.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Không tìm thấy văn bản nào trong ảnh.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
              )
            else
              SelectableText(
                result.fullText,
                style: const TextStyle(fontSize: 15, height: 1.5),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlocksList(
    ColorScheme colorScheme,
    RecognizedTextResult result,
  ) {
    if (result.blocks.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Không tìm thấy khối văn bản nào trong ảnh.',
            textAlign: TextAlign.center,
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ),
      );
    }

    return Column(
      children: List.generate(result.blocks.length, (index) {
        final block = result.blocks[index];
        final languages = block.recognizedLanguages
            .where((lang) => lang.isNotEmpty && lang != 'und')
            .toList();

        return Card(
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      child: Text(
                        '${index + 1}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Khối #${index + 1} • ${block.lines.length} dòng'
                        '${languages.isNotEmpty ? ' • ${languages.join(', ')}' : ''}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sao chép khối này',
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () => _copyText(
                        block.text,
                        label: 'Đã sao chép khối #${index + 1}',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(
                  block.text,
                  style: const TextStyle(fontSize: 14, height: 1.45),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
