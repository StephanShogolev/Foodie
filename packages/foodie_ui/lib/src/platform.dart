import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Colors, type, buttons, cards, empty states and the tab bar are the same
/// everywhere. What follows is the part people expect from their own phone.
bool isApple(BuildContext context) => switch (Theme.of(context).platform) {
  TargetPlatform.iOS || TargetPlatform.macOS => true,
  _ => false,
};

/// Haptics mark a changed value or an outcome, never plain navigation.
abstract final class Haptics {
  static void select() => HapticFeedback.selectionClick();
  static void success() => HapticFeedback.successNotification();
  static void warning() => HapticFeedback.warningNotification();
  static void error() => HapticFeedback.errorNotification();
}

class Choice<T> {
  const Choice(this.label, this.value, {this.destructive = false, this.icon});
  final String label;
  final T value;
  final bool destructive;

  /// Shown on Android; iOS action sheets are text only.
  final Widget? icon;
}

/// Dialogs keep the system typeface and shape, tinted with the brand color.
Widget _system(BuildContext context, WidgetBuilder builder) {
  final theme = Theme.of(context);
  return Theme(
    data: ThemeData(
      platform: theme.platform,
      colorScheme: theme.colorScheme.copyWith(surface: card),
    ),
    child: Builder(builder: builder),
  );
}

/// The platform's own alert. Resolves to null when it is dismissed.
Future<T?> showFoodAlert<T>(
  BuildContext context, {
  required String title,
  String? message,
  required List<Choice<T>> choices,
}) {
  if (isApple(context)) {
    return showCupertinoDialog<T>(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          for (final choice in choices)
            CupertinoDialogAction(
              isDefaultAction: choice == choices.last && !choice.destructive,
              isDestructiveAction: choice.destructive,
              onPressed: () => Navigator.pop(context, choice.value),
              child: Text(choice.label),
            ),
        ],
      ),
    );
  }
  return showDialog<T>(
    context: context,
    builder: (context) => _system(
      context,
      (context) => AlertDialog(
        title: Text(title),
        content: message == null ? null : Text(message),
        actions: [
          for (final choice in choices)
            TextButton(
              onPressed: () => Navigator.pop(context, choice.value),
              style: choice.destructive
                  ? TextButton.styleFrom(foregroundColor: tomato)
                  : null,
              child: Text(choice.label),
            ),
        ],
      ),
    ),
  );
}

/// An action sheet on iOS, a modal bottom sheet on Android.
Future<T?> showFoodActions<T>(
  BuildContext context, {
  required String title,
  String? message,
  required List<Choice<T>> choices,
  String cancelLabel = 'Cancel',
}) {
  if (isApple(context)) {
    return showCupertinoModalPopup<T>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(title),
        message: message == null ? null : Text(message),
        actions: [
          for (final choice in choices)
            CupertinoActionSheetAction(
              isDestructiveAction: choice.destructive,
              onPressed: () => Navigator.pop(context, choice.value),
              child: Text(choice.label),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(context),
          child: Text(cancelLabel),
        ),
      ),
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: card,
    builder: (context) => _system(
      context,
      (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              ListTile(
                title: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                subtitle: message == null ? null : Text(message),
              ),
              for (final choice in choices)
                ListTile(
                  leading: choice.icon,
                  textColor: choice.destructive ? tomato : null,
                  iconColor: choice.destructive ? tomato : null,
                  title: Text(choice.label),
                  onTap: () => Navigator.pop(context, choice.value),
                ),
              ListTile(
                title: Text(cancelLabel),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Asks for one line of text in the platform's own alert.
Future<String?> showFoodPrompt(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  int maxLength = 100,
}) {
  Widget build(BuildContext context) => _Prompt(
    title: title,
    label: label,
    initial: initial,
    maxLength: maxLength,
  );
  return isApple(context)
      ? showCupertinoDialog<String>(context: context, builder: build)
      : showDialog<String>(
          context: context,
          builder: (context) => _system(context, build),
        );
}

class _Prompt extends StatefulWidget {
  const _Prompt({
    required this.title,
    required this.label,
    required this.initial,
    required this.maxLength,
  });
  final String title, label, initial;
  final int maxLength;

  @override
  State<_Prompt> createState() => _PromptState();
}

class _PromptState extends State<_Prompt> {
  late final input = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void cancel() => Navigator.pop(context);
  void save() => Navigator.pop(context, input.text.trim());

  @override
  Widget build(BuildContext context) => isApple(context)
      ? CupertinoAlertDialog(
          title: Text(widget.title),
          content: Padding(
            padding: const EdgeInsets.only(top: 14),
            child: CupertinoTextField(
              controller: input,
              autofocus: true,
              maxLength: widget.maxLength,
              placeholder: widget.label,
              textCapitalization: TextCapitalization.words,
              onSubmitted: (_) => save(),
            ),
          ),
          actions: [
            CupertinoDialogAction(
              onPressed: cancel,
              child: const Text('Cancel'),
            ),
            CupertinoDialogAction(
              isDefaultAction: true,
              onPressed: save,
              child: const Text('Save'),
            ),
          ],
        )
      : AlertDialog(
          title: Text(widget.title),
          content: TextField(
            controller: input,
            autofocus: true,
            maxLength: widget.maxLength,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: widget.label),
            onSubmitted: (_) => save(),
          ),
          actions: [
            TextButton(onPressed: cancel, child: const Text('Cancel')),
            TextButton(onPressed: save, child: const Text('Save')),
          ],
        );
}

/// Picks a time with the iOS wheel or the Android clock dial.
Future<DateTime?> showFoodTimePicker(
  BuildContext context, {
  required String title,
  required DateTime initial,
}) async {
  if (!isApple(context)) {
    final picked = await showTimePicker(
      context: context,
      helpText: title,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => _system(context, (_) => child!),
    );
    return picked == null
        ? null
        : DateTime(
            initial.year,
            initial.month,
            initial.day,
            picked.hour,
            picked.minute,
          );
  }
  var picked = initial;
  final use24 = MediaQuery.alwaysUse24HourFormatOf(context);
  return showCupertinoModalPopup<DateTime>(
    context: context,
    builder: (context) => ColoredBox(
      color: CupertinoColors.systemBackground.resolveFrom(context),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CupertinoButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: CupertinoTheme.of(
                      context,
                    ).textTheme.navTitleTextStyle,
                  ),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.pop(context, picked),
                  child: const Text('Done'),
                ),
              ],
            ),
            SizedBox(
              height: 216,
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.time,
                use24hFormat: use24,
                initialDateTime: initial,
                onDateTimeChanged: (value) => picked = value,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A short message: an alert on iOS, a snackbar on Android.
void showFoodMessage(BuildContext context, String message) {
  if (isApple(context)) {
    showFoodAlert<void>(
      context,
      title: message,
      choices: const [Choice('OK', null)],
    );
  } else {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
