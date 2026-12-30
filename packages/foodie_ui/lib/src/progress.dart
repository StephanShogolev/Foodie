import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'theme.dart';

/// One segment per delivery stage, filled up to the current one.
class StageBar extends StatelessWidget {
  const StageBar({
    required this.total,
    required this.reached,
    this.color = lime,
    super.key,
  });
  final int total, reached;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: reached.toDouble()),
      duration: Duration(milliseconds: reduceMotion(context) ? 0 : 700),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => Row(
        spacing: 5,
        children: [
          for (var index = 0; index < total; index++)
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 6,
                  child: ColoredBox(
                    color: color.withValues(alpha: .24),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: (value - index).clamp(0.0, 1.0),
                      child: ColoredBox(color: color),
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

/// One stop on the order timeline.
class StageRow extends StatelessWidget {
  const StageRow({
    required this.label,
    required this.active,
    required this.reached,
    this.first = false,
    this.last = false,
    this.failed = false,
    this.highlight = lime,
    super.key,
  });
  final String label;
  final bool active, reached, first, last, failed;

  /// Behind the current stage.
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    final done = reached && !active;
    final ink = failed
        ? danger
        : active || reached
        ? brand
        : muted;
    final line = reached || active ? brand : hairline;
    return Semantics(
      selected: active,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: failed
              ? rose
              : active
              ? highlight
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              SizedBox(
                width: 46,
                child: Column(
                  children: [
                    Expanded(child: _line(first ? null : line)),
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: failed
                            ? danger
                            : done || active
                            ? brand
                            : card,
                        border: Border.all(
                          width: 2,
                          color: failed
                              ? danger
                              : done || active
                              ? brand
                              : const Color(0xffb4bcae),
                        ),
                      ),
                      child: failed
                          ? const FoodIcon(
                              FoodIcons.close,
                              size: 14,
                              color: card,
                            )
                          : done
                          ? const FoodIcon(
                              FoodIcons.check,
                              size: 14,
                              color: card,
                            )
                          : active
                          ? SizedBox.square(
                              dimension: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: highlight,
                                ),
                              ),
                            )
                          : null,
                    ),
                    Expanded(child: _line(last ? null : done ? brand : hairline)),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 12, 12),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: ink,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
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

  Widget _line(Color? color) => color == null
      ? const SizedBox(width: 2)
      : SizedBox(
          width: 2,
          height: double.infinity,
          child: ColoredBox(color: color),
        );
}
