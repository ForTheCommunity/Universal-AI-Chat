import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/provider_type.dart';

/// Crisp custom-drawn provider emblem badge for each supported AI platform.
class PlatformAvatar extends StatelessWidget {
  const PlatformAvatar({
    super.key,
    required this.providerType,
    this.size = 28,
  });

  final ProviderType providerType;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = providerType.accentColor;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.30),
        border: Border.all(
          color: accent.withValues(alpha: 0.45),
        ),
      ),
      padding: EdgeInsets.all(size * 0.18),
      child: CustomPaint(
        painter: _ProviderMarkPainter(
          providerType: providerType,
          color: accent,
        ),
      ),
    );
  }
}

class _ProviderMarkPainter extends CustomPainter {
  const _ProviderMarkPainter({
    required this.providerType,
    required this.color,
  });

  final ProviderType providerType;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    switch (providerType) {
      case ProviderType.openai:
        _paintOpenAi(canvas, size);
      case ProviderType.anthropic:
        _paintAnthropic(canvas, size);
      case ProviderType.gemini:
        _paintGemini(canvas, size);
      case ProviderType.groq:
        _paintGroq(canvas, size);
      case ProviderType.mistral:
        _paintMistral(canvas, size);
      case ProviderType.openrouter:
        _paintOpenRouter(canvas, size);
      case ProviderType.ollama:
        _paintOllama(canvas, size);
      case ProviderType.custom:
        _paintCustom(canvas, size);
    }
  }

  /// OpenAI: 6-fold interlocking geometric rosette.
  void _paintOpenAi(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.28;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.105).clamp(1.3, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    for (var i = 0; i < 6; i++) {
      final angle = (i * math.pi / 3) - math.pi / 6;
      final petalCenter = Offset(
        c.dx + math.cos(angle) * r * 0.65,
        c.dy + math.sin(angle) * r * 0.65,
      );
      canvas.drawCircle(petalCenter, r * 0.72, stroke);
    }
  }

  /// Anthropic Claude: 12-ray asymmetric sunburst.
  void _paintAnthropic(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final outer = size.shortestSide * 0.46;
    final inner = size.shortestSide * 0.11;
    final paint = Paint()
      ..color = color
      ..strokeWidth = (size.shortestSide * 0.10).clamp(1.4, 2.8)
      ..strokeCap = StrokeCap.round;

    const rayCount = 10;
    for (var i = 0; i < rayCount; i++) {
      final angle = (i * 2 * math.pi / rayCount) - math.pi / 2;
      final len = i.isEven ? outer : outer * 0.80;
      final p1 = Offset(
        c.dx + math.cos(angle) * inner,
        c.dy + math.sin(angle) * inner,
      );
      final p2 = Offset(
        c.dx + math.cos(angle) * len,
        c.dy + math.sin(angle) * len,
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  /// Google Gemini: sleek concave 4-point sparkle with blue-to-violet gradient.
  void _paintGemini(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    final path = Path()
      ..moveTo(cx, h * 0.04)
      ..quadraticBezierTo(cx, cy, w * 0.96, cy)
      ..quadraticBezierTo(cx, cy, cx, h * 0.96)
      ..quadraticBezierTo(cx, cy, w * 0.04, cy)
      ..quadraticBezierTo(cx, cy, cx, h * 0.04)
      ..close();

    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF4285F4), Color(0xFF8B5CF6)],
      ).createShader(Offset.zero & size);

    canvas.drawPath(path, paint);
  }

  /// Groq: bold geometric open-ring 'G' speed mark.
  void _paintGroq(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: size.shortestSide * 0.36,
    );
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.16).clamp(1.8, 3.6)
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, -math.pi * 0.25, math.pi * 1.55, false, stroke);
    canvas.drawLine(
      Offset(size.width * 0.52, size.height * 0.50),
      Offset(size.width * 0.86, size.height * 0.50),
      stroke,
    );
  }

  /// Mistral: iconic pixelated 'M' blocks in warm orange/amber.
  void _paintMistral(Canvas canvas, Size size) {
    final cell = size.shortestSide / 5;
    final topPaint = Paint()..color = const Color(0xFFFBBF24);
    final midPaint = Paint()..color = const Color(0xFFF97316);
    final botPaint = Paint()..color = const Color(0xFFEA580C);

    void px(int col, int row, Paint p) {
      canvas.drawRect(
        Rect.fromLTWH(col * cell + 0.3, row * cell + 0.3, cell - 0.6, cell - 0.6),
        p,
      );
    }

    // Row 0
    px(0, 0, topPaint);
    px(4, 0, topPaint);
    // Row 1
    px(0, 1, topPaint);
    px(1, 1, topPaint);
    px(3, 1, topPaint);
    px(4, 1, topPaint);
    // Row 2
    px(0, 2, midPaint);
    px(2, 2, midPaint);
    px(4, 2, midPaint);
    // Row 3
    px(0, 3, botPaint);
    px(4, 3, botPaint);
    // Row 4
    px(0, 4, botPaint);
    px(4, 4, botPaint);
  }

  /// OpenRouter: split branching arrow routing paths.
  void _paintOpenRouter(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.13).clamp(1.6, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Upper branch
    final top = Path()
      ..moveTo(w * 0.10, h * 0.50)
      ..cubicTo(w * 0.42, h * 0.50, w * 0.45, h * 0.24, w * 0.86, h * 0.24);
    canvas.drawPath(top, stroke);

    // Lower branch
    final bot = Path()
      ..moveTo(w * 0.10, h * 0.50)
      ..cubicTo(w * 0.42, h * 0.50, w * 0.45, h * 0.76, w * 0.86, h * 0.76);
    canvas.drawPath(bot, stroke);

    // Arrow tips
    canvas.drawLine(Offset(w * 0.72, h * 0.12), Offset(w * 0.88, h * 0.24), stroke);
    canvas.drawLine(Offset(w * 0.72, h * 0.36), Offset(w * 0.88, h * 0.24), stroke);
    canvas.drawLine(Offset(w * 0.72, h * 0.64), Offset(w * 0.88, h * 0.76), stroke);
    canvas.drawLine(Offset(w * 0.72, h * 0.88), Offset(w * 0.88, h * 0.76), stroke);
  }

  /// Ollama: minimalist geometric llama head outline with two upright ears.
  void _paintOllama(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.11).clamp(1.4, 2.8)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()..color = color;

    // Ears
    final leftEar = Path()
      ..moveTo(w * 0.30, h * 0.38)
      ..quadraticBezierTo(w * 0.22, h * 0.08, w * 0.36, h * 0.12)
      ..quadraticBezierTo(w * 0.42, h * 0.22, w * 0.42, h * 0.36);
    final rightEar = Path()
      ..moveTo(w * 0.70, h * 0.38)
      ..quadraticBezierTo(w * 0.78, h * 0.08, w * 0.64, h * 0.12)
      ..quadraticBezierTo(w * 0.58, h * 0.22, w * 0.58, h * 0.36);
    canvas.drawPath(leftEar, stroke);
    canvas.drawPath(rightEar, stroke);

    // Head contour
    final head = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.22, h * 0.36, w * 0.78, h * 0.88),
      Radius.circular(w * 0.24),
    );
    canvas.drawRRect(head, stroke);

    // Eyes
    final eyeR = (size.shortestSide * 0.065).clamp(1.0, 2.5);
    canvas.drawCircle(Offset(w * 0.39, h * 0.58), eyeR, fill);
    canvas.drawCircle(Offset(w * 0.61, h * 0.58), eyeR, fill);
  }

  /// Custom OpenAI-compatible: crisp `</>` endpoint brackets.
  void _paintCustom(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.shortestSide * 0.13).clamp(1.5, 3.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final left = Path()
      ..moveTo(w * 0.34, h * 0.26)
      ..lineTo(w * 0.12, h * 0.50)
      ..lineTo(w * 0.34, h * 0.74);
    final right = Path()
      ..moveTo(w * 0.66, h * 0.26)
      ..lineTo(w * 0.88, h * 0.50)
      ..lineTo(w * 0.66, h * 0.74);
    canvas.drawPath(left, stroke);
    canvas.drawPath(right, stroke);
    canvas.drawLine(
      Offset(w * 0.56, h * 0.22),
      Offset(w * 0.44, h * 0.78),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ProviderMarkPainter oldDelegate) =>
      oldDelegate.providerType != providerType || oldDelegate.color != color;
}
