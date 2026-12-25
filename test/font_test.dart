import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/main.dart' show registerFontLicence;
import 'package:dailygrid/ui/app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('button labels resolve to Nunito', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: dailygridTheme(Brightness.light),
        home: Scaffold(
          body: Column(
            children: [
              FilledButton(onPressed: () {}, child: const Text('Filled')),
              OutlinedButton(onPressed: () {}, child: const Text('Outlined')),
              TextButton(onPressed: () {}, child: const Text('Text')),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('Segment')),
                ],
                selected: const {1},
                onSelectionChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );
    for (final label in ['Filled', 'Outlined', 'Text', 'Segment']) {
      final finder = find.text(label);
      expect(finder, findsOneWidget);
      final style = DefaultTextStyle.of(tester.element(finder)).style;
      expect(style.fontFamily, 'Nunito', reason: label);
    }
  });

  test('the theme sets Nunito in both brightnesses', () {
    for (final brightness in Brightness.values) {
      final theme = dailygridTheme(brightness);
      expect(theme.textTheme.bodyMedium?.fontFamily, 'Nunito');
      expect(theme.textTheme.titleLarge?.fontFamily, 'Nunito');
    }
  });

  test('the Nunito licence is registered', () async {
    registerFontLicence();
    final entries = await LicenseRegistry.licenses.toList();
    final nunito = entries.where((e) => e.packages.contains('Nunito'));
    expect(nunito, hasLength(1));
    final text = nunito.single.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('SIL OPEN FONT LICENSE Version 1.1'));
  });
}
