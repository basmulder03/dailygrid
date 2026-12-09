import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_model.dart';
import 'data/progress_store.dart';
import 'ui/app.dart';
import 'ui/svg_icon.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SvgIcons.load(rootBundle);
  final prefs = await SharedPreferences.getInstance();
  runApp(DailygridApp(model: AppModel(ProgressStore(prefs))));
}
