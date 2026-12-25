import 'package:dailygrid/l10n/gen/app_localizations.dart';
import 'package:dailygrid/ui/buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Brightness b, double scale) async {
  final theme = withButtonThemes(
    ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        brightness: b,
      ),
    ),
  );
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(scale)),
        child: Scaffold(
          body: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  FilledButton(onPressed: () {}, child: const Text('Filled')),
                  FilledButton(onPressed: null, child: const Text('Off')),
                  OutlinedButton.icon(
                    onPressed: () {},
                    icon: const Icon(Icons.lightbulb_outline),
                    label: const Text('Hint'),
                  ),
                  TextButton(onPressed: () {}, child: const Text('Text')),
                  IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 1, label: Text('System')),
                      ButtonSegment(value: 2, label: Text('Light')),
                      ButtonSegment(value: 3, label: Text('Dark')),
                    ],
                    selected: const {1},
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

void main() {
  for (final b in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('buttons: ${b.name}, text x$scale', (tester) async {
        await _pump(tester, b, scale);
        expect(tester.takeException(), isNull);
        for (final type in [
          FilledButton,
          OutlinedButton,
          TextButton,
          IconButton,
        ]) {
          // Segments are TextButtons too, with their own inner corners.
          final buttons = find.descendant(
            of: find.byType(Column),
            matching: find.byType(type),
          );
          for (final e in buttons.evaluate()) {
            if (find
                .ancestor(
                  of: find.byWidget(e.widget),
                  matching: find.byType(SegmentedButton<int>),
                )
                .evaluate()
                .isNotEmpty) {
              continue;
            }
            final size = tester.getSize(find.byWidget(e.widget));
            expect(size.height, greaterThanOrEqualTo(buttonMinSize));
            expect(size.width, greaterThanOrEqualTo(buttonMinSize));
            final material = tester.widget<Material>(
              find
                  .descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(Material),
                  )
                  .first,
            );
            final shape = material.shape! as RoundedRectangleBorder;
            final radius = (shape.borderRadius as BorderRadius).topLeft.x;
            expect(radius, inInclusiveRange(8, 10));
            expect(radius, lessThan(size.height / 2));
          }
        }
        final seg = tester.getSize(find.byType(SegmentedButton<int>));
        expect(seg.height, greaterThanOrEqualTo(buttonMinSize));
      });
    }
  }
}
