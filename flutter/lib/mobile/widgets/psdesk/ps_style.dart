import 'package:flutter/material.dart';

import '../../../common.dart';

/// PS Desk colors resolved for the current brightness.
/// Dark mode uses the Peakfire palette; light mode keeps the orange accent on
/// light neutrals.
class PsColors {
  final bool dark;

  PsColors.of(BuildContext context)
    : dark = Theme.of(context).brightness == Brightness.dark;

  Color get bg => dark ? PsPalette.bg : const Color(0xFFF6F6F9);
  Color get surface => dark ? PsPalette.surface : Colors.white;
  Color get raised => dark ? PsPalette.raised : const Color(0xFFEFEFF3);
  Color get border => dark ? PsPalette.border : const Color(0xFFE1E3EA);
  Color get borderStrong =>
      dark ? PsPalette.borderStrong : const Color(0xFFCDD0DA);
  Color get text => dark ? PsPalette.text : const Color(0xFF14161D);
  Color get textSecondary =>
      dark ? PsPalette.textSecondary : const Color(0xFF3A4050);
  Color get muted => dark ? PsPalette.muted : const Color(0xFF6B7186);
  Color get online => dark ? PsPalette.online : const Color(0xFF15935A);
  Color get onlineBg => dark ? PsPalette.onlineBg : const Color(0xFFE3F6EC);
  Color get orangeTint => dark ? PsPalette.orangeTint : const Color(0xFFFFEBDD);
}

/// Primary action button with the orange -> red gradient.
class PsGradientButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final double height;
  final double radius;
  final double fontSize;

  const PsGradientButton({
    Key? key,
    required this.label,
    this.icon,
    this.onPressed,
    this.height = 44,
    this.radius = 14,
    this.fontSize = 15,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: PsPalette.accentGradient,
          borderRadius: borderRadius,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onPressed,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 0 : 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) Icon(icon, size: 18, color: Colors.white),
                  if (icon != null && label.isNotEmpty)
                    const SizedBox(width: 6),
                  if (label.isNotEmpty)
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: fontSize,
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
}

/// Square icon button with a rounded border (header / card secondary action).
class PsSquareIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final double size;
  final GestureTapDownCallback? onTapDown;
  final VoidCallback? onTap;

  const PsSquareIconButton({
    Key? key,
    required this.icon,
    required this.tooltip,
    this.size = 44,
    this.onTap,
    this.onTapDown,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    final borderRadius = BorderRadius.circular(size >= 44 ? 14 : 12);
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: c.raised,
          shape: RoundedRectangleBorder(
            borderRadius: borderRadius,
            side: BorderSide(color: c.border),
          ),
          child: InkWell(
            borderRadius: borderRadius,
            onTap: onTap,
            onTapDown: onTapDown,
            child: Icon(icon, size: 20, color: c.text),
          ),
        ),
      ),
    );
  }
}
