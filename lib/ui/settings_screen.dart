import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_version.dart';
import '../data/app_model.dart';
import '../l10n/gen/app_localizations.dart';
import 'puzzle_names.dart';
import 'puzzle_settings.dart';
import 'puzzle_view.dart';

const _linkChannel = MethodChannel('io.github.basmulder03.dailygrid/link');
const _website = 'https://basmulder03.github.io/dailygrid/';

/// Opens the website in the browser; where that cannot be done, copies its address.
Future<void> _openWebsite(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = AppLocalizations.of(context);
  if (defaultTargetPlatform == TargetPlatform.android) {
    try {
      await _linkChannel.invokeMethod<void>('open', _website);
      return;
    } on MissingPluginException {
      // Copied below.
    } on PlatformException {
      // Copied below.
    }
  }
  await Clipboard.setData(const ClipboardData(text: _website));
  messenger.showSnackBar(SnackBar(content: Text(l10n.linkCopied)));
}

/// A titled block of the settings screen.
class SettingsSection {
  const SettingsSection(this.title, this.build);

  final String Function(AppLocalizations l10n) title;
  final Widget Function(AppLocalizations l10n, AppModel model) build;
}

const List<SettingsSection> settingsSections = [
  SettingsSection(_themeTitle, _theme),
  SettingsSection(_aboutTitle, _about),
];

String _themeTitle(AppLocalizations l10n) => l10n.settingsTheme;

String _aboutTitle(AppLocalizations l10n) => l10n.settingsAbout;

Widget _theme(AppLocalizations l10n, AppModel model) =>
    SegmentedButton<ThemeSetting>(
      segments: [
        ButtonSegment(
          value: ThemeSetting.system,
          label: Text(l10n.themeSystem),
        ),
        ButtonSegment(value: ThemeSetting.light, label: Text(l10n.themeLight)),
        ButtonSegment(value: ThemeSetting.dark, label: Text(l10n.themeDark)),
      ],
      selected: {model.theme},
      onSelectionChanged: (chosen) => model.setTheme(chosen.single),
    );

Widget _about(AppLocalizations l10n, AppModel model) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(l10n.aboutDescription),
    Text(l10n.aboutVersion(appVersion)),
    Builder(
      builder: (context) => TextButton.icon(
        icon: const Icon(Icons.open_in_new),
        label: Text(l10n.websiteLink),
        onPressed: () => _openWebsite(context),
      ),
    ),
  ],
);

/// One switch per play helper, under the name of its puzzle. Puzzles without
/// helpers have no entry.
Widget _helpers(
  BuildContext context,
  AppModel model,
  List<PuzzleView<Object?, Object?>> puzzles,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    for (final view in puzzles)
      if (view.helpers.isNotEmpty) ...[
        Text(
          puzzleName(AppLocalizations.of(context), view.kind),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        ...helperSwitches(AppLocalizations.of(context), model, view),
      ],
  ],
);

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.model,
    this.puzzles = const [],
  });

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).settings)),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: model,
        builder: (context, _) => Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final section in settingsSections) ...[
                  Text(
                    section.title(AppLocalizations.of(context)),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  section.build(AppLocalizations.of(context), model),
                  const SizedBox(height: 24),
                ],
                if (puzzles.any((view) => view.helpers.isNotEmpty)) ...[
                  Text(
                    AppLocalizations.of(context).playHelpers,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  _helpers(context, model, puzzles),
                  const SizedBox(height: 24),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
