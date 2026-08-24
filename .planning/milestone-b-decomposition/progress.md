# Progress — Milestone B: game.gd Decomposition

| Tarih | Adım | Durum | Not |
|---|---|---|---|
| 2026-08-24 | Plan kuruldu | ✅ | B01-B09 kapsamı + B01 detayı |
| 2026-08-24 | B03 DesignationController | ✅ | `scripts/game/designation_controller.gd` — designation VERİSİ (harvest/build cells, selected_building_id) + rect/confirm/cancel/abort/prune + inşa kuralları + maliyet kapısı/rezervasyon taşındı; game facade property + delege metodlar (testler/overlay/SaveSystem sözleşmesi korundu). game.gd 1666→1510 satır. Suite 26/26 PASS. |
| 2026-08-24 | B02 WorldInputController | ✅ | `scripts/game/world_input_controller.gd` — jest durumu + tap/drag/klavye/fare/touch hattı tasındı; game facade: `_unhandled_input`, `_is_dragging` (getter), `_screen_to_world_pos`, `drag_preview_*`. Komut semantigi (click/rect/manual_move) game'de (B03 kapsami). `_g: Node` uzerinden `:=` tip cikarimi tuzaklari duzeltildi. Tam suite sekansel runner ile 26/26 PASS. |
| 2026-08-24 | B01 SaveSystem | ✅ | `scripts/game/save_system.gd` (RefCounted, tek sahip). game.gd -260 satır (2102→1840 civarı) ince fasad + const alias. main_menu SAVE_DIR duplikasyonu kapandı (SaveSystem.SAVE_DIR). Basilan tuzak: SaveSystem icin `_g`: Node oldugundan `:=` tip cikarimi YASAK (acik tip sart); `_save_dir_abs` game'de fasad olarak kaldi (testler cagiriyor). Tam suite 26/26 PASS (runner'in Start-Job TIMEOUT'lari artefakt; tek basina kosunca yesil). |
