import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../common.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import '../../../models/platform_model.dart';
import '../../../models/state_model.dart';
import 'hub_client.dart';
import 'ps_device_card.dart';
import 'ps_style.dart';

class _Entry {
  final Peer peer;
  final PeerTabIndex tab;
  HubDevice? hub;
  bool hubOnly;
  _Entry(this.peer, this.tab, {this.hub, this.hubOnly = false});

  bool get online => hub != null ? hub!.isOnline : peer.online;
  String get key => hubOnly ? 'hub-${hub!.id}' : '${tab.name}-${peer.id}';
}

/// Placeholder peer for a Hub device that is not in any RustDesk list.
Peer _hubPeer(HubDevice d) => Peer.fromJson({
      'id': d.rustdeskId,
      'alias': d.name,
      'hostname': d.hostname,
    });

/// Group chips + device cards, built from RustDesk's existing peer models
/// (recent sessions, favorites, LAN discovery and the address book).
class PsDeviceList extends StatefulWidget {
  const PsDeviceList({Key? key}) : super(key: key);

  @override
  State<PsDeviceList> createState() => _PsDeviceListState();
}

class _PsDeviceListState extends State<PsDeviceList>
    with WidgetsBindingObserver {
  static const String _all = 'all';
  static const String _recent = 'recent';
  static const String _fav = 'fav';
  static const String _lan = 'lan';
  static const String _ab = 'ab';
  static const String _tagPrefix = 'tag:';
  static const String _hubGroupPrefix = 'hub:';
  static const int _maxQueryIds = 200;

  String _filter = _all;
  Timer? _timer;
  Timer? _hubTimer;
  bool _appActive = true;
  Set<String> _lastQueried = {};
  List<String> _visibleIds = [];
  late final Listenable _models;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _models = Listenable.merge([
      gFFI.recentPeersModel,
      gFFI.favoritePeersModel,
      gFFI.lanPeersModel,
      gFFI.abModel.peersModel,
      PsHub.instance,
    ]);
    bind.mainLoadRecentPeers();
    bind.mainLoadFavPeers();
    if (!isWeb) bind.mainLoadLanPeers();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _queryOnlines(force: true),
    );
    // PS Desk Hub: refresh the device list every 15 s while in foreground.
    _refreshHub();
    _hubTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _refreshHub(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _hubTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) {
      _queryOnlines(force: true);
      _refreshHub();
    }
  }

  void _refreshHub() {
    if (!mounted || !_appActive) return;
    if ((isAndroid || isIOS) && !stateGlobal.isInMainPage) return;
    if (!PsHub.instance.configured) return;
    PsHub.instance.refresh();
  }

  /// Ask the server which of the shown peers are online. Results arrive via
  /// the existing `callback_query_onlines` handlers of the peer models.
  void _queryOnlines({bool force = false}) {
    if (!mounted || !_appActive) return;
    if ((isAndroid || isIOS) && !stateGlobal.isInMainPage) return;
    if (_visibleIds.isEmpty) return;
    final ids = _visibleIds.take(_maxQueryIds).toSet();
    if (!force && setEquals(ids, _lastQueried)) return;
    _lastQueried = ids;
    bind.queryOnlines(ids: ids.toList(growable: false));
  }

  void _select(String filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    if (filter == _lan && !isWeb) {
      bind.mainDiscover();
      bind.mainLoadLanPeers();
    }
  }

  List<_Entry> _entries(List<Peer> abPeers) {
    final recent = gFFI.recentPeersModel.peers;
    final fav = gFFI.favoritePeersModel.peers;
    final lan = gFFI.lanPeersModel.peers;
    final res = <_Entry>[];
    final seen = <String>{};
    void addAll(List<Peer> peers, PeerTabIndex tab) {
      for (final p in peers) {
        if (p.id.isEmpty || seen.contains(p.id)) continue;
        seen.add(p.id);
        res.add(_Entry(p, tab));
      }
    }

    final hub = PsHub.instance;
    final hubDevices = hub.configured ? hub.devices : const <HubDevice>[];

    /// Finds the RustDesk peer entry for a Hub device (`rustdesk_id` ==
    /// peer id), or a placeholder card when there is none.
    _Entry hubEntry(HubDevice d) {
      if (d.rustdeskId.isNotEmpty) {
        for (final pair in [
          [recent, PeerTabIndex.recent],
          [fav, PeerTabIndex.fav],
          [abPeers, PeerTabIndex.ab],
          [lan, PeerTabIndex.lan],
        ]) {
          final peers = pair[0] as List<Peer>;
          for (final p in peers) {
            if (p.id == d.rustdeskId) {
              return _Entry(p, pair[1] as PeerTabIndex, hub: d);
            }
          }
        }
      }
      return _Entry(_hubPeer(d), PeerTabIndex.recent, hub: d, hubOnly: true);
    }

    if (_filter.startsWith(_hubGroupPrefix)) {
      final group = _filter.substring(_hubGroupPrefix.length);
      for (final d in hubDevices) {
        if (d.group == group) res.add(hubEntry(d));
      }
      return res;
    }

    if (_filter == _recent) {
      addAll(recent, PeerTabIndex.recent);
    } else if (_filter == _fav) {
      addAll(fav, PeerTabIndex.fav);
    } else if (_filter == _lan) {
      addAll(lan, PeerTabIndex.lan);
    } else if (_filter == _ab) {
      addAll(abPeers, PeerTabIndex.ab);
    } else if (_filter.startsWith(_tagPrefix)) {
      final tag = _filter.substring(_tagPrefix.length);
      addAll(
        abPeers.where((p) => p.tags.contains(tag)).toList(),
        PeerTabIndex.ab,
      );
    } else {
      addAll(recent, PeerTabIndex.recent);
      addAll(fav, PeerTabIndex.fav);
      addAll(abPeers, PeerTabIndex.ab);
    }
    if (hubDevices.isEmpty) return res;

    if (_filter == _all) {
      // All Hub devices first (online ones on top), then the remaining
      // RustDesk-only peers.
      final hubEntries = hubDevices.map(hubEntry).toList();
      final hubIds = hubDevices
          .map((d) => d.rustdeskId)
          .where((id) => id.isNotEmpty)
          .toSet();
      res.removeWhere((e) => hubIds.contains(e.peer.id));
      return [
        ...hubEntries.where((e) => e.online),
        ...hubEntries.where((e) => !e.online),
        ...res,
      ];
    }
    for (final e in res) {
      e.hub = hub.byRustdeskId(e.peer.id);
    }
    return res;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _models,
      builder: (context, _) => Obx(() {
        final abPeers = gFFI.abModel.currentAbPeers.toList();
        final tags = gFFI.abModel.currentAbTags.toList();
        return _buildBody(context, abPeers, tags);
      }),
    );
  }

  Widget _buildBody(
    BuildContext context,
    List<Peer> abPeers,
    List<String> tags,
  ) {
    // Drop a tag / address book filter that no longer exists.
    if ((_filter == _ab && abPeers.isEmpty) ||
        (_filter.startsWith(_tagPrefix) &&
            !tags.contains(_filter.substring(_tagPrefix.length)))) {
      _filter = _all;
    }
    final hub = PsHub.instance;
    final hubGroups = <String>[];
    if (hub.configured) {
      for (final d in hub.devices) {
        if (d.group.isNotEmpty && !hubGroups.contains(d.group)) {
          hubGroups.add(d.group);
        }
      }
    }
    // Keep a Hub group filter while the list is (re)loading; drop it only
    // once a loaded list no longer has that group.
    if (_filter.startsWith(_hubGroupPrefix) &&
        (!hub.configured ||
            (hub.updatedAt != null &&
                !hubGroups
                    .contains(_filter.substring(_hubGroupPrefix.length))))) {
      _filter = _all;
    }
    final entries = _entries(abPeers);
    // Feature the first online device at the top.
    final featuredIndex = entries.indexWhere((e) => e.online);
    if (featuredIndex > 0) {
      entries.insert(0, entries.removeAt(featuredIndex));
    }
    _visibleIds = entries
        .where((e) => e.peer.id.isNotEmpty)
        .map((e) => e.peer.id)
        .toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => _queryOnlines());

    final chips = <Widget>[
      _chip(context, 'Tümü', _all),
      for (final g in hubGroups)
        _chip(
          context,
          '${g.toUpperCase()} · ${hub.devices.where((d) => d.group == g).length}',
          '$_hubGroupPrefix$g',
        ),
      _chip(context, 'Son', _recent),
      _chip(context, 'Sık kullanılanlar', _fav),
      if (!isWeb) _chip(context, 'Yerel ağ', _lan),
      if (abPeers.isNotEmpty) _chip(context, 'Adres defteri', _ab),
      for (final tag in tags)
        _chip(
          context,
          '${tag.toUpperCase()} · ${abPeers.where((p) => p.tags.contains(tag)).length}',
          '$_tagPrefix$tag',
        ),
    ];

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            itemCount: chips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => chips[i],
          ),
        ),
        if (hub.configured && hub.error.isNotEmpty) _hubErrorBanner(context),
        Expanded(
          child: entries.isEmpty
              ? _buildEmpty(context)
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  itemCount: entries.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    return PsDeviceCard(
                      key: ValueKey(e.key),
                      peer: e.peer,
                      tab: e.tab,
                      featured: i == 0 && e.online,
                      hub: e.hub,
                      hubOnly: e.hubOnly,
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _hubErrorBanner(BuildContext context) {
    final c = PsColors.of(context);
    final hub = PsHub.instance;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PsPalette.danger.withOpacity(0.6)),
        ),
        child: Row(
          children: [
            const Icon(Icons.warning_amber_rounded,
                size: 18, color: PsPalette.danger),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hub.updatedAt == null
                    ? 'Hub: ${hub.error}'
                    : 'Hub: ${hub.error} · son veri '
                        '${psRelativeTime(hub.updatedAt)}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: c.textSecondary, fontSize: 12),
              ),
            ),
            IconButton(
              tooltip: 'Yeniden dene',
              visualDensity: VisualDensity.compact,
              icon: Icon(Icons.refresh, size: 18, color: c.muted),
              onPressed: () => hub.refresh(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, String label, String value) {
    final c = PsColors.of(context);
    final selected = _filter == value;
    final radius = BorderRadius.circular(18);
    return Material(
      color: selected ? PsPalette.orange : c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected ? BorderSide.none : BorderSide(color: c.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: () => _select(value),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              color: selected ? PsPalette.bg : c.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    final c = PsColors.of(context);
    String text;
    if (_filter == _fav) {
      text =
          'Sık kullanılan cihaz yok.\n'
          'Bir cihazın menüsünden sık kullanılanlara ekleyebilirsin.';
    } else if (_filter == _lan) {
      text = 'Yerel ağda cihaz bulunamadı.';
    } else if (_filter == _ab || _filter.startsWith(_tagPrefix)) {
      text = 'Bu grupta cihaz yok.';
    } else {
      text =
          'Henüz bağlandığın bir cihaz yok.\n'
          'Yukarıya bir ID yazıp bağlanabilirsin.';
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 40, 32, 16),
      children: [
        Icon(Icons.devices_other, size: 40, color: c.muted),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: c.muted, fontSize: 14, height: 1.4),
        ),
      ],
    );
  }
}
