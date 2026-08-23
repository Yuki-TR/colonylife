# Bulgular — Mekanik Tutarlılık Auditi

> **DURUM: TÜM BULGULAR DÜZELTİLDİ (2026-08-23).** Aşağıdaki orijinal denetim raporunun
> sonunda düzeltme haritası var. Doğrulama: 11 test dosyası koşturuldu, tamamı geçti
> (job_system, economy, build_flow, input_cancel, save_load, autonomy, food_autonomy,
> raid, needs_behavior, day_night, migration, scene_smoke, hud_integration, milestone1).

Tarih: 2026-08-23 · Yöntem: 5 etiketli iş akışı (W-A…W-E), satır satır izleme.
Not: Task/sub-agent altyapısı bu oturumda arızalı olduğundan ("Expected string aggregate field sessionID")
aynı ayrım ana ajan tarafından simüle edildi; her bulgu dosya:satır kanıtlıdır.

## KÖK NEDENLER (mimari)

**K1 — `arrived_at_target` sinyali iki anlam taşıyor.**
`colonist.gd:_stop_moving()` (satır 339-346) hem "hedefe vardın" hem "yol bulunamadı/vazgeçildi"
durumunda emit ediyor (`move_to_cell` satır 108-110: yol boşsa anında `_stop_moving()`).
`game.gd:_on_colonist_arrived` bu sinyali iş ilerlemesi olarak yorumluyor → mesafe hiç kontrol edilmiyor.
Uzaktan-iş sınıfı bulguların (B2) ve bazı eşya tuhaflıklarının kökü budur.

**K2 — Rezervasyon tek kapıdan geçmiyor.**
Malzeme düşümü yalnızca `_unblock_material_jobs` içindeki `_reserve_cost` (game.gd:992-997) yapılıyor;
`_create_build_job` (game.gd:962) doğuşta stok yetiyorsa bayrağı false yapıp rezervi atlatıyor.

---

## BULGULAR (önem sırasıyla)

### B1 [YÜKSEK · Ekonomi] Stoku yeten inşaat BEDAVA oluyor
- `game.gd:962` — `needs_materials = not _stockpile_covers(cost)`; stok yetiyorsa `false`.
- `_reserve_cost` yalnızca `needs_materials == true` dallarında çağrılıyor (`game.gd:992-997`).
- Tamamlama yolunda (`_on_colonist_work_done` BUILD dalı, game.gd:1569-1571) hiçbir withdraw yok.
- Sonuç: depoda 2 odun varken tasarlanan duvar hiç odun harcamaz; stoksuz tasarlanıp sonra
  serbest kalan duvar ise öder. İki yol farklı davranıyor (testler yalnız stoksuz yolu kapsıyor,
  bkz. build_flow_test.gd:43-47).
- Beklenen: her BUILD, atama anında rezerve olmalı; iade yolu (`_on_job_cancelled`) zaten var.

### B2 [YÜKSEK · Fizik] Akın kaçışı işleri "uzaktan" bitiriyor
- `game.gd:350-354` — kaçış koşulu `state != MOVING`; WORKING'deki (kesen/inen/üreten) koloniste
  `move_to_cell(flee)` mevcut işi DURDURMADAN yol noktalarını değiştirir.
- Kaçış hücresine varınca `_on_colonist_arrived` (game.gd:1524+) `current_job`'a bakar:
  HARVEST/BUILD → else dalı → `start_working()` (game.gd:1552-1554) → kolonist ağacın/binanın
  YANINDA DEĞİLKEN iş tiklemeye devam eder; ağaç uzaktan kesilir, duvar uzaktan örülür,
  atolye uzaktan üretim yapar (PRODUCE da aynı daldadır).
- Ek tetik: `_flee_cell_for` (game.gd:358-374) ulaşılabilirlik testi yapmaz; ulaşılamaz hücre
  seçilirse `move_to_cell` anında `arrived` yayınlar (K1) → aynı sonuç.
- Beklenen: kaçış mekanizması mevcut işi askıya almalı/iptal etmeli; iş, hedef komşuluğu
  doğrulanmadan `WORKING`'e girmemeli (mesafe önkoşulu).

### B3 [YÜKSEK · Muhasebe] Yemek niyeti kesilirse yemek buharlaşır ("sürahi suyu")
- `game.gd:1460-1466` — yemek, depo MERKEZİNE yürümeye BAŞLARKEN depodan düşülüyor
  (`withdraw`), niyet sözlüğüne yazılıyor.
- Kesinti yolları: oyuncu sağ tık (`_manual_move` → `_personal_intents.erase`, game.gd:840),
  kolonist ölümü (game.gd:382), oyun yüklemesi (`_clear_dynamic_entities`, game.gd:1887;
  autosave çekildikten sonra o yemek hiç kimsede değil).
- Hiçbir yolda `stockpile.deposit(&"food", 1)` iadesi yok → sessiz kaynak kaybı.
- Beklenen: ya önce git + varınca düş (atomik tüketim), ya da niyet iptalinde iade.

### B4 [ORTA · Sürahi kalıbı] Taşırken kesilen işte eşya elde kalır / buharlaşır / yanlış teslim edilir
- İPTAL: sağ tık ile HAUL ortasında (eşya alınmış, depoya gidiyor) `_manual_move`
  (game.gd:839-847) işi iptal eder ama `carried_item` TEMİZLENMEZ → kolonist görünmez eşyayla
  gezmeye devam eder (kullanıcının "sürahi elde kalıyor" kalıbının birebir kendisi).
- ÖLÜM: taşırken ölürse `_on_colonist_died` eşyayı yok sayar → node ile birlikte buharlaşır.
- ZİNCİR HATASI: `carried_item`'li kolonisye yeni HAUL verilirse `_on_colonist_arrived`
  (game.gd:1548-1551) `has_carried_item()==true` gördüğü için "2. durak" sanip ESKİ eşyayı
  yeni işin hedef hücresine teslim eder; yeni işin gerçek eşyası yerde kalır, işler karışır.
- LOAD: taşınan eşya kaydedilir ama HAUL işi kaydedilmez → yükleme sonrası eşya sahipsiz
  kalır (teslimat zinciri kopuk).
- Beklenen: `cancel_current_job`/iptal yolları taşıyorsa `drop_carried()` + yere item spawn
  (veya depoya iade); ölümde aynı; HAUL teslimatı `item_id` eşleşmesiyle yapılmalı.

### B5 [ORTA · Kırık özellik] "Depo" binası duvara dönüşüyor, depolama eklemez
- UI'da mevcut: `mobile_hud.gd:29` ("Depo"), tuş 3 `&"stockpile"` seçer (game.gd:700-706).
- `_apply_building` (game.gd:1604-1618) `&"stockpile"` DALI YOK → default → STONE_WALL tile!
- `stockpile.add_cell` yalnız `_setup_stockpile_near`'da (game.gd:432,439) — oyuncu depo kurunca
  ne depolama alanı açılır ne de görsel depo olur; taş duvar çıkar.
- Ayrıca `built_buildings`'e kaydedilir; load sonrası da duvar olarak dirilir.

### B6 [ORTA · Ters hayalet] Emir işaretleri silinince işler yaşamaya devam eder
- ESC: `_clear_designations` (game.gd:878-881) SADECE liste temizler; kuyruktaki HARVEST/BUILD
  işleri sürer → ekranda işareti olmayan "görünmez emirler" çalışır (oyuncu iptal sanır).
- DESIGNATE modunda işaretli ağaca tekrar tık işareti KALDIRIR (toggle, game.gd:802-810) ama
  işi iptal ETMEZ → aynı ters-hayalet sonuç.
- Not: RimWorld'de Esc planlama modunu kapatır, designations kalır — burada sorun, işaretlerin
  silinip işlerin kalması (yarım davranış). Ya ikisi de kalmalı ya da ikisi de gitmeli.
- Ölüm yolu: hayalet X en fazla `_prune_stale_designations` periyodu (~0.5 sn) görünür — LOW.

### B7 [ORTA · Kayıt sadakati] Load sonrası rezervler çift ödetecek, saat kayboluyor
- Kayıt anında rezervli BUILD: odun çoktan düşülmüş, iş kaydedilMİYOR; load'da designation'dan
  YENİ iş kurulur (game.gd:1856-1857) → aynı maliyet bir daha rezerve edilir → çift ödeme
  (ilk ödeme buharlaşır).
- `day_time` / `day_count` save verisinde YOK (game.gd:1734-1748) → yükleme saati sıfırlar/atlar.
- Raid/göç sayaçları da kayıpsız (raid_active, _raid_timer, _migration_timer) → oturumlar arası
  zaman tutarsızlığı.

### B8 [DÜŞÜK · Veri hijyeni] `removed_object_cells` load'da çift ekleniyor
- `load_game` adım 2: `_remove_object(obj)` zaten append ediyor (game.gd:1694), ardından
  satır 1816 tekrar `removed_object_cells.append(rc)` → listede kopya birikir.

### B9 [DÜŞÜK · Önkoşul] Yerleşim kuralları eksik: suya duvar/zemin, ağacın üstüne bina
- `_can_place_building` (game.gd:1027-1038) yalnız dam/stairs kuralına bakar; wall/floor SUYA
  da kurulur (floor suyu kapatıp köprü yapar), WorldObject olan hücreye duvar tasarlanır →
  ağaç+duvar üst üste yaşar (kesilebilir, altında duvar).
- DESIGNATE_BUILD tıkı hücre doluluk kontrolü yapmaz (game.gd:813-820).

### B10 [DÜŞÜK · Çift iş] Aynı ağaca/hücreye ikinci iş açılabiliyor
- Dedupe yalnız PENDING işlere bakar (game.gd:855-861, 869-874); iş ASSIGNED/IN_PROGRESS olunca
  tekrar tıklama ikinci iş üretir → boşa işgücü. (Çift eşya spawn olmaz — TD-24 koruması
  `game.gd:1562-1567` ikincisini güvenle düşürüyor.)

### B11 [DÜŞÜK · Durum artığı] `_fight_target` temizlenmiyor
- `_manual_move` FIGHTING kolonisti MOVE'a çevirirken `_fight_target` null'lanmıyor
  (colonist.gd:155-160, 123-127) → ölü referans kalıntısı (şu an zararsız, riskli alışkanlık).

### D1 [TASARIM NOTU] Açlıkta ölüm/yaptırım yok (hunger 0'da kolonist yaşar);
uyku yerde uyuma (yatak yok — bilinçli v1); `fleeing_until` duvar-saati tabanlı (pause etkimesiz).

### D2 [ÖLÜ KOD] `JobManager.tick`, `get_assigned_job`, `cancel_all_for_colonist` hiç çağrılmıyor.
(Ölümdə `cancel_all_for_colonist` beklenirdi; şu an yalnız aktif iş iptal ediliyor.)

---

## TEMİZ ALANLAR (doğrulandı)
- HAUL normal akışta eşya muhasebesi tutarlı: pickup→world'den silme→teslim→deposit;
  hedef hücre dolarsa genel havuza fallback, kayıp yok (game.gd:1579-1587).
- TD-24 freed-hedef koruması çift kesimi güvenli yapıyor (game.gd:1562-1567).
- Standart iptalde rezerv iadesi doğru (game.gd:1591-1595).
- Pause'ta simülasyon tamamen donuyor (dt<=0 erken çıkış, colonist.gd:250-253).
- `set_cell_type` pathfinder solid bilgisini güncelliyor (world_grid.gd:235-241) — duvar sonrası
  yol bulma tutarlı.
- Stockpile deposit/withdraw toplam korunum sağlıyor (stockpile_zone.gd:69-123).
- Taşınan eşya save'e giriyor (game.gd:1749-1759).
- PRODUCE her zaman `needs_materials=true` doğar → rezerv yolu eksiksiz (game.gd:1022).
