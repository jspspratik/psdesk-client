import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../common.dart';
import '../../../common/widgets/peer_card.dart';
import '../../../models/peer_model.dart';
import '../../../models/peer_tab_model.dart';
import 'hub_client.dart';
import 'ps_style.dart';

/// Shared Hub actions used by the home cards, the device detail page and the
/// media page. Each command shows its result in a snackbar.

void psShowSnack(ScaffoldMessengerState? messenger, String text,
    {bool error = false}) {
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(text),
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? PsPalette.danger : null,
    duration: Duration(seconds: error ? 4 : 2),
  ));
}

/// Sends [action] to [device]; returns true on success.
Future<bool> psRunHubCommand(
  BuildContext context,
  HubDevice device,
  String action, {
  Map<String, dynamic>? args,
  required String okText,
  bool quiet = false,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await PsHub.instance.command(device.id, action, args);
    if (!quiet) psShowSnack(messenger, okText);
    return true;
  } on HubException catch (e) {
    psShowSnack(messenger, e.message, error: true);
  } catch (e) {
    psShowSnack(messenger, "Hub'a ulaşılamıyor", error: true);
  }
  return false;
}

Future<bool> psConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool danger = false,
}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            confirmLabel,
            style: TextStyle(
              color: danger ? PsPalette.danger : PsPalette.orange,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  return res == true;
}

Future<void> psWake(BuildContext context, HubDevice d) async {
  final ok = await psRunHubCommand(context, d, 'wake',
      okText: '${d.displayName}: uyandırma paketi gönderildi');
  if (ok) PsHub.instance.refresh();
}

Future<void> psLock(BuildContext context, HubDevice d) =>
    psRunHubCommand(context, d, 'lock', okText: '${d.displayName} kilitlendi');

Future<void> psScreenOff(BuildContext context, HubDevice d) => psRunHubCommand(
    context, d, 'screen_off',
    okText: '${d.displayName}: ekran kapatıldı');

/// Panic: lock, then turn the screen off.
Future<void> psPanic(BuildContext context, HubDevice d) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final locked = d.has('lock')
      ? await psRunHubCommand(context, d, 'lock', okText: '', quiet: true)
      : true;
  if (!locked) return;
  if (!context.mounted) return;
  final dark = d.has('screen_off')
      ? await psRunHubCommand(context, d, 'screen_off', okText: '', quiet: true)
      : true;
  if (dark) {
    psShowSnack(messenger, '${d.displayName}: kilitlendi ve ekran kapatıldı');
  }
}

/// Opens a RustDesk remote desktop session to the device's RustDesk ID.
/// Uses the peer list entry (shared ab password etc.) when there is one.
void psConnectHub(BuildContext context, HubDevice d,
    {Peer? peer, PeerTabIndex? tab}) {
  if (peer != null && tab != null && peer.id == d.rustdeskId) {
    connectInPeerTab(context, peer, tab);
    return;
  }
  if (d.rustdeskId.isEmpty) {
    psShowSnack(ScaffoldMessenger.maybeOf(context),
        'Bu cihazın RustDesk ID\'si yok',
        error: true);
    return;
  }
  connect(context, d.rustdeskId);
}

/// Picks a file and sends it to the device's desktop / downloads folder.
Future<void> psSendFile(BuildContext context, HubDevice d) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final folder = await showModalBottomSheet<String>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListTile(
            title: Text('Dosya nereye gitsin?',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.desktop_windows_outlined),
            title: const Text('Masaüstü'),
            onTap: () => Navigator.of(ctx).pop('desktop'),
          ),
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: const Text('İndirilenler'),
            onTap: () => Navigator.of(ctx).pop('downloads'),
          ),
        ],
      ),
    ),
  );
  if (folder == null) return;
  FilePickerResult? picked;
  try {
    picked = await FilePicker.platform.pickFiles(withData: true);
  } catch (e) {
    psShowSnack(messenger, 'Dosya seçilemedi', error: true);
    return;
  }
  if (picked == null || picked.files.isEmpty) return;
  final file = picked.files.first;
  final bytes = file.bytes;
  if (bytes == null) {
    psShowSnack(messenger, 'Dosya okunamadı', error: true);
    return;
  }
  psShowSnack(messenger, '${file.name} gönderiliyor…');
  try {
    await PsHub.instance.client().uploadFile(
          d.id,
          fileName: file.name,
          bytes: bytes,
          folder: folder,
        );
    psShowSnack(messenger, '${file.name} gönderildi');
  } on HubException catch (e) {
    psShowSnack(messenger, e.message, error: true);
  }
}

/// Text + color for a Hub device state.
class PsHubState {
  final String text;
  final Color color;
  final Color bg;
  PsHubState(this.text, this.color, this.bg);

  factory PsHubState.of(HubDevice d, PsColors c) {
    if (d.isOnline) return PsHubState('Çevrimiçi', c.online, c.onlineBg);
    if (d.isSleeping) {
      return PsHubState('Uykuda · ${psRelativeTime(d.lastSeen)}',
          PsPalette.yellow, c.orangeTint);
    }
    return PsHubState(
        'Kapalı · son görülme ${psRelativeTime(d.lastSeen)}', c.muted, c.raised);
  }
}

String psFormatPercent(double? v) => v == null ? '–' : '%${v.round()}';

String psFormatGb(double? v) {
  if (v == null) return '–';
  return v >= 10 ? v.round().toString() : v.toStringAsFixed(1);
}
