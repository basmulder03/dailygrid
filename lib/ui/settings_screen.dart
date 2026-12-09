import 'package:flutter/material.dart';

import '../core/app_version.dart';
import '../data/app_model.dart';
import 'puzzle_view.dart';

/// A titled block of the settings screen.
class SettingsSection {
  const SettingsSection(this.title, this.build);

  final String title;
  final Widget Function(AppModel model) build;
}

const List<SettingsSection> settingsSections = [
  SettingsSection('Theme', _theme),
  SettingsSection('About', _about),
];

Widget _theme(AppModel model) => SegmentedButton<ThemeSetting>(
  segments: const [
    ButtonSegment(value: ThemeSetting.system, label: Text('System')),
    ButtonSegment(value: ThemeSetting.light, label: Text('Light')),
    ButtonSegment(value: ThemeSetting.dark, label: Text('Dark')),
  ],
  selected: {model.theme},
  onSelectionChanged: (chosen) => model.setTheme(chosen.single),
);

Widget _about(AppModel model) => const Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text('Dailygrid: daily puzzles, generated on the device.'),
    Text('Version $appVersion'),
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
        Text(view.kind.title, style: Theme.of(context).textTheme.titleMedium),
        for (final helper in view.helpers)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(helper.title),
            subtitle: Text(helper.description),
            value: model.helperOn(
              view.kind,
              helper.id,
              defaultOn: helper.defaultOn,
            ),
            onChanged: (on) => model.setHelper(view.kind, helper.id, on),
          ),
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
    appBar: AppBar(title: const Text('Settings')),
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
                    section.title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  section.build(model),
                  const SizedBox(height: 24),
                ],
                if (puzzles.any((view) => view.helpers.isNotEmpty)) ...[
                  Text(
                    'Play helpers',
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
