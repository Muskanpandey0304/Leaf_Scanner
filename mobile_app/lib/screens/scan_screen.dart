import 'dart:io';

import 'package:flutter/material.dart';

import '../app_state.dart';
import 'result_screen.dart';

/// Shown while the photo is analysed: a scan line sweeps over it, then the result opens.
/// If something fails it pops with the error.
class ScanScreen extends StatefulWidget {
  final AppState state;
  final String photoPath;
  const ScanScreen({super.key, required this.state, required this.photoPath});

  /// The sweep is seen at least this long, even on a fast phone.
  static const minimum = Duration(milliseconds: 1800);

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  @override
  void initState() {
    super.initState();
    _analyse();
  }

  Future<void> _analyse() async {
    final shown = Future<void>.delayed(ScanScreen.minimum);
    try {
      final state = widget.state;
      final top = await state.classifier.classify(widget.photoPath);
      final rec = await state.history.add(widget.photoPath, top);
      await shown;
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return; // the user went back
      Navigator.of(context).pushReplacement(PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, __, ___) => ResultScreen(state: state, record: rec),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ));
    } catch (e) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) Navigator.of(context).pop<Object>(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AspectRatio(
                aspectRatio: 1,
                child: Stack(fit: StackFit.expand, children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Image.file(File(widget.photoPath), fit: BoxFit.cover, cacheWidth: 900),
                    ),
                  ),
                  const SweepOverlay(inset: 14),
                ]),
              ),
              const SizedBox(height: 28),
              Text(widget.state.t('analysing'), style: Theme.of(context).textTheme.titleMedium),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The moving scan line and corners, laid over a photo that sits [inset] inside the box.
class SweepOverlay extends StatefulWidget {
  final double inset;
  const SweepOverlay({super.key, required this.inset});

  @override
  State<SweepOverlay> createState() => _SweepOverlayState();
}

class _SweepOverlayState extends State<SweepOverlay> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return AnimatedBuilder(
      animation: _sweep,
      builder: (_, __) => CustomPaint(
        painter: _SweepPainter(Curves.easeInOut.transform(_sweep.value),
            _sweep.status == AnimationStatus.reverse, color, widget.inset),
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  final double at; // 0 top .. 1 bottom
  final bool goingUp;
  final Color color;
  final double inset;
  _SweepPainter(this.at, this.goingUp, this.color, this.inset);

  @override
  bool shouldRepaint(_SweepPainter old) => old.at != at || old.color != color || old.goingUp != goingUp;

  @override
  void paint(Canvas canvas, Size size) {
    final photo = Rect.fromLTRB(inset, inset, size.width - inset, size.height - inset);
    final y = photo.top + photo.height * at;

    // glowing trail behind the line
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(photo, const Radius.circular(24)));
    final trail = goingUp ? Rect.fromLTRB(photo.left, y, photo.right, y + 80) : Rect.fromLTRB(photo.left, y - 80, photo.right, y);
    canvas.drawRect(
        trail,
        Paint()
          ..shader = LinearGradient(
            begin: goingUp ? Alignment.bottomCenter : Alignment.topCenter,
            end: goingUp ? Alignment.topCenter : Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0), color.withValues(alpha: .38)],
          ).createShader(trail));
    canvas.restore();

    final line = Rect.fromLTWH(4, y - 1.5, size.width - 8, 3);
    canvas.drawRect(
        line.inflate(1.5),
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    canvas.drawRect(line, Paint()..color = color);

    // scanner corners
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = color;
    const len = 30.0, bend = 14.0, m = 2.0;
    for (final sx in const [-1.0, 1.0]) {
      for (final sy in const [-1.0, 1.0]) {
        final x = sx < 0 ? m : size.width - m, cy = sy < 0 ? m : size.height - m;
        canvas.drawPath(
            Path()
              ..moveTo(x - sx * len, cy)
              ..lineTo(x - sx * bend, cy)
              ..quadraticBezierTo(x, cy, x, cy - sy * bend)
              ..lineTo(x, cy - sy * len),
            corner);
      }
    }
  }
}
