import 'package:flutter/material.dart';

/// Editing uses explicit viewport buttons, leaving all drag gestures to nodes.
class EditorScrollView extends StatefulWidget {
  final Widget child;
  final bool editing, runtimeScrollable;
  final Axis axis;
  const EditorScrollView({
    super.key,
    required this.child,
    required this.editing,
    this.runtimeScrollable = true,
    this.axis = Axis.vertical,
  });
  @override
  State<EditorScrollView> createState() => _EditorScrollViewState();
}

class _EditorScrollViewState extends State<EditorScrollView> {
  final scroll = ScrollController();
  bool canScroll = false;
  void metrics(ScrollMetrics m) {
    final next = m.maxScrollExtent > 0;
    if (next == canScroll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && next != canScroll) setState(() => canScroll = next);
    });
  }

  void step(double sign) {
    if (!scroll.hasClients) return;
    final p = scroll.position;
    scroll.animateTo(
      (p.pixels + sign * p.viewportDimension * 0.6).clamp(
        0.0,
        p.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final horizontal = widget.axis == Axis.horizontal;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) {
        if (n.depth == 0) metrics(n.metrics);
        return false;
      },
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.only(
              bottom: widget.editing && canScroll ? 48 : 0,
            ),
            child: SingleChildScrollView(
              controller: scroll,
              scrollDirection: widget.axis,
              physics: widget.editing || !widget.runtimeScrollable
                  ? const NeverScrollableScrollPhysics()
                  : null,
              child: widget.child,
            ),
          ),
          if (widget.editing && canScroll)
            Positioned(
              right: 4,
              bottom: 4,
              child: Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: horizontal ? '向左查看画布' : '向上查看画布',
                      onPressed: () => step(-1),
                      icon: Icon(
                        horizontal ? Icons.arrow_back : Icons.arrow_upward,
                      ),
                    ),
                    IconButton(
                      tooltip: horizontal ? '向右查看画布' : '向下查看画布',
                      onPressed: () => step(1),
                      icon: Icon(
                        horizontal ? Icons.arrow_forward : Icons.arrow_downward,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
