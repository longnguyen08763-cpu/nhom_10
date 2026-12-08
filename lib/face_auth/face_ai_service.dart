import 'dart:io';
import 'dart:math';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class FaceAIService {
  Interpreter? _interpreter;
  final FaceDetector _faceDetector = FaceDetector(
    options: FaceDetectorOptions(
      enableClassification: true, // Kiểm tra mở/nhắm mắt
      enableLandmarks: true,
      performanceMode: FaceDetectorMode.accurate,
    ),
  );

  Future<void> loadModel() async {
    _interpreter ??= await Interpreter.fromAsset('assets/mobilefacenet.tflite');
  }

  /// Trích xuất vector 192 chiều từ ảnh. Trả về null nếu không hợp lệ.
  Future<({List<double>? vector, String? error})> extractFaceVector(
    File imageFile, {
    bool requireStraightFace = true,
  }) async {
    await loadModel();

    final inputImage = InputImage.fromFile(imageFile);
    final faces = await _faceDetector.processImage(inputImage);

    if (faces.isEmpty) {
      return (vector: null, error: 'Không tìm thấy khuôn mặt nào trong ảnh!');
    }
    if (faces.length > 1) {
      return (
        vector: null,
        error: 'Chỉ được phép có 1 khuôn mặt trong khung hình!',
      );
    }

    final face = faces.first;

    // Kiểm tra góc nhìn thẳng (chuẩn eKYC)
    if (requireStraightFace) {
      final yaw = face.headEulerAngleY ?? 0;
      final roll = face.headEulerAngleZ ?? 0;
      if (yaw.abs() > 18 || roll.abs() > 18) {
        return (
          vector: null,
          error: 'Vui lòng giữ khuôn mặt nhìn thẳng vào camera!',
        );
      }
    }

    // Đọc và giải mã ảnh
    final bytes = await imageFile.readAsBytes();
    img.Image? decodedImage = img.decodeImage(bytes);
    if (decodedImage == null) {
      return (vector: null, error: 'Không thể đọc dữ liệu hình ảnh!');
    }

    // Cắt vùng khuôn mặt (có nới biên 10%)
    final box = face.boundingBox;
    final padX = (box.width * 0.1).toInt();
    final padY = (box.height * 0.1).toInt();

    final x = max(0, box.left.toInt() - padX);
    final y = max(0, box.top.toInt() - padY);
    final w = min(decodedImage.width - x, box.width.toInt() + padX * 2);
    final h = min(decodedImage.height - y, box.height.toInt() + padY * 2);

    final cropped = img.copyCrop(decodedImage, x: x, y: y, width: w, height: h);
    final resized = img.copyResize(cropped, width: 112, height: 112);

    // Chuẩn hóa pixel [-1, 1] cho MobileFaceNet [1, 112, 112, 3]
    final input = List.generate(
      1,
      (_) => List.generate(
        112,
        (py) => List.generate(112, (px) {
          final pixel = resized.getPixel(px, py);
          return [
            (pixel.r - 127.5) / 128.0,
            (pixel.g - 127.5) / 128.0,
            (pixel.b - 127.5) / 128.0,
          ];
        }),
      ),
    );

    final output = List.generate(1, (_) => List.filled(192, 0.0));
    _interpreter!.run(input, output);

    final rawVector = List<double>.from(output[0]);
    return (vector: _l2Normalize(rawVector), error: null);
  }

  /// Kiểm tra xem trong ảnh có khuôn mặt và mắt đang mở/nhắm không (dùng cho live camera)
  Future<Face?> detectSingleFace(InputImage inputImage) async {
    final faces = await _faceDetector.processImage(inputImage);
    if (faces.length != 1) return null;
    return faces.first;
  }

  List<double> _l2Normalize(List<double> vector) {
    double sum = 0.0;
    for (final v in vector) {
      sum += v * v;
    }
    final norm = sqrt(sum);
    if (norm == 0) return vector;
    return vector.map((v) => v / norm).toList();
  }

  /// Tính độ tương đồng Cosine [-1..1], càng gần 1 càng giống nhau
  double cosineSimilarity(List<double> v1, List<double> v2) {
    double dot = 0.0;
    for (int i = 0; i < v1.length && i < v2.length; i++) {
      dot += v1[i] * v2[i];
    }
    return dot;
  }

  void dispose() {
    _faceDetector.close();
    _interpreter?.close();
  }
}
