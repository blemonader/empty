import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import '../core/app_model.dart';
import '../core/app_controller.dart';
import 'editor_scroll_view.dart';

Color appColor(String value, [Color fallback = Colors.white]) {
  final raw = value.replaceFirst('#', '');
  final parsed = int.tryParse(raw, radix: 16);
  return parsed == null
      ? fallback
      : Color(raw.length <= 6 ? parsed | 0xff000000 : parsed);
}

/// Delays user click actions until the reserved five-tap sequence is resolved.
/// Native text editing/scrolling remain immediate; the Listener never claims drags.
class EventSurface extends StatefulWidget {
  final Widget child;
  final VoidCallback onFive;
  final VoidCallback? onTap, onDoubleTap, onLongPress;
  final bool reserved;
  final ValueChanged<String>? onDiagnostic;
  const EventSurface({
    super.key,
    required this.child,
    required this.onFive,
    this.onTap,
    this.onDoubleTap,
    this.onLongPress,
    this.reserved = true,
    this.onDiagnostic,
  });
  @override
  State<EventSurface> createState() => _EventSurfaceState();
}

class _EventSurfaceState extends State<EventSurface> {
  static final Map<int, Object> _owners = {};
  Timer? timer, longTimer;
  int count = 0;
  Offset? start;
  int? pointer;
  bool long = false;
  void cancel() {
    if (pointer != null && identical(_owners[pointer], this)) {
      _owners.remove(pointer);
    }
    timer?.cancel();
    longTimer?.cancel();
    count = 0;
    start = null;
    pointer = null;
  }

  @override
  void dispose() {
    cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant EventSurface old) {
    super.didUpdateWidget(old);
    if (old.reserved != widget.reserved) cancel();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (e) {
      if (_owners.containsKey(e.pointer)) return;
      if (pointer != null) {
        widget.onDiagnostic?.call('多指输入，取消点击');
        cancel();
        return;
      }
      start = e.position;
      pointer = e.pointer;
      _owners[e.pointer] = this;
      long = false;
      longTimer = Timer(const Duration(milliseconds: 600), () {
        if (start != null && widget.onLongPress != null) {
          long = true;
          count = 0;
          timer?.cancel();
          widget.onLongPress!();
        }
      });
    },
    onPointerMove: (e) {
      if (pointer == e.pointer &&
          start != null &&
          (e.position - start!).distance > 12) {
        widget.onDiagnostic?.call('位移超过 12，取消点击');
        cancel();
      }
    },
    onPointerCancel: (_) => cancel(),
    onPointerUp: (e) {
      if (pointer != e.pointer || start == null) return;
      longTimer?.cancel();
      _owners.remove(e.pointer);
      start = null;
      pointer = null;
      if (long) return;
      timer?.cancel();
      count++;
      widget.onDiagnostic?.call('点击计数 $count');
      if (widget.reserved && count == 5) {
        count = 0;
        widget.onFive();
        return;
      }
      timer = Timer(Duration(milliseconds: widget.reserved ? 900 : 300), () {
        final taps = count;
        count = 0;
        if (!mounted) return;
        if (taps >= 2 && widget.onDoubleTap != null) {
          widget.onDoubleTap!();
        } else {
          widget.onTap?.call();
        }
      });
    },
    child: widget.child,
  );
}

class AppCanvas extends StatelessWidget {
  final AppController controller;
  final void Function(AppNode) onProperties;
  const AppCanvas({
    super.key,
    required this.controller,
    required this.onProperties,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final page = controller.page;
      controller.viewportWidth = constraints.maxWidth;
      final height = page.scrollable
          ? math.max(page.canvasHeight, constraints.maxHeight)
          : constraints.maxHeight;
      return ColoredBox(
        color: appColor(page.background),
        child: EditorScrollView(
          key: PageStorageKey('canvas-${page.id}'),
          editing: controller.editing,
          runtimeScrollable: page.scrollable,
          child: SizedBox(
            width: constraints.maxWidth,
            height: page.layout == 'free' ? height : null,
            child: NodeLayout(
              nodes: page.nodes,
              layout: page.layout,
              controller: controller,
              onProperties: onProperties,
              available: Size(constraints.maxWidth, height),
            ),
          ),
        ),
      );
    },
  );
}

class NodeLayout extends StatelessWidget {
  final List<AppNode> nodes;
  final String layout;
  final AppController controller;
  final void Function(AppNode) onProperties;
  final Size available;
  const NodeLayout({
    super.key,
    required this.nodes,
    required this.layout,
    required this.controller,
    required this.onProperties,
    required this.available,
  });
  @override
  Widget build(BuildContext context) {
    Widget node(AppNode n, {bool free = false, double? width}) => NodeView(
      key: ValueKey(n.id),
      node: n,
      controller: controller,
      onProperties: onProperties,
      available: Size(
        layout == 'column'
            ? math.max(40, available.width - 24)
            : available.width,
        available.height,
      ),
      free: free,
      flowAxis: layout == 'row' ? Axis.horizontal : Axis.vertical,
      flowWidth: width,
    );
    if (layout == 'free') {
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          if (controller.editing)
            const Positioned.fill(
              child: IgnorePointer(child: CustomPaint(painter: LayoutGrid())),
            ),
          ...nodes.map((n) => node(n, free: true)),
        ],
      );
    }
    if (layout == 'row') {
      return EditorScrollView(
        editing: controller.editing,
        axis: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in nodes) ...[
              node(n, width: n.width),
              const SizedBox(width: 16),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final n in nodes) ...[
            node(
              n,
              width: n.props['stretch'] == false
                  ? math.min(n.width, math.max(40, available.width - 24))
                  : math.max(40, available.width - 24),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class NodeView extends StatefulWidget {
  final AppNode node;
  final AppController controller;
  final void Function(AppNode) onProperties;
  final Size available;
  final bool free;
  final Axis flowAxis;
  final double? flowWidth;
  const NodeView({
    super.key,
    required this.node,
    required this.controller,
    required this.onProperties,
    required this.available,
    this.free = false,
    this.flowAxis = Axis.vertical,
    this.flowWidth,
  });
  @override
  State<NodeView> createState() => _NodeViewState();
}

class _NodeViewState extends State<NodeView>
    with SingleTickerProviderStateMixin {
  late final AnimationController animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );
  AppNode? drag;
  Offset? origin;
  Offset? snapX, snapY;
  int run = -1;
  bool wasEditing = false;
  @override
  void didUpdateWidget(covariant NodeView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (jsonEncode(oldWidget.node.props) != jsonEncode(widget.node.props)) {
      run = -1;
    }
  }

  Timer? editTimer;
  int editTaps = 0;
  void editTap() {
    editTimer?.cancel();
    editTaps++;
    if (editTaps == 5) {
      editTaps = 0;
      c.finish();
      return;
    }
    c.select(n.id);
    editTimer = Timer(const Duration(milliseconds: 900), () => editTaps = 0);
  }

  AppController get c => widget.controller;
  AppNode get n => drag ?? widget.node;
  bool get selected => c.editing && c.selectedId == n.id;
  @override
  void dispose() {
    editTimer?.cancel();
    animation.dispose();
    super.dispose();
  }

  void play() {
    final config = object(n.props['animation'] ?? {});
    animation.duration = Duration(
      milliseconds: number(config['duration'], 500).clamp(100, 10000).toInt(),
    );
    animation.stop();
    animation.reset();
    if (config['repeat'] == true) {
      animation.repeat(reverse: true);
    } else {
      animation.forward();
    }
  }

  void execute(String event, {Map<String, dynamic>? item}) {
    c.execute(
      n.events[event] ?? [],
      item: item,
      collection: n.type == 'list' ? n.prop('collection') : null,
    );
    if (n.prop('animationTrigger') == event) play();
  }

  Rect? startRect;
  bool resizeLeft = false,
      resizeRight = false,
      resizeTop = false,
      resizeBottom = false;
  Offset flowDelta = Offset.zero;
  double get renderedWidth => (widget.flowWidth ?? n.width)
      .clamp(40.0, math.max(40.0, widget.available.width))
      .toDouble();
  double get renderedHeight => widget.free
      ? n.height.clamp(48.0, math.max(48.0, widget.available.height)).toDouble()
      : n.height;
  Rect get rect => Rect.fromLTWH(
    widget.free
        ? n.x.clamp(0.0, math.max(0.0, widget.available.width - renderedWidth))
        : 0,
    widget.free
        ? n.y.clamp(
            0.0,
            math.max(0.0, widget.available.height - renderedHeight),
          )
        : 0,
    renderedWidth,
    renderedHeight,
  );
  bool get resizing => resizeLeft || resizeRight || resizeTop || resizeBottom;

  void begin(DragStartDetails d) {
    if (n.locked || !selected) return;
    editTimer?.cancel();
    editTaps = 0;
    final r = rect;
    final horizontalBand = math.min(20.0, r.width / 3);
    final verticalBand = math.min(20.0, r.height / 3);
    resizeLeft = d.localPosition.dx <= horizontalBand;
    resizeRight = d.localPosition.dx >= r.width - horizontalBand;
    resizeTop = d.localPosition.dy <= verticalBand;
    resizeBottom = d.localPosition.dy >= r.height - verticalBand;
    startRect = r;
    origin = d.globalPosition;
    flowDelta = Offset.zero;
    drag = widget.node.copy();
    drag!.width = r.width;
    drag!.height = r.height;
    if (widget.free) {
      drag!.x = r.left;
      drag!.y = r.top;
    }
  }

  void update(DragUpdateDetails d) {
    if (drag == null || origin == null || startRect == null) return;
    final delta = d.globalPosition - origin!;
    final r = startRect!;
    final maxW = math.max(40.0, widget.available.width);
    final maxH = math.max(48.0, widget.available.height);
    setState(() {
      if (resizing) {
        if (widget.free) {
          final left = resizeLeft
              ? (r.left + delta.dx).clamp(0.0, r.right - 40)
              : r.left;
          final right = resizeRight
              ? (r.right + delta.dx).clamp(r.left + 40, maxW)
              : r.right;
          final top = resizeTop
              ? (r.top + delta.dy).clamp(0.0, r.bottom - 48)
              : r.top;
          final bottom = resizeBottom
              ? (r.bottom + delta.dy).clamp(r.top + 48, maxH)
              : r.bottom;
          drag!.x = left;
          drag!.y = top;
          drag!.width = right - left;
          drag!.height = bottom - top;
        } else {
          drag!.width =
              (r.width +
                      (resizeRight
                          ? delta.dx
                          : resizeLeft
                          ? -delta.dx
                          : 0))
                  .clamp(40.0, maxW)
                  .toDouble();
          drag!.height =
              (r.height +
                      (resizeBottom
                          ? delta.dy
                          : resizeTop
                          ? -delta.dy
                          : 0))
                  .clamp(48.0, 10000.0)
                  .toDouble();
          if (resizeLeft || resizeRight) drag!.props['stretch'] = false;
        }
      } else if (widget.free) {
        final limitX = math.max(0.0, maxW - r.width),
            limitY = math.max(0.0, maxH - r.height);
        var x = (r.left + delta.dx).clamp(0.0, limitX);
        var y = (r.top + delta.dy).clamp(0.0, limitY);
        snapX = null;
        snapY = null;
        if ((x - (x / 8).round() * 8).abs() < 3) {
          x = ((x / 8).round() * 8.0).clamp(0.0, limitX);
          snapX = Offset(x, 0);
        }
        if ((y - (y / 8).round() * 8).abs() < 3) {
          y = ((y / 8).round() * 8.0).clamp(0.0, limitY);
          snapY = Offset(0, y);
        }
        drag!.x = x;
        drag!.y = y;
      } else {
        flowDelta = widget.flowAxis == Axis.vertical
            ? Offset(0, delta.dy)
            : Offset(delta.dx, 0);
      }
    });
  }

  int flowTarget(Offset delta) {
    final siblings = c.siblings(n.id);
    final vertical = widget.flowAxis == Axis.vertical;
    double cursor = 0;
    final centers = <double>[];
    for (final sibling in siblings) {
      final size = vertical
          ? sibling.height
          : sibling.width.clamp(40.0, math.max(40.0, widget.available.width));
      centers.add(cursor + size / 2);
      cursor += size + (vertical ? 12 : 16);
    }
    final index = siblings.indexWhere((s) => s.id == n.id);
    final target = centers[index] + (vertical ? delta.dy : delta.dx);
    var best = index;
    for (var i = 0; i < centers.length; i++) {
      if ((centers[i] - target).abs() < (centers[best] - target).abs()) {
        best = i;
      }
    }
    return best;
  }

  void cancelDrag() {
    setState(() {
      drag = null;
      origin = null;
      startRect = null;
      flowDelta = Offset.zero;
      snapX = null;
      snapY = null;
    });
  }

  void commit() {
    final changed = drag;
    final reorder = changed != null && !widget.free && !resizing;
    final target = reorder ? flowTarget(flowDelta) : 0;
    final index = changed == null
        ? 0
        : c.siblings(changed.id).indexWhere((s) => s.id == changed.id);
    cancelDrag();
    if (changed == null) return;
    if (reorder) {
      if (target == index) return;
      c.change((app) {
        final siblings = c.siblings(changed.id);
        final original = siblings.removeAt(index);
        siblings.insert(target, original);
      });
    } else {
      c.replaceNode(changed);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (wasEditing != c.editing) {
      wasEditing = c.editing;
      run = -1;
    }
    final newRun = c.animationRuns[n.id] ?? 0;
    if (newRun != run) {
      run = newRun;
      if (n.prop('animationType').isNotEmpty &&
          (newRun > 0 || n.prop('animationTrigger', 'appear') == 'appear')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !c.editing) play();
        });
      }
    }
    if (c.editing && animation.isAnimating) animation.stop();
    final width = renderedWidth;
    final height = renderedHeight;
    Widget content = _content(width);
    if (c.editing) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          if (n.type == 'container')
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: editTap,
              child: content,
            )
          else
            IgnorePointer(child: content),
          if (selected || n.type != 'container')
            Positioned.fill(
              child: Listener(
                onPointerCancel: (_) => cancelDrag(),
                child: GestureDetector(
                  key: ValueKey('edit-surface-${n.id}'),
                  behavior: HitTestBehavior.opaque,
                  dragStartBehavior: DragStartBehavior.down,
                  onTap: editTap,
                  onPanStart: selected && !n.locked ? begin : null,
                  onPanUpdate: selected && !n.locked ? update : null,
                  onPanEnd: selected && !n.locked ? (_) => commit() : null,
                  onPanCancel: selected && !n.locked ? cancelDrag : null,
                ),
              ),
            ),
          if (selected)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: SelectionFrame(locked: n.locked)),
              ),
            ),
          if (selected && !n.locked) ...[
            const Positioned.fill(
              child: IgnorePointer(
                child: Center(
                  child: Icon(
                    Icons.drag_indicator,
                    size: 20,
                    color: Colors.blueGrey,
                  ),
                ),
              ),
            ),
            const Positioned(
              right: 2,
              bottom: 2,
              width: 20,
              height: 20,
              child: IgnorePointer(
                child: Icon(Icons.open_in_full, size: 16, color: Colors.blue),
              ),
            ),
          ],
          if (snapX != null || snapY != null)
            const Positioned(
              left: 24,
              bottom: 22,
              child: IgnorePointer(
                child: Text(
                  '对齐网格',
                  style: TextStyle(color: Colors.blue, fontSize: 10),
                ),
              ),
            ),
        ],
      );
      content = SizedBox(width: width, height: height, child: content);
      if (!widget.free) {
        content = Transform.translate(offset: flowDelta, child: content);
      }
    } else {
      content = EventSurface(
        reserved: !c.preview,
        onFive: () => c.select(n.id),
        onDiagnostic: (message) => c.logGesture('${n.text}: $message'),
        onTap:
            n.events.containsKey('tap') || n.prop('animationTrigger') == 'tap'
            ? () => execute('tap')
            : null,
        onDoubleTap:
            n.events.containsKey('doubleTap') ||
                n.prop('animationTrigger') == 'doubleTap'
            ? () => execute('doubleTap')
            : null,
        onLongPress: n.events.containsKey('longPress')
            ? () => execute('longPress')
            : null,
        child: SizedBox(width: width, height: height, child: content),
      );
      final config = object(n.props['animation'] ?? {});
      content = AnimatedBuilder(
        animation: animation,
        child: content,
        builder: (context, child) {
          final curve = n.prop('curve') == 'linear'
              ? Curves.linear
              : n.prop('curve') == 'bounce'
              ? Curves.bounceOut
              : Curves.easeInOut;
          final t = curve.transform(animation.value);
          final from = number(config['from'], 0), to = number(config['to'], 1);
          final value = from + (to - from) * t;
          if (n.prop('animationType').isEmpty) return child!;
          return switch (n.prop('animationType')) {
            'fade' => Opacity(
              opacity: value.clamp(0, 1).toDouble(),
              child: IgnorePointer(ignoring: value <= 0.01, child: child),
            ),
            'scale' => Transform.scale(scale: value, child: child),
            'rotate' => Transform.rotate(
              angle: value * math.pi / 180,
              child: child,
            ),
            'moveX' => Transform.translate(
              offset: Offset(value, 0),
              child: child,
            ),
            'moveY' => Transform.translate(
              offset: Offset(0, value),
              child: child,
            ),
            _ => child!,
          };
        },
      );
    }
    if (widget.free) {
      return Positioned(
        left: n.x
            .clamp(0, math.max(0, widget.available.width - width))
            .toDouble(),
        top: n.y
            .clamp(0, math.max(0, widget.available.height - height))
            .toDouble(),
        child: content,
      );
    }
    return content;
  }

  Widget _content(double width) {
    final color = appColor(n.prop('color', '#FFFFFF'));
    final style = TextStyle(
      fontSize: n.numeric('fontSize', 16).clamp(8, 72).toDouble(),
      color: appColor(n.prop('textColor', '#202820')),
    );
    final text = '${c.resolve(n.text)}';
    Widget child;
    switch (n.type) {
      case 'input':
      case 'multiline':
        child = BoundInput(
          key: ValueKey('${n.id}-${c.formRevision}'),
          controller: c,
          node: n,
          onChange: () => execute('change'),
        );
        break;
      case 'button':
        child = Semantics(
          button: true,
          label: text,
          onTap: () => execute('tap'),
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(n.numeric('radius', 10)),
            ),
            child: Center(
              child: Text(text, style: style, textAlign: TextAlign.center),
            ),
          ),
        );
        break;
      case 'list':
        final source = n.prop('source').isEmpty
            ? null
            : c.resolve(n.prop('source'));
        final rows = source is List
            ? source.map((r) => object(r)).toList()
            : c.query(
                n.prop('collection'),
                field: n.prop('filterField'),
                equals: '${c.resolve(n.prop('filterValue'))}',
              );
        child = rows.isEmpty
            ? Center(child: Text(text, style: style))
            : ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, i) {
                  final row = rows[i];
                  return EventSurface(
                    key: ValueKey(row['id']),
                    reserved: !c.preview,
                    onFive: () => c.select(n.id),
                    onDiagnostic: (message) => c.logGesture('列表项: $message'),
                    onTap: () => execute('itemTap', item: row),
                    onDoubleTap: n.events.containsKey('itemDoubleTap')
                        ? () => execute('itemDoubleTap', item: row)
                        : null,
                    child: ListTile(
                      title: Text(
                        '${c.resolve(n.prop('title', '{{item.title}}'), item: row)}',
                        style: style,
                      ),
                      subtitle: Text(
                        '${c.resolve(n.prop('subtitle', '{{item.body}}'), item: row)}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  );
                },
              );
        break;
      case 'container':
        child = NodeLayout(
          nodes: n.children,
          layout: n.prop('layout', 'column'),
          controller: c,
          onProperties: widget.onProperties,
          available: Size(width, n.height),
        );
        if (n.prop('layout', 'column') == 'column') {
          child = EditorScrollView(editing: c.editing, child: child);
        }
        break;
      default:
        child = SingleChildScrollView(
          child: Text(
            text,
            style: style,
            textAlign: n.prop('align') == 'center'
                ? TextAlign.center
                : TextAlign.start,
          ),
        );
    }
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(n.numeric('radius', 0)),
      ),
      clipBehavior: Clip.hardEdge,
      padding: n.type == 'container'
          ? EdgeInsets.zero
          : const EdgeInsets.all(8),
      child: child,
    );
  }
}

class BoundInput extends StatefulWidget {
  final AppController controller;
  final AppNode node;
  final VoidCallback onChange;
  const BoundInput({
    super.key,
    required this.controller,
    required this.node,
    required this.onChange,
  });
  @override
  State<BoundInput> createState() => _BoundInputState();
}

class _BoundInputState extends State<BoundInput> {
  late final text = TextEditingController(
    text: widget.controller.input(widget.node.prop('field', widget.node.id)),
  );
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: text,
    key: ValueKey('input-${widget.node.prop('field', widget.node.id)}'),
    expands: widget.node.type == 'multiline',
    minLines: widget.node.type == 'multiline' ? null : 1,
    maxLines: widget.node.type == 'multiline' ? null : 1,
    textAlignVertical: TextAlignVertical.top,
    decoration: InputDecoration(
      labelText: widget.node.text,
      border: const OutlineInputBorder(),
      alignLabelWithHint: true,
    ),
    onChanged: (value) {
      widget.controller.updateInput(
        widget.node.prop('field', widget.node.id),
        value,
      );
      widget.onChange();
    },
  );
}

class LayoutGrid extends CustomPainter {
  const LayoutGrid();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x182196F3)
      ..strokeWidth = 0.5;
    for (double x = 0; x < size.width; x += 8) {
      paint.strokeWidth = x % 40 == 0 ? 1 : 0.4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += 8) {
      paint.strokeWidth = y % 40 == 0 ? 1 : 0.4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant LayoutGrid oldDelegate) => false;
}

class SelectionFrame extends CustomPainter {
  final bool locked;
  const SelectionFrame({required this.locked});
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = locked ? Colors.grey : Colors.blue
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRect(Offset.zero & size, paint);
    if (locked) return;
    paint.style = PaintingStyle.fill;
    for (final point in [
      const Offset(4, 4),
      Offset(size.width / 2, 4),
      Offset(size.width - 4, 4),
      Offset(4, size.height / 2),
      Offset(size.width - 4, size.height / 2),
      Offset(4, size.height - 4),
      Offset(size.width / 2, size.height - 4),
      Offset(size.width - 4, size.height - 4),
    ]) {
      canvas.drawRect(
        Rect.fromCenter(center: point, width: 7, height: 7),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant SelectionFrame oldDelegate) =>
      locked != oldDelegate.locked;
}
