import 'dart:math';
import 'package:flutter/material.dart';

class ConfettiOverlay extends StatefulWidget {
  final Widget child;
  final ConfettiController controller;

  const ConfettiOverlay({
    super.key,
    required this.child,
    required this.controller,
  });

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class ConfettiController extends ChangeNotifier {
  void play() {
    notifyListeners();
  }
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _anim;
  final List<_Particle> _particles = [];
  final Random _rand = Random();

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2500),
    )..addListener(() => setState(() {}));

    widget.controller.addListener(_trigger);
  }

  void _trigger() {
    _particles.clear();
    for (int i = 0; i < 75; i++) {
      _particles.add(_Particle(_rand));
    }
    _anim.forward(from: 0);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_trigger);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        if (_anim.isAnimating)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                size: Size.infinite,
                painter: _ConfettiPainter(_particles, _anim.value),
              ),
            ),
          ),
      ],
    );
  }
}

class _Particle {
  late double x;
  late double yStart;
  late double speed;
  late double size;
  late Color color;
  late double rotationSpeed;

  _Particle(Random rand) {
    x = rand.nextDouble();
    yStart = -0.1 - rand.nextDouble() * 0.2;
    speed = 0.8 + rand.nextDouble() * 0.6;
    size = 8 + rand.nextDouble() * 8;
    rotationSpeed = (rand.nextDouble() - 0.5) * 10;

    final colors = [
      Colors.amber,
      Colors.redAccent,
      Colors.cyanAccent,
      Colors.greenAccent,
      Colors.pinkAccent,
      Colors.purpleAccent,
      Colors.orangeAccent,
    ];
    color = colors[rand.nextInt(colors.length)];
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_Particle> particles;
  final double progress;

  _ConfettiPainter(this.particles, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final y = (p.yStart + progress * p.speed) * size.height;
      final x = (p.x + sin(progress * 8 + p.x * 10) * 0.05) * size.width;

      final paint = Paint()
        ..color = p.color.withAlpha(((1 - progress).clamp(0.0, 1.0) * 255).round())
        ..style = PaintingStyle.fill;

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * p.rotationSpeed);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: p.size,
          height: p.size * 0.6,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => true;
}
