import '../l10n/gen/app_localizations.dart';

/// The spoken label of a cell or other part of a board: [parts], as a list.
String spokenList(AppLocalizations l10n, List<String> parts) =>
    parts.reduce(l10n.listPair);
