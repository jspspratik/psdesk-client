# DIKKAT

## 2026-11-27 — PS Desk macOS (Apple Silicon) derlemesi, imzasız

**Yapılması gerekenler:**
- [ ] `PS Desk Derleme` iş akışını çalıştır; `aarch64-apple-darwin` işinin geçtiğini ve sürüme `rustdesk-1.5.3-aarch64.dmg` eklendiğini kontrol et (yerelde Mac derlemesi denenmedi).
- [ ] Mac'te dene: dmg'den `/Applications`'a kopyala, ilk açılışta Sistem Ayarları › Gizlilik ve Güvenlik › "Yine de Aç" (ya da `xattr -dr com.apple.quarantine /Applications/PSDesk.app`).
- [ ] Mac'te dene: Ekran Kaydı + Erişilebilirlik izinleri, servis kurulumu ("Yükle"), uzaktan bağlanma; Dock/menü adı "PS Desk", ikon doğru mu.
- [ ] Ad-hoc imza her derlemede değişir: güncellemeden sonra izinlerin yeniden istenip istenmediğine bak.

**Yapılanlar:**
- `build-for-macOS` açıldı: yalnız aarch64 (x86_64 matristen çıkarıldı); sertifika/notarize adımları `if: false`; dmg'den önce `codesign --force --deep --sign -` (ad-hoc); dmg mevcut "Publish DMG package" adımıyla aynı sürüme yükleniyor.
- macOS markası: `PSDesk.app` (PRODUCT_NAME = PSDesk, Swift modülü RustDesk kaldı), CFBundleName/DisplayName "PS Desk", kimlik `com.peakfirestudio.psdesk`, URL şeması `psdesk://`, telif Peakfire Studio, `AppIcon.icns` icon.svg'den.
- Hepsi `client-branding/marka_uygula.py` + `ikon_uret.py` içinde (idempotent).

## 2026-11-26 — Mobil ana ekran (PS Desk arayüzü, 1. tur)

**Yapılması gerekenler:**
- [ ] CI'da (Flutter 3.24.5) Android derlemesinin geçtiğini kontrol et (yerelde tam derleme yapılamadı; `flutter analyze` yeni kodda hata vermedi).
- [ ] Cihazda dene: ana ekran, ID yazıp bağlanma, "Bağlan" düğmesi, kart menüsü (uzun basma / "..." düğmesi: dosya aktarımı, yeniden adlandır, favori, sil).
- [ ] Cihazda dene: çevrimiçi/çevrimdışı rozetleri birkaç saniye içinde güncelleniyor mu?
- [ ] Cihazda dene: "Yerel ağ" ve adres defteri etiket çipleri (hesapla giriş yapılmışken).
- [ ] Ayarlar > Tema: Açık / Koyu / Sistem seçimleri doğru çalışıyor mu (mobilde varsayılan artık koyu).
- [ ] Açık temada ana ekranın okunaklı olduğunu kontrol et.

**Yapılanlar:**
- Peakfire paleti (`PsPalette`) eklendi; vurgu rengi turuncu. Koyu tema arka planları yalnız mobilde yeni palete geçti (masaüstü renkleri korunuyor). Mobilde tema hiç seçilmemişse varsayılan koyu.
- Mobil bağlantı sayfası yeniden tasarlandı: başlık (ikon + "PS Desk"), selamlama + "Cihazların", "Ara ya da ID yaz" alanı, grup çipleri (Tümü / Son / Sık kullanılanlar / Yerel ağ / Adres defteri + etiketler), cihaz kartları (platform, ad, ID, çevrimiçi durumu, "Bağlan", mevcut menü). İlk çevrimiçi cihaz öne çıkarılmış kart olarak gösteriliyor.
- Eski sekmeli liste "Tüm listeler" düğmesiyle hâlâ erişilebilir.
- Alt menü palete göre yeniden renklendirildi.
- Sahte veri (CPU/GPU sıcaklığı, kilit/gizlilik/medya düğmeleri) eklenmedi; bunlar için cihaz tarafında ajan gerekiyor.
