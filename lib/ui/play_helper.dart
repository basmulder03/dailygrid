import '../l10n/gen/app_localizations.dart';

/// A play aid that a puzzle offers and the player can switch on or off in the
/// settings. A helper only shows or does what is already visible on the board:
/// it never reads the solution and never counts as a hint.
class PlayHelper {
  const PlayHelper(
    this.id,
    this.title,
    this.description, {
    this.defaultOn = true,
  });

  /// Stable, and unique among the helpers of one puzzle: it is part of the
  /// stored key.
  final String id;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) description;
  final bool defaultOn;
}
