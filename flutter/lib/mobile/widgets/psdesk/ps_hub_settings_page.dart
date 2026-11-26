import 'package:flutter/material.dart';

import '../../../common.dart';
import 'hub_client.dart';
import 'ps_hub_scan_page.dart';
import 'ps_style.dart';

/// "PS Desk Hub" settings: Hub address, access key and a connection test.
/// Values are stored in RustDesk's local options
/// (`psdesk-hub-url`, `psdesk-hub-token`).
class PsHubSettingsPage extends StatefulWidget {
  const PsHubSettingsPage({Key? key}) : super(key: key);

  @override
  State<PsHubSettingsPage> createState() => _PsHubSettingsPageState();
}

class _PsHubSettingsPageState extends State<PsHubSettingsPage> {
  late final TextEditingController _url;
  late final TextEditingController _token;
  bool _obscure = true;
  bool _testing = false;
  String _result = '';
  bool _resultOk = false;

  @override
  void initState() {
    super.initState();
    _url = TextEditingController(text: PsHub.instance.url);
    _token = TextEditingController(text: PsHub.instance.token);
  }

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await PsHub.instance.saveSettings(_url.text, _token.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Hub ayarları kaydedildi'),
      behavior: SnackBarBehavior.floating,
    ));
  }

  /// QR ile eşleştir: okut, alanları doldur, kaydet ve test et.
  Future<void> _scan() async {
    final p = await Navigator.of(context).push<PsHubPairing>(
      MaterialPageRoute(builder: (_) => const PsHubScanPage()),
    );
    if (p == null || !mounted) return;
    setState(() {
      if (p.url != null) _url.text = p.url!;
      _token.text = p.token;
    });
    await _save();
    await _test();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = '';
    });
    final client = HubClient(baseUrl: _url.text, token: _token.text.trim());
    String result;
    bool ok = false;
    try {
      final health = await client.health();
      final version = health['version']?.toString() ?? '';
      final hubName = health['hub']?.toString() ?? 'Hub';
      if (_token.text.trim().isEmpty) {
        result = '$hubName yanıt verdi${version.isEmpty ? '' : ' (v$version)'}.'
            '\nCihazları görmek için erişim anahtarını gir.';
      } else {
        final devices = await client.devices();
        final online = devices.where((d) => d.isOnline).length;
        result = '$hubName bağlı${version.isEmpty ? '' : ' (v$version)'}.'
            '\n${devices.length} cihaz, $online çevrimiçi.';
        ok = true;
      }
    } on HubException catch (e) {
      result = e.message;
    } catch (e) {
      result = "Hub'a ulaşılamıyor";
    }
    if (!mounted) return;
    setState(() {
      _testing = false;
      _result = result;
      _resultOk = ok;
    });
  }

  InputDecoration _decoration(PsColors c, String label, {Widget? suffix}) =>
      InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: c.muted),
        filled: true,
        fillColor: c.surface,
        suffixIcon: suffix,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: PsPalette.orange, width: 1.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = PsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(title: const Text('PS Desk Hub')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            'Hub, cihazlarının durumunu gösterir ve kilitleme, medya, '
            'güç gibi komutları iletir. Yalnız Tailscale ağı üzerinden çalışır.',
            style: TextStyle(color: c.muted, fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 16),
          PsGradientButton(
            label: 'QR ile eşleştir',
            icon: Icons.qr_code_scanner,
            height: 52,
            onPressed: _scan,
          ),
          const SizedBox(height: 8),
          Text(
            'ya da elle gir:',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            style: TextStyle(color: c.text),
            decoration: _decoration(c, 'Hub adresi'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _token,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.visiblePassword,
            style: TextStyle(color: c.text),
            decoration: _decoration(
              c,
              'Erişim anahtarı',
              suffix: IconButton(
                tooltip: _obscure ? 'Göster' : 'Gizle',
                icon: Icon(
                  _obscure ? Icons.visibility : Icons.visibility_off,
                  color: c.muted,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 20),
          PsGradientButton(
            label: 'Kaydet',
            icon: Icons.check,
            height: 48,
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: c.text,
                side: BorderSide(color: c.borderStrong),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _testing ? null : _test,
              icon: _testing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_error_rounded, size: 20),
              label: const Text(
                'Bağlantıyı test et',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          if (_result.isNotEmpty) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _resultOk ? c.onlineBg : c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _resultOk ? c.online : PsPalette.danger,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    _resultOk
                        ? Icons.check_circle_outline
                        : Icons.warning_amber_rounded,
                    color: _resultOk ? c.online : PsPalette.danger,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _result,
                      style: TextStyle(color: c.text, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Text(
            'Erişim anahtarı boşken Hub kullanılmaz; ana ekran yalnız '
            'RustDesk cihazlarını gösterir. Test, kaydetmeden önce de çalışır.',
            style: TextStyle(color: c.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }
}
