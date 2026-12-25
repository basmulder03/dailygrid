import 'package:flutter/material.dart';

import '../core/hint.dart';
import '../l10n/gen/app_localizations.dart';
import 'hint_text.dart';

/// The explanation of a hint, with the buttons that act on it. It fills the
/// space it is given and scrolls its text, so it never changes the layout
/// around it.
class HintPanel extends StatelessWidget {
  const HintPanel({
    super.key,
    required this.hint,
    required this.onFill,
    required this.onClose,
  });

  final HintExplanation hint;
  final VoidCallback onFill;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = hintWords(l10n, hint);
    final theme = Theme.of(context);
    final place = hint.kind == HintKind.place;
    return Material(
      color: theme.colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Semantics(
                container: true,
                liveRegion: true,
                label: words.spoken,
                excludeSemantics: true,
                child: Scrollbar(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          words.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          words.body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                if (place) ...[
                  Expanded(
                    child: FilledButton(
                      onPressed: onFill,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(l10n.hintFill),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: OutlinedButton(
                    onPressed: onClose,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(place ? l10n.hintClose : l10n.gotIt),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
