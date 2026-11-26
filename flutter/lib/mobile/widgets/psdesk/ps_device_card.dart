import 'package:flutter/material.dart';

import '../../../common.dart';
import '../../../common/formatter/id_formatter.dart';
import '../../../common/widgets/peer_card.dart';
import '../../../consts.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import 'hub_client.dart';
import 'ps_device_detail_page.dart';
import 'ps_hub_actions.dart';
import 'ps_media_page.dart';
import 'ps_screen_mirror.dart';
import 'ps_style.dart';

/// PS Desk device card for the mobile home screen.
///
/// Shows only real data: name (alias / hostname / ID), platform, ID and the
/// online state reported by the rendezvous server. "Bağlan" uses the existing
/// connect flow, the "more" button / long press opens RustDesk's existing peer
/// menu (file transfer, rename, favorite, remove, ...).
///
/// When [hub] is set the card is Hub-backed: it shows the Hub state, the
/// status row and quick commands, and a tap opens the device detail page.
/// [hubOnly] marks a Hub device without a RustDesk peer entry (no peer menu).
class PsDeviceCard extends StatefulWidget {
  final Peer peer;
  final PeerTabIndex tab;
  final bool featured;
  final HubDevice? hub;
  final bool hubOnly;

  const PsDeviceCard({
    Key? key,
    required this.peer,
    required this.tab,
    this.featured = false,
    this.hub,
    this.hubOnly = false,
  }) : super(key: key);

  @override
  State<PsDeviceCard> createState() => _PsDeviceCardState();
}

class _PsDeviceCardState extends State<PsDeviceCard> {
  Offset _menuPos = Offset.zero;

  Peer get peer => widget.peer;

  HubDevice? get hub => widget.hub;

  String get _name {
    if (hub != null) return hub!.displayName;
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    return formatID(peer.id);
  }

  String get _subtitle {
    final parts = <String>[];
    final h = hub;
    if (h != null) {
      if (h.group.isNotEmpty) parts.add(h.group);
      if (h.os.isNotEmpty) {
        parts.add(h.os);
      } else if (h.platform.isNotEmpty) {
        parts.add(h.platform);
      }
      if (h.rustdeskId.isNotEmpty) parts.add(formatID(h.rustdeskId));
      return parts.join(' · ');
    }
    if (peer.platform.isNotEmpty) parts.add(peer.platform);
    parts.add(formatID(peer.id));
    return parts.join(' · ');
  }

  IconData get _platformIcon {
    final h = hub;
    if (h != null && h.platform.isNotEmpty) {
      switch (h.platform.toLowerCase()) {
        case 'windows':
          return Icons.desktop_windows;
        case 'macos':
        case 'mac':
        case 'darwin':
          return Icons.laptop_mac;
        case 'linux':
          return Icons.computer;
        case 'android':
          return Icons.phone_android;
      }
    }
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

  void _connect() {
    final h = hub;
    if (h != null) {
      psConnectHub(context, h,
          peer: widget.hubOnly ? null : peer, tab: widget.tab);
      return;
    }
    connectInPeerTab(context, peer, widget.tab);
  }

  void _onTap() {
    final h = hub;
    if (h == null) {
      _connect();
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PsDeviceDetailPage(
        device: h,
        peer: widget.hubOnly ? null : peer,
        tab: widget.hubOnly ? null : widget.tab,
      ),
    ));
  }

  void _openMenu(Offset globalPos) {
    if (widget.hubOnly) return;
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
      onTap: _onTap,
      onLongPressStart: (details) => _openMenu(details.globalPosition),
      child: hub != null
          ? (hub!.isOnline
              ? _buildHubOnline(c, hub!)
              : _buildHubOffline(c, hub!))
          : (widget.featured ? _buildFeatured(c) : _buildRegular(c)),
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

  // ---------------------------------------------------------------- Hub ---

  Widget _hubStateBadge(PsColors c, HubDevice h, {bool pill = true}) {
    final st = PsHubState.of(h, c);
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: st.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            st.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: st.color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
    if (!pill) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: st.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: row,
    );
  }

  Widget _statCell(PsColors c, String label, String value) => Expanded(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: c.bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(color: c.muted, fontSize: 11)),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );

  Widget? _statsRow(PsColors c, HubDevice h) {
    final s = h.status;
    if (s == null || s.isEmpty) return null;
    final String ram;
    if (s.ramUsedGb == null) {
      ram = '–';
    } else if (s.ramTotalGb == null) {
      ram = '${psFormatGb(s.ramUsedGb)} GB';
    } else {
      ram = '${psFormatGb(s.ramUsedGb)}/${psFormatGb(s.ramTotalGb)} GB';
    }
    return Row(
      children: [
        _statCell(c, 'CPU', psFormatPercent(s.cpuPercent)),
        const SizedBox(width: 8),
        _statCell(c, 'RAM', ram),
        const SizedBox(width: 8),
        _statCell(c, s.diskLabel.isEmpty ? 'Disk' : 'Disk ${s.diskLabel}',
            psFormatPercent(s.diskUsedPercent)),
      ],
    );
  }

  Widget _quickButton(IconData icon, String tooltip, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(left: 8),
        child: PsSquareIconButton(icon: icon, tooltip: tooltip, onTap: onTap),
      );

  void _openMedia(HubDevice h) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PsMediaPage(device: h),
    ));
  }

  /// Online Hub device: header, stats row, Bağlan + quick commands.
  Widget _buildHubOnline(PsColors c, HubDevice h) {
    final stats = _statsRow(c, h);
    final canConnect = h.rustdeskId.isNotEmpty;
    final quick = <Widget>[
      if (h.has('lock'))
        _quickButton(Icons.lock_outline, 'Kilitle', () => psLock(context, h)),
      if (h.has('screen_off'))
        _quickButton(Icons.desktop_access_disabled_outlined, 'Ekranı kapat',
            () => psScreenOff(context, h)),
      if (h.has('media') || h.has('volume'))
        _quickButton(Icons.music_note_outlined, 'Medya', () => _openMedia(h)),
    ];
    // Only when the row still has room next to "Bağlan".
    if (PsMirror.available(h) && (!canConnect || quick.length < 3)) {
      quick.add(AnimatedBuilder(
        animation: PsMirror.listenable,
        builder: (context, _) => _quickButton(
          PsMirror.icon(),
          PsMirror.label(),
          () => PsMirror.toggle(context, h),
        ),
      ));
    }
    final content = Column(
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
            _hubStateBadge(c, h),
          ],
        ),
        if (stats != null) ...[const SizedBox(height: 12), stats],
        if (canConnect || quick.isNotEmpty) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              if (canConnect)
                Expanded(
                  child: PsGradientButton(
                    label: 'Bağlan',
                    icon: Icons.arrow_forward,
                    onPressed: _connect,
                  ),
                )
              else
                const Spacer(),
              ...quick,
            ],
          ),
        ],
      ],
    );
    if (!widget.featured) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: c.border),
        ),
        child: content,
      );
    }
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
        child: content,
      ),
    );
  }

  /// Sleeping / offline Hub device: state text, and a wake button when the
  /// Hub knows the MAC address.
  Widget _buildHubOffline(PsColors c, HubDevice h) {
    Widget? trailing;
    if (h.canWake) {
      final sleeping = h.isSleeping;
      trailing = SizedBox(
        height: 40,
        child: TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            backgroundColor: sleeping ? c.orangeTint : c.raised,
            foregroundColor: sleeping ? PsPalette.amber : c.text,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: sleeping
                    ? (c.dark ? const Color(0xFF5A3A1E) : PsPalette.amber)
                    : c.border,
              ),
            ),
          ),
          onPressed: () => psWake(context, h),
          child: Text(
            sleeping ? 'Uyandır' : 'Aç',
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ),
      );
    } else if (!widget.hubOnly) {
      trailing = _moreButton(38);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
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
                _hubStateBadge(c, h, pill: false),
                const SizedBox(height: 2),
                _subtitleText(c),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }
}
