# Findings — Milestone A: Stabilize

## Ortam
- Godot binary: `C:\Users\tr\Documents\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe`
- Test komutu: `<godot_console> --headless --path "proje kökü" --script res://tests/<test>.gd`
- Testler `extends SceneTree` + `_init()` + assert + `quit()` konvansiyonu.
- Git: son commit 8471901 (audit fix'leri). Çalışma ağacında doküman/asset değişiklikleri var (bu task ile ilgisiz).

## Kod kanıtları (doğrulandı)

### TD-23 — game.gd:476-574 `_update_mode_label()`
- Her çağrıda: `res_panel = PanelContainer.new()` + satır Label'ları + `$HUD.add_child`,
  `autosave_label = Label.new()`, `canvas_mod = CanvasModulate.new()`, `overlay = OverlayLayer.new()`,
  `clock_label = Label.new()` yeniden yaratılır.
- `mobile_hud.save_pressed.connect(_on_hud_save)` + load_pressed her çağrıda YENIDEN bağlanır.
- weather_layer'da tek guard var (`if weather_layer == null:`).
- Çağrı noktaları: `_ready`, `_set_input_mode`, `_on_hud_building`, `_confirm_*_designations`
  civarı (grep: 10+ nokta).
- `_ready()` zaten mobile_hud.set_speed/mode/building_ui çağırıyor → setup/refresh bölünebilir.
- NOT: `_shot_path`/COLONY_REMOTE kurulumu da bu fonksiyonun içinde → once-only kısma taşınmalı.
- mode_label text seçimi (match input_mode) saf refresh → refresh kısmında kalmalı.

### TD-24 — world_grid.gd
- Render: `pos.y = cell.y*32 - elev*ELEV_STEP(12)` (satır 114).
- Picking: `world_to_cell()` düz bölme (satır 221-225), lift yok.
- Kolonist hit-testi telafi ediyor: colonist.gd:94-99 (`contains_world_point` lift çıkarıyor).
- Tap→build/harvest designation yolu telafi ETMİYOR (game.gd input handler `world_to_cell` kullanıyor).

### TD-25 — grid_pathfinder.gd
- `_try_neighbor` (160-183): diagonal için iki ortogonal komşunun blocked + `_can_step(cur,orth)` kontrolü.
- `line_of_sight` (240-278): sadece ardışık çiftlerde `_can_step(prev,cur)` — Bresenham adımları
  DİKEY/YATAY; ama anchor→j atlaması çok hücreli sıçrama yapar ve aradaki köşe kesme kuralını denetlemez.
- `simplify_path`: greedy farthest-visible; LOS yanlış pozitif verirse bloklı köşeden kısalır.

### TD-26 — game.gd:1850-1856 + 216
- Save kolonist alanları: name/cell/body_color/needs/carried. hp, brave, kalıcı id YOK.
- `_spawn_colonist` (216): `c.brave = (randi() % 100) < 35` → load'da brave yeniden zarlanıyor.

### TD-22 — iki SAVE_DIR
- `game.gd:163`: `const SAVE_DIR := "res://saves/"`
- `main_menu.gd:8`: `const DEFAULT_SAVE_DIR := "res://saves/"`

### TD-27 — gece çarpanı
- game.gd:1198-1200: `var light := _light_factor(); c.game_time_scale = scale_f * light`
- colonist.gd:258: `dt = delta * game_time_scale` → needs.tick(dt), work tick, move step hepsi birden yavaşlar.

## Test envanteri (baseline)
job_system_test · economy_test · build_flow_test · input_cancel_test · save_load_test ·
autonomy_test · food_autonomy_test · raid_test · needs_behavior_test · day_night_test ·
migration_test · scene_smoke · smooth_path_test · elevation_test · hud_integration_test ·
main_menu_test · name_and_bar_test · resource_db_test · world_gen_test · milestone1_test ·
ux_feedback_test · movement_debug · camera_smoke · enum_inspect · test_grass_shot (görsel QA)

Not: `save_load_test.gd:67` `save_version == 1` assert eder → A04'te bilinçli güncellenecek
(v2 beklenen değer); bu "eski test kırıldı" değil, milestone'un tanımlı davranış değişikliğidir.
v1 dosya yükleme desteği korunacak (exit gate).

## A00 baseline sonuçları (2026-08-23, HEAD=8471901)
Tam çıktı: `baseline_results.json`. TÜM TESTLER GEÇTİ.

| Test | Durum | Not |
|---|---|---|
| autonomy_test | PASS | en yavaş test (~23 sn); ilk koşuda timeout sanıldı, direkt koşumda geçti |
| build_flow_test | PASS | |
| day_night_test | PASS | |
| economy_test | PASS | |
| elevation_test | PASS | |
| food_autonomy_test | PASS | |
| hud_integration_test | PASS | |
| input_cancel_test | PASS | |
| job_system_test | PASS | exit'te "1 ObjectDB instance leaked" uyarısı — ÖNCEDEN VAR, test hatası değil |
| main_menu_test | PASS | |
| migration_test | PASS | |
| milestone1_test | PASS | |
| name_and_bar_test | PASS | |
| needs_behavior_test | PASS | exit'te leak uyarıları — ÖNCEDEN VAR |
| raid_test | PASS | |
| resource_db_test | PASS | |
| save_load_test | PASS | save_version==1 assert'li (A04'te bilinçli güncellenecek) |
| scene_smoke | PASS | |
| smooth_path_test | PASS | |
| ux_feedback_test | PASS | |
| world_gen_test | PASS | |

Atlananlar (görsel QA/debug araçları, otomatik pass/fail üretimez): test_grass_shot,
camera_smoke, movement_debug, enum_inspect.

Tag: `pre-refactor-baseline` → 8471901.
