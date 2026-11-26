import 'dart:async';

import 'package:flutter/material.dart';

import '../../../common.dart';
import '../../../consts.dart';
import '../../../models/platform_model.dart';
import '../../../models/server_model.dart';
import '../../pages/server_page.dart' show ScamWarningDialog;
import 'hub_client.dart';
import 'ps_hub_actions.dart';

/// "Ekranımı burada göster": starts this phone's screen sharing service (the
/// same flow as the "Share screen" page, so Android asks for MediaProjection
/// consent), then asks the Hub to make the PC connect to this phone with the
/// one-time password. While the service runs the same button stops it.
class PsMirror {
  PsMirror._();

  static const Duration _kMediaTimeout = Duration(seconds: 30);
  // The scam warning dialog has a countdown and starts the service itself,
  // so the user needs more time to get through the dialogs on that path.
  static const Duration _kDialogTimeout = Duration(seconds: 60);
  static const Duration _kPoll = Duration(milliseconds: 300);

  /// True while a start / stop flow runs (buttons ignore taps meanwhile).
  static final ValueNotifier<bool> busy = ValueNotifier<bool>(false);

  /// Rebuild trigger for the mirror buttons: service state and [busy].
  static final Listenable listenable =
      Listenable.merge([gFFI.serverModel, busy]);

  static bool get supported => isAndroid && !bind.isOutgoingOnly();

  static bool available(HubDevice d) =>
      supported && d.isOnline && d.has('view_screen');

  /// The share service is running (button shows "Yansıtmayı durdur").
  static bool get running => gFFI.serverModel.isStart;

  static String label() =>
      running ? 'Yansıtmayı durdur' : 'Ekranımı burada göster';

  static IconData icon() =>
      running ? Icons.stop_screen_share_outlined : Icons.cast;

  static Future<void> toggle(BuildContext context, HubDevice d) async {
    if (busy.value) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    busy.value = true;
    try {
      if (running) {
        await _stop();
        psShowSnack(messenger, 'Ekran yansıtma durduruldu');
      } else {
        await _start(context, messenger, d);
      }
    } finally {
      busy.value = false;
    }
  }

  static Future<void> _stop() async {
    await gFFI.serverModel.stopService();
    // Make the password that was sent to the PC useless.
    try {
      await bind.mainUpdateTemporaryPassword();
    } catch (e) {
      debugPrint('PS Desk: temporary password refresh failed: $e');
    }
  }

  static Future<bool> _waitFor(bool Function() cond, Duration timeout,
      {bool Function()? abort}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      if (cond()) return true;
      if (abort != null && abort()) return false;
      await Future.delayed(_kPoll);
    }
    return cond();
  }

  /// Makes the one-time password usable without tapping "accept" on the
  /// phone: only changes "click only" approval and "permanent password only"
  /// verification. Returns an error text when the settings are locked.
  static Future<String?> _ensurePasswordAccess() async {
    final sm = gFFI.serverModel;
    final approve = await bind.mainGetOption(key: kOptionApproveMode);
    if (approve == 'click') {
      if (isOptionFixed(kOptionApproveMode) == true) {
        return 'Bağlantılar yalnızca onayla kabul ediliyor (ayar kilitli)';
      }
      await sm.setApproveMode(defaultOptionApproveMode);
    }
    final method = await bind.mainGetOption(key: kOptionVerificationMethod);
    if (method == kUsePermanentPassword) {
      if (isOptionFixed(kOptionVerificationMethod) == true) {
        return 'Tek kullanımlık parola kapalı (ayar kilitli)';
      }
      await sm.setVerificationMethod(kUseBothPasswords);
    }
    await sm.updatePasswordModel();
    return null;
  }

  static Future<String> _temporaryPassword() async {
    var pw = await bind.mainGetTemporaryPassword();
    if (pw.isNotEmpty) return pw;
    try {
      await bind.mainUpdateTemporaryPassword();
    } catch (e) {
      debugPrint('PS Desk: temporary password refresh failed: $e');
    }
    final end = DateTime.now().add(const Duration(seconds: 5));
    while (pw.isEmpty && DateTime.now().isBefore(end)) {
      await Future.delayed(_kPoll);
      pw = await bind.mainGetTemporaryPassword();
    }
    return pw;
  }

  static Future<void> _start(BuildContext context,
      ScaffoldMessengerState? messenger, HubDevice d) async {
    const failText = 'Ekran paylaşımı başlatılamadı';
    final settingsError = await _ensurePasswordAccess();
    if (settingsError != null) {
      psShowSnack(messenger, settingsError, error: true);
      return;
    }

    final sm = gFFI.serverModel;
    var startedHere = false;
    if (!sm.isStart) {
      startedHere = true;
      final scamWarning = gFFI.userModel.userName.value.isEmpty &&
          bind.mainGetLocalOption(key: 'show-scam-warning') != 'N';
      try {
        if (scamWarning) {
          if (!context.mounted) return;
          // Same dialog as the share page; on "I Agree" it calls
          // toggleService() itself.
          await showDialog(
            context: context,
            builder: (_) => ScamWarningDialog(serverModel: sm),
          );
          if (!await _waitFor(() => sm.isStart, _kDialogTimeout)) {
            psShowSnack(messenger, failText, error: true);
            return;
          }
        } else {
          // Shows the start warning, then startService() on OK.
          await sm.toggleService();
          if (!sm.isStart) return; // cancelled by the user
        }
      } catch (e) {
        debugPrint('PS Desk: start service failed: $e');
        psShowSnack(messenger, failText, error: true);
        return;
      }
    }

    // MediaProjection consent ("Şimdi başlat"); a refusal stops the service.
    final ready = await _waitFor(
      () => sm.isStart && sm.mediaOk,
      _kMediaTimeout,
      abort: () => !sm.isStart,
    );
    if (!ready) {
      if (startedHere && sm.isStart) await _stop();
      psShowSnack(messenger, failText, error: true);
      return;
    }

    final id = (await bind.mainGetMyId()).replaceAll(' ', '');
    final password = await _temporaryPassword();
    if (id.isEmpty || password.isEmpty) {
      if (startedHere) await _stop();
      psShowSnack(
          messenger,
          id.isEmpty
              ? 'Bu telefonun ID\'si alınamadı'
              : 'Tek kullanımlık parola alınamadı',
          error: true);
      return;
    }

    try {
      await PsHub.instance.command(d.id, 'view_screen', {
        'rustdesk_id': id,
        'password': password,
      });
      psShowSnack(messenger, 'Ekranın ${d.displayName}\'da açılıyor');
    } catch (e) {
      if (startedHere) await _stop();
      psShowSnack(
          messenger, e is HubException ? e.message : "Hub'a ulaşılamıyor",
          error: true);
    }
  }
}
