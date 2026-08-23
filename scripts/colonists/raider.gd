class_name Raider
extends Node2D

## FAZ 6: akın düşmanı. Kenardan gelir, en yakın koloniste saldırır.

signal died(raider: Raider)

const SPEED := 84.0

var hp := 30.0
var dmg := 7.0
var _world: WorldGrid = null
var _target: Node2D = null
var _retarget_cd := 0.0
var _attack_cd := 0.0

var _waypoints: PackedVector2Array = PackedVector2Array()
var _seg_index := 0
var _seg_progress := 0.0


func setup(world: WorldGrid, cell: Vector2i) -> void:
	_world = world
	global_position = world.cell_to_world(cell)


func take_damage(dmg_taken: float) -> void:
	hp -= dmg_taken
	queue_redraw()
	if hp <= 0.0:
		died.emit(self)


func _physics_process(delta: float) -> void:
	if hp <= 0.0 or _world == null:
		return
	var dt := delta * 1.0   # raid dunyanin hizina uyar (game scale'i game tarafindan alir)
	if game_time_scale_getter != null:
		dt = delta * game_time_scale_getter.call()

	_retarget_cd -= dt
	_attack_cd -= dt

	if _target == null or not is_instance_valid(_target):
		_pick_target()
		if _target == null:
			return

	var dist := global_position.distance_to(_target.global_position)
	if dist > 36.0:
		if _retarget_cd <= 0.0:
			move_toward_target()
			_retarget_cd = 0.5
	else:
		if _attack_cd <= 0.0 and _target.has_method("take_damage"):
			_target.call("take_damage", dmg)
			_attack_cd = 1.2
		return

	_follow_waypoints(dt)
	queue_redraw()


# game.gd baglar (kolonistlerin ayni zaman olceğini kullanması icin)
var game_time_scale_getter: Callable = Callable()


func move_toward_target() -> void:
	if _world == null or _target == null:
		return
	var from_c := _world.world_to_cell(global_position)
	var to_c := _world.world_to_cell(_target.global_position)
	_waypoints = _world.get_smooth_path(from_c, to_c)
	if _waypoints.size() <= 1:
		_waypoints = PackedVector2Array()
		_seg_index = 0
		return
	if global_position.distance_squared_to(_waypoints[0]) < 4.0:
		_seg_index = 1
	else:
		_waypoints.insert(0, global_position)
		_seg_index = 1
	_seg_progress = 0.0


func _follow_waypoints(dt: float) -> void:
	if _seg_index >= _waypoints.size():
		return
	var step := SPEED * dt
	while true:
		var a: Vector2 = _waypoints[_seg_index - 1]
		var b: Vector2 = _waypoints[_seg_index]
		var seg_len := a.distance_to(b)
		if seg_len <= 0.001:
			_seg_index += 1
			if _seg_index >= _waypoints.size():
				return
			continue
		_seg_progress += step
		if _seg_progress < seg_len:
			global_position = a.lerp(b, _seg_progress / seg_len)
			return
		step = _seg_progress - seg_len
		_seg_index += 1
		if _seg_index >= _waypoints.size():
			global_position = b
			return


func _pick_target() -> void:
	var best: Node2D = null
	var best_d := INF
	for c in get_tree().get_nodes_in_group("colonists"):
		if not is_instance_valid(c):
			continue
		var col := c as Node2D
		var d := global_position.distance_squared_to(col.global_position)
		if d < best_d:
			best_d = d
			best = col
	_target = best


func _draw() -> void:
	if _world != null:
		draw_set_transform(Vector2(0, -_world.elev_lift_px(_world.world_to_cell(global_position))))
	# koyu figür + silah
	draw_rect(Rect2(-6, -10, 12, 18), Color(0.35, 0.15, 0.12))
	draw_circle(Vector2(0, -14), 5.0, Color(0.55, 0.30, 0.22))
	draw_line(Vector2(7, -8), Vector2(13, 2), Color(0.75, 0.75, 0.80), 2.5)
	# saglik barı
	var ratio: float = clamp(hp / 30.0, 0.0, 1.0)
	draw_rect(Rect2(-8, -22, 16, 3), Color(0.1, 0.05, 0.05), true)
	draw_rect(Rect2(-8, -22, 16 * ratio, 3), Color(0.9, 0.25, 0.2), true)
