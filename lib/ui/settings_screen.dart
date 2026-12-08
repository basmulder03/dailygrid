import 'package:flutter/material.dart';

import '../core/app_version.dart';
import '../data/app_model.dart';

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

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.model});

  final AppModel model;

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
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
