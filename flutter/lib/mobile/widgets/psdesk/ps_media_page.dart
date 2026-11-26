import 'package:flutter/material.dart';

import '../../../common.dart';
import 'hub_client.dart';
import 'ps_hub_actions.dart';
import 'ps_style.dart';

/// Media remote for one Hub device: prev / play-pause / next, volume and a
/// "turn the screen off" helper. The Hub has no now-playing info, so only
/// the controls are shown.
class PsMediaPage extends StatelessWidget {
  final HubDevice device;

  const PsMediaPage({Key? key, required this.device}) : super(key: key);

  void _media(BuildContext context, String key, String ok) =>
      psRunHubCommand(context, device, 'media', args: {'key': key}, okText: ok);

  void _volume(BuildContext context, String op, String ok) =>
      psRunHubCommand(context, device, 'volume', args: {'op': op}, okText: ok);

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    final hasMedia = device.has('media');
    final hasVolume = device.has('volume');
    final hasScreenOff = device.has('screen_off');
    return Scaffold(
      backgroundColor: c.bg,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.1),
            radius: 1.2,
            colors: [
              c.dark ? const Color(0xFF3A2014) : c.orangeTint,
              c.bg,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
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
                          Text('Medya kumandası',
                              style: TextStyle(
                                  color: c.textSecondary, fontSize: 12)),
                          Text(
                            device.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.text,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (hasMedia) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _roundButton(c, Icons.skip_previous_rounded, 'Önceki', 64,
                        () => _media(context, 'prev', 'Önceki parça')),
                    const SizedBox(width: 22),
                    _playButton(context),
                    const SizedBox(width: 22),
                    _roundButton(c, Icons.skip_next_rounded, 'Sonraki', 64,
                        () => _media(context, 'next', 'Sonraki parça')),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text('Oynat / Duraklat',
                      style: TextStyle(color: c.muted, fontSize: 12)),
                ),
              ],
              if (hasVolume) ...[
                const SizedBox(height: 32),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Row(
                    children: [
                      Expanded(
                        child: _volumeButton(c, Icons.volume_down_rounded,
                            'Ses -', () => _volume(context, 'down', 'Ses kısıldı')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _volumeButton(
                            c,
                            Icons.volume_off_rounded,
                            'Sessiz',
                            () => _volume(
                                context, 'mute', 'Sessiz açıldı/kapandı')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _volumeButton(c, Icons.volume_up_rounded,
                            'Ses +', () => _volume(context, 'up', 'Ses açıldı')),
                      ),
                    ],
                  ),
                ),
              ],
              if (!hasMedia && !hasVolume)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'Bu cihaz medya kontrolünü desteklemiyor.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.muted),
                  ),
                ),
              const Spacer(),
              if (hasScreenOff)
                Container(
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: c.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.monitor,
                          size: 20, color: PsPalette.yellow),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${device.displayName} ekranını kapat, '
                          'müzik çalmaya devam etsin',
                          style:
                              TextStyle(color: c.textSecondary, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 36,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: c.raised,
                            foregroundColor: c.text,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => psScreenOff(context, device),
                          child: const Text('Ekranı kapat',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roundButton(PsColors c, IconData icon, String tooltip, double size,
      VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Icon(icon, size: 34, color: c.text),
          ),
        ),
      ),
    );
  }

  Widget _playButton(BuildContext context) {
    return Tooltip(
      message: 'Oynat / Duraklat',
      child: SizedBox(
        width: 88,
        height: 88,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [PsPalette.orange, PsPalette.red],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () =>
                  _media(context, 'play_pause', 'Oynat / duraklat gönderildi'),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_arrow_rounded, size: 34, color: Colors.white),
                  Icon(Icons.pause_rounded, size: 28, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _volumeButton(
      PsColors c, IconData icon, String label, VoidCallback onTap) {
    final radius = BorderRadius.circular(16);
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
          height: 64,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 24, color: c.text),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}
