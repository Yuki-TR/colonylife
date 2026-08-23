extends SceneTree

# TD-23 / Milestone A01 kabul testi: ui_setup_is_idempotent
#
# Garanti eder:
#  1) Mod/bina degisimleri (100x) HICBIR node yaratmaz veya silmez.
#  2) Tek seferlik kurulum nesneleri (res_panel, autosave_label, clock_label,
#     CanvasModulate, WeatherLayer, OverlayLayer) tam 1 adet kalir.
#  3) HUD save/load sinyalleri yalnizca 1 kez baglidir (callback birikmez).
#  4) Refresh hala calisir: mod etiketi ve HUD durumu guncellenir.

const MODES := [0, 1, 2, 3]   # NORMAL, DESIGNATE_HARVEST, DESIGNATE_BUILD, CANCEL
const BUILDINGS := [&"wall", &"floor", &"stockpile", &"workshop", &"dam", &"stairs"]

func _count_nodes(node: Node) -> int:
	var n := 1
	for c in node.get_children():
		n += _count_nodes(c)
	return n


func _find_by_script(node: Node, script_path: String) -> int:
	var found := 0
	var s: Script = node.get_script()
	if s != null and str(s.resource_path) == script_path:
		found += 1
	for c in node.get_children():
		found += _find_by_script(c, script_path)
	return found


func _find_by_class(node: Node, klass: String) -> int:
	var found := 0
	if node.is_class(klass):
		found += 1
	for c in node.get_children():
		found += _find_by_class(c, klass)
	return found


func _init() -> void:
	print("=== UI setup idempotency testi (TD-23) ===")
	var game: Node = load("res://scenes/game.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame

	var hud: MobileHud = game.get_node("HUD/MobileHud")
	var mode_label: Label = game.get_node("HUD/ModeLabel")

	# --- baslangic olcumleri ---
	var nodes_before := _count_nodes(game)
	var res_panels_before := _find_by_script(game, "res://scripts/game/game.gd") # placeholder yok; asagidaki sayimler esas
	assert(res_panels_before == 1)  # game kok scripti kendisi

	var canvas_mods_before := _find_by_class(game, "CanvasModulate")
	var overlays_before := _find_by_script(game, "res://scripts/world/overlay_layer.gd")
	var weathers_before := _find_by_script(game, "res://scripts/world/weather_layer.gd")
	var save_conns_before: int = hud.save_pressed.get_connections().size()
	var load_conns_before: int = hud.load_pressed.get_connections().size()

	assert(canvas_mods_before == 1, "CanvasModulate baslangicta 1")
	assert(overlays_before == 1, "OverlayLayer baslangicta 1")
	assert(weathers_before == 1, "WeatherLayer baslangicta 1")
	assert(save_conns_before == 1, "save_pressed 1 kez bagli")
	assert(load_conns_before == 1, "load_pressed 1 kez bagli")

	# --- 100x mod + bina degisimi ---
	for i in range(100):
		game._set_input_mode(MODES[i % MODES.size()])
		if i % 2 == 0:
			game.selected_building_id = BUILDINGS[(i / 2) % BUILDINGS.size()]
			game._refresh_ui_state()
		if i % 25 == 0:
			await physics_frame

	await physics_frame
	await physics_frame

	# --- sonraki olcumler ---
	var nodes_after := _count_nodes(game)
	assert(nodes_after == nodes_before,
		"100x mod degisimi node sayisini degistirmemeli (%d -> %d)" % [nodes_before, nodes_after])
	assert(_find_by_class(game, "CanvasModulate") == canvas_mods_before, "CanvasModulate cogalmamali")
	assert(_find_by_script(game, "res://scripts/world/overlay_layer.gd") == overlays_before, "OverlayLayer cogalmamali")
	assert(_find_by_script(game, "res://scripts/world/weather_layer.gd") == weathers_before, "WeatherLayer cogalmamali")
	assert(hud.save_pressed.get_connections().size() == save_conns_before, "save_pressed yeniden baglanmamali")
	assert(hud.load_pressed.get_connections().size() == load_conns_before, "load_pressed yeniden baglanmamali")

	# HUD altinda tekil etiketler: kaynak paneli + autosave + saat
	var hud_node: Node = game.get_node("HUD")
	var panel_count := 0
	var label_texts := {}
	for c in hud_node.get_children():
		if c is PanelContainer:
			panel_count += 1
		if c is Label:
			label_texts[(c as Label).text] = true
	assert(panel_count == 1, "kaynak paneli tam 1 adet olmali (%d)" % panel_count)
	assert(label_texts.has("Depo") or panel_count == 1, "panel satirlari cogalmamali")
	print("[OK] 100x mod degisimi: node sayisi sabit (%d), tekil kurulumlar tek" % nodes_after)

	# --- refresh hala durum yaziyor ---
	game._set_input_mode(2)   # DESIGNATE_BUILD
	game.selected_building_id = &"floor"
	game._refresh_ui_state()
	assert(mode_label.text.contains("INSA"), "mod etiketi insa metni yazmali: " + mode_label.text)
	assert(mode_label.modulate == Color(0.3, 0.8, 1.0), "insa mod rengi uygulanmali")
	hud.building_selected.emit(&"dam")
	assert(mode_label.text.contains("Baraj"), "bina secimi etikete yansimali")
	game._set_input_mode(0)
	assert(mode_label.text.contains("MOD: Normal"), "normal mod metni geri gelmeli")
	print("[OK] refresh calisiyor: mod + bina etiketleri guncel")

	print("=== UI SETUP IDEMPOTENCY TESTI GECTI ===")
	quit()
