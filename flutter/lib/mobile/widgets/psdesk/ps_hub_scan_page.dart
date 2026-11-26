import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';

import '../../../common.dart';

/// Hub eşleştirme QR'ından okunan bilgiler.
class PsHubPairing {
  final String? url;
  final String token;
  const PsHubPairing({this.url, required this.token});

  /// Desteklenen biçimler:
  /// - `psdesk-hub:{"url":"http://...","token":"..."}`
  /// - `psdesk://hub?url=...&token=...`
  /// - yalnız anahtar (43 karakterlik base64url metin)
  static PsHubPairing? parse(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    try {
      if (s.startsWith('psdesk-hub:')) {
        final m = jsonDecode(s.substring('psdesk-hub:'.length));
        if (m is Map && m['token'] is String) {
          final url = m['url'];
          return PsHubPairing(
              url: url is String && url.isNotEmpty ? url : null,
              token: (m['token'] as String).trim());
        }
        return null;
      }
      if (s.startsWith('psdesk://hub')) {
        final u = Uri.parse(s);
        final t = u.queryParameters['token'];
        if (t == null || t.isEmpty) return null;
        final url = u.queryParameters['url'];
        return PsHubPairing(
            url: url != null && url.isNotEmpty ? url : null, token: t.trim());
      }
    } catch (_) {
      return null;
    }
    if (RegExp(r'^[A-Za-z0-9_\-]{20,128}$').hasMatch(s)) {
      return PsHubPairing(token: s);
    }
    return null;
  }
}

/// Kamerayla Hub eşleştirme QR'ını okur; bulunca [PsHubPairing] ile geri döner.
class PsHubScanPage extends StatefulWidget {
  const PsHubScanPage({Key? key}) : super(key: key);

  @override
  State<PsHubScanPage> createState() => _PsHubScanPageState();
}

class _PsHubScanPageState extends State<PsHubScanPage> {
  final GlobalKey _qrKey = GlobalKey(debugLabel: 'PsHubQR');
  QRViewController? _controller;
  StreamSubscription? _sub;
  bool _done = false;

  @override
  void reassemble() {
    super.reassemble();
    if (isAndroid) {
      _controller?.pauseCamera();
    } else {
      _controller?.resumeCamera();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  void _onCreated(QRViewController controller) {
    setState(() => _controller = controller);
    _sub = controller.scannedDataStream.listen((data) {
      final code = data.code;
      if (_done || code == null) return;
      final p = PsHubPairing.parse(code);
      if (p == null) {
        showToast('Bu bir PS Desk Hub QR kodu değil');
        return;
      }
      _done = true;
      controller.pauseCamera();
      if (mounted) Navigator.of(context).pop(p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final area = (size.width < 400 || size.height < 400) ? 220.0 : 280.0;
    return Scaffold(
      appBar: AppBar(title: const Text('Hub QR kodunu okut')),
      body: Stack(
        children: [
          QRView(
            key: _qrKey,
            onQRViewCreated: _onCreated,
            overlay: QrScannerOverlayShape(
              borderColor: PsPalette.orange,
              borderRadius: 14,
              borderLength: 30,
              borderWidth: 8,
              cutOutSize: area,
            ),
            onPermissionSet: (ctrl, p) {
              if (!p) showToast('Kamera izni gerekli');
            },
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                "Monster'da Hub'ın eşleştirme QR kodunu aç ve kameraya göster.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
