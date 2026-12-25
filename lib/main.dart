import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_model.dart';
import 'data/cast_names.dart';
import 'data/progress_store.dart';
import 'ui/app.dart';
import 'ui/svg_icon.dart';

/// Shows the Nunito licence on Flutter's licence page.
void registerFontLicence() {
  LicenseRegistry.addLicense(() async* {
    final text = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Nunito'], text);
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicence();
  await SvgIcons.load(rootBundle);
  final prefs = await SharedPreferences.getInstance();
  final castNames = await loadCastNames(prefs, Random());
  runApp(
    DailygridApp(model: AppModel(ProgressStore(prefs), castNames: castNames)),
  );
}
