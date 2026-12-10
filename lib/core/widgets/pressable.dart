import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/tokens.dart';

/// Nền chung cho mọi thứ bấm được: vùng chạm tối thiểu 44, trạng thái nhấn,
/// vòng focus 2 màu primary cách mép 2, kích hoạt bằng bàn phím và nhãn cho trình đọc màn hình.
/// Không dùng hiệu ứng gợn sóng: nhấn chỉ đổi màu nền theo đặc tả.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onPressed,
    required this.builder,
    this.onLongPress,
    this.radius = AppRadius.control,
    this.semanticLabel,
    this.selected,
    this.toggled,
    this.minSize = AppSize.touch,
  });

  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  /// Vẽ phần nhìn thấy; [pressed] là đang bị nhấn.
  final Widget Function(BuildContext context, bool pressed) builder;

  /// Bo góc của vòng focus, bằng bo góc phần nhìn thấy.
  final double radius;

  /// Có nhãn thì bỏ phần đọc của con (dùng cho nút chỉ có icon).
  final String? semanticLabel;
  final bool? selected;
  final bool? toggled;
  final double minSize;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  void _setPressed(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: widget.toggled == null,
      enabled: _enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.onPressed,
      onLongPress: widget.onLongPress,
      child: FocusableActionDetector(
        enabled: _enabled,
        mouseCursor: _enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onPressed?.call())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: _enabled ? (_) => _setPressed(true) : null,
          onTapUp: _enabled ? (_) => _setPressed(false) : null,
          onTapCancel: _enabled ? () => _setPressed(false) : null,
          onTap: widget.onPressed,
          onLongPress: widget.onLongPress,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: widget.minSize, minHeight: widget.minSize),
            // Vừa khít phần nhìn thấy và căn giữa trong vùng chạm 44; cha ép chiều rộng (nút rộng hết khung) thì giữ nguyên.
            child: _CenterKeepWidth(
              child: CustomPaint(
                foregroundPainter: _focused ? _FocusRing(widget.radius) : null,
                child: widget.builder(context, _pressed && _enabled),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FocusRing extends CustomPainter {
  _FocusRing(this.radius);
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    const gap = 2.0, stroke = 2.0, out = gap + stroke / 2;
    final rect = (Offset.zero & size).inflate(out);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(radius + out)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(_FocusRing old) => old.radius != radius;
}

/// Như Align(widthFactor: 1, heightFactor: 1) nhưng không nới chiều rộng đã bị ép cứng.
/// Không dùng LayoutBuilder vì nó không đo được kích thước nội tại (IntrinsicHeight ở Liên kết nhanh).
class _CenterKeepWidth extends SingleChildRenderObjectWidget {
  const _CenterKeepWidth({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCenterKeepWidth();
}

class _RenderCenterKeepWidth extends RenderShiftedBox {
  _RenderCenterKeepWidth() : super(null);

  @override
  void performLayout() {
    final c = constraints;
    final child = this.child;
    if (child == null) {
      size = c.smallest;
      return;
    }
    child.layout(c.loosen().copyWith(minWidth: c.hasTightWidth ? c.maxWidth : 0), parentUsesSize: true);
    size = c.constrain(child.size);
    (child.parentData! as BoxParentData).offset = Alignment.center.alongOffset(size - child.size as Offset);
  }
}
