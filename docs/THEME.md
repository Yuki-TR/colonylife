# ColonyLife — Tema Kimliği Paketi (THEME)

> Durum: **v0.1 kararı — değişebilir** · Oluşturma: 2026-08-22 (Faz 8)
> Bu belge isimlendirme, palet ve font kararlarını **karar belgesi** olarak tutar.
> Kod tarafındaki kalıcı konvansiyon ROADMAP §4/§5'tedir (İngilizce tanımlayıcı,
> magic string yok); buradaki kararlar onun ÜZERİNE yazılan içerik kimliğidir.

---

## 1. İsimlendirme Kuralları

### 1.1 Genel katman ayrımı
| Katman | Dil | Örnek | Nerede yaşar |
|---|---|---|---|
| Kod tanımlayıcısı | İngilizce | `harvest`, `build`, `stockpile` | her yer |
| Varlık id (StringName) | İngilizce, snake_case | `&"wood"`, `&"wall"` | blueprint/ResourceDef sabitleri |
| UI metni | Türkçe | "Duvar", "Depo", "Atolye" | `BUILDING_TR` sözlüğü, `display_name_tr` alanları |

Kural: id asla ekrana basılmaz; ekran metni daima TR sözlük/alan üzerinden geçer.
Bu, ROADMAP §8'deki "Arayüz dili TR/EN/i18n" açık kararına da hazırlıktır:
gün gelir i18n istenirse sadece bu sözlükler çoğalır, kod değişmez.

### 1.2 Kolonist adları
Mevcut uygulama `scripts/colonists/name_generator.gd` havuzudur. v0.1 kuralları:
- **Tek kelime**, ASCII güvenli (ç/ş/ğ/İ kullanılmaz — mobil font fallback riskini
  sıfırlar), Türkçe okunuşlu fantezi adlar (Imani, Lars, Torben tarzı).
- Havuza yeni ad eklerken: (1) tek kelime, (2) ASCII, (3) mevcut adlarla sesli
  benzerlik kontrolü (kulağa aynı gelen ad eklenmez).
- Benzersizlik motor tarafında çözülür: çakışan ada `-2`, `-3` soneki eklenir.
- Havuz biterse jenerik ad + sayı üretilir ("Settler-13"); oyun kırılmaz.
- Event/bina adları aynı felsefeyi izler: kısa Türkçe, tek-iki kelime
  ("Göçmen geldi", "Baraj", "Merdiven").

### 1.3 Event adlandırma (Faz 5+ için ön karar)
Event'ler kodda `StringName` id alır (`&"migrant_wave"`), HUD'da kısa Türkçe
cümle görür ("Yeni yüzler: 2 göçmen katıldı"). Uzun hikâye metni v0.x'e girmez.

---

## 2. Palet (tile tabanlı türetme)

Kaynak: `make_tiles.py` baz renkleri + proje ayarları. Bu hexler zaten oyunda;
yeni UI bunlarla uyumlu kalır. Yeni tile eklenirse satır ekleyerek büyütülür.

| Rol | Hex | RGB | Kaynak |
|---|---|---|---|
| Çimen | `#4A7636` | 74,118,54 | make_grass base |
| Toprak | `#705438` | 112,84,56 | make_dirt base |
| Su | `#305C8A` | 48,92,138 | make_water base |
| Kum | `#C2AC7A` | 194,172,122 | make_sand base |
| Ahşap (zemin laması ort.) | `#966C40` | 150,108,64 | wood_floor planks |
| Taş (duvar tuğlası) | `#807E84` | 128,126,132 | stone_wall brick base |
| UI arka plan | `#212B38` | 33,43,56 | project.godot default_clear_color |
| UI vurgu (amber) | `#F2CC4D` | 242,204,77 | overlay_layer bekleyen-inşa amberi Color(0.95,0.80,0.30) |
| UI metin (krem) | `#F2EBCC` | 242,235,205 | clock_label font_color |

Kullanım notları (v0.1):
- Ana menü arka planı `#212B38`, başlık/krem metin `#F2EBCC`; vurgu gerektiren
  tek öğe Devam butonu durumudur (disabled = gri, enabled = varsayılan tema).
- Amber yalnızca "dikkat/bekleme" anlamında kullanılır (TD-16 konvansiyonu);
  dekoratif amber kullanılmaz.

---

## 3. Font Kararı

**v0.1 kararı: Godot varsayılan fontu (Noto Sans) KALIR.**

Gerekçe:
1. **Türkçe kapsam:** Varsayılan font ğ/ş/İ/ç diakritiklerini tam kapsar.
   Pixel fontlarda (Pixelify vb.) TR glip eksikliği yaygındır; "ColonyLife"
   başlığı değil, HUD cümleleri ("MOD: Kes") riske girer.
2. **Mobil okunabilirlik @1280x720:** HUD etiketleri 16–20px'te varsayılan
   fontla net; canvas_items stretch + expand aspect ile küçük ekranda ölçek
   korunur. Pixel font geçişi ayrıca snap/filter ayarlarının yeniden
   doğrulanmasını gerektirir.
3. **APK boyutu/sıfır maliyet:** Gömülü font yok = export boyutu ve yükleme
   süresi etkilenmez (Android hedefi için bedava kazanım).

Geçiş planı (değişebilir): Android performans turunda (Faz 5 kabulü: 10
kolonist @ 2x, 50x50, ≥30 FPS gerçek cihazda) tek bir `Theme` kaynağı üzerinden
Kenney Fonts → Pixelify Sans sırasıyla denenir. Pixel fonta geçişte zorunlu
kontrol listesi: (a) tüm TR glipler mevcut mu, (b) nearest filtreyle bulanık
ölçekleme var mı, (c) 720p'de 14px altı etiket okunuyor mu.

---

## 4. Android Export & Cihaz Notu

- `export_presets.cfg` iskeleti EKLENDİ: tek preset "Android", paket adı
  placeholder `com.example.colonylife`, min/target SDK boş (= motor varsayılanı),
  gradle build kapalı, armeabi-v7a + arm64-v8a.
- Renderer Compatibility ve landscape zorunluluğu **preset'te değil proje
  ayarlarındadır** (`project.godot`: gl_compatibility, handheld orientation).
  `window/handheld/orientation` artık **0 (landscape)** — GDD ile hizalandı
  (entegrasyon turunda düzeltildi).
- **Gerçek cihaz profiler raporu donanım bekliyor:** Android build template'i
  ve fiziksel cihaz olmadan preset yalnızca sözdizimsel düzeyde doğrulanabilir.
  Cihaz gelince ROADMAP Faz 8'in "gerçek cihaz profiler raporu" maddesi
  kapanacak; THEME.md'nin bu bölümüne rapor bağlantısı eklenecek.

---

## 5. Açık Sorular

| Soru | Ne zaman | Not |
|---|---|---|
| Tema kimliği (uzay/ortaçağ/post-apok/ada) | Faz 6 başında | ROADMAP §8'den buraya bağlandı; palet o karara göre genişler |
| ~~`window/handheld/orientation` portrait mi kalsın?~~ | ✅ Çözüldü | `orientation=0` (landscape) yapıldı; headless süite 21/21 yeşil |
| Kayıt dizini `res://saves/` → `user://saves/` göçü | Export öncesi ŞART | Gerçek APK'da `res://` yazılabilir değildir; game.gd SAVE_DIR değişimi save_version etkilemez ama testleri de taşımak gerekir |
| Pixel font denemesinin zamanı | Android perf turundan sonra | Bölüm 3 geçiş planına bağlı |
| APK imzalama (keystore) kim yönetecek? | İlk release denemesinde | Placeholder paket adı `com.example.colonylife` o zamana kadar kalır |
