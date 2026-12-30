import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'frame.dart';
import 'icons.dart';
import 'platform.dart';
import 'shapes.dart';
import 'theme.dart';
import 'tone.dart';

/// Dips slightly while pressed, then springs back.
class Pressable extends StatefulWidget {
  const Pressable({
    required this.child,
    required this.onTap,
    this.color = card,
    this.radius = 22,
    this.border,
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final double radius;
  final Color? border;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: pressed && !reduceMotion(context) ? .975 : 1,
    duration: Duration(milliseconds: pressed ? 90 : 260),
    curve: pressed ? Curves.easeOut : Curves.easeOutBack,
    child: Material(
      color: widget.color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.radius),
        side: widget.border == null
            ? BorderSide.none
            : BorderSide(color: widget.border!, width: 2),
      ),
      child: Semantics(
        button: widget.onTap != null,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => pressed = value),
          child: widget.child,
        ),
      ),
    ),
  );
}

/// The solid surface content sits on.
class Panel extends StatelessWidget {
  const Panel({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color = card,
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    if (onTap != null) {
      return Pressable(onTap: onTap, color: color, child: content);
    }
    return Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(22),
      child: content,
    );
  }
}

/// A bill with a scalloped tear-off edge that echoes the awning.
class Receipt extends StatelessWidget {
  const Receipt({required this.children, super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: const ScallopClipper(),
    child: Material(
      color: card,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class RoundAction extends StatelessWidget {
  const RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = brand,
    this.background = card,
    super.key,
  });
  final FoodIcons icon;
  final String label;
  final VoidCallback? onTap;
  final Color color, background;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: label,
    style: IconButton.styleFrom(
      backgroundColor: background,
      foregroundColor: color,
      disabledBackgroundColor: background,
      minimumSize: const Size.square(44),
      padding: EdgeInsets.zero,
    ),
    icon: AnimatedSwitcher(
      duration: Duration(milliseconds: reduceMotion(context) ? 0 : 240),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      child: FoodIcon(icon, key: ValueKey(icon), color: color),
    ),
  );
}

/// A small status label.
class Tag extends StatelessWidget {
  const Tag(
    this.label, {
    this.icon,
    this.color = lime,
    this.ink = brand,
    super.key,
  });
  final String label;
  final FoodIcons? icon;
  final Color color, ink;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          if (icon case final icon?) FoodIcon(icon, size: 16, color: ink),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: ink,
                fontSize: 14,
                height: 1.25,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One selectable pill.
class Pill extends StatelessWidget {
  const Pill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.background = card,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color background;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: AnimatedContainer(
      duration: Duration(milliseconds: reduceMotion(context) ? 0 : 220),
      curve: Curves.easeOutCubic,
      decoration: ShapeDecoration(
        color: selected ? brand : background,
        shape: const StadiumBorder(),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () {
            Haptics.select();
            onTap();
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected ? card : brand,
                    fontSize: 15,
                    height: 1.25,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A row of pills that scrolls sideways when it runs out of room.
class PillTabs<T> extends StatelessWidget {
  const PillTabs({
    required this.values,
    required this.selected,
    required this.label,
    required this.onSelected,
    super.key,
  });
  final Iterable<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      spacing: 8,
      children: [
        for (final value in values)
          Pill(
            label: label(value),
            selected: value == selected,
            onTap: () => onSelected(value),
          ),
      ],
    ),
  );
}

/// Minus, count and plus in one pill. The count rolls in the direction of the
/// change.
class QuantityStepper extends StatefulWidget {
  const QuantityStepper({
    required this.value,
    required this.onChange,
    this.min = 0,
    this.max = 20,
    this.decreaseLabel = 'Decrease',
    this.increaseLabel = 'Increase',
    this.removesAtMinimum = false,
    this.background = paper,
    super.key,
  });
  final int value, min, max;
  final ValueChanged<int> onChange;
  final String decreaseLabel, increaseLabel;

  /// Shows a bin instead of a minus on the last item.
  final bool removesAtMinimum;
  final Color background;

  @override
  State<QuantityStepper> createState() => _QuantityStepperState();
}

class _QuantityStepperState extends State<QuantityStepper> {
  bool rising = true;

  @override
  void didUpdateWidget(QuantityStepper old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) rising = widget.value > old.value;
  }

  Widget _button(FoodIcons icon, String label, VoidCallback? onTap) =>
      IconButton(
        tooltip: label,
        onPressed: onTap == null
            ? null
            : () {
                Haptics.select();
                onTap();
              },
        style: IconButton.styleFrom(
          foregroundColor: brand,
          disabledForegroundColor: brand.withValues(alpha: .3),
          minimumSize: const Size.square(44),
          padding: EdgeInsets.zero,
        ),
        icon: FoodIcon(icon, size: 20),
      );

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: widget.background,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _button(
            widget.removesAtMinimum && value == 1
                ? FoodIcons.trash
                : FoodIcons.minus,
            widget.decreaseLabel,
            value > widget.min ? () => widget.onChange(value - 1) : null,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 24),
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: Duration(
                  milliseconds: reduceMotion(context) ? 0 : 220,
                ),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  final entering = child.key == ValueKey(value);
                  final from = rising == entering ? .8 : -.8;
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: Offset(0, from),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: Text(
                  '$value',
                  key: ValueKey(value),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
          _button(
            FoodIcons.plus,
            widget.increaseLabel,
            value < widget.max ? () => widget.onChange(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

/// A tappable line inside a [Panel].
class LineTile extends StatelessWidget {
  const LineTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.ink = brand,
    super.key,
  });
  final FoodIcons icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color ink;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            FoodIcon(icon, color: ink),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                  if (subtitle case final subtitle?)
                    Text(
                      subtitle,
                      style: const TextStyle(color: muted, fontSize: 14),
                    ),
                ],
              ),
            ),
            if (trailing case final trailing?)
              Padding(padding: const EdgeInsets.only(left: 8), child: trailing)
            else if (onTap != null)
              const FoodIcon(
                FoodIcons.chevronRight,
                size: 20,
                color: muted,
              ),
          ],
        ),
      ),
    ),
  );
}

/// A short inline message: an error, a confirmation or a warning.
class Notice extends StatelessWidget {
  const Notice(this.message, {this.problem = false, super.key});
  final String message;
  final bool problem;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: TweenAnimationBuilder<double>(
      // A new message replays the nudge.
      key: ValueKey(message),
      tween: Tween(begin: problem && !reduceMotion(context) ? 1 : 0, end: 0),
      duration: const Duration(milliseconds: 420),
      builder: (context, value, child) => Transform.translate(
        // Two decaying swings.
        offset: Offset(8 * value * _swing(value), 0),
        child: child,
      ),
      child: Panel(
        color: problem ? rose : lime,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            FoodIcon(
              problem ? FoodIcons.alert : FoodIcons.check,
              color: problem ? danger : brand,
            ),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: problem ? danger : brand,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  static double _swing(double value) {
    final phase = (value * 4) % 2;
    return phase < 1 ? 1 - 2 * phase : 2 * phase - 3;
  }
}

/// Nothing here yet, or nothing could be loaded.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.message,
    this.seed = 'empty',
    this.action,
    this.onAction,
    super.key,
  });
  final String message, seed;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Panel(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 104, child: PlatePattern(seed: seed)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            spacing: 14,
            children: [
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              if (action case final action?)
                OutlinedButton(onPressed: onAction, child: Text(action)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Placeholder rows that breathe while content loads.
class SkeletonList extends StatefulWidget {
  const SkeletonList({this.count = 3, this.height = 112, super.key});
  final int count;
  final double height;

  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList>
    with SingleTickerProviderStateMixin {
  late final breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      breath.stop();
    } else if (!breath.isAnimating) {
      breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    breath.dispose();
    super.dispose();
  }

  Widget _bar(double width, double height) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: paper,
      borderRadius: BorderRadius.circular(8),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: FadeTransition(
      opacity: Tween<double>(begin: 1, end: .5).animate(breath),
      child: Column(
        spacing: 14,
        children: [
          for (var index = 0; index < widget.count; index++)
            Container(
              height: widget.height,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: math.min(widget.height - 24, 88),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: paper,
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [_bar(130, 18), _bar(84, 14)],
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

/// A label and a value on one line.
class Pairs extends StatelessWidget {
  const Pairs(this.label, this.value, {this.strong = false, super.key});
  final String label, value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final size = strong ? 20.0 : 16.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: size,
              color: strong ? brand : muted,
              fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: size,
            fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Page title. Announced as a heading by screen readers.
class PageTitle extends StatelessWidget {
  const PageTitle(this.label, {this.note, super.key});
  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      TitleAnchor(
        label: label,
        child: Semantics(
          header: true,
          child: Text(label, style: Theme.of(context).textTheme.headlineLarge),
        ),
      ),
      if (note case final note?)
        Text(note, style: const TextStyle(color: muted)),
    ],
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key});
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(label, style: Theme.of(context).textTheme.titleLarge),
  );
}

/// A colored tile that picks one kind of thing, such as a cuisine.
class ToneTile extends StatelessWidget {
  const ToneTile({
    required this.label,
    required this.tone,
    required this.selected,
    required this.onTap,
    super.key,
  });
  final String label;
  final Tone tone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    child: Pressable(
      onTap: () {
        Haptics.select();
        onTap();
      },
      color: tone.field,
      radius: 20,
      border: selected ? brand : null,
      child: SizedBox(
        width: 128,
        child: Stack(
          children: [
            // A plate peeking in from the corner.
            Positioned(
              right: -20,
              top: -20,
              child: AnimatedScale(
                scale: selected ? 1.25 : 1,
                duration: Duration(milliseconds: reduceMotion(context) ? 0 : 260),
                curve: Curves.easeOutBack,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: tone.field,
                    border: Border.all(
                      color: selected ? brand : tone.deep,
                      width: 15,
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 44, 14, 12),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
