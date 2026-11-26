import 'dart:async';

import 'package:flutter/material.dart';

import '../../../common.dart';
import '../../../common/formatter/id_formatter.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import 'hub_client.dart';
import 'ps_hub_actions.dart';
import 'ps_media_page.dart';
import 'ps_screen_mirror.dart';
import 'ps_style.dart';

/// Device detail for a Hub-backed device: state, remote desktop, status
/// tiles, quick actions, power and panic. Only actions listed in the
/// device's `capabilities` are shown.
class PsDeviceDetailPage extends StatefulWidget {
  final HubDevice device;
  final Peer? peer;
  final PeerTabIndex? tab;

  const PsDeviceDetailPage({
    Key? key,
    required this.device,
    this.peer,
    this.tab,
  }) : super(key: key);

  @override
  State<PsDeviceDetailPage> createState() => _PsDeviceDetailPageState();
}

class _PsDeviceDetailPageState extends State<PsDeviceDetailPage> {
  late HubDevice _d;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _d = widget.device;
    PsHub.instance.addListener(_onHub);
    _reload();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _reload());
  }

  @override
  void dispose() {
    _timer?.cancel();
    PsHub.instance.removeListener(_onHub);
    super.dispose();
  }

  void _onHub() {
    final d = PsHub.instance.byId(_d.id);
    if (d != null && mounted) setState(() => _d = d);
  }

  Future<void> _reload() async {
    try {
      final d = await PsHub.instance.client().device(_d.id);
      if (!mounted) return;
      setState(() => _d = d);
      PsHub.instance.updateDevice(d);
    } catch (_) {
      // Keep showing the last known state.
    }
  }

  Future<void> _power(String op, String title, String message, String ok) async {
    final confirmed = await psConfirm(
      context,
      title: title,
      message: message,
      confirmLabel: title,
      danger: op != 'sleep',
    );
    if (!confirmed || !mounted) return;
    final done = await psRunHubCommand(context, _d, 'power',
        args: {'op': op}, okText: ok);
    if (done) _reload();
  }

  /// No confirmation on purpose: lock + screen off are harmless and the
  /// button is meant for emergencies.
  Future<void> _panic() => psPanic(context, _d);

  String get _subtitle {
    final parts = <String>[];
    if (_d.group.isNotEmpty) parts.add(_d.group);
    if (_d.os.isNotEmpty) {
      parts.add(_d.os);
    } else if (_d.platform.isNotEmpty) {
      parts.add(_d.platform);
    }
    if (_d.rustdeskId.isNotEmpty) parts.add('ID ${formatID(_d.rustdeskId)}');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    final online = _d.isOnline;
    final showPanic = online && (_d.has('lock') || _d.has('screen_off'));
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: Column(
          children: [
            _header(c),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _reload,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  children: [
                    _stateCard(c),
                    if (_d.status != null && !_d.status!.isEmpty) ...[
                      const SizedBox(height: 12),
                      _statusTiles(c),
                    ],
                    ..._actions(c),
                    ..._powerRow(c),
                  ],
                ),
              ),
            ),
            if (showPanic)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: _panicButton(c),
              ),
          ],
        ),
      ),
    );
  }

  Widget _header(PsColors c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
        child: Row(
          children: [
            PsSquareIconButton(
              icon: Icons.arrow_back_ios_new,
              tooltip: 'Geri',
              onTap: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _d.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.text,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  Text(
                    _subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PsSquareIconButton(
              icon: Icons.refresh,
              tooltip: 'Yenile',
              onTap: _reload,
            ),
          ],
        ),
      );

  Widget _stateCard(PsColors c) {
    final st = PsHubState.of(_d, c);
    var stateText = st.text;
    final uptime = _d.status?.uptimeSec;
    if (_d.isOnline && uptime != null && uptime > 0) {
      stateText = '$stateText · ${psDuration(uptime)}';
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
            color: c.dark ? const Color(0xFF3A2A22) : c.borderStrong),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: const [0, 0.7],
          colors: [c.orangeTint, c.surface],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: st.color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  stateText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: st.color,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_d.tailscaleIp.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.bg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _d.tailscaleIp,
                    style: TextStyle(color: c.textSecondary, fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_d.rustdeskId.isNotEmpty)
            PsGradientButton(
              label: 'Uzak masaüstü',
              icon: Icons.desktop_windows_outlined,
              height: 52,
              radius: 16,
              fontSize: 16,
              onPressed: () => psConnectHub(context, _d,
                  peer: widget.peer, tab: widget.tab),
            ),
          if (_d.canWake) ...[
            if (_d.rustdeskId.isNotEmpty) const SizedBox(height: 8),
            _outlineButton(
              c,
              _d.isSleeping ? 'Uyandır' : 'Aç',
              Icons.power_settings_new,
              () => psWake(context, _d),
            ),
          ],
        ],
      ),
    );
  }

  Widget _outlineButton(
      PsColors c, String label, IconData icon, VoidCallback onTap) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: c.orangeTint,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
            color: c.dark ? const Color(0xFF5A3A1E) : PsPalette.amber),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: PsPalette.amber),
              const SizedBox(width: 8),
              Text(label,
                  style: const TextStyle(
                      color: PsPalette.amber,
                      fontWeight: FontWeight.w700,
                      fontSize: 15)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusTiles(PsColors c) {
    final s = _d.status!;
    final ramPct = (s.ramUsedGb != null &&
            s.ramTotalGb != null &&
            s.ramTotalGb! > 0)
        ? s.ramUsedGb! / s.ramTotalGb! * 100
        : null;
    final stale = !_d.isOnline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _tile(c, 'CPU', psFormatPercent(s.cpuPercent),
                  s.cpuPercent, PsPalette.orange, ''),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _tile(
                  c,
                  'RAM',
                  s.ramUsedGb == null ? '–' : '${psFormatGb(s.ramUsedGb)} GB',
                  ramPct,
                  PsPalette.amber,
                  s.ramTotalGb == null
                      ? ''
                      : "${psFormatGb(s.ramTotalGb)} GB'tan"),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _tile(
                  c,
                  s.diskLabel.isEmpty ? 'Disk' : 'Disk ${s.diskLabel}',
                  psFormatPercent(s.diskUsedPercent),
                  s.diskUsedPercent,
                  PsPalette.yellow,
                  ''),
            ),
          ],
        ),
        if (stale && s.updatedAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              'Son bilinen değerler · ${psRelativeTime(s.updatedAt)}',
              style: TextStyle(color: c.muted, fontSize: 11),
            ),
          ),
      ],
    );
  }

  Widget _tile(PsColors c, String label, String value, double? pct,
      Color barColor, String foot) {
    final f = pct == null ? 0.0 : (pct / 100).clamp(0.0, 1.0).toDouble();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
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
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: SizedBox(
              height: 4,
              child: LinearProgressIndicator(
                value: f,
                backgroundColor: c.border,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
          if (foot.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(foot,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.muted, fontSize: 11)),
          ],
        ],
      ),
    );
  }

  Widget _sectionTitle(PsColors c, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 8),
        child: Text(
          text.toUpperCase(),
          style: TextStyle(
            color: c.muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
      );

  List<Widget> _actions(PsColors c) {
    if (!_d.isOnline) return const [];
    final tiles = <Widget>[
      if (_d.has('lock'))
        _actionTile(c, Icons.lock_outline, 'Kilitle', () => psLock(context, _d)),
      if (_d.has('screen_off'))
        _actionTile(c, Icons.desktop_access_disabled_outlined, 'Ekranı kapat',
            () => psScreenOff(context, _d),
            accent: true),
      if (_d.has('media') || _d.has('volume'))
        _actionTile(c, Icons.music_note_outlined, 'Medya', _openMedia),
      if (_d.has('files'))
        _actionTile(c, Icons.upload_file, 'Dosya gönder',
            () => psSendFile(context, _d)),
      if (PsMirror.available(_d))
        AnimatedBuilder(
          animation: PsMirror.listenable,
          builder: (context, _) => _actionTile(
            c,
            PsMirror.icon(),
            PsMirror.label(),
            () => PsMirror.toggle(context, _d),
            accent: PsMirror.running,
            maxLines: 3,
            busy: PsMirror.busy.value,
          ),
        ),
    ];
    if (tiles.isEmpty) return const [];
    return [
      _sectionTitle(c, 'İşlemler'),
      GridView.count(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.95,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: tiles,
      ),
    ];
  }

  void _openMedia() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => PsMediaPage(device: _d),
    ));
  }

  Widget _actionTile(PsColors c, IconData icon, String label, VoidCallback onTap,
      {bool accent = false, int maxLines = 2, bool busy = false}) {
    final radius = BorderRadius.circular(16);
    final fg = accent ? PsPalette.amber : c.text;
    return Material(
      color: accent ? c.orangeTint : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
            color: accent
                ? (c.dark ? const Color(0xFF5A3A1E) : PsPalette.amber)
                : c.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (busy)
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                )
              else
                Icon(icon, size: 22, color: fg),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: maxLines,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: accent ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _powerRow(PsColors c) {
    if (!_d.isOnline || !_d.has('power')) return const [];
    return [
      _sectionTitle(c, 'Güç'),
      Row(
        children: [
          Expanded(
            child: _powerButton(
                c,
                'Uyku',
                () => _power('sleep', 'Uyku',
                    '${_d.displayName} uyku moduna alınsın mı?',
                    '${_d.displayName} uyku moduna alınıyor')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _powerButton(
                c,
                'Yeniden başlat',
                () => _power(
                    'restart',
                    'Yeniden başlat',
                    '${_d.displayName} 5 saniye içinde yeniden başlatılacak. '
                        'Kaydedilmemiş işler kaybolabilir.',
                    '${_d.displayName} yeniden başlatılıyor')),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _powerButton(
                c,
                'Kapat',
                () => _power(
                    'shutdown',
                    'Kapat',
                    '${_d.displayName} 5 saniye içinde kapatılacak. '
                        'Kaydedilmemiş işler kaybolabilir.',
                    '${_d.displayName} kapatılıyor')),
          ),
        ],
      ),
    ];
  }

  Widget _powerButton(PsColors c, String label, VoidCallback onTap) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: c.text,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panicButton(PsColors c) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: c.dark ? const Color(0xFF2A1414) : const Color(0xFFFDE8E4),
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: const BorderSide(color: PsPalette.danger, width: 1.5),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: _panic,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.warning_amber_rounded,
                  size: 20,
                  color: c.dark ? const Color(0xFFFF8A73) : PsPalette.danger),
              const SizedBox(width: 8),
              Text(
                'Panik: kilitle ve ekranı karart',
                style: TextStyle(
                  color: c.dark ? const Color(0xFFFF8A73) : PsPalette.danger,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
