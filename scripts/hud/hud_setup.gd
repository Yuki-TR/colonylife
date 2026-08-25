class_name HudSetup
extends RefCounted

# Milestone B / B09: HUD widget kurulumu + durum tazelemesi game.gd'den buraya
# tasindi. Kurulum (setup_once) YALNIZCA _ready()'de bir kez calisir ve node
# yaratir (TD-23); tazeleme (refresh_resource_rows / refresh_input_mode) hicbir
# node yaratmaz/baglamaz, yalnizca text/visible/modulate yazar.
# game yalnizca olusturulan referanslari tutar (res_panel, _res_rows,
# autosave_label, clock_label — testler/game kodu ayni erisimi korur) ve
# panel/etiket guncelleme cagrilarini buraya delege eder.

# Insa modu etiketinde Turkce bina adlari + yerlesim kisitlari
const BUILDING_TR := {
	&"wall": "Duvar", &"floor": "Zemin", &"stockpile": "Depo",
	&"workshop": "Atolye", &"dam": "Baraj", &"stairs": "Merdiven",
}
const BUILDING_HINT := {
	&"dam": " (sadece SUYA kurulur)",
	&"stairs": " (sadece DIK KENARA)",
}

# GameSession referansi (orchestrator).
# DIKKAT: `_g: Node` oldugundan `:=` tip cikarimi KULLANILMAZ (acik tip sart).
var _g: Node = null


func _init(game: Node = null) -> void:
	_g = game


## Bir kez: HUD widget'larini yaratir (kaynak paneli + etiketler) ve
## olusturduklarini game referanslarina yazar.
func setup_once() -> void:
	# kaynak paneli: baslik + her kaynak ayri satir (sol ust, mod etiketinin alti)
	_g.res_panel = PanelContainer.new()
	_g.res_panel.position = Vector2(10, 84)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.05, 0.07, 0.70)
	psb.set_corner_radius_all(5)
	psb.content_margin_left = 8.0
	psb.content_margin_right = 8.0
	psb.content_margin_top = 4.0
	psb.content_margin_bottom = 4.0
	_g.res_panel.add_theme_stylebox_override("panel", psb)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 0)
	_g.res_panel.add_child(vbox)
	var title := Label.new()
	title.text = "Depo"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	vbox.add_child(title)
	for id in ResourceDB.all_ids():
		var row := Label.new()
		row.add_theme_font_size_override("font_size", 14)
		vbox.add_child(row)
		_g._res_rows[id] = row
	var hud: Node = _g.get_node("HUD")
	hud.add_child(_g.res_panel)

	# oto-kayit gostergesi (kaynak panelinin alti)
	_g.autosave_label = Label.new()
	_g.autosave_label.position = Vector2(10, 226)
	_g.autosave_label.add_theme_font_size_override("font_size", 11)
	_g.autosave_label.add_theme_color_override("font_color", Color(0.7, 0.9, 0.7, 0.85))
	hud.add_child(_g.autosave_label)

	_g.clock_label = Label.new()
	_g.clock_label.position = Vector2(10, 196)
	_g.clock_label.add_theme_font_size_override("font_size", 13)
	_g.clock_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80))
	hud.add_child(_g.clock_label)


## Sik cagrilan durum tazelemesi: HICBIR node yaratmaz, HICBIR sinyal baglamaz.
func refresh_input_mode(mode: int, building_id: StringName) -> void:
	if _g.mobile_hud != null:
		_g.mobile_hud.set_mode_ui(mode)
		_g.mobile_hud.set_building_ui(building_id)
		_g.mobile_hud.set_build_row_visible(mode == 2)   # InputMode.DESIGNATE_BUILD

	if _g.mode_label == null:
		return
	match mode:
		0:   # InputMode.NORMAL
			_g.mode_label.text = "MOD: Normal | H=Kes B=Insa Esc=Cik"
			_g.mode_label.modulate = Color.WHITE
		1:   # InputMode.DESIGNATE_HARVEST
			_g.mode_label.text = "KESIM EMRI - Agaclarla tikla/surukle | Esc=Iptal"
			_g.mode_label.modulate = Color(1.0, 0.6, 0.3)
		2:   # InputMode.DESIGNATE_BUILD
			var bname: String = BUILDING_TR.get(building_id, str(building_id))
			var hint: String = BUILDING_HINT.get(building_id, "")
			_g.mode_label.text = "INSA: %s%s - kareye tikla | 1-6 Esc=Iptal" % [bname, hint]
			_g.mode_label.modulate = Color(0.3, 0.8, 1.0)
		_:   # InputMode.CANCEL
			_g.mode_label.text = "IPTAL MODU - isaretli agac/yapiya tikla veya surukle | C/Esc=Cik"
			_g.mode_label.modulate = Color(1.0, 0.45, 0.35)


## Depo icerigi paneli: her kaynak ayri satir, kaynak rengiyle.
func refresh_resource_rows() -> void:
	if _g.res_panel == null:
		return
	for id: StringName in _g._res_rows:
		var row: Label = _g._res_rows[id]
		var amount: int = int(_g.stockpile.inventory.get(id, 0))
		var def := ResourceDB.get_def(id)
		var nm: String = ResourceDB.display_name(id)
		if def != null and def.display_name_tr != "":
			nm = def.display_name_tr
		row.text = "%s: %d" % [nm, amount]
		row.add_theme_color_override(
			"font_color",
			Color(1, 1, 1, 0.55) if amount == 0 else Color(1, 0.98, 0.92)
		)


## Test/UI icin tek satir ozet.
func resource_summary_text() -> String:
	var parts: Array[String] = []
	for id: StringName in _g._res_rows:
		var row: Label = _g._res_rows[id]
		parts.append(row.text)
	return " | ".join(parts)
