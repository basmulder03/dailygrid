import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_model.dart';
import 'buttons.dart';
import 'home_screen.dart';
import 'puzzle_view.dart';
import 'puzzles.dart';

/// The light or dark theme of the app.
ThemeData dailygridTheme(Brightness brightness) => withButtonThemes(
  ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Colors.indigo,
      brightness: brightness,
    ),
  ),
);

class DailygridApp extends StatefulWidget {
  const DailygridApp({
    super.key,
    required this.model,
    this.puzzles = puzzleViews,
    this.pregenerate = true,
  });

  final AppModel model;
  final List<PuzzleView<Object?, Object?>> puzzles;

  /// The [puzzles] the user gets to see.
  List<PuzzleView<Object?, Object?>> get shown => [
    for (final view in puzzles)
      if (!view.kind.unscheduled) view,
  ];

  /// Whether to make the coming puzzles in the background.
  final bool pregenerate;

  @override
  State<DailygridApp> createState() => _DailygridAppState();
}

class _DailygridAppState extends State<DailygridApp>
    with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleRollover();
    if (widget.pregenerate) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.model.startPregeneration([
          for (final view in widget.shown) view.kind,
        ]);
      });
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      widget.model.pausePregeneration();
    }
    if (state != AppLifecycleState.resumed) return;
    widget.model.refreshDay();
    _scheduleRollover();
    if (widget.pregenerate) widget.model.resumePregeneration();
  }

  /// Fires at the next local midnight.
  void _scheduleRollover() {
    _midnight?.cancel();
    final now = widget.model.clock();
    final next = DateTime(now.year, now.month, now.day + 1);
    var wait = next.difference(now);
    if (wait < const Duration(seconds: 1)) wait = const Duration(seconds: 1);
    _midnight = Timer(wait, () {
      widget.model.refreshDay();
      _scheduleRollover();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.model,
    builder: (context, _) => MaterialApp(
      title: 'Dailygrid',
      theme: dailygridTheme(Brightness.light),
      darkTheme: dailygridTheme(Brightness.dark),
      themeMode: switch (widget.model.theme) {
        ThemeSetting.system => ThemeMode.system,
        ThemeSetting.light => ThemeMode.light,
        ThemeSetting.dark => ThemeMode.dark,
      },
      home: HomeScreen(model: widget.model, puzzles: widget.shown),
    ),
  );
}
