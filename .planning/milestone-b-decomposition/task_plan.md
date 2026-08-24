# Task Plan — Milestone B: game.gd Decomposition

Kaynak: `docs/IMPLEMENTATION_PLAN.md` §3 Milestone B.
Hedef: `game.gd` (2102 satır) orchestrator'a dönüşür; gameplay implementasyonu
ayrı controller/sistem sınıflarına taşınır. Tümü sahneye bağlı, autoload DEĞİL.
Her çıkarım ayrı commit + test; mevcut davranış sözleşmesi korunur.

## Durum göstergesi
- [x] Plan kuruldu (2026-08-24)
- [x] B01 — SaveSystem çıkarımı (A04 mantığı `scripts/game/save_system.gd`'e)
- [ ] B02 — WorldInputController (input semantiği, tap/drag/mod tablosu)
- [ ] B03 — DesignationController (harvest/build designation durumu)
- [ ] B04 — RaidDirector (raid timer + spawn + tepki)
- [ ] B05 — MigrationDirector (göçmen periyodu)
- [ ] B06 — NeedDirector (kişisel ihtiyaç niyet zinciri tetikleyicisi)
- [ ] B07 — DevQaController (COLONY_SHOT / COLONY_REMOTE)
- [ ] B08 — game_events.gd event bus (sim → presentation köprüsü)
- [ ] B09 — HUD setup ayrımı (MobileHud + ColonistBar kurulum/refresh)
- [ ] Exit gate: game.gd gameplay implementasyonu içermez; testler yeşil; satır sayısı raporu

### İlk sinyaller (B08'de)
`building_completed`, `colonist_damaged`, `colonist_died`, `job_started/completed`,
`item_picked/dropped`, `crop_harvested`, `raid_started`.

## B01 — SaveSystem çıkarımı (detay)
Mevcut: `game.gd` 164-183 (SAVE_VERSION/SAVE_DIR/AUTOSAVE), 1845-2102
(save/load/migration/temizlik/hücre dönüşümleri), `_save_dir_abs` 180,
otomatik kayıt zamanlayıcısı 1210-1217, HUD save/load 1772-1784,
`main_menu.gd` 8-15 (SAVE_DIR duplikasyonu, TD-22 notu).

Tasarım:
- `scripts/game/save_system.gd` — `class_name SaveSystem extends RefCounted`
- Sahibi: SAVE_VERSION, SAVE_DIR, dosya I/O, JSON, v1→v2 migration, hücre
  array dönüşümleri, `_clear_dynamic_entities` çağrısı dahil TAM load akışı
  (game'in kamusal yardımcılarına `_game.` üzerinden erişir: `_generate_world`,
  `_apply_building`, `_spawn_colonist`, `_spawn_item`, `_remove_object`,
  `_get_tree_at`, `_confirm_*_designations`, `_update_time_label`, `_remote_log`,
  `stockpile`, `job_manager`, kökler vb.)
- `game.gd` ince fasad: `SAVE_VERSION`/`SAVE_DIR` alias const + `save_game`/
  `load_game` delegesi; autosave zamanlayıcısı game'de kalır (zaman döngüsünün
  parçası), kaydetmeyi SaveSystem üzerinden yapar.
- `main_menu.gd`: `DEFAULT_SAVE_DIR := SaveSystem.SAVE_DIR` (TD-22 duplikasyonu kapanır).

Korunacak sözleşmeler:
- `game.SAVE_VERSION == 2`, `game.SAVE_DIR == "user://saves/"` (save_identity_test:37-38)
- `game.save_game(path) -> Dictionary`, `game.load_game(path) -> bool` imzaları aynı
- v1 dosyalar hâlâ yüklenir; migration default'ları aynı
- ileri sürüm reddi davranışı aynı
- Save yükü alanları birebir aynı (testler key'leri kontrol ediyor)

Testler: save_load_test, save_identity_test, main_menu_test, night_work_test,
hud_integration_test (save/load yolları), tam suite.

## Protokol (IMPLEMENTATION_PLAN §4)
1. Aktif planı oku. 2. Korunacak sözleşmeleri listele. 3. En küçük adım.
4. Test → ilgili testler → tam suite. 5. Progress güncelle.
