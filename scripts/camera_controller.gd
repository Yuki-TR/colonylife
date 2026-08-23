class_name CameraController
extends Node2D

const MIN_ZOOM: float = 0.4
const MAX_ZOOM: float = 3.0
const ZOOM_STEP: float = 1.15

@export var default_zoom: float = 1.0
@export var target_path: NodePath

var _camera: Camera2D
var _zoom: float = 1.0

# 2 touch (pinch + iki parmak pan)
var _touch_positions: Dictionary = {}  # index(int) -> Vector2 (screen)
var _pinch_initial_distance: float = -1.0
var _pinch_initial_zoom: float = 1.0
var _pinch_focus_world: Vector2 = Vector2.ZERO
var _pinch_prev_center_screen: Vector2 = Vector2.ZERO

# Pan (orta veya sağ tuş, veya 1 parmak drag - NORMAL modda game yönlendirir)
var _panning: bool = false
var _pan_last_screen: Vector2 = Vector2.ZERO


func _ready() -> void:
	_camera = get_node_or_null(target_path) as Camera2D
	if _camera == null:
		push_warning("CameraController.target_path geçersiz")
		return
	_apply_zoom()


func set_default_zoom(z: float) -> void:
	default_zoom = clamp(z, MIN_ZOOM, MAX_ZOOM)
	_zoom = default_zoom
	if _camera != null:
		_apply_zoom()


func get_zoom() -> float:
	return _zoom


## Ekrandaki delta kadar kamera pan (içerik parmağı takip eder).
## game.gd, NORMAL moddaki tek parmak sürüklemeyi buraya yönlendirir.
func pan_by_screen(delta_screen: Vector2) -> void:
	if _camera == null or delta_screen == Vector2.ZERO:
		return
	_camera.global_position -= delta_screen / _zoom


func _unhandled_input(event: InputEvent) -> void:
	if _camera == null:
		return

	# ====== Mouse ======
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		# wheel zoom
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_apply_zoom_at_screen(get_viewport().get_mouse_position(), ZOOM_STEP)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_apply_zoom_at_screen(get_viewport().get_mouse_position(), 1.0 / ZOOM_STEP)
			return
		# pan start/stop (orta veya sağ tuş)
		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not _panning:
				_panning = true
				_pan_last_screen = mb.position
			elif not mb.pressed and _panning:
				_panning = false
			return

	if event is InputEventMouseMotion and _panning:
		var mm: InputEventMouseMotion = event
		var delta: Vector2 = mm.position - _pan_last_screen
		_pan_last_screen = mm.position
		_camera.global_position -= delta / _zoom
		return

	# ====== Touch (mobil) ======
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_touch_positions[st.index] = st.position
			# Pinch başlat: 2 touch var
			if _touch_positions.size() == 2:
				_pinch_initial_distance = _current_pinch_distance()
				_pinch_initial_zoom = _zoom
				_pinch_prev_center_screen = _current_pinch_focus_screen()
				var screen_focus: Vector2 = _current_pinch_focus_screen()
				_pinch_focus_world = _screen_to_world(screen_focus)
		else:
			_touch_positions.erase(st.index)
			if _touch_positions.size() < 2:
				_pinch_initial_distance = -1.0
		return

	if event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		_touch_positions[sd.index] = sd.position

		# Pinch aktif mi?
		if _touch_positions.size() == 2 and _pinch_initial_distance > 0.0:
			var new_distance: float = _current_pinch_distance()
			if new_distance > 1.0 and _pinch_initial_distance > 1.0:
				var ratio: float = new_distance / _pinch_initial_distance
				# Hedef zoom (clamp)
				var target_zoom: float = clamp(
					_pinch_initial_zoom * ratio, MIN_ZOOM, MAX_ZOOM
				)
				# Önce focus world sabit, kamera pozisyonunu önceki focus'a göre koru
				# Yöntem: yeni focus ekranda olduğu yere taşı
				var screen_focus: Vector2 = _current_pinch_focus_screen()
				var world_pos_at_focus_now: Vector2 = _screen_to_world(screen_focus)
				var diff: Vector2 = world_pos_at_focus_now - _pinch_focus_world
				_zoom = target_zoom
				_apply_zoom()
				_camera.global_position -= diff

			# İki parmak pan: merkez noktanın kayması kadar kamerayı kaydır
			var center_now: Vector2 = _current_pinch_focus_screen()
			_camera.global_position -= (center_now - _pinch_prev_center_screen) / _zoom
			_pinch_prev_center_screen = center_now
		else:
			# Tek parmak drag: game.gd mod semantiğine göre karar verir.
			# NORMAL -> game pan_by_screen()'e yönlendirir,
			# DESIGNATE_* -> rect seçimdir, buraya dokunulmaz.
			pass
		return


func _current_pinch_distance() -> float:
	if _touch_positions.size() < 2:
		return -1.0
	var values: Array = _touch_positions.values()
	return (values[0] - values[1]).length()


func _current_pinch_focus_screen() -> Vector2:
	if _touch_positions.size() < 2:
		return Vector2.ZERO
	var values: Array = _touch_positions.values()
	return (values[0] + values[1]) * 0.5


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var canvas_transform: Transform2D = get_viewport().get_canvas_transform()
	return canvas_transform.affine_inverse() * screen_pos


func _apply_zoom() -> void:
	_camera.zoom = Vector2.ONE * _zoom


func _apply_zoom_at_screen(screen_pos: Vector2, factor: float) -> void:
	# Önce ekrandaki noktanın world uzayı
	var world_pos: Vector2 = _screen_to_world(screen_pos)
	# Yeni zoom
	var new_zoom: float = clamp(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
	if abs(new_zoom - _zoom) < 0.001:
		return
	_zoom = new_zoom
	_apply_zoom()
	# Zoom sonrası ekrandaki world tekrar
	var new_world_pos: Vector2 = _screen_to_world(screen_pos)
	var diff: Vector2 = new_world_pos - world_pos
	_camera.global_position -= diff
