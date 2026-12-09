import 'dart:math' as math;

import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';
import 'package:material_ui/material_ui.dart';

import '../services/barcode_scanner_service.dart';

/// Paints bounding boxes and format labels around detected [Barcode]s aligned
/// with a [BoxFit.contain] image preview.
class BarcodeBoundingBoxPainter extends CustomPainter {
  const BarcodeBoundingBoxPainter({
    required this.barcodes,
    required this.imageSize,
    required this.boxColor,
  });

  final List<Barcode> barcodes;
  final Size imageSize;
  final Color boxColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width <= 0 || imageSize.height <= 0 || barcodes.isEmpty) {
      return;
    }

    final scale = math.min(
      size.width / imageSize.width,
      size.height / imageSize.height,
    );
    final renderedWidth = imageSize.width * scale;
    final renderedHeight = imageSize.height * scale;
    final offsetX = (size.width - renderedWidth) / 2;
    final offsetY = (size.height - renderedHeight) / 2;

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = boxColor;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = boxColor.withValues(alpha: 0.15);

    final badgePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = boxColor;

    for (var i = 0; i < barcodes.length; i++) {
      final barcode = barcodes[i];
      final rect = barcode.boundingBox;
      if (rect == Rect.zero) continue;

      final scaledRect = Rect.fromLTRB(
        offsetX + rect.left * scale,
        offsetY + rect.top * scale,
        offsetX + rect.right * scale,
        offsetY + rect.bottom * scale,
      );

      final rrect = RRect.fromRectAndRadius(
        scaledRect,
        const Radius.circular(6),
      );
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);

      final label =
          '#${i + 1} • ${BarcodeScannerService.formatLabel(barcode.format)}';
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final badgeRect = Rect.fromLTWH(
        scaledRect.left,
        math.max(0, scaledRect.top - 18),
        textPainter.width + 10,
        18,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(4)),
        badgePaint,
      );
      textPainter.paint(
        canvas,
        Offset(badgeRect.left + 5, badgeRect.top + 2),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BarcodeBoundingBoxPainter oldDelegate) {
    return oldDelegate.barcodes != barcodes ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.boxColor != boxColor;
  }
}
