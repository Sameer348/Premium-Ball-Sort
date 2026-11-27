import 'package:flutter/material.dart';

import '../../core/theme/game_themes.dart';
import '../../game/ball/ball_sprite_cache.dart';
import '../../game/tube/tube_renderer.dart';
import '../../models/cosmetics.dart';

/// Live miniature of tubes + balls using the real renderers, so shop
/// previews look exactly like the board.
class MiniPreview extends StatefulWidget {
  const MiniPreview({super.key, required this.ballSkin, required this.tubeSkin, required this.theme, this.showBackground = false});

  final BallSkin ballSkin;
  final TubeSkin tubeSkin;
  final GameThemeSpec theme;
  final bool showBackground;

  @override
  State<MiniPreview> createState() => _MiniPreviewState();
}

class _MiniPreviewState extends State<MiniPreview> {
  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(builder: (context, c) {
      final ball = (c.maxHeight / 4.2).clamp(8.0, 40.0).floorToDouble();
      final tw = ball * 1.22;
      final th = ball * (3 * 1.02 + 0.53);
      // Baking new sprites is the expensive part: allow one
      // new previews per frame so a whole tab never bakes in one frame.
      final ready = _PreviewSprites.isReady(widget.ballSkin, ball / 2, widget.tubeSkin, Size(tw, th), dpr, widget.theme.tubeTint);
      if (!ready && !_PreviewSprites.takeBudget()) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
        return const SizedBox.expand();
      }
      final balls = _PreviewSprites.balls(widget.ballSkin, ball / 2, dpr);
      final tubes = _PreviewSprites.tubes(widget.tubeSkin, Size(tw, th), dpr, widget.theme.tubeTint);
      for (final c in _MiniPainter.colors) {
        balls.image(c);
      }
      return RepaintBoundary(
        child: CustomPaint(
          size: Size(c.maxWidth, c.maxHeight),
          painter: _MiniPainter(balls, tubes, ball, tw, th, widget.theme, widget.showBackground, widget.ballSkin, widget.tubeSkin),
        ),
      );
    });
  }
}

/// Ball and tube sprites shared by every shop preview for the app's
/// lifetime. Each card used to bake its own copies (about 7 blurred images
/// per card), so opening the shop or switching tabs baked 60-80 images in
/// one frame and froze for ~50 ms. Now each skin is baked once.
class _PreviewSprites {
  static final _balls = <(BallSkin, double, double), BallSpriteCache>{};
  static final _tubes = <(TubeSkin, double, double, double, int), TubeRenderer>{};

  static const _perFrame = 1;
  static int _used = 0;
  static bool _resetScheduled = false;

  static bool isReady(BallSkin b, double radius, TubeSkin t, Size size, double dpr, Color tint) =>
      _balls.containsKey((b, radius, dpr)) && _tubes.containsKey((t, size.width, size.height, dpr, tint.toARGB32()));

  /// True if this frame may still bake a new preview.
  static bool takeBudget() {
    if (!_resetScheduled) {
      _resetScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _used = 0;
        _resetScheduled = false;
      });
    }
    if (_used >= _perFrame) return false;
    _used++;
    return true;
  }

  static BallSpriteCache balls(BallSkin skin, double radius, double dpr) {
    if (_balls.length > 40) _clear(_balls.values, _balls.clear);
    return _balls.putIfAbsent((skin, radius, dpr), () => BallSpriteCache()..configure(radius: radius, dpr: dpr, skin: skin, symbols: false));
  }

  static TubeRenderer tubes(TubeSkin skin, Size size, double dpr, Color tint) {
    if (_tubes.length > 40) _clear(_tubes.values, _tubes.clear);
    return _tubes.putIfAbsent(
      (skin, size.width, size.height, dpr, tint.toARGB32()),
      () => TubeRenderer()..configure(size: size, dpr: dpr, skin: skin, tint: tint),
    );
  }

  static void _clear(Iterable<dynamic> caches, void Function() clear) {
    for (final c in caches) {
      c.dispose();
    }
    clear();
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(this.balls, this.tubes, this.ball, this.tw, this.th, this.theme, this.bg, this.bs, this.ts);
  final BallSpriteCache balls;
  final TubeRenderer tubes;
  final double ball, tw, th;
  final GameThemeSpec theme;
  final bool bg;
  final BallSkin bs;
  final TubeSkin ts;

  static const colors = [0, 1, 3, 4, 6];

  static const _content = [
    [0, 1, 1],
    [3, 3, 3],
    [4, 0, 6],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (bg) {
      final r = Offset.zero & size;
      canvas.drawRect(r, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [theme.top, theme.bottom]).createShader(r));
      canvas.drawCircle(Offset(size.width * 0.2, size.height * 0.2), size.width * 0.6,
          Paint()..shader = RadialGradient(colors: [theme.glowA.withValues(alpha: 0.35), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(size.width * 0.2, size.height * 0.2), radius: size.width * 0.6)));
      canvas.drawCircle(Offset(size.width * 0.9, size.height * 0.9), size.width * 0.6,
          Paint()..shader = RadialGradient(colors: [theme.glowB.withValues(alpha: 0.25), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(size.width * 0.9, size.height * 0.9), radius: size.width * 0.6)));
    }
    const n = 3;
    final gap = ball * 0.5;
    final total = n * tw + (n - 1) * gap;
    final x0 = (size.width - total) / 2;
    final top = (size.height - th) / 2;
    for (var i = 0; i < n; i++) {
      final r = Rect.fromLTWH(x0 + i * (tw + gap), top, tw, th);
      tubes.drawBack(canvas, r);
      final col = _content[i];
      for (var k = 0; k < col.length; k++) {
        balls.draw(canvas, col[k], Offset(r.center.dx, r.bottom - ball * 0.11 - ball / 2 - k * ball * 1.02));
      }
      tubes.drawFront(canvas, r);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniPainter old) => old.bs != bs || old.ts != ts || old.theme != theme || old.ball != ball;
}
