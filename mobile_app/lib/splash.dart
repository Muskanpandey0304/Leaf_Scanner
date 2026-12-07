// The opening animation: dots gather into a mango leaf, spots appear, the scanner finds them,
// the leaf recovers and the dots spell the name.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

const double kSplashSeconds = 3.9;
const double _hold = .45; // the finished picture stays this long
const double _w = 360, _h = 720, _cx = _w / 2, _tilt = .42;
const double _scanFrom = 140, _scanTo = 460, _scanStart = 1.7, _scanEnd = 2.3;
const List<double> _heal = [2.38, 2.48, 2.58];

double _span(double t, double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
double _lerp(double a, double b, double p) => a + (b - a) * p;
double _out3(double p) => 1 - math.pow(1 - p, 3).toDouble();
double _inOut(double p) => p < .5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2;
double _back(double p) => 1 + 2.4 * math.pow(p - 1, 3) + 1.4 * math.pow(p - 1, 2);
Color _fade(Color c, double a) => c.withValues(alpha: (c.a * a).clamp(0.0, 1.0));

class SplashColors {
  final Color bg, ink, mute, acc, alert, vein, edge;
  final List<Color> dots, leaf, fresh;
  const SplashColors(
      {required this.bg,
      required this.ink,
      required this.mute,
      required this.acc,
      required this.alert,
      required this.vein,
      required this.edge,
      required this.dots,
      required this.leaf,
      required this.fresh});

  static const dark = SplashColors(
    bg: Color(0xFF090B0E),
    ink: Color(0xFFEBE7E0),
    mute: Color(0xFF9C9E97),
    acc: Color(0xFFC8F462),
    alert: Color(0xFFFF9A5C),
    vein: Color(0xFFCDF07F),
    edge: Color(0xFFC8F462),
    dots: [Color(0xFFC8F462), Color(0xFF8CCB4E), Color(0xFFEDFFB8), Color(0xFF5E9E45)],
    leaf: [Color(0xFF153D24), Color(0xFF3F8A36)],
    fresh: [Color(0xFF2F7A33), Color(0xFFA9DE52)],
  );

  static const light = SplashColors(
    bg: Color(0xFFF7F6F0),
    ink: Color(0xFF14231A),
    mute: Color(0xFF55645A),
    acc: Color(0xFF1F5C3A),
    alert: Color(0xFFB8501C),
    vein: Color(0xFFE4F2D4),
    edge: Color(0xFF1F5C3A),
    dots: [Color(0xFF1F5C3A), Color(0xFF3F8A55), Color(0xFF6FA87C), Color(0xFF14452B)],
    leaf: [Color(0xFF2E6B43), Color(0xFF6FA85F)],
    fresh: [Color(0xFF1F6B3C), Color(0xFF7DBA4E)],
  );
}

class _LeafDot {
  final double x, y, delay, far, turn, from, r;
  final int c;
  _LeafDot(this.x, this.y, this.delay, this.far, this.turn, this.from, this.r, this.c);
}

class _NameDot {
  final double tx, ty, sx, sy, delay, bend;
  final int c;
  _NameDot(this.tx, this.ty, this.sx, this.sy, this.delay, this.bend, this.c);
}

class _Bit {
  final double a, v, r;
  _Bit(this.a, this.v, this.r);
}

class _Spot {
  final double x, y, r;
  final List<double> edge;
  final List<_Bit> bits;
  _Spot(this.x, this.y, this.r, this.edge, this.bits);
}

class _Dust {
  final double x, y, r, v, a, d;
  _Dust(this.x, this.y, this.r, this.v, this.a, this.d);
}

/// Where the leaf sits at a moment: it moves up a little to make room for the name.
class _Pose {
  final double y, s;
  _Pose(double t)
      : y = _lerp(300, 252, _inOut(_span(t, 2.7, 3.25))),
        s = _lerp(1, .84, _inOut(_span(t, 2.7, 3.25)));

  Offset toScreen(double x, double yy) => Offset(
      _cx + s * (x * math.cos(_tilt) - yy * math.sin(_tilt)), y + s * (x * math.sin(_tilt) + yy * math.cos(_tilt)));
}

Path _leafPath() => Path()
  ..moveTo(6, -150)
  ..cubicTo(30, -108, 62, -50, 54, 18)
  ..cubicTo(48, 72, 20, 108, 0, 124)
  ..cubicTo(-24, 106, -56, 68, -57, 12)
  ..cubicTo(-58, -56, -20, -106, 6, -150)
  ..close();

Path _veinPath() {
  final p = Path()
    ..moveTo(-2, 158)
    ..cubicTo(4, 70, -6, -40, 6, -140);
  const ys = [92.0, 58.0, 22.0, -14.0, -50.0, -84.0];
  const ws = [30.0, 43.0, 47.0, 43.0, 34.0, 22.0];
  for (var i = 0; i < ys.length; i++) {
    for (final s in const [-1.0, 1.0]) {
      p
        ..moveTo(0, ys[i])
        ..quadraticBezierTo(s * ws[i] * .55, ys[i] - 10, s * ws[i], ys[i] - 34);
    }
  }
  return p;
}

/// Everything random in the animation, made once.
class LeafStory {
  final List<_LeafDot> _leafDots;
  final List<_NameDot> _nameDots;
  final List<_Spot> _spots;
  final List<_Dust> _dust;
  final List<double> _hits; // when the scan line reaches each spot
  LeafStory._(this._leafDots, this._nameDots, this._spots, this._dust, this._hits);

  static Future<LeafStory> create() async {
    final rnd = math.Random(11);
    double r() => rnd.nextDouble();

    final spots = [
      for (final s in const [
        [-18.0, -58.0, 15.0],
        [22.0, 6.0, 19.0],
        [-14.0, 64.0, 13.0]
      ])
        _Spot(s[0], s[1], s[2], List.generate(14, (_) => .78 + r() * .4),
            List.generate(26, (_) => _Bit(r() * 6.28, 24 + r() * 70, 1 + r() * 2)))
    ];

    final dust = List.generate(
        55, (_) => _Dust(r() * _w, r() * _h, .6 + r() * 1.4, 4 + r() * 12, .08 + r() * .3, r() * 6.28));

    final leaf = _leafPath();
    final targets = <Offset>[];
    while (targets.length < 620) {
      final p = Offset(r() * 130 - 65, r() * 290 - 155);
      if (leaf.contains(p)) targets.add(p);
    }
    // extra dots along the outline and the middle vein so the shape reads clearly
    const curves = [
      [6.0, -150.0, 30.0, -108.0, 62.0, -50.0, 54.0, 18.0],
      [54.0, 18.0, 48.0, 72.0, 20.0, 108.0, 0.0, 124.0],
      [0.0, 124.0, -24.0, 106.0, -56.0, 68.0, -57.0, 12.0],
      [-57.0, 12.0, -58.0, -56.0, -20.0, -106.0, 6.0, -150.0],
      [-2.0, 158.0, 4.0, 70.0, -6.0, -40.0, 6.0, -140.0],
    ];
    for (final c in curves) {
      for (var i = 0; i < 75; i++) {
        final u = i / 75, v = 1 - u;
        double at(int k) =>
            v * v * v * c[k] + 3 * v * v * u * c[k + 2] + 3 * v * u * u * c[k + 4] + u * u * u * c[k + 6];
        targets.add(Offset(at(0), at(1)));
      }
    }
    final leafDots = [
      for (final p in targets)
        _LeafDot(p.dx, p.dy, r() * .38, 190 + r() * 260, 1.6 + r() * 1.8, r() * 6.28, .9 + r() * 1.5, rnd.nextInt(4))
    ];

    // the points that spell the name: draw it off screen and read back where the ink is
    final nameDots = <_NameDot>[];
    final recorder = ui.PictureRecorder();
    _drawCentred(Canvas(recorder), 'Leaf Scanner', 66, _nameStyle(const Color(0xFF000000)));
    final picture = recorder.endRecording();
    final image = await picture.toImage(_w.toInt(), 100);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    picture.dispose();
    image.dispose();
    if (data != null) {
      for (var y = 0; y < 100; y += 3) {
        for (var x = 0; x < _w; x += 3) {
          if (data.getUint8((y * _w.toInt() + x) * 4 + 3) <= 128) continue;
          final src = leafDots[rnd.nextInt(leafDots.length)];
          nameDots.add(_NameDot(
              x.toDouble(), 470.0 + y, src.x, src.y, (x / _w) * .22 + r() * .1, r() * 80 - 40, src.c));
        }
      }
    }

    final hits = [
      for (final s in spots)
        () {
          final sy = _Pose(0).toScreen(s.x, s.y).dy;
          var t = _scanStart;
          while (t < _scanEnd && _lerp(_scanFrom, _scanTo, _inOut(_span(t, _scanStart, _scanEnd))) < sy) {
            t += .01;
          }
          return t;
        }()
    ];
    return LeafStory._(leafDots, nameDots, spots, dust, hits);
  }
}

TextStyle _nameStyle(Color color) => TextStyle(fontFamily: 'InstrumentSerif', fontSize: 64, color: color);

/// Draws one line of text centred, with its baseline at [baseline].
void _drawCentred(Canvas canvas, String text, double baseline, TextStyle style) {
  final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)..layout();
  tp.paint(canvas, Offset(_cx - tp.width / 2, baseline - tp.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  tp.dispose();
}

class LeafStoryPainter extends CustomPainter {
  final LeafStory story;
  final SplashColors c;
  final double t; // seconds
  LeafStoryPainter(this.story, this.c, this.t);

  @override
  bool shouldRepaint(LeafStoryPainter old) => old.t != t || old.c != c;

  void _dot(Canvas canvas, Offset at, double r, Color color) => canvas.drawCircle(at, r, Paint()..color = color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = c.bg);
    final scale = math.min(size.width / _w, size.height / _h);
    final origin = Offset((size.width - _w * scale) / 2, (size.height - _h * scale) / 2);
    final pose = _Pose(t);

    // glow: green, warm while the spots are there, green again after recovery
    final warm = _span(t, 1.35, 1.8) * (1 - _span(t, 2.4, 2.8));
    final bloom = _out3(_span(t, 0, 1.0));
    final tone = warm > .5 ? c.alert : c.acc;
    final centre = origin + Offset(_cx, pose.y) * scale;
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(centre, 260 * scale,
              [_fade(tone, (.20 - .05 * math.sin(math.pi * warm)) * bloom), _fade(tone, 0)]));

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);

    for (final d in story._dust) {
      final y = (d.y - d.v * t + _h) % _h;
      if (y > 455 && y < 700) continue; // keep dots off the text
      _dot(canvas, Offset(d.x + math.sin(t * 1.3 + d.d) * 5, y), d.r, _fade(c.acc, d.a * bloom));
    }

    // 1. dots swirl in and build the leaf
    final solid = _inOut(_span(t, 1.05, 1.5));
    if (solid > 0) _paintLeaf(canvas, pose, solid);
    if (solid < 1) {
      for (final d in story._leafDots) {
        final k = _out3(_span(t, d.delay, d.delay + .85));
        if (k <= 0) continue;
        final target = pose.toScreen(d.x, d.y);
        final tr = (target - Offset(_cx, pose.y)).distance;
        final ta = math.atan2(target.dy - pose.y, target.dx - _cx);
        final turn = math.atan2(math.sin(d.from - ta), math.cos(d.from - ta));
        final a = ta + (turn + d.turn) * (1 - k), r = _lerp(d.far, tr, k);
        _dot(canvas, Offset(_cx + math.cos(a) * r, pose.y + math.sin(a) * r), d.r,
            _fade(c.dots[d.c], math.min(1, k * 2.5) * (1 - solid)));
      }
    }

    // 2. scan line
    final scan = _span(t, _scanStart, _scanEnd);
    if (scan > 0 && scan < 1) {
      final y = _lerp(_scanFrom, _scanTo, _inOut(scan));
      canvas.drawRect(
          Rect.fromLTWH(36, y - 80, _w - 72, 80),
          Paint()
            ..shader = ui.Gradient.linear(Offset(0, y - 80), Offset(0, y), [_fade(c.acc, 0), _fade(c.acc, .28)]));
      canvas.drawRect(
          Rect.fromLTWH(30, y - 3, _w - 60, 6),
          Paint()
            ..color = c.acc
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      canvas.drawRect(Rect.fromLTWH(30, y - 1.5, _w - 60, 3), Paint()..color = c.acc);
    }

    // 3. targets lock on to each spot as the line passes, then turn into ticks
    for (var i = 0; i < story._spots.length; i++) {
      _paintTarget(canvas, pose, i);
    }

    // 4. dots leave the leaf and spell the name
    final letters = _span(t, 3.28, 3.52);
    if (t > 2.75 && letters < 1) {
      for (final d in story._nameDots) {
        final k = _inOut(_span(t, 2.75 + d.delay, 3.18 + d.delay));
        if (k <= 0) continue;
        final s = pose.toScreen(d.sx, d.sy);
        _dot(canvas, Offset(_lerp(s.dx, d.tx, k) + math.sin(math.pi * k) * d.bend, _lerp(s.dy, d.ty, k)), 1.6,
            _fade(c.dots[d.c], (1 - letters) * math.min(1, k * 4)));
      }
    }
    if (letters > 0) _drawCentred(canvas, 'Leaf Scanner', 536, _nameStyle(_fade(c.ink, letters)));
    final line = _out3(_span(t, 3.45, 3.72));
    if (line > 0) {
      _drawCentred(canvas, 'Scan the leaf. Find the problem. Save the plant.', 574,
          TextStyle(fontFamily: 'Roboto', fontSize: 15, color: _fade(c.mute, line)));
    }
    final foot = _out3(_span(t, 3.6, 3.88));
    if (foot > 0) {
      _drawCentred(canvas, 'Works offline  ·  English  ·  हिंदी  ·  मराठी', 668,
          TextStyle(fontFamily: 'Roboto', fontSize: 13, fontWeight: FontWeight.w600, color: _fade(c.acc, foot)));
    }
    canvas.restore();
  }

  void _paintLeaf(Canvas canvas, _Pose pose, double alpha) {
    final fresh = _out3(_span(t, 2.45, 2.95));
    final leaf = _leafPath();
    canvas.save();
    canvas.translate(_cx, pose.y);
    canvas.rotate(_tilt);
    canvas.scale(pose.s);

    Paint fill(List<Color> k, double a) => Paint()
      ..shader = ui.Gradient.linear(const Offset(-60, 120), const Offset(60, -120), [_fade(k[0], a), _fade(k[1], a)]);
    canvas.drawPath(leaf, fill(c.leaf, alpha));
    if (fresh > 0) canvas.drawPath(leaf, fill(c.fresh, alpha * fresh));
    canvas.drawPath(
        _veinPath(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = _fade(c.vein, alpha * .75));
    canvas.drawPath(
        leaf,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeJoin = StrokeJoin.round
          ..color = _fade(c.edge, alpha));

    // disease spots bloom, then shrink away when the leaf recovers
    for (var i = 0; i < story._spots.length; i++) {
      final s = story._spots[i];
      final grow = _span(t, 1.3 + i * .09, 1.66 + i * .09), gone = _inOut(_span(t, _heal[i], _heal[i] + .28));
      final k = (grow > 0 ? _back(grow) : 0.0) * (1 - gone);
      if (k <= .01) continue;
      final at = Offset(s.x, s.y);
      canvas.drawCircle(
          at,
          s.r * k * 1.75,
          Paint()
            ..shader = ui.Gradient.radial(at, s.r * k * 1.75,
                [_fade(const Color(0xF2ECCC3C), alpha), _fade(const Color(0x00ECCC3C), alpha)], [.343, 1.0]));
      canvas.drawPath(_blob(s, k), Paint()..color = _fade(const Color(0xFF7A4A1E), alpha));
      canvas.drawPath(
          _blob(s, k * .8),
          Paint()
            ..shader = ui.Gradient.radial(
                at, s.r * k * .75, [_fade(const Color(0xFF2A180A), alpha), const Color(0x003A200E)]));
    }

    // a band of light crosses the healthy leaf
    final shine = _span(t, 2.7, 3.15);
    if (shine > 0 && shine < 1) {
      canvas.save();
      canvas.clipPath(leaf);
      canvas.rotate(-.9);
      final x = _lerp(-190, 190, shine);
      canvas.drawRect(
          Rect.fromLTWH(x - 40, -220, 80, 440),
          Paint()
            ..shader = ui.Gradient.linear(Offset(x - 40, 0), Offset(x + 40, 0),
                const [Color(0x00FFFFFF), Color(0x8CFFFFFF), Color(0x00FFFFFF)], const [0, .5, 1]));
      canvas.restore();
    }
    canvas.restore();
  }

  /// A soft, uneven round shape.
  Path _blob(_Spot s, double k) {
    final n = s.edge.length;
    final pts = [
      for (var i = 0; i < n; i++)
        Offset(s.x + math.cos(i / n * 6.283) * s.r * k * (.55 + .45 * s.edge[i]),
            s.y + math.sin(i / n * 6.283) * s.r * k * (.55 + .45 * s.edge[i]))
    ];
    Offset mid(Offset a, Offset b) => (a + b) / 2;
    final start = mid(pts[0], pts[1]);
    final path = Path()..moveTo(start.dx, start.dy);
    for (var i = 1; i <= n; i++) {
      final p = pts[i % n], m = mid(p, pts[(i + 1) % n]);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    return path;
  }

  void _paintTarget(Canvas canvas, _Pose pose, int i) {
    final s = story._spots[i];
    final at = pose.toScreen(s.x, s.y);
    final on = _span(t, story._hits[i], story._hits[i] + .22);
    final done = _span(t, _heal[i], _heal[i] + .22);
    final leave = _span(t, 2.95, 3.15);
    if (on <= 0 || leave >= 1) return;

    if (done < 1) {
      final r = (s.r * pose.s + 11) * (1 + 1.1 * (1 - _back(on))) * (1 - .5 * done);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..color = _fade(c.alert, (on * 2).clamp(0.0, 1.0) * (1 - leave) * (1 - done));
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate((1 - on) * 2.2);
      canvas.drawCircle(Offset.zero, r, paint);
      for (var k = 0; k < 4; k++) {
        canvas.rotate(math.pi / 2);
        canvas.drawLine(Offset(r - 4, 0), Offset(r + 8, 0), paint);
      }
      canvas.restore();
    }
    if (done > 0) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.scale(_back(done));
      _dot(canvas, Offset.zero, 12, _fade(c.acc, 1 - leave));
      canvas.drawPath(
          Path()
            ..moveTo(-5.5, .5)
            ..lineTo(-1.5, 4.5)
            ..lineTo(6, -3.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = _fade(c.bg, 1 - leave));
      canvas.restore();
    }
    // bits of the spot blow away
    final fly = _span(t, _heal[i], _heal[i] + .55);
    if (fly > 0 && fly < 1) {
      for (final b in s.bits) {
        _dot(canvas, at + Offset(math.cos(b.a) * b.v * _out3(fly), math.sin(b.a) * b.v * _out3(fly) - 20 * fly), b.r,
            _fade(c.acc, 1 - fly));
      }
    }
  }
}

/// Plays the animation once, then calls [onDone]. A tap skips it.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
      vsync: this, duration: Duration(milliseconds: ((kSplashSeconds + _hold) * 1000).round()));
  LeafStory? _story;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _clock.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finish();
    });
    LeafStory.create().then((story) {
      if (!mounted) return;
      setState(() => _story = story);
      _clock.forward();
    }, onError: (Object _) => _finish()); // never let the intro keep someone out of the app
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark ? SplashColors.dark : SplashColors.light;
    final story = _story;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: ColoredBox(
        color: colors.bg,
        child: story == null
            ? const SizedBox.expand()
            : AnimatedBuilder(
                animation: _clock,
                builder: (_, __) => CustomPaint(
                  size: Size.infinite,
                  painter: LeafStoryPainter(
                      story, colors, math.min(_clock.value * (kSplashSeconds + _hold), kSplashSeconds)),
                ),
              ),
      ),
    );
  }
}
