extends SceneTree

# HUD <-> Game entegrasyon testi:
# MobilHud sinyallerinin game durumunu dogru guncelledigini dogrular.

func _init() -> void:
	print("=== HUD entegrasyon testi ===")

	var scene_packed: PackedScene = load("res://scenes/game.tscn")
	if scene_packed == null:
		print("[FAIL] Sahne yuklenemedi")
		quit(1)
		return

	var game: Node = scene_packed.instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var hud: MobileHud = game.get_node("HUD/MobileHud")
	if hud == null:
		print("[FAIL] MobileHud yok")
		quit(1)
		return

	# 1) Mod secimi: Kes (DESIGNATE_HARVEST = 1)
	hud.mode_selected.emit(1)
	assert(game.input_mode == 1, "Mod Kes olarak guncellenmeli")
	print("[OK] HUD mod sinyali -> game.input_mode")

	# 2) Insa moduna gecis + bina secimi
	hud.mode_selected.emit(2)
	hud.building_selected.emit(&"floor")
	assert(game.input_mode == 2, "Mod Insa olmali")
	assert(game.selected_building_id == &"floor", "Bina floor olmali")
	print("[OK] HUD bina sinyali -> selected_building_id")

	# 3) Hiz: pause (0)
	hud.speed_selected.emit(0)
	await physics_frame
	var tm = game.time_manager
	assert(tm.get_time_scale() == 0.0, "Pause'da time_scale 0 olmali")
	assert(game.colonists[0].simulation_delta == 0.0, "Pause'da kolonist kalp atisi 0 olmali (TD-27)")
	print("[OK] HUD hiz sinyali -> TimeManager + kolonist olcegi")

	# 4) Hiz: 2x
	hud.speed_selected.emit(2)
	await physics_frame
	assert(tm.get_time_scale() == 2.0, "2x'te scale 2 olmali")
	print("[OK] 2x hiz calisiyor")

	# 5) Esc ile normal moda donus hala calisiyor mu (klavye yolu simulasyonu)
	game._set_input_mode(0)
	assert(game.input_mode == 0, "Normal moda donulmeli")
	print("[OK] Mod sifirlama calisiyor")

	print("=== TUM HUD ENTEGRASYON TESTLERI GECTI ===")
	quit()
