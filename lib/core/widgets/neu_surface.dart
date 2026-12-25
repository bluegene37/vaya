import 'package:material_ui/material_ui.dart';
import 'package:vaya/core/theme/vaya_theme.dart';

enum NeuStyle { raised, inset, flat }

class NeuSurface extends StatefulWidget {
  const NeuSurface({
    super.key,
    required this.child,
    this.style = NeuStyle.raised,
    this.borderRadius = 18,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.onTap,
    this.customColor,
    this.clipBehavior = Clip.antiAlias,
    // Gene - Dec, 23, 2026: optional button semantics for tappable cards
    this.semanticsLabel,
    this.semanticsSelected,
    // Gene - Dec, 25, 2026: exclude child semantics when card label summarizes the whole card
    this.excludeSemantics = false,
  });

  final Widget child;
  final NeuStyle style;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final VoidCallback? onTap;
  final Color? customColor;
  final Clip clipBehavior;
  final String? semanticsLabel;
  final bool? semanticsSelected;
  final bool excludeSemantics;

  @override
  State<NeuSurface> createState() => _NeuSurfaceState();
}

class _NeuSurfaceState extends State<NeuSurface> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final neu = VayaNeuTheme.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);
    final effectiveStyle =
        _pressed && widget.onTap != null && widget.style == NeuStyle.raised
            ? NeuStyle.inset
            : widget.style;

    final BoxDecoration decoration;
    switch (effectiveStyle) {
      case NeuStyle.raised:
        decoration = BoxDecoration(
          borderRadius: radius,
          color: widget.customColor,
          gradient: widget.customColor != null
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [neu.convexStart, neu.convexEnd],
                ),
          border: Border.all(color: neu.rimColor.withValues(alpha: 0.45)),
          boxShadow: [
            BoxShadow(
              color: neu.lightShadow.withValues(alpha: 0.72),
              offset: const Offset(-4, -4),
              blurRadius: 10,
            ),
            BoxShadow(
              color: neu.darkShadow.withValues(alpha: 0.85),
              offset: const Offset(5, 5),
              blurRadius: 12,
            ),
          ],
        );
      case NeuStyle.inset:
        decoration = BoxDecoration(
          borderRadius: radius,
          color: widget.customColor ?? neu.inset,
          border: Border.all(color: neu.darkShadow.withValues(alpha: 0.35)),
        );
      case NeuStyle.flat:
        decoration = BoxDecoration(
          borderRadius: radius,
          color: widget.customColor ?? neu.base,
          border: Border.all(color: neu.rimColor.withValues(alpha: 0.28)),
        );
    }

    Widget content = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      width: widget.width,
      height: widget.height,
      margin: widget.margin,
      decoration: decoration,
      clipBehavior: widget.clipBehavior,
      child: effectiveStyle == NeuStyle.inset
          ? CustomPaint(
              painter: _NeuInsetPainter(
                radius: widget.borderRadius,
                darkColor: neu.darkShadow,
                lightColor: neu.lightShadow,
              ),
              child: Padding(
                padding: widget.padding ?? EdgeInsets.zero,
                child: widget.child,
              ),
            )
          : Padding(
              padding: widget.padding ?? EdgeInsets.zero,
              child: widget.child,
            ),
    );

    // Gene - Dec, 23, 2026: use InkWell + Semantics for keyboard focus and screen readers
    /*
    if (widget.onTap != null) {
      content = AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: content,
        ),
      );
    }
    */
    if (widget.onTap != null) {
      final focusColor = Theme.of(context).colorScheme.primary;
      content = AnimatedScale(
        scale: _pressed ? 0.985 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        child: Semantics(
          button: true,
          label: widget.semanticsLabel,
          selected: widget.semanticsSelected,
          excludeSemantics: widget.excludeSemantics,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onFocusChange: (focused) {
                if (_focused != focused) setState(() => _focused = focused);
              },
              onHighlightChanged: (v) {
                if (_pressed != v) setState(() => _pressed = v);
              },
              onTap: widget.onTap,
              child: Container(
                foregroundDecoration: _focused
                    ? BoxDecoration(
                        borderRadius: radius,
                        border: Border.all(color: focusColor, width: 2.5),
                      )
                    : null,
                child: content,
              ),
            ),
          ),
        ),
      );
    }

    return content;
  }
}

class _NeuInsetPainter extends CustomPainter {
  _NeuInsetPainter({
    required this.radius,
    required this.darkColor,
    required this.lightColor,
  });

  final double radius;
  final Color darkColor;
  final Color lightColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(rrect);

    final darkPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..color = darkColor.withValues(alpha: 0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawRRect(rrect.shift(const Offset(1.5, 1.5)), darkPaint);

    final lightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = lightColor.withValues(alpha: 0.42)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    canvas.drawRRect(rrect.shift(const Offset(-1.5, -1.5)), lightPaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NeuInsetPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.darkColor != darkColor ||
        oldDelegate.lightColor != lightColor;
  }
}

class NeuButton extends StatefulWidget {
  const NeuButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isPrimary = true,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isPrimary;
  final bool loading;

  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _pressed = false;
  bool _focused = false;

  // Gene - Dec, 23, 2026: fix light button contrast, 48dp target, focus ring, and disabled colors
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final neu = VayaNeuTheme.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final enabled = widget.onPressed != null && !widget.loading;

    final fgColor = !enabled
        ? scheme.onSurface.withValues(alpha: 0.72)
        : (widget.isPrimary ? scheme.onPrimary : scheme.onSurface);
    final gradient = !enabled
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [scheme.surfaceContainerHigh, scheme.surfaceContainer],
          )
        : widget.isPrimary
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const [Color(0xFF1CE9B2), Color(0xFF0BB889)]
                    : const [Color(0xFF067357), Color(0xFF045B44)],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [neu.convexStart, neu.convexEnd],
              );

    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.loading ? '${widget.label}, loading' : widget.label,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: const Duration(milliseconds: 140),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onFocusChange: (focused) {
              if (_focused != focused) setState(() => _focused = focused);
            },
            onHighlightChanged: enabled
                ? (v) {
                    if (_pressed != v) setState(() => _pressed = v);
                  }
                : null,
            onTap: enabled ? widget.onPressed : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: gradient,
                border: Border.all(
                  color: _focused
                      ? (widget.isPrimary ? scheme.onSurface : scheme.primary)
                      : (widget.isPrimary && enabled
                          ? Colors.white.withValues(alpha: 0.25)
                          : neu.rimColor.withValues(alpha: 0.45)),
                  width: _focused ? 2.5 : 1.0,
                ),
                boxShadow: _pressed || !enabled
                    ? null
                    : [
                        BoxShadow(
                          color: widget.isPrimary
                              ? scheme.primary.withValues(alpha: 0.3)
                              : neu.darkShadow.withValues(alpha: 0.8),
                          offset: const Offset(4, 5),
                          blurRadius: 12,
                        ),
                        BoxShadow(
                          color: neu.lightShadow.withValues(alpha: 0.55),
                          offset: const Offset(-3, -3),
                          blurRadius: 8,
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.loading) ...[
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (widget.icon != null) ...[
                    Icon(widget.icon, size: 18, color: fgColor),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fgColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /*
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final neu = VayaNeuTheme.of(context);
    final enabled = widget.onPressed != null && !widget.loading;

    final fgColor = widget.isPrimary ? scheme.onPrimary : scheme.onSurface;
    final gradient = widget.isPrimary
        ? LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: Theme.of(context).brightness == Brightness.dark
                ? const [Color(0xFF1CE9B2), Color(0xFF0BB889)]
                : const [Color(0xFF0CA981), Color(0xFF078061)],
          )
        : LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [neu.convexStart, neu.convexEnd],
          );

    return AnimatedScale(
      scale: _pressed ? 0.975 : 1.0,
      duration: const Duration(milliseconds: 140),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.55,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled ? widget.onPressed : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: gradient,
              border: Border.all(
                color: widget.isPrimary
                    ? Colors.white.withValues(alpha: 0.25)
                    : neu.rimColor.withValues(alpha: 0.45),
              ),
              boxShadow: _pressed
                  ? null
                  : [
                      BoxShadow(
                        color: widget.isPrimary
                            ? scheme.primary.withValues(alpha: 0.3)
                            : neu.darkShadow.withValues(alpha: 0.8),
                        offset: const Offset(4, 5),
                        blurRadius: 12,
                      ),
                      BoxShadow(
                        color: neu.lightShadow.withValues(alpha: 0.55),
                        offset: const Offset(-3, -3),
                        blurRadius: 8,
                      ),
                    ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.loading) ...[
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fgColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else if (widget.icon != null) ...[
                  Icon(widget.icon, size: 18, color: fgColor),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  */
}
