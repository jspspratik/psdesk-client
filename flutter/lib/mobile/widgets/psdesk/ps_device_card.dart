import 'package:flutter/material.dart';

import '../../../common.dart';
import '../../../common/formatter/id_formatter.dart';
import '../../../common/widgets/peer_card.dart';
import '../../../consts.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import 'ps_style.dart';

/// PS Desk device card for the mobile home screen.
///
/// Shows only real data: name (alias / hostname / ID), platform, ID and the
/// online state reported by the rendezvous server. "Bağlan" uses the existing
/// connect flow, the "more" button / long press opens RustDesk's existing peer
/// menu (file transfer, rename, favorite, remove, ...).
class PsDeviceCard extends StatefulWidget {
  final Peer peer;
  final PeerTabIndex tab;
  final bool featured;

  const PsDeviceCard({
    Key? key,
    required this.peer,
    required this.tab,
    this.featured = false,
  }) : super(key: key);

  @override
  State<PsDeviceCard> createState() => _PsDeviceCardState();
}

class _PsDeviceCardState extends State<PsDeviceCard> {
  Offset _menuPos = Offset.zero;

  Peer get peer => widget.peer;

  String get _name {
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    return formatID(peer.id);
  }

  String get _subtitle {
    final parts = <String>[];
    if (peer.platform.isNotEmpty) parts.add(peer.platform);
    parts.add(formatID(peer.id));
    return parts.join(' · ');
  }

  IconData get _platformIcon {
    switch (peer.platform) {
      case kPeerPlatformWindows:
        return Icons.desktop_windows;
      case kPeerPlatformMacOS:
        return Icons.laptop_mac;
      case kPeerPlatformLinux:
        return Icons.computer;
      case kPeerPlatformAndroid:
        return Icons.phone_android;
      default:
        return Icons.devices_other;
    }
  }

  BasePeerCard _menuCard() {
    if (widget.tab == PeerTabIndex.fav) {
      return FavoritePeerCard(peer: peer);
    } else if (widget.tab == PeerTabIndex.lan) {
      return DiscoveredPeerCard(peer: peer);
    } else if (widget.tab == PeerTabIndex.ab) {
      return AddressBookPeerCard(peer: peer);
    } else if (widget.tab == PeerTabIndex.group) {
      return MyGroupPeerCard(peer: peer);
    }
    return RecentPeerCard(peer: peer);
  }

  void _connect() => connectInPeerTab(context, peer, widget.tab);

  void _openMenu(Offset globalPos) {
    final pos = RelativeRect.fromLTRB(
      globalPos.dx,
      globalPos.dy,
      globalPos.dx,
      globalPos.dy,
    );
    _menuCard().showPeerMenuAt(context, pos);
  }

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _connect,
      onLongPressStart: (details) => _openMenu(details.globalPosition),
      child: widget.featured ? _buildFeatured(c) : _buildRegular(c),
    );
  }

  Widget _moreButton(double size) => PsSquareIconButton(
    icon: Icons.more_horiz,
    tooltip: 'Diğer işlemler',
    size: size,
    onTapDown: (details) => _menuPos = details.globalPosition,
    onTap: () => _openMenu(_menuPos),
  );

  Widget _platformTile(PsColors c, double size, bool accent) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: accent ? c.orangeTint : c.raised,
      borderRadius: BorderRadius.circular(size >= 46 ? 14 : 13),
    ),
    child: Icon(
      _platformIcon,
      size: size >= 46 ? 24 : 22,
      color: accent ? PsPalette.orange : c.textSecondary,
    ),
  );

  Widget _titleText(PsColors c, double fontSize) => Text(
    _name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: c.text,
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    ),
  );

  Widget _subtitleText(PsColors c) => Text(
    _subtitle,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(color: c.muted, fontSize: 12),
  );

  /// Online state as text + color (never color only).
  Widget _statusBadge(PsColors c, {bool pill = true}) {
    final online = peer.online;
    final color = online ? c.online : c.muted;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          online ? 'Çevrimiçi' : 'Çevrimdışı',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
    if (!pill) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: online ? c.onlineBg : c.raised,
        borderRadius: BorderRadius.circular(10),
      ),
      child: row,
    );
  }

  Widget _buildFeatured(PsColors c) {
    return Container(
      padding: const EdgeInsets.all(1.2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            PsPalette.orange.withOpacity(0.75),
            PsPalette.red.withOpacity(0.2),
          ],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            stops: const [0, 0.6],
            colors: [c.raised, c.surface],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _platformTile(c, 46, true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _titleText(c, 17),
                      const SizedBox(height: 2),
                      _subtitleText(c),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _statusBadge(c),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PsGradientButton(
                    label: 'Bağlan',
                    icon: Icons.arrow_forward,
                    onPressed: _connect,
                  ),
                ),
                const SizedBox(width: 8),
                _moreButton(44),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRegular(PsColors c) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          _platformTile(c, 42, false),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _titleText(c, 16),
                const SizedBox(height: 3),
                _statusBadge(c, pill: false),
                const SizedBox(height: 2),
                _subtitleText(c),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PsGradientButton(
            label: 'Bağlan',
            height: 38,
            radius: 12,
            fontSize: 13,
            onPressed: _connect,
          ),
          const SizedBox(width: 6),
          _moreButton(38),
        ],
      ),
    );
  }
}
