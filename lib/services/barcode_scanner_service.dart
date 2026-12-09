import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

/// Structured result returned by [BarcodeScannerService].
class BarcodeScanResult {
  const BarcodeScanResult({
    required this.barcodes,
    required this.processingTime,
  });

  final List<Barcode> barcodes;
  final Duration processingTime;

  bool get isEmpty => barcodes.isEmpty;
}

/// Service wrapping Google ML Kit's [BarcodeScanner].
class BarcodeScannerService {
  BarcodeScannerService({
    List<BarcodeFormat> formats = const [BarcodeFormat.all],
  }) : _scanner = BarcodeScanner(formats: formats);

  final BarcodeScanner _scanner;

  /// Scans barcodes from an image file on disk.
  Future<BarcodeScanResult> scanFromFilePath(String imagePath) async {
    final inputImage = InputImage.fromFilePath(imagePath);
    return scanFromInputImage(inputImage);
  }

  /// Scans barcodes from a prepared [InputImage] (file or live camera stream).
  Future<BarcodeScanResult> scanFromInputImage(InputImage inputImage) async {
    final stopwatch = Stopwatch()..start();
    final barcodes = await _scanner.processImage(inputImage);
    stopwatch.stop();

    return BarcodeScanResult(
      barcodes: barcodes,
      processingTime: stopwatch.elapsed,
    );
  }

  /// Releases native ML Kit resources.
  Future<void> dispose() async {
    await _scanner.close();
  }

  static String formatLabel(BarcodeFormat format) {
    switch (format) {
      case BarcodeFormat.qrCode:
        return 'QR Code';
      case BarcodeFormat.ean13:
        return 'EAN-13';
      case BarcodeFormat.ean8:
        return 'EAN-8';
      case BarcodeFormat.upca:
        return 'UPC-A';
      case BarcodeFormat.upce:
        return 'UPC-E';
      case BarcodeFormat.code128:
        return 'Code 128';
      case BarcodeFormat.code39:
        return 'Code 39';
      case BarcodeFormat.code93:
        return 'Code 93';
      case BarcodeFormat.codabar:
        return 'Codabar';
      case BarcodeFormat.itf:
        return 'ITF';
      case BarcodeFormat.pdf417:
        return 'PDF417';
      case BarcodeFormat.dataMatrix:
        return 'Data Matrix';
      case BarcodeFormat.aztec:
        return 'Aztec';
      case BarcodeFormat.all:
        return 'Tất cả định dạng';
      case BarcodeFormat.unknown:
        return 'Không xác định';
    }
  }

  static String typeLabel(BarcodeType type) {
    switch (type) {
      case BarcodeType.url:
        return 'Liên kết Web (URL)';
      case BarcodeType.wifi:
        return 'Mạng Wi-Fi';
      case BarcodeType.product:
        return 'Mã sản phẩm';
      case BarcodeType.isbn:
        return 'Mã sách (ISBN)';
      case BarcodeType.contactInfo:
        return 'Danh bạ (vCard)';
      case BarcodeType.email:
        return 'Email';
      case BarcodeType.phone:
        return 'Số điện thoại';
      case BarcodeType.sms:
        return 'Tin nhắn SMS';
      case BarcodeType.geoCoordinates:
        return 'Tọa độ GPS';
      case BarcodeType.calendarEvent:
        return 'Sự kiện lịch';
      case BarcodeType.driverLicense:
        return 'Giấy phép / Thẻ định danh';
      case BarcodeType.text:
        return 'Văn bản';
      case BarcodeType.unknown:
        return 'Dữ liệu mã';
    }
  }

  /// Extracts structured key-value fields depending on the barcode's [BarcodeValue].
  static List<({String label, String value})> extractDetails(Barcode barcode) {
    final details = <({String label, String value})>[];
    final val = barcode.value;

    if (val is BarcodeWifi) {
      if (val.ssid != null && val.ssid!.isNotEmpty) {
        details.add((label: 'Tên Wi-Fi (SSID)', value: val.ssid!));
      }
      if (val.password != null && val.password!.isNotEmpty) {
        details.add((label: 'Mật khẩu', value: val.password!));
      }
      if (val.encryptionType != null) {
        final enc = switch (val.encryptionType) {
          1 => 'Không mật khẩu (Open)',
          2 => 'WPA / WPA2',
          3 => 'WEP',
          _ => 'Khác (${val.encryptionType})',
        };
        details.add((label: 'Bảo mật', value: enc));
      }
    } else if (val is BarcodeUrl) {
      if (val.title != null && val.title!.isNotEmpty) {
        details.add((label: 'Tiêu đề', value: val.title!));
      }
      if (val.url != null && val.url!.isNotEmpty) {
        details.add((label: 'Đường dẫn', value: val.url!));
      }
    } else if (val is BarcodeEmail) {
      if (val.address != null && val.address!.isNotEmpty) {
        details.add((label: 'Địa chỉ Email', value: val.address!));
      }
      if (val.subject != null && val.subject!.isNotEmpty) {
        details.add((label: 'Tiêu đề', value: val.subject!));
      }
      if (val.body != null && val.body!.isNotEmpty) {
        details.add((label: 'Nội dung', value: val.body!));
      }
    } else if (val is BarcodePhone) {
      if (val.number != null && val.number!.isNotEmpty) {
        details.add((label: 'Số điện thoại', value: val.number!));
      }
    } else if (val is BarcodeSMS) {
      if (val.phoneNumber != null && val.phoneNumber!.isNotEmpty) {
        details.add((label: 'Số điện thoại', value: val.phoneNumber!));
      }
      if (val.message != null && val.message!.isNotEmpty) {
        details.add((label: 'Tin nhắn', value: val.message!));
      }
    } else if (val is BarcodeGeoPoint) {
      if (val.latitude != null && val.longitude != null) {
        details.add((
          label: 'Tọa độ (Lat, Lng)',
          value: '${val.latitude}, ${val.longitude}',
        ));
      }
    }

    return details;
  }

  static const Map<DeviceOrientation, int> _orientations = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  /// Converts a live [CameraImage] frame to an ML Kit [InputImage].
  static InputImage? cameraImageToInputImage({
    required CameraImage image,
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final sensorOrientation = camera.sensorOrientation;
    InputImageRotation? rotation;

    if (Platform.isIOS) {
      rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    } else if (Platform.isAndroid) {
      var rotationCompensation = _orientations[deviceOrientation];
      if (rotationCompensation == null) return null;
      if (camera.lensDirection == CameraLensDirection.front) {
        rotationCompensation = (sensorOrientation + rotationCompensation) % 360;
      } else {
        rotationCompensation =
            (sensorOrientation - rotationCompensation + 360) % 360;
      }
      rotation = InputImageRotationValue.fromRawValue(rotationCompensation);
    }
    if (rotation == null) return null;

    if (Platform.isIOS) {
      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null || image.planes.length != 1) return null;
      final plane = image.planes.first;
      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    }

    if (Platform.isAndroid) {
      if (image.planes.length == 1) {
        final plane = image.planes.first;
        return InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: plane.bytesPerRow,
          ),
        );
      }

      if (image.planes.length == 3) {
        final nv21Bytes = _yuv420ToNv21(image);
        return InputImage.fromBytes(
          bytes: nv21Bytes,
          metadata: InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: InputImageFormat.nv21,
            bytesPerRow: image.width,
          ),
        );
      }
    }

    return null;
  }

  /// Converts 3-plane Android YUV_420_888 frames into packed NV21 bytes.
  static Uint8List _yuv420ToNv21(CameraImage image) {
    final width = image.width;
    final height = image.height;
    final yPlane = image.planes[0];
    final uPlane = image.planes[1];
    final vPlane = image.planes[2];

    final nv21 = Uint8List(width * height + (width * height ~/ 2));
    var outIndex = 0;

    for (var row = 0; row < height; row++) {
      final rowOffset = row * yPlane.bytesPerRow;
      nv21.setRange(outIndex, outIndex + width, yPlane.bytes, rowOffset);
      outIndex += width;
    }

    final uvHeight = height ~/ 2;
    final uvWidth = width ~/ 2;
    final uvPixelStride = uPlane.bytesPerPixel ?? 1;

    for (var row = 0; row < uvHeight; row++) {
      final vRowOffset = row * vPlane.bytesPerRow;
      final uRowOffset = row * uPlane.bytesPerRow;
      for (var col = 0; col < uvWidth; col++) {
        final vIndex = vRowOffset + col * uvPixelStride;
        final uIndex = uRowOffset + col * uvPixelStride;
        nv21[outIndex++] = vPlane.bytes[vIndex];
        nv21[outIndex++] = uPlane.bytes[uIndex];
      }
    }

    return nv21;
  }
}
