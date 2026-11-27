import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/game_themes.dart';

/// Theme backdrop: deep gradient, two soft ambient light blobs, a vignette
/// and a few slowly drifting orbs.
///
/// Performance: the gradient, blobs and vignette are full-screen shader
/// fills, so they are baked once into a small image (shared by every screen
/// with the same theme and size) and blitted. Only the nine small orbs are
/// drawn per frame, and without orbs (or with reduced motion / low
/// graphics) nothing animates at all.
class AnimatedBackground extends StatefulWidget {
  const AnimatedBackground({super.key, required this.theme, this.orbs = true, this.child, this.reduceMotion = false});

  final GameThemeSpec theme;
  final bool orbs;
  final bool reduceMotion;
  final Widget? child;

  @override
  State<AnimatedBackground> createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 40));

  bool get _animate => widget.orbs && !widget.reduceMotion;

  @override
  void initState() {
    super.initState();
    if (_animate) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant AnimatedBackground old) {
    super.didUpdateWidget(old);
    if (!_animate && _c.isAnimating) _c.stop();
    if (_animate && !_c.isAnimating) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(fit: StackFit.expand, children: [
      RepaintBoundary(
        child: CustomPaint(painter: _BgPainter(widget.theme, _c, widget.orbs)),
      ),
      if (widget.child != null) widget.child!,
    ]);
  }
}

/// Baked static layer, shared across screens. Rendered at logical (1×)
/// resolution: smooth gradients upscale invisibly, and it keeps memory at
/// ~2 MB instead of ~16 MB per screen.
class _BaseLayerCache {
  static GameThemeSpec? _theme;
  static Size _size = Size.zero;
  static ui.Image? _image;

  static ui.Image get(GameThemeSpec t, Size size) {
    final img = _image;
    if (img != null && identical(t, _theme) && size == _size) return img;
    img?.dispose();
    final w = math.max(1, size.width.ceil());
    final h = math.max(1, size.height.ceil());
    final rec = ui.PictureRecorder();
    _paintBase(Canvas(rec), Size(w.toDouble(), h.toDouble()), t);
    final pic = rec.endRecording();
    _image = pic.toImageSync(w, h);
    pic.dispose();
    _theme = t;
    _size = size;
    return _image!;
  }

  static void _paintBase(Canvas canvas, Size size, GameThemeSpec t) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.top, t.bottom]).createShader(rect));
    void blob(Offset c, double r, Color col, double alpha) {
      canvas.drawCircle(c, r, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: alpha), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r)));
    }

    blob(Offset(size.width * 0.2, size.height * 0.22), size.width * 0.75, t.glowA, 0.16);
    blob(Offset(size.width * 0.91, size.height * 0.78), size.width * 0.8, t.glowB, 0.11);
    canvas.drawRect(
      rect,
      Paint()..shader = RadialGradient(radius: 1.0, colors: [Colors.transparent, Colors.black.withValues(alpha: t.vignette)], stops: const [0.55, 1]).createShader(rect),
    );
  }
}

class _BgPainter extends CustomPainter {
  _BgPainter(this.t, this.anim, this.orbs) : super(repaint: anim);
  final GameThemeSpec t;
  final Animation<double> anim;
  final bool orbs;

  static final _orbs = List.generate(9, (i) {
    final r = math.Random(i * 13 + 5);
    return (r.nextDouble(), r.nextDouble(), 6 + r.nextDouble() * 16, r.nextInt(10), r.nextDouble() * math.pi * 2);
  });

  static final Paint _blit = Paint()..filterQuality = FilterQuality.low;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final base = _BaseLayerCache.get(t, size);
    canvas.drawImageRect(
      base,
      Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      Offset.zero & size,
      _blit,
    );
    if (!orbs) return;
    final a = anim.value * math.pi * 2;
    for (final o in _orbs) {
      final x = (o.$1 + 0.03 * math.sin(a + o.$5)) * size.width;
      final y = ((o.$2 - anim.value * 0.25 + 1) % 1.0) * size.height;
      final c = Offset(x, y);
      final col = BallPalette.of(o.$4);
      canvas.drawCircle(c, o.$3, Paint()..shader = RadialGradient(center: const Alignment(-0.3, -0.3), colors: [col.withValues(alpha: 0.16), col.withValues(alpha: 0.02)]).createShader(Rect.fromCircle(center: c, radius: o.$3)));
    }
  }

  @override
  bool shouldRepaint(covariant _BgPainter old) => old.t != t || old.orbs != orbs;
}
