import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:google_mlkit_selfie_segmentation/google_mlkit_selfie_segmentation.dart';
import 'package:image/image.dart' as img;

class IdPhotoService {
  static const int _maxWorkingDimension = 1024;

  /// Xử lý ảnh gốc -> Tách nền xanh + Làm mịn & nâng sáng + Cắt chuẩn tỷ lệ 3x4 (600x800)
  static Future<Uint8List> processToIdPhoto(String imagePath) async {
    final rawBytes = await File(imagePath).readAsBytes();
    final rawDecoded = img.decodeImage(rawBytes);
    if (rawDecoded == null) {
      throw Exception('Không thể đọc dữ liệu hình ảnh.');
    }

    // Chuẩn hóa hướng xoay EXIF & thu gọn kích thước về <= 1024px để tránh tràn RAM / đơ UI
    final decoded = _resizeAndStripExif(img.bakeOrientation(rawDecoded));

    final tempDir = Directory.systemTemp;
    final alignedFile = File(
      '${tempDir.path}/id_aligned_${DateTime.now().microsecondsSinceEpoch}.jpg',
    );
    await alignedFile.writeAsBytes(
      img.encodeJpg(decoded, quality: 95),
      flush: true,
    );

    final segmenter = SelfieSegmenter(
      mode: SegmenterMode.single,
      enableRawSizeMask: true,
    );
    final faceDetector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate),
    );

    try {
      final inputImage = InputImage.fromFilePath(alignedFile.path);

      // 1. Tách người khỏi hậu cảnh bằng Google ML Kit Selfie Segmentation
      final mask = await segmenter.processImage(inputImage);
      if (mask == null ||
          mask.width <= 0 ||
          mask.height <= 0 ||
          mask.confidences.length < mask.width * mask.height) {
        throw Exception('Không nhận diện được chủ thể trong ảnh.');
      }

      // 2. Phát hiện khuôn mặt để tự động căn khung chuẩn ảnh thẻ 3x4
      final faces = await faceDetector.processImage(inputImage);

      // 3. Làm mịn da nhẹ & điều phối ánh sáng khuôn mặt
      // Tạo bản làm mượt nhẹ và hòa trộn 35% với ảnh gốc để giữ nguyên nét mắt/mũi/miệng
      final smoothed = img.gaussianBlur(img.Image.from(decoded), radius: 2);
      final enhanced = img.Image(width: decoded.width, height: decoded.height);

      // Màu xanh dương chuẩn ảnh thẻ (RGB: 0, 114, 188)
      const int bgR = 0;
      const int bgG = 114;
      const int bgB = 188;

      final maskW = mask.width;
      final maskH = mask.height;
      final confidences = mask.confidences;

      for (int y = 0; y < decoded.height; y++) {
        final my = min(((y * maskH) / decoded.height).floor(), maskH - 1);
        for (int x = 0; x < decoded.width; x++) {
          final mx = min(((x * maskW) / decoded.width).floor(), maskW - 1);
          final conf = confidences[my * maskW + mx];

          final origPx = decoded.getPixel(x, y);
          final smoothPx = smoothed.getPixel(x, y);

          // Hòa trộn làm mịn da + nâng sáng nhẹ (+8%)
          final fgR = (origPx.r * 0.65 + smoothPx.r * 0.35) * 1.08;
          final fgG = (origPx.g * 0.65 + smoothPx.g * 0.35) * 1.08;
          final fgB = (origPx.b * 0.65 + smoothPx.b * 0.35) * 1.08;

          // Pha trộn biên mềm mại (Alpha Blending) giữa người và nền xanh
          final double alpha;
          if (conf >= 0.72) {
            alpha = 1.0;
          } else if (conf <= 0.35) {
            alpha = 0.0;
          } else {
            alpha = (conf - 0.35) / (0.72 - 0.35);
          }

          final finalR = (fgR * alpha + bgR * (1 - alpha))
              .clamp(0, 255)
              .toInt();
          final finalG = (fgG * alpha + bgG * (1 - alpha))
              .clamp(0, 255)
              .toInt();
          final finalB = (fgB * alpha + bgB * (1 - alpha))
              .clamp(0, 255)
              .toInt();

          enhanced.setPixelRgb(x, y, finalR, finalG, finalB);
        }
      }

      // Tăng nhẹ độ tương phản & sắc nét cho ảnh thẻ rõ nét
      img.adjustColor(enhanced, contrast: 1.06, saturation: 1.03);

      // 4. Cắt khung chuẩn tỷ lệ 3 : 4 dựa trên vị trí khuôn mặt
      final cropped = _cropTo3x4(
        enhanced,
        faces.isNotEmpty ? faces.first.boundingBox : null,
      );

      // Xuất kích thước chuẩn ảnh thẻ 3x4 độ phân giải cao (600 x 800 px)
      final finalIdPhoto = img.copyResize(
        cropped,
        width: 600,
        height: 800,
        interpolation: img.Interpolation.cubic,
      );

      return Uint8List.fromList(img.encodePng(finalIdPhoto));
    } finally {
      await segmenter.close();
      await faceDetector.close();
      try {
        if (await alignedFile.exists()) {
          await alignedFile.delete();
        }
      } catch (_) {}
    }
  }

  static img.Image _resizeAndStripExif(img.Image image) {
    final resized =
        (image.width <= _maxWorkingDimension &&
            image.height <= _maxWorkingDimension)
        ? img.Image.from(image)
        : img.copyResize(
            image,
            width: image.width >= image.height ? _maxWorkingDimension : null,
            height: image.height > image.width ? _maxWorkingDimension : null,
            interpolation: img.Interpolation.linear,
          );
    resized.exif.imageIfd.orientation = null;
    return resized;
  }

  /// Tính toán khung cắt tỷ lệ 3:4 căn giữa khuôn mặt và lấy đủ phần vai
  static img.Image _cropTo3x4(img.Image source, Rect? faceBox) {
    final srcW = source.width;
    final srcH = source.height;

    if (faceBox == null) {
      // Nếu không phát hiện rõ khung mặt, cắt tỷ lệ 3:4 ở chính giữa ảnh
      int cropW = srcW;
      int cropH = (cropW * 4 / 3).round();
      if (cropH > srcH) {
        cropH = srcH;
        cropW = (cropH * 3 / 4).round();
      }
      final x = ((srcW - cropW) / 2).round();
      final y = ((srcH - cropH) / 2).round();
      return img.copyCrop(source, x: x, y: y, width: cropW, height: cropH);
    }

    // Khuôn mặt chiếm khoảng 42% chiều cao ảnh thẻ chuẩn
    int cropH = (faceBox.height / 0.42).round();
    int cropW = (cropH * 3 / 4).round();

    if (cropW > srcW) {
      cropW = srcW;
      cropH = (cropW * 4 / 3).round();
    }
    if (cropH > srcH) {
      cropH = srcH;
      cropW = (cropH * 3 / 4).round();
    }

    // Căn tâm ngang theo mặt, đỉnh đầu cách mép trên khoảng 30% chiều cao mặt
    int x = (faceBox.center.dx - cropW / 2).round();
    int y = (faceBox.top - faceBox.height * 0.32).round();

    x = x.clamp(0, max(0, srcW - cropW));
    y = y.clamp(0, max(0, srcH - cropH));

    return img.copyCrop(source, x: x, y: y, width: cropW, height: cropH);
  }
}
