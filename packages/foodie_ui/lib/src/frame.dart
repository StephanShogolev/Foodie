import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSliverRefreshControl;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'platform.dart';
import 'shapes.dart';
import 'theme.dart';
import 'tone.dart';
import 'widgets.dart';

/// A page under the awning.
///
/// The header is a hybrid, the same idea on both systems: a large title
/// scrolls with the content, and once it has gone under the awning a compact
/// copy fades into the bar. iOS centers it next to a chevron; Android aligns
/// it to the start, next to an arrow.
class AppFrame extends StatefulWidget {
  const AppFrame({
    required this.children,
    this.kitchen = false,
    this.tone,
    this.actions = const [],
    this.below,
    this.compactBelow,
    this.footer,
    this.onRefresh,
    super.key,
  });
  final List<Widget> children;
  final bool kitchen;

  /// Defaults to lime, or forest in the kitchen.
  final Tone? tone;
  final List<Widget> actions;

  /// A row inside the awning that folds away as the page scrolls.
  final Widget? below;

  /// Takes over from the wordmark once [below] has folded away.
  final String? compactBelow;
  final Widget? footer;
  final RefreshCallback? onRefresh;

  static const bar = 60.0;
  static const belowHeight = 68.0;
  static const _maxWidth = 620.0;

  @override
  State<AppFrame> createState() => _AppFrameState();
}

class _AppFrameState extends State<AppFrame> {
  final offset = ValueNotifier(0.0);

  /// The label of the large title, once it is out of sight.
  final compact = ValueNotifier<String?>(null);
  _TitleAnchorState? anchor;
  bool placing = false;

  @override
  void dispose() {
    offset.dispose();
    compact.dispose();
    super.dispose();
  }

  bool scrolled(ScrollNotification notification) =>
      moved(notification.depth, notification.metrics);

  /// Shorter content can pull the page back up without any scrolling.
  bool resized(ScrollMetricsNotification notification) =>
      moved(notification.depth, notification.metrics);

  bool moved(int depth, ScrollMetrics metrics) {
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    offset.value = metrics.pixels;
    if (!placing) {
      // The notification comes before layout, so the title is measured once
      // it has actually moved.
      placing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        placing = false;
        if (mounted) compact.value = _compactLabel();
      });
      WidgetsBinding.instance.ensureVisualUpdate();
    }
    return false;
  }

  String? _compactLabel() {
    final box = anchor?.context.findRenderObject();
    final frame = context.findRenderObject();
    if (box is RenderBox && box.hasSize && frame is RenderBox) {
      final bottom = box
          .localToGlobal(Offset(0, box.size.height), ancestor: frame)
          .dy;
      if (bottom < MediaQuery.paddingOf(context).top + AppFrame.bar) {
        return anchor!.widget.label;
      }
    }
    return widget.below != null && offset.value >= AppFrame.belowHeight
        ? widget.compactBelow
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final apple = isApple(context);
    final tone = widget.tone ?? (widget.kitchen ? Tone.forest : Tone.lime);
    final padding = MediaQuery.paddingOf(context);
    final expanded = widget.below == null ? 0.0 : AppFrame.belowHeight;
    final inset = padding.top + AppFrame.bar + expanded + Awning.drop;
    final refresh = widget.onRefresh;

    Widget scroll = NotificationListener<ScrollNotification>(
      onNotification: scrolled,
      child: NotificationListener<ScrollMetricsNotification>(
        onNotification: resized,
        child: CustomScrollView(
          primary: true,
          // The default behavior already bounces on iOS and stretches on
          // Android. This only keeps short pages pullable.
          physics: refresh == null ? null : const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPersistentHeader(pinned: true, delegate: _Inset(inset)),
            if (apple && refresh != null)
              CupertinoSliverRefreshControl(onRefresh: refresh),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                20,
                22,
                20,
                24 + (widget.footer == null ? padding.bottom : 0),
              ),
              sliver: SliverToBoxAdapter(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppFrame._maxWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 14,
                      children: widget.children,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (!apple && refresh != null) {
      scroll = RefreshIndicator(
        onRefresh: refresh,
        edgeOffset: inset,
        color: brand,
        backgroundColor: card,
        child: scroll,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: tone.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: _TitleScope(
          state: this,
          child: Stack(
            children: [
              Positioned.fill(
                child: Column(
                  children: [
                    Expanded(child: scroll),
                    if (widget.footer case final footer?)
                      _Footer(child: footer),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Awning(
                  tone: tone,
                  child: SafeArea(
                    bottom: false,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: Center(
                        heightFactor: 1,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: AppFrame._maxWidth + 40,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  height: AppFrame.bar,
                                  child: _toolbar(context, tone, apple),
                                ),
                                if (widget.below case final below?)
                                  _Folding(offset: offset, child: below),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbar(BuildContext context, Tone tone, bool apple) {
    final back = Navigator.canPop(context);
    final actions = widget.actions;
    final before = back ? 52.0 : 0.0;
    final after = actions.length * 50.0;
    return Stack(
      alignment: Alignment.center,
      children: [
        // Shrinks before it can run into the buttons.
        Padding(
          padding: apple
              ? EdgeInsets.symmetric(horizontal: math.max(before, after))
              : EdgeInsets.only(left: before + 4, right: after),
          child: Align(
            alignment: apple ? Alignment.center : Alignment.centerLeft,
            child: ValueListenableBuilder(
              valueListenable: compact,
              builder: (context, label, _) => _BarTitle(
                label: label,
                kitchen: widget.kitchen,
                tone: tone,
                apple: apple,
              ),
            ),
          ),
        ),
        if (back)
          Align(
            alignment: Alignment.centerLeft,
            child: RoundAction(
              icon: apple ? FoodIcons.backIos : FoodIcons.backAndroid,
              label: 'Back',
              onTap: () => Navigator.maybePop(context),
            ),
          ),
        if (actions.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: actions,
            ),
          ),
      ],
    );
  }
}

/// Swaps the wordmark for the compact title. The copy barely moves: the large
/// title has already done the traveling.
class _BarTitle extends StatelessWidget {
  const _BarTitle({
    required this.label,
    required this.kitchen,
    required this.tone,
    required this.apple,
  });
  final String? label;
  final bool kitchen, apple;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return AnimatedSwitcher(
      duration: Duration(milliseconds: still ? 0 : 160),
      layoutBuilder: (current, previous) => Stack(
        alignment: apple ? Alignment.center : Alignment.centerLeft,
        children: [...previous, ?current],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: Offset(0, still ? 0 : .25),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: label == null
          ? FittedBox(
              key: const ValueKey('wordmark'),
              fit: BoxFit.scaleDown,
              child: Wordmark(kitchen: kitchen, color: tone.ink),
            )
          // The large title is still in the reading order.
          : ExcludeSemantics(
              key: ValueKey(label),
              child: Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tone.ink,
                  fontSize: 19,
                  height: 1.2,
                  letterSpacing: -.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
    );
  }
}

/// Folds [child] away in step with the scroll position.
class _Folding extends StatelessWidget {
  const _Folding({required this.offset, required this.child});
  final ValueNotifier<double> offset;
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: offset,
    child: Align(alignment: Alignment.topCenter, child: child),
    builder: (context, value, child) {
      final height = (AppFrame.belowHeight - value).clamp(
        0.0,
        AppFrame.belowHeight,
      );
      final shown = height / AppFrame.belowHeight;
      return IgnorePointer(
        ignoring: shown < .6,
        child: ExcludeFocus(
          excluding: shown < .6,
          child: SizedBox(
            height: height,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.bottomCenter,
                minHeight: AppFrame.belowHeight,
                maxHeight: AppFrame.belowHeight,
                child: Opacity(
                  opacity: ((shown - .35) / .65).clamp(0.0, 1.0),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Keeps the content clear of the awning, and hands the overscroll on to the
/// iOS refresh control.
class _Inset extends SliverPersistentHeaderDelegate {
  const _Inset(this.height);
  final double height;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      const IgnorePointer(child: SizedBox.expand());
  @override
  bool shouldRebuild(_Inset old) => old.height != height;
}

class _TitleScope extends InheritedWidget {
  const _TitleScope({required this.state, required super.child});
  final _AppFrameState state;

  @override
  bool updateShouldNotify(_TitleScope old) => old.state != state;
}

/// Marks the large title that the bar takes over from.
class TitleAnchor extends StatefulWidget {
  const TitleAnchor({required this.label, required this.child, super.key});
  final String label;
  final Widget child;

  @override
  State<TitleAnchor> createState() => _TitleAnchorState();
}

class _TitleAnchorState extends State<TitleAnchor> {
  _AppFrameState? frame;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    frame = context.dependOnInheritedWidgetOfExactType<_TitleScope>()?.state;
    // The first title on the page leads.
    final current = frame?.anchor;
    if (current == null || !current.mounted) frame?.anchor = this;
  }

  @override
  void dispose() {
    if (frame?.anchor == this) frame?.anchor = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Footer extends StatelessWidget {
  const _Footer({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: paper,
      border: Border(top: BorderSide(color: hairline)),
    ),
    child: SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 660),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: SizedBox(width: double.infinity, child: child),
          ),
        ),
      ),
    ),
  );
}

class Wordmark extends StatelessWidget {
  const Wordmark({
    this.kitchen = false,
    this.size = 28,
    this.color,
    this.stacked = false,
    super.key,
  });
  final bool kitchen, stacked;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      text: 'Foodie',
      children: [
        if (kitchen)
          TextSpan(
            text: stacked ? '\nKitchen' : ' Kitchen',
            style: const TextStyle(
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w400,
            ),
          ),
      ],
    ),
    maxLines: stacked ? 2 : 1,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontFamily: foodieFont,
      color: color ?? (kitchen ? card : brand),
      fontSize: size,
      height: 1.05,
      letterSpacing: -size * .025,
      fontWeight: FontWeight.w700,
    ),
  );
}
