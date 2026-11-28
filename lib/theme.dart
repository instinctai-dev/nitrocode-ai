import 'dart:math' as math;
import 'package:flutter/material.dart';

const kCream = Color(0xFFF7F4EE);
const kCard = Color(0xFFEFEBE3);
const kRed = Color(0xFFD62828);
const kInk = Color(0xFF1B1A18);
const kMuted = Color(0xFF8A857C);

TextStyle serif(double size, {FontWeight w = FontWeight.w600, Color c = kInk}) =>
    TextStyle(fontFamily: 'serif', fontSize: size, fontWeight: w, color: c, height: 1.3);

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: kCream,
      colorScheme: ColorScheme.fromSeed(seedColor: kRed, surface: kCream),
      fontFamily: 'sans-serif',
    );

/// Starburst logo drawn in code (original mark).
class Burst extends StatelessWidget {
  final double size;
  const Burst({super.key, this.size = 64});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _BurstPainter());
}

class _BurstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = kRed
      ..strokeWidth = s.width * 0.07
      ..strokeCap = StrokeCap.round;
    final c = s.center(Offset.zero);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6;
      final inner = s.width * (i.isEven ? 0.18 : 0.26);
      final outer = s.width * 0.48;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * inner,
          c + Offset(math.cos(a), math.sin(a)) * outer, p);
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
