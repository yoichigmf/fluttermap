import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

/// ドラッグ可能なダイアログウィジェット
class DraggableDialog extends StatefulWidget {
  final Offset position;
  final Function(Offset) onPositionChanged;
  final VoidCallback onClose;
  final String title;
  final Widget child;
  final double width;
  final double height;

  const DraggableDialog({
    super.key,
    required this.position,
    required this.onPositionChanged,
    required this.onClose,
    required this.title,
    required this.child,
    this.width = 400,
    this.height = 500,
  });

  @override
  State<DraggableDialog> createState() => _DraggableDialogState();
}

class _DraggableDialogState extends State<DraggableDialog> {
  Offset? dragStartPosition;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: widget.position.dx,
      top: widget.position.dy,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        // すべてのポインターイベントを吸収して地図に伝播しないようにする
        onPointerDown: (event) {
          // イベントを消費
        },
        onPointerMove: (event) {
          // イベントを消費
        },
        onPointerUp: (event) {
          // イベントを消費
        },
        onPointerSignal: (event) {
          // スクロールイベントも消費して地図のズームを防ぐ
        },
        onPointerHover: (event) {
          // ホバーイベントも消費
        },
        onPointerCancel: (event) {
          // キャンセルイベントも消費
        },
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                // ドラッグ可能なヘッダー
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) {
                    setState(() {
                      dragStartPosition = event.position;
                    });
                  },
                  onPointerMove: (event) {
                    if (dragStartPosition != null) {
                      final delta = event.position - dragStartPosition!;
                      widget.onPositionChanged(widget.position + delta);
                      dragStartPosition = event.position;
                    }
                  },
                  onPointerUp: (event) {
                    setState(() {
                      dragStartPosition = null;
                    });
                  },
                  onPointerCancel: (event) {
                    setState(() {
                      dragStartPosition = null;
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(8),
                        topRight: Radius.circular(8),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.drag_indicator, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: widget.onClose,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                // コンテンツ
                Expanded(
                  child: widget.child,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
