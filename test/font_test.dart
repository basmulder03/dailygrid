import 'package:dailygrid/main.dart' show registerFontLicence;
import 'package:dailygrid/ui/app.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
