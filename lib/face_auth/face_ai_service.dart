import 'dart:io';
import 'dart:math';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

class FaceAIService {
  static const int _maxProcessingDimension = 1280;
  static const double _maxYawDegrees = 25.0;
  static const double _maxRollDegrees = 25.0;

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

    final bytes = await imageFile.readAsBytes();
    final rawDecoded = img.decodeImage(bytes);
    if (rawDecoded == null) {
      return (vector: null, error: 'Không thể đọc dữ liệu hình ảnh!');
    }

    final detection = await _detectBestOrientedFace(
      rawDecoded,
      requireStraightFace: requireStraightFace,
    );
    if (detection.error != null ||
        detection.face == null ||
        detection.image == null) {
      return (
        vector: null,
        error: detection.error ?? 'Không tìm thấy khuôn mặt nào trong ảnh!',
      );
    }

    final face = detection.face!;
    final workingImage = detection.image!;

    // Cắt vùng khuôn mặt theo đúng tọa độ của workingImage (đã chuẩn hóa hướng)
    final box = face.boundingBox;
    final padX = (box.width * 0.1).toInt();
    final padY = (box.height * 0.1).toInt();

    final x = max(0, box.left.toInt() - padX);
    final y = max(0, box.top.toInt() - padY);
    final w = min(workingImage.width - x, box.width.toInt() + padX * 2);
    final h = min(workingImage.height - y, box.height.toInt() + padY * 2);

    if (w <= 0 || h <= 0) {
      return (
        vector: null,
        error: 'Vùng khuôn mặt không hợp lệ, vui lòng chụp lại!',
      );
    }

    final cropped = img.copyCrop(workingImage, x: x, y: y, width: w, height: h);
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

  /// Thử chuẩn hóa hướng ảnh để ML Kit và bộ crop đọc cùng một hệ tọa độ.
  /// Trên iOS, image_picker đôi khi lưu pixel đã xoay sẵn nhưng vẫn giữ EXIF
  /// Orientation cũ, nên cần fallback thử cả ảnh gốc đã xóa EXIF và xoay 90/-90.
  Future<({img.Image? image, Face? face, String? error})>
  _detectBestOrientedFace(
    img.Image rawDecoded, {
    required bool requireStraightFace,
  }) async {
    final hasNonDefaultExif =
        rawDecoded.exif.imageIfd.hasOrientation &&
        rawDecoded.exif.imageIfd.orientation != 1;

    final baked = _stripExifAndResize(img.bakeOrientation(rawDecoded));
    final candidates = <img.Image>[baked];

    if (hasNonDefaultExif) {
      candidates.add(_stripExifAndResize(img.Image.from(rawDecoded)));
    }

    ({img.Image image, Face face})? bestFallback;
    bool sawMultipleFaces = false;

    Future<bool> evaluateCandidate(img.Image candidate) async {
      final faces = await _detectFacesFromNormalizedImage(candidate);
      if (faces.length > 1) {
        sawMultipleFaces = true;
        return false;
      }
      if (faces.length != 1) {
        return false;
      }

      final face = faces.first;
      final roll = (face.headEulerAngleZ ?? 0).abs();
      final yaw = (face.headEulerAngleY ?? 0).abs();

      if (bestFallback == null ||
          roll < (bestFallback!.face.headEulerAngleZ ?? 0).abs()) {
        bestFallback = (image: candidate, face: face);
      }

      return yaw <= _maxYawDegrees && roll <= _maxRollDegrees;
    }

    for (final candidate in candidates) {
      if (await evaluateCandidate(candidate)) {
        return (image: candidate, face: bestFallback!.face, error: null);
      }
    }

    // Nếu ảnh bị mất/sai EXIF khiến mặt bị nằm ngang, thử xoay 90° / -90°
    if (bestFallback == null ||
        (bestFallback!.face.headEulerAngleZ ?? 0).abs() > 45) {
      for (final angle in const [90, -90, 180]) {
        final rotated = _stripExifAndResize(
          img.copyRotate(baked, angle: angle),
        );
        if (await evaluateCandidate(rotated)) {
          return (image: rotated, face: bestFallback!.face, error: null);
        }
      }
    }

    if (sawMultipleFaces && bestFallback == null) {
      return (
        image: null,
        face: null,
        error: 'Chỉ được phép có 1 khuôn mặt trong khung hình!',
      );
    }

    if (bestFallback == null) {
      return (
        image: null,
        face: null,
        error: 'Không tìm thấy khuôn mặt nào trong ảnh!',
      );
    }

    if (requireStraightFace) {
      final yaw = (bestFallback!.face.headEulerAngleY ?? 0).abs();
      final roll = (bestFallback!.face.headEulerAngleZ ?? 0).abs();
      if (yaw > _maxYawDegrees || roll > _maxRollDegrees) {
        return (
          image: null,
          face: null,
          error: 'Vui lòng giữ khuôn mặt nhìn thẳng vào camera!',
        );
      }
    }

    return (
      image: bestFallback!.image,
      face: bestFallback!.face,
      error: null,
    );
  }

  img.Image _stripExifAndResize(img.Image image) {
    final resized =
        (image.width <= _maxProcessingDimension &&
            image.height <= _maxProcessingDimension)
        ? img.Image.from(image)
        : img.copyResize(
            image,
            width: image.width >= image.height ? _maxProcessingDimension : null,
            height: image.height > image.width ? _maxProcessingDimension : null,
            interpolation: img.Interpolation.linear,
          );
    resized.exif.imageIfd.orientation = null;
    return resized;
  }

  Future<List<Face>> _detectFacesFromNormalizedImage(img.Image image) async {
    final tempFile = File(
      '${Directory.systemTemp.path}/face_norm_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    try {
      await tempFile.writeAsBytes(
        img.encodeJpg(image, quality: 95),
        flush: true,
      );
      final inputImage = InputImage.fromFile(tempFile);
      return await _faceDetector.processImage(inputImage);
    } finally {
      try {
        if (await tempFile.exists()) {
          await tempFile.delete();
        }
      } catch (_) {}
    }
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
