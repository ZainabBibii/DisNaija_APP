import 'package:flutter/material.dart';

/// For full-bleed pages (photo at the top, no app bar): once the page has
/// scrolled past [threshold], a solid strip fades in behind the status bar so
/// the clock and icons never sit on top of text.
class StatusBarScrim extends StatefulWidget {
  const StatusBarScrim({super.key, required this.child, this.threshold = 240});

  final Widget child;
  final double threshold;

  @override
  State<StatusBarScrim> createState() => _StatusBarScrimState();
}

class _StatusBarScrimState extends State<StatusBarScrim> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
          final show = n.metrics.pixels > widget.threshold;
          if (show != _visible) setState(() => _visible = show);
        }
        return false;
      },
      child: Stack(
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _visible ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 4),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
