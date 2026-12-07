import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Paints bounding boxes around recognized [TextBlock]s aligned with a
/// [BoxFit.contain] image preview.
class TextBoundingBoxPainter extends CustomPainter {
  const TextBoundingBoxPainter({
    required this.blocks,
    required this.imageSize,
    required this.boxColor,
  });

  final List<TextBlock> blocks;
  final Size imageSize;
  final Color boxColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageSize.width <= 0 || imageSize.height <= 0 || blocks.isEmpty) {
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
      ..strokeWidth = 2.0
      ..color = boxColor;

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = boxColor.withValues(alpha: 0.14);

    final badgePaint = Paint()
      ..style = PaintingStyle.fill
      ..color = boxColor;

    for (var i = 0; i < blocks.length; i++) {
      final rect = blocks[i].boundingBox;
      final scaledRect = Rect.fromLTRB(
        offsetX + rect.left * scale,
        offsetY + rect.top * scale,
        offsetX + rect.right * scale,
        offsetY + rect.bottom * scale,
      );

      final rrect = RRect.fromRectAndRadius(
        scaledRect,
        const Radius.circular(4),
      );
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);

      final textPainter = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final badgeRect = Rect.fromLTWH(
        scaledRect.left,
        math.max(0, scaledRect.top - 16),
        textPainter.width + 8,
        16,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(badgeRect, const Radius.circular(3)),
        badgePaint,
      );
      textPainter.paint(
        canvas,
        Offset(badgeRect.left + 4, badgeRect.top + 1.5),
      );
    }
  }

  @override
  bool shouldRepaint(covariant TextBoundingBoxPainter oldDelegate) {
    return oldDelegate.blocks != blocks ||
        oldDelegate.imageSize != imageSize ||
        oldDelegate.boxColor != boxColor;
  }
}
