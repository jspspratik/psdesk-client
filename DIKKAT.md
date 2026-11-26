# DIKKAT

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
