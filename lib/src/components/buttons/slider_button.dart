import 'package:flutter/material.dart';

class SkSliderButton extends StatefulWidget {
  final double height;
  final double width;
  final double innerPadding;
  final Color backgroundColor;
  final Color backgroundProgressColor;
  final Color? backgroundColorEnd;
  final Color foregroundColor;
  final Color iconColor;
  final Widget sliderButtonContent;
  final BoxShadow? shadow;
  final BoxShadow foregroundShadow;
  final String text;
  final TextStyle? textStyle;
  final VoidCallback onConfirmation;
  final VoidCallback? onTapDown;
  final VoidCallback? onTapUp;
  final BorderRadius? foregroundShape;
  final BorderRadius? backgroundShape;
  final bool stickToEnd;

  const SkSliderButton({
    Key? key,
    this.height = 70,
    this.width = 300,
    this.innerPadding = 5,
    this.backgroundColor = Colors.white,
    this.backgroundProgressColor = Colors.white,
    this.backgroundColorEnd,
    this.foregroundColor = Colors.blueAccent,
    this.iconColor = Colors.white,
    this.shadow,
    this.foregroundShadow = const BoxShadow(),
    this.sliderButtonContent = const Icon(
      Icons.chevron_right,
      color: Colors.white,
      size: 35,
    ),
    this.text = 'Slide to confirm',
    this.textStyle,
    required this.onConfirmation,
    this.onTapDown,
    this.onTapUp,
    this.foregroundShape,
    this.backgroundShape,
    this.stickToEnd = false,
  })  : assert(height >= 25 && width >= 250),
        super(key: key);

  @override
  State<StatefulWidget> createState() {
    return SkSliderButtonState();
  }
}

class SkSliderButtonState extends State<SkSliderButton>
    with TickerProviderStateMixin {
  static const Duration _snapDuration = Duration(milliseconds: 600);

  final ValueNotifier<double> _position = ValueNotifier<double>(0);

  late final AnimationController _controller;
  Animation<double>? _snap;

  double get _max =>
      widget.width > widget.height ? widget.width - widget.height : 0.0;

  double getPosition() {
    return _position.value.clamp(0.0, _max).toDouble();
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _snapDuration,
    );
  }

  @override
  void didUpdateWidget(covariant SkSliderButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final clamped = getPosition();
    if (clamped != _position.value) {
      _position.value = clamped;
    }
  }

  @override
  void dispose() {
    _stopSnap();
    _controller.dispose();
    _position.dispose();
    super.dispose();
  }

  void _stopSnap() {
    _snap?.removeListener(_onSnapTick);
    _snap = null;
    if (_controller.isAnimating) {
      _controller.stop();
    }
  }

  void _onSnapTick() {
    _position.value = _snap!.value;
  }

  void _animateTo(double target) {
    _stopSnap();
    final start = _position.value;
    if (start == target) {
      return;
    }
    _snap = Tween<double>(begin: start, end: target).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _snap!.addListener(_onSnapTick);
    _controller.forward(from: 0);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _stopSnap();
    _position.value =
        (_position.value + details.delta.dx).clamp(0.0, _max).toDouble();
  }

  void _handleDragEnd(DragEndDetails details) {
    widget.onTapUp?.call();
    final confirmed = _max > 0 && _position.value >= _max;
    if (confirmed) {
      widget.onConfirmation();
    }
    if (!mounted) {
      return;
    }
    _animateTo(confirmed && widget.stickToEnd ? _max : 0);
  }

  void _handlePanCancel() {
    if (!mounted) {
      return;
    }
    _animateTo(0);
  }

  void updatePosition(dynamic details) {
    if (details is DragUpdateDetails) {
      _handleDragUpdate(details);
    } else if (details is DragEndDetails) {
      _handleDragEnd(details);
    }
  }

  void sliderReleased(DragEndDetails details) {
    _handleDragEnd(details);
  }

  Color _outerColor(double percent) {
    final end = widget.backgroundColorEnd;
    if (end == null) {
      return widget.backgroundColor;
    }
    return Color.lerp(widget.backgroundColor, end, percent)!;
  }

  Color _progressColor(double percent) {
    final end = widget.backgroundColorEnd;
    if (end == null) {
      return widget.backgroundProgressColor;
    }
    return Color.lerp(widget.backgroundProgressColor, end, percent)!;
  }

  Color calculateBackground() {
    final percent = _max == 0
        ? 0.0
        : (_position.value / _max).clamp(0.0, 1.0).toDouble();
    return _outerColor(percent);
  }

  @override
  Widget build(BuildContext context) {
    final shadow = widget.shadow ??
        const BoxShadow(
          color: Colors.black38,
          offset: Offset(0, 2),
          blurRadius: 2,
        );

    final style = widget.textStyle ??
        const TextStyle(
          color: Colors.black26,
          fontWeight: FontWeight.bold,
        );

    final thumbSize = widget.height - widget.innerPadding * 2;
    final backgroundRadius = widget.backgroundShape ??
        BorderRadius.all(Radius.circular(widget.height));
    final progressRadius = widget.backgroundShape ??
        const BorderRadius.all(Radius.circular(1000));
    final foregroundRadius = widget.foregroundShape ??
        BorderRadius.all(Radius.circular(widget.height / 2));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => widget.onTapDown?.call(),
      onTapUp: (_) => widget.onTapUp?.call(),
      onPanUpdate: _handleDragUpdate,
      onPanEnd: _handleDragEnd,
      onPanCancel: _handlePanCancel,
      child: AnimatedBuilder(
        animation: _position,
        child: Center(
          child: Text(
            widget.text,
            style: style,
          ),
        ),
        builder: (context, child) {
          final position = getPosition();
          final percent = _max == 0 ? 0.0 : position / _max;

          return Container(
            height: widget.height,
            width: widget.width,
            decoration: BoxDecoration(
              borderRadius: backgroundRadius,
              color: _outerColor(percent),
              boxShadow: <BoxShadow>[shadow],
            ),
            child: ClipRRect(
              borderRadius: backgroundRadius,
              child: Stack(
                children: <Widget>[
                  child!,
                  // Full-bleed progress: anchored to the button's left edge
                  // and as tall as the button, independent of innerPadding.
                  Positioned(
                    left: 0,
                    top: 0,
                    child: Container(
                      height: widget.height,
                      width: widget.innerPadding + position + thumbSize,
                      decoration: BoxDecoration(
                        borderRadius: progressRadius,
                        color: _progressColor(percent),
                      ),
                    ),
                  ),
                  Positioned(
                    left: widget.innerPadding + position,
                    top: widget.innerPadding,
                    child: RepaintBoundary(
                      child: Container(
                        height: thumbSize,
                        width: thumbSize,
                        decoration: BoxDecoration(
                          boxShadow: [widget.foregroundShadow],
                          borderRadius: foregroundRadius,
                          color: widget.foregroundColor,
                        ),
                        child: widget.sliderButtonContent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
