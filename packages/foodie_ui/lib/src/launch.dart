import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'frame.dart';
import 'shapes.dart';
import 'theme.dart';
import 'tone.dart';
import 'widgets.dart';

/// The loading screen shown when the app opens.
///
/// The first frame matches the native launch screen. Food shapes then pop up
/// around the wordmark, and once [ready] is set the awning rolls up to the
/// height it has on every page, uncovering [child].
class LaunchScreen extends StatefulWidget {
  const LaunchScreen({
    required this.ready,
    this.kitchen = false,
    this.message,
    this.onRetry,
    this.child,
    super.key,
  });
  final bool ready, kitchen;

  /// Shown instead of the dots when connecting failed.
  final String? message;
  final VoidCallback? onRetry;
  final Widget? child;

  @override
  State<LaunchScreen> createState() => _LaunchScreenState();
}

class _LaunchScreenState extends State<LaunchScreen>
    with TickerProviderStateMixin {
  // Connecting happens meanwhile, so this only shows in full on a fast
  // connection.
  late final intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final dots = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );
  late final roll = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  bool done = false;

  @override
  void initState() {
    super.initState();
    intro
      ..addStatusListener((_) => advance())
      ..forward();
    roll.addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() => done = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      dots.stop();
    } else if (!dots.isAnimating && roll.isDismissed) {
      dots.repeat();
    }
  }

  @override
  void didUpdateWidget(LaunchScreen old) {
    super.didUpdateWidget(old);
    advance();
  }

  void advance() {
    if (widget.ready && intro.isCompleted && roll.isDismissed) {
      dots.stop();
      roll.forward();
    }
  }

  @override
  void dispose() {
    intro.dispose();
    dots.dispose();
    roll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      // The page keeps its place in the tree, so nothing reloads when the
      // curtain is gone.
      KeyedSubtree(
        key: const ValueKey('page'),
        child: ExcludeSemantics(
          excluding: !done && roll.isDismissed,
          child: widget.child ?? const ColoredBox(color: paper),
        ),
      ),
      if (!done)
        AnimatedBuilder(
          key: const ValueKey('curtain'),
          animation: roll,
          builder: (context, _) => _curtain(context),
        ),
    ],
  );

  Widget _curtain(BuildContext context) {
    final tone = widget.kitchen ? Tone.forest : Tone.lime;
    final still = reduceMotion(context);
    final media = MediaQuery.of(context);
    final height = media.size.height + Awning.drop;
    final rested = media.padding.top + AppFrame.bar + Awning.drop;
    final t = still ? 0.0 : Curves.easeInOutCubic.transform(roll.value);
    // The curtain ends up exactly over the real awning, then lets go of it.
    // Reduced motion only cross-fades.
    final gone = still
        ? roll.value
        : ((roll.value - .86) / .14).clamp(0.0, 1.0);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: tone.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Opacity(
        opacity: 1 - gone,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: height + (rested - height) * t,
              child: Awning(
                tone: tone,
                child: ClipRect(
                  child: OverflowBox(
                    minHeight: media.size.height,
                    maxHeight: media.size.height,
                    child: Opacity(
                      opacity: (1 - t * 2.4).clamp(0.0, 1.0),
                      child: _content(context, tone),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(BuildContext context, Tone tone) => Material(
    type: MaterialType.transparency,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: intro,
              builder: (context, _) => CustomPaint(
                painter: _MarketPainter(
                  reduceMotion(context) ? 1 : intro.value,
                  dark: tone.dark,
                ),
              ),
            ),
          ),
        ),
        MediaQuery.withNoTextScaling(
          child: Wordmark(kitchen: widget.kitchen, stacked: true, size: 60),
        ),
        Align(
          alignment: const Alignment(0, .42),
          child: widget.message == null
              ? Semantics(
                  label: 'Loading',
                  child: AnimatedBuilder(
                    animation: dots,
                    builder: (context, _) => Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 10,
                      children: [
                        for (var i = 0; i < 3; i++) _dot(i, tone.ink),
                      ],
                    ),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 12,
                    children: [
                      Notice(widget.message!, problem: true),
                      if (widget.onRetry != null)
                        OutlinedButton(
                          onPressed: widget.onRetry,
                          child: const Text('Try again'),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );

  Widget _dot(int i, Color color) {
    final phase = (dots.value - i * .16) % 1.0;
    final lift = phase < .5 ? math.sin(phase * 2 * math.pi) : 0.0;
    return Transform.translate(
      offset: Offset(0, -9 * lift),
      child: SizedBox.square(
        dimension: 11,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
      ),
    );
  }
}

/// Plates, leaves, slices and peas in the market colors, popping up one after
/// another around the wordmark.
class _MarketPainter extends CustomPainter {
  const _MarketPainter(this.progress, {required this.dark});
  final double progress;
  final bool dark;

  // x and y as fractions of the screen, size in points, shape, color, turn.
  static const _items = [
    (.14, .13, 104.0, 0, Tone.coral, 0.0),
    (.82, .10, 128.0, 2, Tone.sky, .4),
    (.50, .24, 62.0, 3, Tone.butter, .2),
    (.93, .33, 96.0, 1, Tone.mint, -.5),
    (.06, .37, 90.0, 1, Tone.lilac, .7),
    (.10, .66, 110.0, 2, Tone.butter, 2.6),
    (.90, .63, 104.0, 0, Tone.apricot, 0.0),
    (.28, .85, 92.0, 1, Tone.mint, .2),
    (.62, .90, 116.0, 0, Tone.blush, 0.0),
    (.94, .88, 78.0, 3, Tone.sky, .3),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final (index, (x, y, extent, shape, tone, turn)) in _items.indexed) {
      final start = .06 + index * .055;
      final t = ((progress - start) / .34).clamp(0.0, 1.0);
      if (t == 0) continue;
      final scale = Curves.easeOutBack.transform(t);
      final half = extent / 2;
      final fill = Paint()..color = tone.field;
      final accent = Paint()..color = dark ? tone.deep : brand;
      canvas
        ..save()
        ..translate(size.width * x, size.height * y)
        ..rotate(turn + (1 - scale) * .8)
        ..scale(scale);
      switch (shape) {
        case 0: // plate
          canvas
            ..drawCircle(Offset.zero, half, fill)
            ..drawCircle(Offset.zero, half * .52, accent);
        case 1: // leaf
          canvas
            ..drawPath(
              Path()
                ..moveTo(-half, half)
                ..arcToPoint(
                  Offset(half, -half),
                  radius: Radius.circular(extent),
                )
                ..arcToPoint(
                  Offset(-half, half),
                  radius: Radius.circular(extent),
                ),
              fill,
            )
            ..drawLine(
              Offset(-half * .8, half * .8),
              Offset(half * .55, -half * .55),
              accent
                ..strokeWidth = 3
                ..strokeCap = StrokeCap.round,
            );
        case 2: // melon slice
          canvas
            ..drawArc(
              Rect.fromCircle(center: Offset.zero, radius: half),
              0,
              math.pi,
              true,
              accent,
            )
            ..drawArc(
              Rect.fromCircle(center: Offset.zero, radius: half * .82),
              0,
              math.pi,
              true,
              fill,
            );
        default: // peas
          for (final dx in [-.5, .5]) {
            for (final dy in [-.5, .5]) {
              canvas.drawCircle(Offset(half * dx, half * dy), half * .38, fill);
            }
          }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_MarketPainter old) =>
      old.progress != progress || old.dark != dark;
}
