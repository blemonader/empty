import 'dart:math';
import 'package:flutter/material.dart';
import '../models/component_model.dart';

// 拖拽模式枚举：none 无操作，move 移动组件，resizeLeft/Right/Top/Bottom 拉伸边缘，resizeTopLeft 等拉伸四角
enum _DragMode {
  none,
  move,
  resizeLeft,
  resizeRight,
  resizeTop,
  resizeBottom,
  resizeTopLeft,
  resizeTopRight,
  resizeBottomLeft,
  resizeBottomRight,
}

class DraggableResizableWidget extends StatefulWidget {
  final CompModel model;
  final int index;
  final Function(int, CompModel) onUpdate;
  final Function(int) onDelete;
  final Function(int, CompModel) onOpenEdit; // 双指缩放时触发：打开组件编辑页面

  const DraggableResizableWidget({
    super.key,
    required this.model,
    required this.index,
    required this.onUpdate,
    required this.onDelete,
    required this.onOpenEdit,
  });

  @override
  State<DraggableResizableWidget> createState() =>
      _DraggableResizableWidgetState();
}

class _DraggableResizableWidgetState extends State<DraggableResizableWidget> {
  _DragMode _dragMode = _DragMode.none; // 当前拖拽模式
  Offset _startOffset = Offset.zero; // 拖拽开始时的全局触摸坐标
  double _startWidth = 0; // 拖拽开始时的组件实际宽度
  double _startHeight = 0; // 拖拽开始时的组件高度
  double _startLeft = 0; // 拖拽开始时的组件 left 位置
  double _startTop = 0; // 拖拽开始时的组件 top 位置

  int _tapCount = 0; // 连续点击计数
  DateTime? _lastTapTime; // 上一次点击时间

  // 触摸感应区宽度（手指放在边缘/角多少像素内可触发拉伸）
  static const double _touchEdgeSize = 30;
  // 视觉边框宽度（显示为细条，可独立于感应区宽度）
  static const double _visualBorderWidth = 2;

  // 组件最小宽度和高度限制
  static const double _minWidth = 80;
  static const double _minHeight = 40;

  // 将 Hex 颜色字符串转换为 Color 对象（例如 "#FF0000" → Colors.red）
  Color _hexToColor(String hex) {
    return Color(int.parse(hex.substring(1), radix: 16) + 0xFF000000);
  }

  /// 处理单击事件：连续点击5次切换编辑模式
  /// - 1秒内连续点击5次 → 进入/退出编辑模式
  /// - 超过1秒未点击 → 重置计数
  void _handleTap() {
    final now = DateTime.now();
    if (_lastTapTime != null &&
        now.difference(_lastTapTime!).inMilliseconds > 1000) {
      _tapCount = 0;
    }
    _tapCount++;
    _lastTapTime = now;

    if (_tapCount >= 5) {
      _tapCount = 0;
      setState(() {
        _dragMode = _dragMode == _DragMode.none
            ? _DragMode
                  .move // 进入编辑模式（允许移动和拉伸）
            : _DragMode.none; // 退出编辑模式
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    // 如果模型宽度为无穷大，则计算为充满剩余宽度（屏幕宽度减去当前 left）
    final actualWidth = widget.model.width == double.infinity
        ? screenWidth - widget.model.left
        : widget.model.width;

    return Positioned(
      left: widget.model.left,
      top: widget.model.top,
      child: GestureDetector(
        // 单击：连续点击5次进入/退出编辑模式
        onTap: _handleTap,
        child: Stack(
          // 允许视觉边框溢出组件边界显示
          clipBehavior: Clip.none,
          children: [
            // ---------- 组件主体 ----------
            Container(
              height: widget.model.height,
              width: actualWidth,
              color: _hexToColor(widget.model.colorHex),
              child: ListTile(
                title: Center(child: Text(widget.model.text)),
                subtitle: _dragMode != _DragMode.none
                    ? const Text("点击5次退出")
                    : const Text("点击5次进入编辑"),
              ),
            ),

            // ---------- 编辑模式下的统一拖拽监听层 ----------
            // 该层向外扩展 _touchEdgeSize/2，确保所有边缘/角的感应区域都被覆盖。
            // 使用 GestureDetector 同时支持点击（5次切换模式）和拖动（移动/拉伸）。
            if (_dragMode != _DragMode.none)
              Positioned(
                // 向外扩展触控区
                left: -_touchEdgeSize / 2,
                top: -_touchEdgeSize / 2,
                right: -_touchEdgeSize / 2,
                bottom: -_touchEdgeSize / 2,
                child: GestureDetector(
                  // 编辑模式下也需要支持5次点击退出编辑模式
                  onTap: _handleTap,
                  // 用 onScale 系列代替 onPan（Flutter 不允许同时有 onPan 和 onScale）
                  // 通过 details.pointerCount 判断：
                  //   pointerCount == 1 → 单指 → 移动/拉伸（原 onPan 的功能）
                  //   pointerCount == 2 → 双指 → 打开编辑页面
                  onScaleStart: (details) {
                    if (details.pointerCount >= 2) {
                      // 双指：打开组件编辑页面
                      _dragMode = _DragMode.none;
                      widget.onOpenEdit(widget.index, widget.model);
                      return;
                    }
                    // 单指：判断触摸区域 + 设置拖拽模式（与原来的 onPanStart 相同）
                    final localX =
                        details.localFocalPoint.dx - _touchEdgeSize / 2;
                    final localY =
                        details.localFocalPoint.dy - _touchEdgeSize / 2;
                    final w = actualWidth;
                    final h = widget.model.height;
                    final edge = _touchEdgeSize;

                    final isTop = localY < edge;
                    final isBottom = localY > h - edge;
                    final isLeft = localX < edge;
                    final isRight = localX > w - edge;

                    // 记录拖拽初始状态（focalPoint 代替 globalPosition）
                    _startOffset = details.focalPoint;
                    _startWidth = w;
                    _startHeight = h;
                    _startLeft = widget.model.left;
                    _startTop = widget.model.top;

                    // 根据触摸区域设置对应的拖拽模式
                    if (isTop && isLeft) {
                      _dragMode = _DragMode.resizeTopLeft;
                    } else if (isTop && isRight) {
                      _dragMode = _DragMode.resizeTopRight;
                    } else if (isBottom && isLeft) {
                      _dragMode = _DragMode.resizeBottomLeft;
                    } else if (isBottom && isRight) {
                      _dragMode = _DragMode.resizeBottomRight;
                    } else if (isLeft) {
                      _dragMode = _DragMode.resizeLeft;
                    } else if (isRight) {
                      _dragMode = _DragMode.resizeRight;
                    } else if (isTop) {
                      _dragMode = _DragMode.resizeTop;
                    } else if (isBottom) {
                      _dragMode = _DragMode.resizeBottom;
                    } else {
                      _dragMode = _DragMode.move;
                    }
                  },
                  onScaleUpdate: (details) {
                    // 只有单指操作时才执行拖动/拉伸；双指操作忽略（因为已经打开了编辑页面）
                    if (details.pointerCount >= 2) return;
                    if (_dragMode == _DragMode.none) return;

                    // focalPoint 代替 globalPosition 计算偏移量
                    final delta = details.focalPoint - _startOffset;
                    final double dx = delta.dx;
                    final double dy = delta.dy;

                    // 根据拖拽模式计算新的尺寸和位置（与原来的 onPanUpdate 逻辑完全相同）
                    double newLeft = _startLeft;
                    double newTop = _startTop;
                    double newWidth = _startWidth;
                    double newHeight = _startHeight;

                    switch (_dragMode) {
                      case _DragMode.move:
                        final moveMaxLeft = max(0.0, screenWidth - _startWidth);
                        newLeft = (_startLeft + dx).clamp(0.0, moveMaxLeft);
                        final moveMaxTop = max(
                          0.0,
                          screenHeight - _startHeight,
                        );
                        newTop = (_startTop + dy).clamp(0.0, moveMaxTop);
                        newWidth = _startWidth;
                        newHeight = _startHeight;
                        break;

                      case _DragMode.resizeLeft:
                        {
                          final maxLeft = max(
                            0.0,
                            _startLeft + _startWidth - _minWidth,
                          );
                          newLeft = (_startLeft + dx).clamp(0.0, maxLeft);
                          final maxWidth = max(
                            _minWidth,
                            screenWidth - newLeft,
                          );
                          newWidth = (_startWidth - dx).clamp(
                            _minWidth,
                            maxWidth,
                          );
                        }
                        break;

                      case _DragMode.resizeRight:
                        {
                          final maxRightWidth = max(
                            _minWidth,
                            screenWidth - widget.model.left,
                          );
                          newWidth = (_startWidth + dx).clamp(
                            _minWidth,
                            maxRightWidth,
                          );
                        }
                        break;

                      case _DragMode.resizeTop:
                        {
                          final maxTop = max(
                            0.0,
                            _startTop + _startHeight - _minHeight,
                          );
                          newTop = (_startTop + dy).clamp(0.0, maxTop);
                          final maxHeight = max(
                            _minHeight,
                            screenHeight - newTop,
                          );
                          newHeight = (_startHeight - dy).clamp(
                            _minHeight,
                            maxHeight,
                          );
                        }
                        break;

                      case _DragMode.resizeBottom:
                        {
                          final maxBottomHeight = max(
                            _minHeight,
                            screenHeight - widget.model.top,
                          );
                          newHeight = (_startHeight + dy).clamp(
                            _minHeight,
                            maxBottomHeight,
                          );
                        }
                        break;

                      case _DragMode.resizeTopLeft:
                        {
                          final maxLeft = max(
                            0.0,
                            _startLeft + _startWidth - _minWidth,
                          );
                          newLeft = (_startLeft + dx).clamp(0.0, maxLeft);
                          final maxWidth = max(
                            _minWidth,
                            screenWidth - newLeft,
                          );
                          newWidth = (_startWidth - dx).clamp(
                            _minWidth,
                            maxWidth,
                          );

                          final maxTop = max(
                            0.0,
                            _startTop + _startHeight - _minHeight,
                          );
                          newTop = (_startTop + dy).clamp(0.0, maxTop);
                          final maxHeight = max(
                            _minHeight,
                            screenHeight - newTop,
                          );
                          newHeight = (_startHeight - dy).clamp(
                            _minHeight,
                            maxHeight,
                          );
                        }
                        break;

                      case _DragMode.resizeTopRight:
                        {
                          final maxWidth = max(
                            _minWidth,
                            screenWidth - widget.model.left,
                          );
                          newWidth = (_startWidth + dx).clamp(
                            _minWidth,
                            maxWidth,
                          );

                          final maxTop = max(
                            0.0,
                            _startTop + _startHeight - _minHeight,
                          );
                          newTop = (_startTop + dy).clamp(0.0, maxTop);
                          final maxHeight = max(
                            _minHeight,
                            screenHeight - newTop,
                          );
                          newHeight = (_startHeight - dy).clamp(
                            _minHeight,
                            maxHeight,
                          );
                        }
                        break;

                      case _DragMode.resizeBottomLeft:
                        {
                          final maxLeft = max(
                            0.0,
                            _startLeft + _startWidth - _minWidth,
                          );
                          newLeft = (_startLeft + dx).clamp(0.0, maxLeft);
                          final maxWidth = max(
                            _minWidth,
                            screenWidth - newLeft,
                          );
                          newWidth = (_startWidth - dx).clamp(
                            _minWidth,
                            maxWidth,
                          );

                          final maxHeight = max(
                            _minHeight,
                            screenHeight - widget.model.top,
                          );
                          newHeight = (_startHeight + dy).clamp(
                            _minHeight,
                            maxHeight,
                          );
                        }
                        break;

                      case _DragMode.resizeBottomRight:
                        {
                          final maxWidth = max(
                            _minWidth,
                            screenWidth - widget.model.left,
                          );
                          newWidth = (_startWidth + dx).clamp(
                            _minWidth,
                            maxWidth,
                          );

                          final maxHeight = max(
                            _minHeight,
                            screenHeight - widget.model.top,
                          );
                          newHeight = (_startHeight + dy).clamp(
                            _minHeight,
                            maxHeight,
                          );
                        }
                        break;

                      default:
                        break;
                    }

                    final updateWidth = _dragMode == _DragMode.move
                        ? widget.model.width
                        : newWidth;
                    widget.onUpdate(
                      widget.index,
                      CompModel(
                        text: widget.model.text,
                        height: newHeight,
                        colorHex: widget.model.colorHex,
                        left: newLeft,
                        top: newTop,
                        width: updateWidth,
                      ),
                    );
                  },
                  onScaleEnd: (details) {
                    // 拖动结束后保持编辑模式（move 状态），方便继续调整或点击5次退出
                    _dragMode = _DragMode.move;
                  },
                  // 透明容器，仅用于接收触摸事件
                  child: Container(color: Colors.transparent),
                ),
              ),

            // ---------- 视觉边框（仅用于显示，不参与交互）----------
            // 使用半透明细条组成外边框，宽度为 _visualBorderWidth，位置居中于感应区。
            if (_dragMode != _DragMode.none) ...[
              // 左边缘细条
              Positioned(
                left:
                    -_touchEdgeSize / 2 +
                    (_touchEdgeSize - _visualBorderWidth) / 2,
                top: _touchEdgeSize,
                bottom: _touchEdgeSize,
                width: _visualBorderWidth,
                child: Container(color: Colors.black26),
              ),
              // 右边缘细条
              Positioned(
                right:
                    -_touchEdgeSize / 2 +
                    (_touchEdgeSize - _visualBorderWidth) / 2,
                top: _touchEdgeSize,
                bottom: _touchEdgeSize,
                width: _visualBorderWidth,
                child: Container(color: Colors.black26),
              ),
              // 上边缘细条
              Positioned(
                top:
                    -_touchEdgeSize / 2 +
                    (_touchEdgeSize - _visualBorderWidth) / 2,
                left: _touchEdgeSize,
                right: _touchEdgeSize,
                height: _visualBorderWidth,
                child: Container(color: Colors.black26),
              ),
              // 下边缘细条
              Positioned(
                bottom:
                    -_touchEdgeSize / 2 +
                    (_touchEdgeSize - _visualBorderWidth) / 2,
                left: _touchEdgeSize,
                right: _touchEdgeSize,
                height: _visualBorderWidth,
                child: Container(color: Colors.black26),
              ),
              // 左上角细条交叉（可省略，边缘条已自然形成角）
              // 右上角、左下角、右下角同理，无需额外添加
            ],
          ],
        ),
      ),
    );
  }
}
