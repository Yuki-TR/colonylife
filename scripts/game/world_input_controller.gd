class_name WorldInputController
extends RefCounted

# Milestone B / B02: game.gd _unhandled_input boru hattinin OSM (input semantigi:
# tap/drag/mod tablosu, ROADMAP §6.4) bu controller'a tasindi.
# Kurallar:
#  - Klavye YALNIZCA kısayol (DON'T #7): birincil girdi fare/dokunmatik.
#  - emulate_mouse_from_touch=false -> fare ve dokunma yollari bagimsiz.
#  - Tap: bas->birak hareketi DRAG_THRESHOLD (8px) alti = komut; ustu jest.
#  - TD-14: surukleme SADECE sol tus basiliyken / parmak basiliyken baslar.
# Komut semantigi (_handle_click, _apply_rect_selection, _manual_move...) Game'de
# kalir; controller yalnizca JESTI tercume edip oyu nasil cagirir.

const DRAG_THRESHOLD: float = 8.0

var _g: Node = null   # GameSession (orchestrator)

# Fare surukleme durumu
var drag_start: Vector2 = Vector2.ZERO
var is_dragging: bool = false

# Touch gesture state (dokunmatik)
var touches: Dictionary = {}               # index -> Vector2 (screen)
var touch_tap_index: int = -1              # bekleyen tap adayinin touch index'i
var touch_tap_start: Vector2 = Vector2.ZERO
var touch_pan_active: bool = false         # NORMAL mod tek parmak pan
var touch_rect_active: bool = false        # DESIGNATE mod tek parmak rect secim
var touch_rect_start_world: Vector2 = Vector2.ZERO
var touch_rect_cur_world: Vector2 = Vector2.ZERO


func _init(game: Node = null) -> void:
	_g = game


## Yeni moda geciste (veya iptalde) yari kalan jestler sifirlanir.
func reset_gesture_state() -> void:
	is_dragging = false
	touch_tap_index = -1
	touch_pan_active = false
	touch_rect_active = false


func screen_to_world_pos(screen_pos: Vector2) -> Vector2:
	var canvas_transform: Transform2D = _g.get_viewport().get_canvas_transform()
	return canvas_transform.affine_inverse() * screen_pos


## Overlay'in soracagi surukleme onizleme uclari (fare veya touch rect).
func drag_preview_start() -> Vector2:
	if is_dragging:
		return screen_to_world_pos(drag_start)
	if touch_rect_active:
		return touch_rect_start_world
	return Vector2.ZERO


func drag_preview_end() -> Vector2:
	if is_dragging:
		return _g.get_global_mouse_position()
	if touch_rect_active:
		return touch_rect_cur_world
	return Vector2.ZERO


# === ANA GIRIS ===

func handle_unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_handle_key_input(event as InputEventKey)
		return

	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
		return

	if event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)
		return

	# Not: emulate_mouse_from_touch=false -> fare ve dokunma yollari bagimsiz.
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
		return

	if event is InputEventScreenDrag:
		_handle_touch_drag(event as InputEventScreenDrag)
		return


# === TOUCH GESTURES ===

func _handle_touch(st: InputEventScreenTouch) -> void:
	if st.pressed:
		touches[st.index] = st.position
		if touches.size() == 1:
			# ilk parmak: tap adayi
			touch_tap_index = st.index
			touch_tap_start = st.position
			touch_pan_active = false
			touch_rect_active = false
		else:
			# ikinci parmak geldi: tap/rect/pan iptal, pinch + pan'a devret
			touch_tap_index = -1
			touch_pan_active = false
			if touch_rect_active:
				touch_rect_active = false
				_g.redraw_overlays()
	else:
		touches.erase(st.index)
		if st.index == touch_tap_index:
			var moved := st.position.distance_to(touch_tap_start) > DRAG_THRESHOLD
			if not moved and not touch_rect_active:
				# TEMIZ TAP -> komut
				_g._handle_click(screen_to_world_pos(st.position))
			touch_tap_index = -1
		if touch_rect_active:
			touch_rect_active = false
			_g._apply_rect_selection(touch_rect_start_world, touch_rect_cur_world)
			_g.redraw_overlays()


func _handle_touch_drag(sd: InputEventScreenDrag) -> void:
	touches[sd.index] = sd.position

	# 2+ parmak: pinch zoom ve iki parmak pan CameraController'da; burada is yok.
	if touches.size() >= 2 or sd.index != touch_tap_index:
		return

	match _g.input_mode:
		_g.InputMode.NORMAL:
			# esik asilana dek bekle, sonra kamera pan
			if not touch_pan_active and sd.position.distance_to(touch_tap_start) > DRAG_THRESHOLD:
				touch_pan_active = true
			if touch_pan_active:
				_g.camera_ctrl.pan_by_screen(sd.relative)
		_g.InputMode.DESIGNATE_HARVEST, _g.InputMode.DESIGNATE_BUILD:
			if not touch_rect_active and sd.position.distance_to(touch_tap_start) > DRAG_THRESHOLD:
				touch_rect_active = true
				touch_rect_start_world = screen_to_world_pos(touch_tap_start)
			if touch_rect_active:
				touch_rect_cur_world = screen_to_world_pos(sd.position)
				_g.redraw_overlays()


# === KLAVYE KISAYOLLARI (birincil girdi DEĞİL; ayna) ===

func _handle_key_input(event: InputEventKey) -> void:
	match event.keycode:
		KEY_C:
			if _g.input_mode == _g.InputMode.CANCEL:
				_g._set_input_mode(_g.InputMode.NORMAL)
			else:
				_g._set_input_mode(_g.InputMode.CANCEL)
			_g.get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			# B6: Esc yalnizca moddan cikar. Emirler ve isaretler YASAMAYA DEVAM EDER
			# (RimWorld beklentisi) — isaret silinip isi yasanacak "ters hayalet" yasak.
			if _g.input_mode != _g.InputMode.NORMAL:
				_g._set_input_mode(_g.InputMode.NORMAL)
			else:
				_g._deselect_all()
			_g.get_viewport().set_input_as_handled()
		KEY_H:
			_g._set_input_mode(_g.InputMode.DESIGNATE_HARVEST)
			_g.get_viewport().set_input_as_handled()
		KEY_B:
			_g._set_input_mode(_g.InputMode.DESIGNATE_BUILD)
			_g.get_viewport().set_input_as_handled()
		KEY_SPACE:
			_g.time_manager.toggle_pause()
			_g._update_time_label()
			_g.get_viewport().set_input_as_handled()
		KEY_TAB:
			_g.time_manager.cycle_speed()
			_g._update_time_label()
			_g.get_viewport().set_input_as_handled()
		KEY_1:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"wall"
				_g._refresh_ui_state()
			else:
				_g.time_manager.set_speed(TimeManager.Speed.X1)
				_g._update_time_label()
			_g.get_viewport().set_input_as_handled()
		KEY_2:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"floor"
				_g._refresh_ui_state()
			else:
				_g.time_manager.set_speed(TimeManager.Speed.X2)
				_g._update_time_label()
			_g.get_viewport().set_input_as_handled()
		KEY_3:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"stockpile"
				_g._refresh_ui_state()
			else:
				_g.time_manager.set_speed(TimeManager.Speed.X3)
				_g._update_time_label()
			_g.get_viewport().set_input_as_handled()
		KEY_4:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"workshop"
				_g._refresh_ui_state()
			_g.get_viewport().set_input_as_handled()
		KEY_5:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"dam"
				_g._refresh_ui_state()
			_g.get_viewport().set_input_as_handled()
		KEY_6:
			if _g.input_mode == _g.InputMode.DESIGNATE_BUILD:
				_g.selected_building_id = &"stairs"
				_g._refresh_ui_state()
			_g.get_viewport().set_input_as_handled()


# === FARE ===

func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_start = event.position
			is_dragging = false
		else:
			if is_dragging:
				_handle_drag_end(event.position)
			else:
				# TD-20: gizli mouse bagimliligi yerine event pozisyonu
				# (test edilebilir + dokunmatik emulasyonuyla tutarli)
				_g._handle_click(screen_to_world_pos(event.position))
			is_dragging = false
	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var sel: Variant = _g._current_selection()
		if sel != null:
			var target_cell: Vector2i = _g.world.world_to_cell(_g.get_global_mouse_position())
			if _g.world.is_cell_inside(target_cell):
				_g._manual_move(sel as Colonist, target_cell)
		_g.get_viewport().set_input_as_handled()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	# TD-14 DUZELTME: Surukleme SADECE sol tus basilirken baslar.
	# Eskiden tus durumu kontrol edilmiyordu; tek tiklamadan sonra fareyi
	# gezdirmek "alan seciyorum" algisi yaratiyordu (imlecte dikdortgen geziyordu).
	# Kural (fare ve dokunmatik ayni):
	#   bas -> cek (<8px hareket)  = TEK TIK / komut
	#   basili tut + surukle (>=8px) = ALAN SECIMI
	if event.button_mask & MOUSE_BUTTON_MASK_LEFT == 0:
		return
	if _g.input_mode == _g.InputMode.NORMAL:
		return   # normal modda surukleme ile alan secilmez
	if not is_dragging:
		if event.position.distance_squared_to(drag_start) > DRAG_THRESHOLD * DRAG_THRESHOLD:
			is_dragging = true
			_g.redraw_overlays()


func _handle_drag_end(end_screen_pos: Vector2) -> void:
	_g._apply_rect_selection(screen_to_world_pos(drag_start), screen_to_world_pos(end_screen_pos))
