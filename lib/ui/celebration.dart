import 'package:flutter/material.dart';

/// Pops [child] in once, when first shown with [play]. It never takes pointers,
/// and stays still when the system asks for no animations.
class Celebration extends StatefulWidget {
  const Celebration({super.key, required this.play, required this.child});

  final bool play;
  final Widget child;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop;
  bool? _playing;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    // Decided once: a later change of settings never starts it.
    if (_playing == null) {
      _playing = widget.play && !still;
      if (_playing!) _pop.forward();
    } else if (still) {
      _playing = false;
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_playing!) return widget.child;
    return IgnorePointer(
      child: ScaleTransition(
        key: const ValueKey('celebration'),
        scale: Tween<double>(
          begin: 0.4,
          end: 1,
        ).chain(CurveTween(curve: Curves.elasticOut)).animate(_pop),
        child: widget.child,
      ),
    );
  }
}
