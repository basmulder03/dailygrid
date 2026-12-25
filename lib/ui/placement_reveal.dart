import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';

/// The stars and the "You beat N of M" line. When first shown with [play], the
/// stars appear and the count runs up, unless the system asks for no
/// animations. A screen reader gets the final values from the start.
class PlacementReveal extends StatefulWidget {
  const PlacementReveal({
    super.key,
    required this.play,
    required this.stars,
    required this.beaten,
    required this.of,
  });

  final bool play;
  final int stars;
  final int beaten;
  final int of;

  @override
  State<PlacementReveal> createState() => _PlacementRevealState();
}

class _PlacementRevealState extends State<PlacementReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _reveal = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    // Decided once: a later change of settings never starts it.
    if (!_started && widget.play && !still) {
      _reveal.forward();
    } else if (!_started || still) {
      _reveal.value = 1;
    }
    _started = true;
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.primary;
    final placement = l10n.youBeat(widget.beaten, widget.of);
    return Semantics(
      container: true,
      liveRegion: true,
      label: l10n.placementSummary(l10n.starsLabel(widget.stars, 3), placement),
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _reveal,
          builder: (context, _) => Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < 3; i++)
                    Stack(
                      children: [
                        Icon(Icons.star_border, size: 40, color: color),
                        // Earned stars pop in one after the other.
                        if (i < widget.stars)
                          Transform.scale(
                            key: ValueKey('star-$i'),
                            scale: Interval(
                              i * 0.25,
                              i * 0.25 + 0.5,
                              curve: Curves.easeOutBack,
                            ).transform(_reveal.value),
                            child: Icon(Icons.star, size: 40, color: color),
                          ),
                      ],
                    ),
                ],
              ),
              Stack(
                alignment: Alignment.topCenter,
                children: [
                  // Holds the final size, so nothing below moves.
                  Visibility.maintain(
                    visible: _reveal.isCompleted,
                    child: Text(placement, textAlign: TextAlign.center),
                  ),
                  if (!_reveal.isCompleted)
                    Text(
                      l10n.youBeat(
                        (widget.beaten * _reveal.value).floor(),
                        widget.of,
                      ),
                      textAlign: TextAlign.center,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
