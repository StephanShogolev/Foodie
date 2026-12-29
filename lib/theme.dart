import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

const brand = Color(0xff203e1b);
const paper = Color(0xffeceae7);
const lime = Color(0xffd8da8e);
const muted = Color(0xff4f5c4a);
const rose = Color(0xffefd7cf);
const danger = Color(0xff632b21);
const _smallCircle = '16ecd2a6dff52103.svg';
const _largeCircle = '80eb9397077fd8bb.svg';

ThemeData foodieTheme() => ThemeData(
  fontFamily: 'Instrument Sans',
  scaffoldBackgroundColor: paper,
  colorScheme: ColorScheme.fromSeed(
    seedColor: brand,
    primary: brand,
    error: danger,
    surface: paper,
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(
      fontSize: 33,
      height: 1.15,
      fontWeight: FontWeight.w700,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      height: 1.18,
      fontWeight: FontWeight.w700,
    ),
    titleLarge: TextStyle(
      fontSize: 21,
      height: 1.25,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 1.25,
      fontWeight: FontWeight.w600,
    ),
    bodyMedium: TextStyle(fontSize: 16, height: 1.28),
    bodySmall: TextStyle(fontSize: 13, height: 1.28, color: muted),
  ).apply(bodyColor: brand, displayColor: brand),
  dividerTheme: const DividerThemeData(
    color: Color(0x30203e1b),
    space: 14,
    thickness: 1,
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: brand,
      foregroundColor: paper,
      minimumSize: const Size(44, 52),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
    ),
  ),
  inputDecorationTheme: const InputDecorationTheme(
    border: UnderlineInputBorder(),
  ),
);

class DesignIcon extends StatelessWidget {
  const DesignIcon(this.file, {super.key});
  final String file;
  @override
  Widget build(BuildContext context) => SvgPicture.asset('assets/design/$file');
}

class FoodFrame extends StatelessWidget {
  const FoodFrame({
    required this.children,
    this.footer,
    this.actions = const [],
    this.showBack = true,
    super.key,
  });
  final List<Widget> children;
  final Widget? footer;
  final List<Widget> actions;
  final bool showBack;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: LayoutBuilder(
      builder: (context, box) {
        final usableWidth = box.maxWidth.clamp(0, 620).toDouble();
        final scale = usableWidth / 402;
        final circles = <(double, double, bool)>[
          (267, 97, false),
          (-86, -81, false),
          (-75, 313, false),
          (44, 621, true),
          (213, 706, false),
        ];
        return Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              child: IgnorePointer(
                child: Center(
                  child: SizedBox(
                    width: usableWidth,
                    height: double.infinity,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        for (final (x, y, small) in circles)
                          Positioned(
                            left: x * scale,
                            top: y * scale,
                            child: SvgPicture.asset(
                              'assets/design/${small ? _smallCircle : _largeCircle}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 48,
                              child: showBack && Navigator.canPop(context)
                                  ? RoundAction(
                                      icon: const DesignIcon(
                                        '0a4e5dfe4c2d4db2.svg',
                                      ),
                                      label: 'Back',
                                      onTap: () => Navigator.maybePop(context),
                                    )
                                  : null,
                            ),
                            Expanded(
                              child: Text(
                                'Foodie',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 36,
                                  height: 1.22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (actions.isEmpty)
                              const SizedBox(width: 48)
                            else
                              ...actions,
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
                          children: [
                            for (final (i, child) in children.indexed) ...[
                              if (i > 0) const SizedBox(height: 12),
                              child,
                            ],
                          ],
                        ),
                      ),
                      if (footer != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 5, 24, 16),
                          child: SizedBox(
                            width: double.infinity,
                            child: footer,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class RoundAction extends StatelessWidget {
  const RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });
  final Widget icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: label,
    icon: icon,
    style: IconButton.styleFrom(
      backgroundColor: paper.withValues(alpha: .72),
      foregroundColor: brand,
    ),
  );
}

class Glass extends StatelessWidget {
  const Glass({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
    super.key,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      child: Material(
        color: paper.withValues(alpha: .79),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0x40ffffff)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    ),
  );
}

Widget title(BuildContext context, String label) =>
    Text(label, style: Theme.of(context).textTheme.headlineLarge);
Widget section(BuildContext context, String label) =>
    Text(label, style: Theme.of(context).textTheme.titleLarge);
Widget note(String label) => Text(label, style: const TextStyle(color: muted));
void alert(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
Widget failure(VoidCallback retry) => Glass(
  child: Column(
    children: [
      const Text('Foodie couldn’t load this right now.'),
      TextButton(onPressed: retry, child: const Text('Try again')),
    ],
  ),
);
Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<T>(builder: (_) => page));

class Pairs extends StatelessWidget {
  const Pairs(this.label, this.value, {super.key});
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label)),
      const SizedBox(width: 12),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
    ],
  );
}
