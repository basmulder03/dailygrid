import 'dart:io';

import 'package:dailygrid/core/app_version.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pump.dart';

ThemeMode? themeMode(WidgetTester tester) =>
    tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode;

void main() {
  test('the shown version is the one in pubspec.yaml', () {
    final version = RegExp(
      r'^version: (\S+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);
    expect(appVersion, version);
  });

  testWidgets('the theme choice applies and is kept', (tester) async {
    final model = await pumpPhone(tester, width: 320);
    expect(themeMode(tester), ThemeMode.system);
    await tapAndSettle(tester, find.byTooltip('Settings'));
    expect(find.text('Version $appVersion'), findsOneWidget);

    for (final (label, mode) in [
      ('Dark', ThemeMode.dark),
      ('Light', ThemeMode.light),
      ('System', ThemeMode.system),
      ('Dark', ThemeMode.dark),
    ]) {
      await tapAndSettle(tester, find.text(label));
      expect(themeMode(tester), mode);
    }
    expect(
      Theme.of(tester.element(find.text('About'))).brightness,
      Brightness.dark,
    );

    // A new start reads it back.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('setting|theme'), 'dark');
    expect(AppModel(model.store).theme, ThemeSetting.dark);
  });

  testWidgets('a stored choice is used from the start', (tester) async {
    await pumpPhone(tester, prefs: {'setting|theme': 'light'});
    expect(themeMode(tester), ThemeMode.light);
  });

  testWidgets('an unknown stored choice follows the system', (tester) async {
    await pumpPhone(tester, prefs: {'setting|theme': 'sepia'});
    expect(themeMode(tester), ThemeMode.system);
  });
}
