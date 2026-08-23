class_name MobileHud
extends Control

## Dokunmatik HUD: hız butonları (sağ üst), mod + bina butonları (alt bar).
## Tüm butonlar ButtonGroup'lu toggle; durum game tarafından set_*_ui ile yansıtılır.

signal speed_selected(speed: int)
signal mode_selected(mode: int)
signal building_selected(building_id: StringName)
signal save_pressed
signal load_pressed

const BTN_MIN_WIDTH := 64.0
const BTN_HEIGHT := 44.0
const FONT_SIZE := 15

# game.gd InputMode değerleriyle eşleşir (0=NORMAL, 1=HARVEST, 2=BUILD, 3=CANCEL)
const MODE_ENTRIES := [
	{"mode": 0, "label": "Sec"},
	{"mode": 1, "label": "Kes"},
	{"mode": 2, "label": "Insa"},
	{"mode": 3, "label": "Iptal"},
]

# BuildBlueprint BUILDING_DEFS id'leriyle eşleşir
const BUILDING_ENTRIES := [
	{"id": &"wall", "label": "Duvar"},
	{"id": &"floor", "label": "Zemin"},
	{"id": &"stockpile", "label": "Depo"},
	{"id": &"workshop", "label": "Atolye"},
	{"id": &"dam", "label": "Baraj"},
	{"id": &"stairs", "label": "Merdiven"},
]

var _speed_buttons: Dictionary = {}     # int(speed) -> Button
var _mode_buttons: Dictionary = {}      # int(mode) -> Button
var _building_buttons: Dictionary = {}  # StringName -> Button
var _build_row: HBoxContainer

var _speed_group := ButtonGroup.new()
var _mode_group := ButtonGroup.new()
var _build_group := ButtonGroup.new()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_speed_cluster()
	_build_bottom_bar()


# === KURULUM ===

func _build_speed_cluster() -> void:
	var box := HBoxContainer.new()
	box.name = "SpeedCluster"
	box.anchor_left = 1.0
	box.anchor_right = 1.0
	box.offset_left = -320.0
	box.offset_top = 10.0
	box.offset_right = -10.0
	box.offset_bottom = 10.0 + BTN_HEIGHT
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)

	var entries := [
		{"speed": 0, "label": "II"},
		{"speed": 1, "label": "1x"},
		{"speed": 2, "label": "2x"},
		{"speed": 3, "label": "3x"},
	]
	for e in entries:
		var btn := _make_button(e["label"])
		btn.toggle_mode = true
		btn.button_group = _speed_group
		btn.pressed.connect(_on_speed_pressed.bind(e["speed"]))
		box.add_child(btn)
		_speed_buttons[e["speed"]] = btn

	# ikinci satir: Kaydet / Yukle (Faz 4)
	var savebox := HBoxContainer.new()
	savebox.name = "SaveCluster"
	savebox.anchor_left = 1.0
	savebox.anchor_right = 1.0
	savebox.offset_left = -320.0
	savebox.offset_top = 10.0 + BTN_HEIGHT + 6.0
	savebox.offset_right = -10.0
	savebox.offset_bottom = 10.0 + BTN_HEIGHT * 2.0 + 6.0
	savebox.alignment = BoxContainer.ALIGNMENT_END
	savebox.add_theme_constant_override("separation", 6)
	savebox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(savebox)

	var save_btn := Button.new()
	save_btn.text = "Kaydet"
	save_btn.custom_minimum_size = Vector2(90, 34)
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.pressed.connect(func() -> void: save_pressed.emit())
	savebox.add_child(save_btn)
	var load_btn := Button.new()
	load_btn.text = "Yukle"
	load_btn.custom_minimum_size = Vector2(90, 34)
	load_btn.focus_mode = Control.FOCUS_NONE
	load_btn.pressed.connect(func() -> void: load_pressed.emit())
	savebox.add_child(load_btn)


func _build_bottom_bar() -> void:
	var panel := PanelContainer.new()
	panel.name = "BottomBar"
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.anchor_right = 1.0
	panel.offset_top = -(BTN_HEIGHT + 16.0)
	panel.offset_bottom = -8.0
	panel.offset_left = 8.0
	panel.offset_right = -8.0
	panel.add_theme_stylebox_override("panel", _make_panel_style())
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)

	for e in MODE_ENTRIES:
		var btn := _make_button(e["label"])
		btn.toggle_mode = true
		btn.button_group = _mode_group
		btn.pressed.connect(_on_mode_pressed.bind(e["mode"]))
		row.add_child(btn)
		_mode_buttons[e["mode"]] = btn

	var sep := VSeparator.new()
	row.add_child(sep)

	_build_row = HBoxContainer.new()
	_build_row.add_theme_constant_override("separation", 6)
	row.add_child(_build_row)

	for e in BUILDING_ENTRIES:
		var btn := _make_button(e["label"])
		btn.toggle_mode = true
		btn.button_group = _build_group
		btn.pressed.connect(_on_building_pressed.bind(e["id"]))
		_build_row.add_child(btn)
		_building_buttons[e["id"]] = btn


func _make_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(BTN_MIN_WIDTH, BTN_HEIGHT)
	btn.add_theme_font_size_override("font_size", FONT_SIZE)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _make_btn_style(Color(0.13, 0.13, 0.16, 0.9)))
	btn.add_theme_stylebox_override("hover", _make_btn_style(Color(0.2, 0.2, 0.25, 0.95)))
	# toggle açıkken (seçili) görünen stil
	btn.add_theme_stylebox_override("pressed", _make_btn_style(Color(0.25, 0.45, 0.7)))
	btn.add_theme_stylebox_override("hover_pressed", _make_btn_style(Color(0.3, 0.52, 0.78)))
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1))
	return btn


# === DURUM YANSITMA (game çağırır) ===

func set_speed_ui(speed: int) -> void:
	if _speed_buttons.has(speed):
		(_speed_buttons[speed] as Button).set_pressed_no_signal(true)


func set_mode_ui(mode: int) -> void:
	if _mode_buttons.has(mode):
		(_mode_buttons[mode] as Button).set_pressed_no_signal(true)


func set_building_ui(building_id: StringName) -> void:
	if _building_buttons.has(building_id):
		(_building_buttons[building_id] as Button).set_pressed_no_signal(true)


func set_build_row_visible(visible_now: bool) -> void:
	if _build_row != null:
		_build_row.visible = visible_now


# === SİNYALLER ===

func _on_speed_pressed(speed: int) -> void:
	speed_selected.emit(speed)


func _on_mode_pressed(mode: int) -> void:
	mode_selected.emit(mode)


func _on_building_pressed(building_id: StringName) -> void:
	building_selected.emit(building_id)


# === STİL ===

func _make_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.07, 0.6)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _make_btn_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(1)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb
