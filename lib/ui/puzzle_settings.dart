import 'package:flutter/material.dart';

import '../data/app_model.dart';
import '../l10n/gen/app_localizations.dart';
import 'puzzle_names.dart';
import 'puzzle_view.dart';

/// Width from which the settings open as a dialog instead of a bottom sheet.
const double wideScreen = 600;

/// One switch per play helper of [view], following [model] live.
List<Widget> helperSwitches(
  AppLocalizations l10n,
  AppModel model,
  PuzzleView<Object?, Object?> view,
) => [
  for (final helper in view.helpers)
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(helper.title(l10n)),
      subtitle: Text(helper.description(l10n)),
      value: model.helperOn(view.kind, helper.id, defaultOn: helper.defaultOn),
      onChanged: (on) => model.setHelper(view.kind, helper.id, on),
    ),
];

/// The play helpers of [view] while playing. Completes when closed.
Future<void> showPuzzleSettings(
  BuildContext context,
  AppModel model,
  PuzzleView<Object?, Object?> view,
) {
  final l10n = AppLocalizations.of(context);
  final title = l10n.puzzleSettingsTitle(puzzleName(l10n, view.kind));
  Widget switches(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => Column(
      mainAxisSize: MainAxisSize.min,
      children: helperSwitches(l10n, model, view),
    ),
  );
  if (MediaQuery.sizeOf(context).width >= wideScreen) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: SizedBox(width: 400, child: switches(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.done),
          ),
        ],
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            switches(context),
          ],
        ),
      ),
    ),
  );
}
