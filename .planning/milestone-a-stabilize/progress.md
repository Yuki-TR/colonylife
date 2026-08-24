# Progress — Milestone A: Stabilize

| Tarih | Adım | Durum | Not |
|---|---|---|---|
| 2026-08-23 | Plan kuruldu | ✅ | task_plan.md + findings.md yazıldı |
| 2026-08-24 | A00 Baseline | ✅ | 21/21 test PASS; tag `pre-refactor-baseline` @ 8471901; sonuçlar baseline_results.json |
| 2026-08-24 | A01 (TD-23) | ✅ | game.gd → _setup_ui_once/_connect_signals_once/_setup_overlay_once/_setup_dev_qa_once/_refresh_ui_state; 12 çağrı noktası refresh'e çevrildi; tests/ui_setup_test.gd (100x mod değişimi node sabit) |
| 2026-08-24 | A02 (TD-24) | ✅ | world_grid.gd → pick_visual_cell (ters projeksiyon + uçurum yüzü); game.gd tap/rect/cancel yolları buna bağlandı; tests/visual_pick_test.gd |
| 2026-08-24 | A03 (TD-25) | ✅ | grid_pathfinder.gd → can_transition tek hareket gerçeği; A* expansion + LOS aynı API'de; tests/path_transition_test.gd |
| 2026-08-24 | A04 (TD-26+TD-22) | ✅ | SAVE_VERSION=2, SAVE_DIR=user://saves/ (game+main_menu), colonist_id/hp/brave/traits/skills kaydedilir, _migrate_save_v1_to_v2, brave load'da artık zarlanmaz; tests/save_identity_test.gd |
| 2026-08-24 | A05 (TD-27) | ✅ | game.gd sim_delta + work_speed_modifier=light; colonist.gd modifier ayrımı (need/move/documented 1.0, work=ışık); tests/night_work_test.gd (bayrak + davranışsal ölçüm: gece iş 0.70x, ihtiyaç eşit) |
| 2026-08-24 | A06 Regresyon paketi | ✅ | ui_setup_test (idempotent) + save_identity_test (hp/brave/identity/carrying/raid/v1→v2) hepsi mevcut ve PASS |
| 2026-08-24 | Exit gate | ✅ | Tam suite 26/26 PASS (exit_gate_results.json); input_cancel runner'da TIMEOUT göründü ama tek başına exit=0 (runner artefaktı). save v2 geriye dönük yükleme PASS; UI 100x mod değişimi node sabit PASS |

# Milestone A — TAMAMLANDI
Bu kapsamın Definition of Done'ları karşılandı; sıradaki adım Milestone B (game.gd decomposition, IMPLEMENTATION_PLAN §3).

## Bulgular / karar notları
- Test harita şeması üretici sınırlarıyla uyumlulandi (komsu |dh|<=2); dh=3 güney-yükselişli
  basamakta kuzey hücre bandı neredeyse tamamen örünüyor → round-trip probe üst şeritten alınır.
- simplify_path waypoint sözleşmesi: ardışık nokta çiftlerinde can_transition DEĞİL line_of_sight beklenir.
- Raid save/load mevcut davranışı KORUNDU (raid devam eder, timer periyoda resetlenir) — davranış
  değişikliği B'nin RaidDirector'ına bırakıldı.

