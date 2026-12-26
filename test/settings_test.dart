import 'dart:io';

import 'package:dailygrid/core/app_version.dart';
import 'package:dailygrid/data/app_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  group('website link', () {
    const channel = MethodChannel('io.github.basmulder03.dailygrid/link');
    const url = 'https://basmulder03.github.io/dailygrid/';
    const copiedMessage = 'Link copied to the clipboard';

    /// Taps the link, with [error] thrown by the channel, and gives what was
    /// sent to the channel and what was put on the clipboard.
    Future<(List<Object?>, List<Object?>)> follow(
      WidgetTester tester, {
      Exception? error,
    }) async {
      final opened = <Object?>[];
      final copied = <Object?>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'open');
        opened.add(call.arguments);
        if (error != null) throw error;
        return null;
      });
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text']);
        }
        return null;
      });
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });
      await pumpPhone(tester);
      await tapAndSettle(tester, find.byTooltip('Settings'));
      await tapAndSettle(tester, find.text('Dailygrid website'));
      return (opened, copied);
    }

    testWidgets('opens through the channel', (tester) async {
      final (opened, copied) = await follow(tester);
      expect(opened, [url]);
      expect(copied, isEmpty);
      expect(find.text(copiedMessage), findsNothing);
    });

    for (final error in [
      MissingPluginException(),
      PlatformException(code: 'no_browser'),
    ]) {
      testWidgets('copies on ${error.runtimeType}', (tester) async {
        final (_, copied) = await follow(tester, error: error);
        expect(copied, [url]);
        expect(find.text(copiedMessage), findsOneWidget);
      });
    }

    testWidgets('copies without asking the channel off Android', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final (opened, copied) = await follow(tester);
        expect(opened, isEmpty);
        expect(copied, [url]);
        expect(find.text(copiedMessage), findsOneWidget);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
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
