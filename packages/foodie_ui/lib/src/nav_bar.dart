import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'icons.dart';
import 'platform.dart';
import 'theme.dart';
import 'tone.dart';

/// How a tab's icon reacts when it is chosen.
enum TabMotion { hop, look, print, nod }

class FoodTab {
  const FoodTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.tone,
    required this.motion,
    this.badge = 0,
  });
  final String label;
  final FoodIcons icon, selectedIcon;
  final Tone tone;
  final TabMotion motion;
  final int badge;
}

/// The bottom bar, identical on iOS and Android. One awning scallop hangs
/// from its edge and slides to the chosen tab, taking on that tab's color.
class FoodNavBar extends StatelessWidget {
  const FoodNavBar({
    required this.tabs,
    required this.index,
    required this.onSelected,
    super.key,
  });
  final List<FoodTab> tabs;
  final int index;

  /// Also called for the current tab, so it can scroll back to the top.
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final duration = Duration(milliseconds: reduceMotion(context) ? 0 : 280);
    return Material(
      color: card,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: hairline)),
        ),
        child: SafeArea(
          top: false,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: AnimatedAlign(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        alignment: Alignment(
                          -1 + 2 * index / math.max(1, tabs.length - 1),
                          -1,
                        ),
                        child: FractionallySizedBox(
                          widthFactor: 1 / tabs.length,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: TweenAnimationBuilder<Color?>(
                              key: const ValueKey('tab marker'),
                              tween: ColorTween(end: tabs[index].tone.field),
                              duration: duration,
                              builder: (context, color, _) => CustomPaint(
                                size: const Size(68, 40),
                                painter: _ScallopPainter(color!),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (final (i, tab) in tabs.indexed)
                          Expanded(
                            child: _TabButton(
                              tab: tab,
                              selected: i == index,
                              position: 'tab ${i + 1} of ${tabs.length}',
                              onTap: () {
                                if (i != index) Haptics.select();
                                onSelected(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScallopPainter extends CustomPainter {
  const _ScallopPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width, 0)
      ..arcToPoint(
        Offset.zero,
        radius: Radius.elliptical(size.width / 2, size.height),
      )
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_ScallopPainter old) => old.color != color;
}

class _TabButton extends StatefulWidget {
  const _TabButton({
    required this.tab,
    required this.selected,
    required this.position,
    required this.onTap,
  });
  final FoodTab tab;
  final bool selected;
  final String position;
  final VoidCallback onTap;

  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton>
    with SingleTickerProviderStateMixin {
  late final react = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );
  bool focused = false;

  @override
  void didUpdateWidget(_TabButton old) {
    super.didUpdateWidget(old);
    if (widget.selected && !old.selected && !reduceMotion(context)) {
      react.forward(from: 0);
    } else if (!widget.selected && old.selected) {
      // Leaving halfway through settles at once.
      react.value = 1;
    }
  }

  @override
  void dispose() {
    react.dispose();
    super.dispose();
  }

  /// Every motion starts and ends on the resting icon.
  Widget _move(double t, Widget icon) {
    final fade = 1 - t;
    final wave = math.sin(t * math.pi * 3) * fade;
    return switch (widget.tab.motion) {
      TabMotion.hop => Transform.translate(
        offset: Offset(0, -7 * wave.abs()),
        child: icon,
      ),
      TabMotion.look => Transform.translate(
        offset: Offset(
          4 * math.sin(t * math.pi * 2) * fade,
          4 * (math.cos(t * math.pi * 2) - 1) * fade,
        ),
        child: icon,
      ),
      TabMotion.print => ClipRect(
        child: FractionalTranslation(
          translation: Offset(0, Curves.easeOutBack.transform(t) - 1),
          child: icon,
        ),
      ),
      TabMotion.nod => Transform.rotate(angle: .32 * wave, child: icon),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tab = widget.tab;
    final selected = widget.selected;
    final color = selected ? brand : muted;
    final news = tab.badge > 0 ? ', ${tab.badge} new' : '';
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${tab.label}$news, ${widget.position}',
      onTap: widget.onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        onFocusChange: (value) => setState(() => focused = value),
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: focused ? brand : Colors.transparent,
              width: 2,
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 7),
                Badge(
                  isLabelVisible: tab.badge > 0,
                  label: Text('${tab.badge}'),
                  backgroundColor: tomato,
                  offset: const Offset(9, -5),
                  textColor: card,
                  child: AnimatedBuilder(
                    animation: react,
                    child: FoodIcon(
                      selected ? tab.selectedIcon : tab.icon,
                      size: 24,
                      color: color,
                    ),
                    builder: (context, child) => _move(react.value, child!),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Pages behind a [FoodNavBar]. Each tab is built on its first visit and
/// keeps its scroll position. Android's back gesture returns to the first
/// tab before it leaves the app.
class TabShell extends StatefulWidget {
  const TabShell({
    required this.tabs,
    required this.builder,
    this.accessory,
    super.key,
  });
  final List<FoodTab> tabs;

  /// `visits` goes up every time the tab is opened, so pages can refresh.
  final Widget Function(BuildContext context, int index, int visits) builder;

  /// Docks above the bar, for example a cart button.
  final Widget? Function(int index)? accessory;

  @override
  State<TabShell> createState() => TabShellState();
}

class TabShellState extends State<TabShell> {
  int index = 0;
  late final visits = List.filled(widget.tabs.length, 0)..[0] = 1;
  late final scrolls = [for (final _ in widget.tabs) ScrollController()];

  @override
  void dispose() {
    for (final scroll in scrolls) {
      scroll.dispose();
    }
    super.dispose();
  }

  void select(int next) {
    if (next != index) {
      setState(() {
        index = next;
        visits[next]++;
      });
      return;
    }
    final scroll = scrolls[next];
    if (!scroll.hasClients) return;
    if (reduceMotion(context)) {
      scroll.jumpTo(0);
    } else {
      scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final accessory = typing ? null : widget.accessory?.call(index);
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) select(0);
      },
      child: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeBottom: true,
                child: IndexedStack(
                  index: index,
                  sizing: StackFit.expand,
                  children: [
                    for (var i = 0; i < widget.tabs.length; i++)
                      visits[i] == 0
                          ? const SizedBox.shrink()
                          : TickerMode(
                              enabled: i == index,
                              child: PrimaryScrollController(
                                controller: scrolls[i],
                                child: Builder(
                                  builder: (context) =>
                                      widget.builder(context, i, visits[i]),
                                ),
                              ),
                            ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: Duration(milliseconds: reduceMotion(context) ? 1 : 260),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: accessory == null
                  ? const SizedBox(width: double.infinity)
                  : Center(
                      heightFactor: 1,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 660),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                          child: SizedBox(
                            width: double.infinity,
                            child: accessory,
                          ),
                        ),
                      ),
                    ),
            ),
            if (!typing)
              FoodNavBar(
                tabs: widget.tabs,
                index: index,
                onSelected: select,
              ),
          ],
        ),
      ),
    );
  }
}
