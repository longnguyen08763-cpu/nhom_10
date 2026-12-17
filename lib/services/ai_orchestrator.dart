import 'package:google_generative_ai/google_generative_ai.dart';

import '../config/app_config.dart';
import 'local_profile_service.dart';

enum AppActionType {
  navigateHome, // Tìm đường về nhà (kiểm tra địa chỉ trước)
  navigateToPlace, // Tìm đường tới địa điểm bất kỳ
  openIdPhoto, // Mở tính năng tách nền xanh ảnh thẻ 3x4
  openFaceScan, // Mở quét nhận diện khuôn mặt
  openTranslate, // Mở dịch ngôn ngữ
  openProfileEdit, // Mở trang đăng ký / sửa thông tin cá nhân
  answerQuestion, // Trả lời thông tin cá nhân đã lưu
  unknownCommand, // Không hiểu lệnh -> hiện thông báo
}

class AiCommandResult {
  final AppActionType action;
  final String? parameter;
  final String message;

  AiCommandResult({
    required this.action,
    this.parameter,
    required this.message,
  });
}

class AiOrchestrator {
  final String apiKey;
  late final GenerativeModel _model;

  AiOrchestrator(this.apiKey) {
    final tools = [
      Tool(
        functionDeclarations: [
          FunctionDeclaration(
            'navigate_home',
            'Chỉ đường ngắn nhất từ vị trí hiện tại về nhà của người dùng.',
            Schema.object(properties: {}),
          ),
          FunctionDeclaration(
            'navigate_to_place',
            'Chỉ đường trên bản đồ OpenStreetMap tới một địa điểm cụ thể.',
            Schema.object(
              properties: {
                'destination': Schema.string(
                  description: 'Tên địa điểm hoặc địa chỉ muốn đến',
                ),
              },
              requiredProperties: ['destination'],
            ),
          ),
          FunctionDeclaration(
            'open_id_photo',
            'Mở chức năng tách nền xanh, cắt ảnh thẻ 3x4 và làm mịn da.',
            Schema.object(properties: {}),
          ),
          FunctionDeclaration(
            'open_face_scan',
            'Mở chức năng quét và nhận diện khuôn mặt.',
            Schema.object(properties: {}),
          ),
          FunctionDeclaration(
            'open_translate',
            'Mở chức năng dịch ngôn ngữ.',
            Schema.object(
              properties: {
                'text_to_translate': Schema.string(
                  description: 'Đoạn văn bản cần dịch nếu có',
                ),
              },
            ),
          ),
          FunctionDeclaration(
            'open_profile_edit',
            'Mở màn hình nhập hoặc chỉnh sửa thông tin cá nhân (họ tên, ngày sinh, SĐT, địa chỉ nhà).',
            Schema.object(properties: {}),
          ),
          FunctionDeclaration(
            'answer_user_info',
            'Trả lời câu hỏi liên quan đến thông tin cá nhân đã lưu của người dùng.',
            Schema.object(
              properties: {
                'reply': Schema.string(
                  description:
                      'Câu trả lời trực tiếp dựa trên hồ sơ người dùng',
                ),
              },
              requiredProperties: ['reply'],
            ),
          ),
          FunctionDeclaration(
            'unknown_command',
            'Gọi hàm này khi câu lệnh không rõ nghĩa, không liên quan đến các tính năng của ứng dụng hoặc AI không hiểu yêu cầu.',
            Schema.object(
              properties: {
                'reason': Schema.string(
                  description:
                      'Lý do không hiểu lệnh bằng tiếng Việt thân thiện',
                ),
              },
              requiredProperties: ['reason'],
            ),
          ),
        ],
      ),
    ];

    _model = GenerativeModel(
      model: AppConfig.geminiModel,
      apiKey: apiKey,
      tools: tools,
    );
  }

  Future<AiCommandResult> processCommand(String userSpeechText) async {
    final profile = await LocalProfileService.loadProfile();

    final systemContext =
        '''
Bạn là trợ lý AI điều hành ứng dụng di động. Hãy phân tích câu lệnh của người dùng (có thể bị lỗi chính tả nhẹ do nhận diện giọng nói, ví dụ "tắt ảnh nền" nghĩa là "tách ảnh nền") và gọi ĐÚNG 1 hàm phù hợp nhất.
Thông tin cá nhân hiện tại lưu trên máy người dùng:
- Họ tên: ${profile.fullName.isEmpty ? 'Chưa nhập' : profile.fullName}
- Ngày sinh: ${profile.dob.isEmpty ? 'Chưa nhập' : profile.dob}
- Số điện thoại: ${profile.phone.isEmpty ? 'Chưa nhập' : profile.phone}
- Địa chỉ nhà: ${profile.homeAddress.isEmpty ? 'Chưa nhập' : profile.homeAddress}

Nếu câu lệnh vô nghĩa hoặc ngoài chức năng của app (Bản đồ, Ảnh thẻ 3x4, Quét mặt, Dịch thuật, Hồ sơ cá nhân), bắt buộc gọi hàm unknown_command.
''';

    final response = await _model.generateContent([
      Content.text('$systemContext\nLệnh người dùng: "$userSpeechText"'),
    ]);

    final functionCalls = response.functionCalls.toList();
    if (functionCalls.isEmpty) {
      return AiCommandResult(
        action: AppActionType.unknownCommand,
        message:
            'Xin lỗi, tôi chưa hiểu rõ yêu cầu "$userSpeechText". Bạn có thể nói ví dụ: "Chỉ đường về nhà" hoặc "Tách nền ảnh thẻ".',
      );
    }

    final call = functionCalls.first;
    switch (call.name) {
      case 'navigate_home':
        return AiCommandResult(
          action: AppActionType.navigateHome,
          parameter: profile.homeAddress,
          message: 'Đang kiểm tra địa chỉ nhà và mở bản đồ...',
        );
      case 'navigate_to_place':
        return AiCommandResult(
          action: AppActionType.navigateToPlace,
          parameter: call.args['destination'] as String?,
          message: 'Đang tìm đường tới ${call.args['destination']}...',
        );
      case 'open_id_photo':
        return AiCommandResult(
          action: AppActionType.openIdPhoto,
          message: 'Đang mở tính năng tách nền xanh ảnh thẻ 3x4...',
        );
      case 'open_face_scan':
        return AiCommandResult(
          action: AppActionType.openFaceScan,
          message: 'Đang mở tính năng nhận diện khuôn mặt...',
        );
      case 'open_translate':
        return AiCommandResult(
          action: AppActionType.openTranslate,
          parameter: call.args['text_to_translate'] as String?,
          message: 'Đang mở trình dịch ngôn ngữ...',
        );
      case 'open_profile_edit':
        return AiCommandResult(
          action: AppActionType.openProfileEdit,
          message: 'Đang mở trang thông tin cá nhân...',
        );
      case 'answer_user_info':
        return AiCommandResult(
          action: AppActionType.answerQuestion,
          message:
              call.args['reply'] as String? ?? 'Đã kiểm tra thông tin của bạn.',
        );
      default:
        return AiCommandResult(
          action: AppActionType.unknownCommand,
          message: call.args['reason'] as String? ?? 'Tôi không hiểu câu lệnh này. Vui lòng thử lại với các lệnh về bản đồ, ảnh thẻ, dịch thuật hoặc quét khuôn mặt.',
        );
    }
  }
}
