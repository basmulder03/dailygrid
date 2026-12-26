import 'dart:async';

import 'package:flutter/material.dart';

import '../data/app_model.dart';
import '../data/infinite_loader.dart';
import '../data/infinite_store.dart';
import '../l10n/gen/app_localizations.dart';
import 'buttons.dart';
import 'home_screen.dart';
import 'puzzle_view.dart';
import 'puzzles.dart';

/// "Sunny paper": [ColorScheme.surface] is the page, the low surface containers
/// are the cards, and the highlight is [ColorScheme.primaryContainer].
const _sunnyPaper = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF8A4B00),
  onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFFFD466),
  onPrimaryContainer: Color(0xFF2B2118),
  secondary: Color(0xFF6B5A48),
  onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE8DCF6),
  onSecondaryContainer: Color(0xFF2B1F45),
  tertiary: Color(0xFF8E2F6B),
  onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFF9D5E9),
  onTertiaryContainer: Color(0xFF3D0B2C),
  error: Color(0xFFA3141C),
  onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFFFD3CF),
  onErrorContainer: Color(0xFF5C0008),
  surface: Color(0xFFFFF6E5),
  onSurface: Color(0xFF2B2118),
  onSurfaceVariant: Color(0xFF6B5A48),
  surfaceDim: Color(0xFFEBDFC8),
  surfaceBright: Color(0xFFFFF6E5),
  surfaceContainerLowest: Color(0xFFFFFFFF),
  surfaceContainerLow: Color(0xFFFFFFFF),
  surfaceContainer: Color(0xFFFCF0DA),
  surfaceContainerHigh: Color(0xFFF7E9D0),
  surfaceContainerHighest: Color(0xFFF2E2C4),
  outline: Color(0xFF857360),
  outlineVariant: Color(0xFFD8C7AB),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFF3F3226),
  onInverseSurface: Color(0xFFFFF6E5),
  inversePrimary: Color(0xFFFFD466),
  surfaceTint: Color(0xFF8A4B00),
);

/// "Warm dusk": as above, but the highlight is [ColorScheme.primary].
const _warmDusk = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFFF9F68),
  onPrimary: Color(0xFF2A2140),
  primaryContainer: Color(0xFF6E3B2C),
  onPrimaryContainer: Color(0xFFFFF4E8),
  secondary: Color(0xFFD9CBEA),
  onSecondary: Color(0xFF2A2140),
  secondaryContainer: Color(0xFF5D4B8A),
  onSecondaryContainer: Color(0xFFFFF4E8),
  tertiary: Color(0xFF8FDDB8),
  onTertiary: Color(0xFF10372A),
  tertiaryContainer: Color(0xFF245446),
  onTertiaryContainer: Color(0xFFD4F7E6),
  error: Color(0xFFFFA3B8),
  onError: Color(0xFF5C0020),
  errorContainer: Color(0xFF8A1C3A),
  onErrorContainer: Color(0xFFFFD9E0),
  surface: Color(0xFF2A2140),
  onSurface: Color(0xFFFFF4E8),
  onSurfaceVariant: Color(0xFFD9CBEA),
  surfaceDim: Color(0xFF2A2140),
  surfaceBright: Color(0xFF51446F),
  surfaceContainerLowest: Color(0xFF221A35),
  surfaceContainerLow: Color(0xFF3A2F57),
  surfaceContainer: Color(0xFF3A2F57),
  surfaceContainerHigh: Color(0xFF433764),
  surfaceContainerHighest: Color(0xFF4C3F6E),
  outline: Color(0xFFA698C0),
  outlineVariant: Color(0xFF5A4D7A),
  shadow: Color(0xFF000000),
  scrim: Color(0xFF000000),
  inverseSurface: Color(0xFFFFF4E8),
  onInverseSurface: Color(0xFF2A2140),
  inversePrimary: Color(0xFF8A4B00),
  surfaceTint: Color(0xFFFF9F68),
);

/// The light or dark theme of the app.
ThemeData dailygridTheme(Brightness brightness) => withButtonThemes(
  ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: brightness == Brightness.light ? _sunnyPaper : _warmDusk,
  ),
);

/// The languages the app ships. Not [AppLocalizations.supportedLocales], which
/// also has the pseudo-locale `en_XA`.
const shippedLocales = [Locale('en')];

class DailygridApp extends StatefulWidget {
  const DailygridApp({
    super.key,
    required this.model,
    this.puzzles = puzzleViews,
    this.pregenerate = true,
    this.locale,
    this.infiniteGenerate,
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

  /// Null follows the device; a test sets the pseudo-locale.
  final Locale? locale;

  /// How infinite puzzles are made; null makes them in an isolate.
  final InfiniteGenerate? infiniteGenerate;

  @override
  State<DailygridApp> createState() => _DailygridAppState();
}

class _DailygridAppState extends State<DailygridApp>
    with WidgetsBindingObserver {
  Timer? _midnight;

  /// Kept for the app's lifetime, so the puzzles made ahead survive a visit.
  late final InfiniteLoader _infinite = InfiniteLoader(
    InfiniteStore(widget.model.store.prefs),
    generate: widget.infiniteGenerate,
  );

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
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      locale: widget.locale,
      supportedLocales: widget.locale == null
          ? shippedLocales
          : [widget.locale!],
      theme: dailygridTheme(Brightness.light),
      darkTheme: dailygridTheme(Brightness.dark),
      themeMode: switch (widget.model.theme) {
        ThemeSetting.system => ThemeMode.system,
        ThemeSetting.light => ThemeMode.light,
        ThemeSetting.dark => ThemeMode.dark,
      },
      home: HomeScreen(
        model: widget.model,
        puzzles: widget.shown,
        infinite: _infinite,
      ),
    ),
  );
}
