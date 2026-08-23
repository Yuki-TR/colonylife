extends SceneTree

# Faz 8 kabul: ana menu -> Yeni Oyun / Devam akislari headless dogrulama.
# Izolasyon: menu gercek res://saves dizinine DEGMEZ; save_dir uye degiskeni
# ile gecici user:// dizinine yonlendirilir (save_load_test akisi aynen izlenir:
# gercek game.save_game() ile kayit uretilir, load sonrasi durum karsilastirilir).

const TEMP_DIR := "user://menu_test_saves/"


func _wait(cond: Callable, max_frames: int) -> bool:
	var i := 0
	while i < max_frames:
		if cond.call():
			return true
		await physics_frame
		i += 1
	return cond.call()


func _wipe_temp_dir() -> void:
	var abs := ProjectSettings.globalize_path(TEMP_DIR)
	if DirAccess.dir_exists_absolute(abs):
		for f in DirAccess.get_files_at(abs):
			DirAccess.remove_absolute(abs + f)
	else:
		DirAccess.make_dir_recursive_absolute(abs)


func _make_menu() -> Control:
	# save_dir, _ready Devam kontrolunden ONCE set edilmeli.
	var menu: Control = load("res://scenes/main_menu.tscn").instantiate()
	menu.save_dir = TEMP_DIR
	root.add_child(menu)
	return menu


func _init() -> void:
	print("=== Ana menu testi ===")
	_wipe_temp_dir()

	# --- 1) Menu kurulur, butonlar var ---
	var menu := _make_menu()
	await physics_frame
	var new_btn: Button = menu.get_node("Layout/VBox/NewGameButton")
	var cont_btn: Button = menu.get_node("Layout/VBox/ContinueButton")
	var quit_btn: Button = menu.get_node("Layout/VBox/QuitButton")
	assert(new_btn != null and cont_btn != null and quit_btn != null, "uc buton var")
	assert(cont_btn.disabled, "kayit yokken Devam KAPALI olmali")
	print("[OK] menu kuruldu; bos dizinde Devam kapali")

	# --- 2) Gecici kayit uret: gercek oyun acip save_game() ---
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	game.stockpile.deposit(&"wood", 7)
	game.save_game(ProjectSettings.globalize_path(TEMP_DIR) + "manual.json")
	game.queue_free()
	await physics_frame
	await physics_frame

	# --- 3) manual.json varken Devam ACIK ---
	var menu2 := _make_menu()
	await physics_frame
	assert(not menu2.get_node("Layout/VBox/ContinueButton").disabled,
		"manual.json varken Devam ACIK olmali")
	print("[OK] kayit varken Devam acik")

	# --- 4) Devam akisi: Game agacta + kayit geri yuklendi ---
	menu2.get_node("Layout/VBox/ContinueButton").pressed.emit()
	var ok := await _wait(func():
		return current_scene != null and current_scene.name == "Game", 120)
	assert(ok, "Devam sonrasi Game current_scene olmali")
	var loaded: Node = current_scene
	await physics_frame
	await physics_frame
	assert(loaded.colonists.size() == 3, "yuklenen koloni 3 kisili olmali")
	assert(int(loaded.stockpile.inventory.get(&"wood", 0)) == 7,
		"kayittaki odun geri yuklenmeli")
	assert(current_scene.has_method("load_game"), "load_game API'si erisilebilir")
	assert(not is_instance_valid(menu2), "menu sahne degisiminde kaldirilmali")
	print("[OK] Devam: Game kuruldu, kayit birebir geri yuklendi")

	# --- 5) Yeni Oyun akisi: taze dunya ---
	loaded.queue_free()
	await physics_frame
	await physics_frame

	var menu3 := _make_menu()
	await physics_frame
	menu3.get_node("Layout/VBox/NewGameButton").pressed.emit()
	ok = await _wait(func():
		return is_instance_valid(current_scene) and current_scene.name == "Game", 120)
	assert(ok, "Yeni Oyun sonrasi Game current_scene olmali")
	await physics_frame
	await physics_frame
	assert(current_scene.colonists.size() == 3, "taze oyunda 3 kolonist olmali")
	assert(int(current_scene.stockpile.inventory.get(&"wood", 0)) < 7,
		"taze dunya onceki depoyu TASIMAMALI")
	current_scene.queue_free()
	print("[OK] Yeni Oyun: taze dunya + varsayilan 3 kolonist")

	# --- temizlik ---
	_wipe_temp_dir()

	print("=== TUM MENU TESTLERI GECTI ===")
	quit()
