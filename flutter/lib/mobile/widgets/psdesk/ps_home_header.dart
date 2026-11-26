import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'ps_style.dart';

/// Home screen header: app icon + name, an action button, greeting and the
/// big "Cihazların" title.
class PsHomeHeader extends StatelessWidget {
  final VoidCallback onOpenLists;
  final VoidCallback? onOpenHub;

  const PsHomeHeader({Key? key, required this.onOpenLists, this.onOpenHub})
      : super(key: key);

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'Günaydın';
    if (h >= 12 && h < 18) return 'İyi günler';
    if (h >= 18 && h < 23) return 'İyi akşamlar';
    return 'İyi geceler';
  }

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SvgPicture.asset(
                  'assets/icon.svg',
                  width: 36,
                  height: 36,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'PS Desk',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (onOpenHub != null) ...[
                PsSquareIconButton(
                  icon: Icons.router_outlined,
                  tooltip: 'PS Desk Hub',
                  onTap: onOpenHub,
                ),
                const SizedBox(width: 8),
              ],
              PsSquareIconButton(
                icon: Icons.view_list_outlined,
                tooltip: 'Tüm listeler',
                onTap: onOpenLists,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(_greeting(), style: TextStyle(color: c.muted, fontSize: 14)),
          const SizedBox(height: 2),
          Text(
            'Cihazların',
            style: TextStyle(
              color: c.text,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}
