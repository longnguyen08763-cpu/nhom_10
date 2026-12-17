import 'package:flutter/services.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_config.dart';

class TranslateScreen extends StatefulWidget {
  const TranslateScreen({super.key, this.initialText = '', this.apiKey = ''});

  final String initialText;
  final String apiKey;

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  static const List<String> _sourceLanguages = [
    'Tự động nhận diện',
    'Tiếng Việt',
    'Tiếng Anh',
    'Tiếng Nhật',
    'Tiếng Hàn',
    'Tiếng Trung',
    'Tiếng Pháp',
  ];

  static const List<String> _targetLanguages = [
    'Tiếng Việt',
    'Tiếng Anh',
    'Tiếng Nhật',
    'Tiếng Hàn',
    'Tiếng Trung',
    'Tiếng Pháp',
  ];

  late final TextEditingController _inputCtrl;
  String _sourceLang = 'Tự động nhận diện';
  String _targetLang = 'Tiếng Anh';
  String _translatedText = '';
  String? _errorMessage;
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    _inputCtrl = TextEditingController(text: widget.initialText);
    if (widget.initialText.trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _translate());
    }
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _translate() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      setState(() => _errorMessage = 'Vui lòng nhập văn bản cần dịch.');
      return;
    }

    final passedKey = widget.apiKey.trim();
    final key = AppConfig.isValidGeminiKey(passedKey)
        ? passedKey
        : await AppConfig.resolveGeminiApiKey();
    if (!AppConfig.isValidGeminiKey(key)) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Chưa có Gemini API Key. Hãy chạy/build kèm --dart-define=GEMINI_API_KEY=... hoặc nhập trong Hồ sơ cá nhân.';
      });
      return;
    }

    setState(() {
      _isTranslating = true;
      _errorMessage = null;
    });

    try {
      final model = GenerativeModel(model: AppConfig.geminiModel, apiKey: key);
      final sourceInstruction = _sourceLang == 'Tự động nhận diện'
          ? 'tự động nhận diện ngôn ngữ nguồn'
          : 'từ $_sourceLang';
      final prompt =
          'Hãy dịch đoạn văn bản sau ($sourceInstruction) sang $_targetLang một cách tự nhiên, đúng ngữ cảnh. Chỉ trả về phần văn bản đã dịch, không giải thích thêm.\n\n$text';

      final response = await model.generateContent([Content.text(prompt)]);
      if (!mounted) return;
      setState(() {
        _translatedText = (response.text ?? '').trim();
        _isTranslating = false;
        if (_translatedText.isEmpty) {
          _errorMessage = 'Không nhận được kết quả dịch từ AI.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _errorMessage = 'Lỗi dịch AI: $e';
      });
    }
  }

  void _swapLanguages() {
    if (_sourceLang == 'Tự động nhận diện') return;
    setState(() {
      final prevSource = _sourceLang;
      _sourceLang = _targetLang;
      _targetLang = prevSource;
      if (_translatedText.isNotEmpty) {
        _inputCtrl.text = _translatedText;
        _translatedText = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(title: const Text('Dịch ngôn ngữ AI'), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _sourceLang,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Ngôn ngữ nguồn',
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: _sourceLanguages
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(lang, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _sourceLang = val);
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'Đổi chiều dịch',
                  onPressed: _sourceLang == 'Tự động nhận diện'
                      ? null
                      : _swapLanguages,
                  icon: const Icon(Icons.swap_horiz_rounded),
                ),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _targetLang,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Dịch sang',
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: _targetLanguages
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(lang, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _targetLang = val);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _inputCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Văn bản cần dịch',
                hintText: 'Nhập hoặc dán nội dung muốn dịch...',
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: _isTranslating ? null : _translate,
                icon: _isTranslating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.translate_rounded),
                label: Text(_isTranslating ? 'Đang dịch...' : 'Dịch ngay'),
              ),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  _errorMessage!,
                  style: TextStyle(color: Colors.red.shade900, fontSize: 13),
                ),
              ),
            ],
            if (_translatedText.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Kết quả ($_targetLang)',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF5E35B1),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Sao chép',
                            icon: const Icon(Icons.copy_rounded, size: 20),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: _translatedText),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Đã sao chép bản dịch!'),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const Divider(),
                      SelectableText(
                        _translatedText,
                        style: const TextStyle(fontSize: 16, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
