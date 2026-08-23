class_name ColonistBar
extends Control

signal colonist_clicked(colonist: Node)

const BAR_HEIGHT_REST: float = 78.0
const BAR_HEIGHT_SELECTED: float = 100.0
const BAR_WIDTH: float = 60.0
const BAR_GAP: float = 6.0
const PORTRAIT_SIZE: float = 36.0
const NAME_HEIGHT: float = 18.0
const NEED_BAR_HEIGHT: float = 3.0
const NEED_BAR_GAP: float = 2.0
const NEED_BAR_BG_COLOR := Color(0.16, 0.16, 0.18)
const HUNGER_RED_THRESHOLD: float = 30.0

var colonist_buttons: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS  # bar DISINDA mouse dünyaya geçsin
	get_viewport().size_changed.connect(queue_redraw)
	if size.x <= 0 or size.y <= 0:
		size = get_viewport_rect().size
	if not resized.is_connected(_on_resized):
		resized.connect(_on_resized)
	queue_redraw()


func _on_resized() -> void:
	queue_redraw()


func register_colonist(c: Node) -> void:
	colonist_buttons.append({
		"colonist": c,
		"selected": false,
	})
	c.selected_changed.connect(_on_colonist_selected_changed)
	_on_resized()
	queue_redraw()


## Yukleme sonrasi portre listesini temizler (kolonist node'larina dokunmaz).
func clear_all() -> void:
	colonist_buttons.clear()
	queue_redraw()


## Olen kolonistin portresini kaldirir (Faz 6).
func remove_colonist(c: Node) -> void:
	for i in range(colonist_buttons.size()):
		if colonist_buttons[i]["colonist"] == c:
			colonist_buttons.remove_at(i)
			break
	queue_redraw()


func _on_colonist_selected_changed(is_selected: bool, c: Node) -> void:
	for entry in colonist_buttons:
		var other: Node = entry["colonist"]
		if other == c:
			entry["selected"] = is_selected
		else:
			entry["selected"] = false
			if other != null and other.selected:
				other.deselect()
	queue_redraw()


func click_colonist(c: Node) -> void:
	if c.selected:
		c.deselect()
	else:
		c.select()


func _draw() -> void:
	# Arka plan paneli (üst orta)
	var count: int = colonist_buttons.size()
	if count == 0:
		return
	var total_width: float = count * (BAR_WIDTH + BAR_GAP) - BAR_GAP
	var start_x: float = (size.x - total_width) * 0.5
	var panel_y: float = 8.0
	var panel_rect := Rect2(start_x - 8.0, panel_y, total_width + 16.0, BAR_HEIGHT_SELECTED)
	draw_rect(panel_rect, Color(0, 0, 0, 0.55), true)
	draw_rect(panel_rect, Color(1, 1, 1, 0.15), false, 1.0)

	var x: float = start_x
	for i in range(count):
		var entry: Dictionary = colonist_buttons[i]
		var c: Node = entry["colonist"]
		var selected: bool = entry["selected"]

		var y_offset: float = (BAR_HEIGHT_SELECTED - BAR_HEIGHT_REST) if selected else 0.0
		var btn_rect := Rect2(
			x,
			panel_y + y_offset,
			BAR_WIDTH,
			BAR_HEIGHT_REST
		)

		# bar background
		var bg := btn_rect
		draw_rect(bg, Color(0.12, 0.12, 0.14, 0.85), true)
		# selection outline
		var outline_color := Color(1.0, 0.85, 0.30, 1.0) if selected else Color(1.0, 1.0, 1.0, 0.25)
		var outline_w := 2.5 if selected else 1.0
		draw_rect(bg, outline_color, false, outline_w)

		# portre alanı
		var portrait_pos := Vector2(
			bg.position.x + (BAR_WIDTH - PORTRAIT_SIZE) * 0.5,
			bg.position.y + 8.0
		)
		_draw_portrait(portrait_pos, c, PORTRAIT_SIZE)

		# isim alanı
		var name_str: String = c.display_name if c != null else "?"
		var font := ThemeDB.fallback_font
		var font_size := 12
		var text_size := font.get_string_size(name_str, HORIZONTAL_ALIGNMENT_CENTER, -1.0, font_size)
		var text_pos := Vector2(
			bg.position.x + (BAR_WIDTH - text_size.x) * 0.5,
			bg.position.y + 8.0 + PORTRAIT_SIZE + 2.0
		)
		draw_string(font, text_pos, name_str, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(1, 1, 1, 0.95))

		# ihtiyaç barları (üstten alta: hunger, rest, mood); needs yoksa çizilmez
		if c != null and c.needs != null:
			_draw_need_bars(bg, c.needs, text_size.y)

		x += BAR_WIDTH + BAR_GAP


func _draw_need_bars(btn_bg: Rect2, needs: Object, text_h: float) -> void:
	var bar_y: float = btn_bg.position.y + 8.0 + PORTRAIT_SIZE + 2.0 + text_h + 2.0
	var bar_x: float = btn_bg.position.x + 5.0
	var bar_w: float = BAR_WIDTH - 10.0
	var ratios: Array[float] = [
		clampf(needs.hunger / ColonistNeeds.MAX, 0.0, 1.0),
		clampf(needs.rest / ColonistNeeds.MAX, 0.0, 1.0),
		clampf(needs.mood / ColonistNeeds.MAX, 0.0, 1.0),
	]
	# hunger: yeşilden kırmızıya; eşik altında tam kırmızı
	var hunger_color := Color(0.4, 0.85, 0.4).lerp(
		Color(0.9, 0.25, 0.25), clampf(1.0 - ratios[0], 0.0, 1.0)
	)
	if needs.hunger < HUNGER_RED_THRESHOLD:
		hunger_color = Color(0.9, 0.25, 0.25)
	var fill_colors: Array[Color] = [
		hunger_color,
		Color(0.35, 0.6, 0.9),   # rest
		Color(0.95, 0.8, 0.3),   # mood
	]
	for i in range(ratios.size()):
		draw_rect(Rect2(bar_x, bar_y, bar_w, NEED_BAR_HEIGHT), NEED_BAR_BG_COLOR, true)
		var fill_w: float = bar_w * ratios[i]
		if fill_w > 0.01:
			draw_rect(Rect2(bar_x, bar_y, fill_w, NEED_BAR_HEIGHT), fill_colors[i], true)
		bar_y += NEED_BAR_HEIGHT + NEED_BAR_GAP


func _draw_portrait(at: Vector2, c: Node, size_px: float) -> void:
	# Portre arka planı (siyah)
	var bg_rect := Rect2(at, Vector2(size_px, size_px))
	draw_rect(bg_rect, Color(0.05, 0.05, 0.05), true)

	if c == null:
		return

	# Kolonist body'selek color/eye/outline al, küçük ölçekte çiz
	var scale_factor: float = size_px / 32.0
	var center := at + Vector2(size_px, size_px) * 0.5
	var body_color: Color = c.body_color
	var outline_color: Color = c.outline_color
	var eye_color: Color = c.eye_color

	var body_rect := Rect2(
		center + Vector2(-12.0, -8.0) * scale_factor,
		Vector2(24.0, 24.0) * scale_factor
	)
	draw_rect(body_rect, body_color, true)
	draw_rect(body_rect, outline_color, false, max(1.0, 2.0 * scale_factor))

	var eye_y: float = body_rect.position.y + 8.0 * scale_factor
	draw_circle(center + Vector2(-4.0, 6.0) * scale_factor, 1.5 * scale_factor, eye_color)
	draw_circle(center + Vector2(4.0, 6.0) * scale_factor, 1.5 * scale_factor, eye_color)


func _gui_input(event: InputEvent) -> void:
	if not (
		(
			event is InputEventMouseButton
			and event.button_index == MOUSE_BUTTON_LEFT
			and event.pressed
		) or (
			event is InputEventScreenTouch and event.pressed
		)
	):
		return

	var local_pos: Variant = _get_local_position(event)
	if local_pos == null:
		return

	var hit_index := -1
	var count: int = colonist_buttons.size()
	if count == 0:
		accept_event()
		return
	var total_width: float = count * (BAR_WIDTH + BAR_GAP) - BAR_GAP
	var start_x: float = (size.x - total_width) * 0.5
	var panel_y: float = 8.0
	var x: float = start_x
	for i in range(count):
		var entry: Dictionary = colonist_buttons[i]
		var selected: bool = entry["selected"]
		var y_offset: float = (BAR_HEIGHT_SELECTED - BAR_HEIGHT_REST) if selected else 0.0
		var btn_rect := Rect2(
			x,
			panel_y + y_offset,
			BAR_WIDTH,
			BAR_HEIGHT_REST
		)
		if btn_rect.has_point(local_pos):
			hit_index = i
			break
		x += BAR_WIDTH + BAR_GAP

	if hit_index >= 0:
		var c: Node = colonist_buttons[hit_index]["colonist"]
		colonist_clicked.emit(c)
		accept_event()
	else:
		# Bar dışına tıklandı, event'i dünyaya geçsin
		pass


func _get_local_position(event: InputEvent) -> Variant:
	if event is InputEventMouseButton:
		return get_local_mouse_position()
	if event is InputEventScreenTouch:
		return get_global_transform_with_canvas().affine_inverse() * event.position
	return null
