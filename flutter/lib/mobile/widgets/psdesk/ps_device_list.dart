import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../common.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import '../../../models/platform_model.dart';
import '../../../models/state_model.dart';
import 'ps_device_card.dart';
import 'ps_style.dart';

class _Entry {
  final Peer peer;
  final PeerTabIndex tab;
  _Entry(this.peer, this.tab);
}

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
  static const int _maxQueryIds = 200;

  String _filter = _all;
  Timer? _timer;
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
    ]);
    bind.mainLoadRecentPeers();
    bind.mainLoadFavPeers();
    if (!isWeb) bind.mainLoadLanPeers();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _queryOnlines(force: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    _appActive = state == AppLifecycleState.resumed;
    if (_appActive) _queryOnlines(force: true);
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
    final entries = _entries(abPeers);
    // Feature the first online device at the top.
    final featuredIndex = entries.indexWhere((e) => e.peer.online);
    if (featuredIndex > 0) {
      entries.insert(0, entries.removeAt(featuredIndex));
    }
    _visibleIds = entries.map((e) => e.peer.id).toList();
    WidgetsBinding.instance.addPostFrameCallback((_) => _queryOnlines());

    final chips = <Widget>[
      _chip(context, 'Tümü', _all),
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
                      key: ValueKey('${e.tab.name}-${e.peer.id}'),
                      peer: e.peer,
                      tab: e.tab,
                      featured: i == 0 && e.peer.online,
                    );
                  },
                ),
        ),
      ],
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
