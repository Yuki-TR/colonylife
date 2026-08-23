class_name WorldObject
extends Node2D

enum ObjectType {
	TREE,
	ROCK,
	BUSH,
}

signal harvested(obj: WorldObject)

@export var object_type: ObjectType = ObjectType.TREE
@export var harvest_work_duration: float = 3.0
@export var output_resource_id: StringName = &"wood"
@export var output_amount: int = 5

var cell: Vector2i = Vector2i.ZERO
var _world: WorldGrid = null
# Çalı gibi yumuşak nesneler hareketi engellemez
var blocks_movement: bool = true
var _color: Color = Color(0.2, 0.5, 0.15)
var _size: float = 28.0


func setup(p_type: ObjectType, p_cell: Vector2i, world: WorldGrid) -> void:
	object_type = p_type
	cell = p_cell
	_world = world
	global_position = world.cell_to_world(p_cell)
	match p_type:
		ObjectType.TREE:
			blocks_movement = true
			_color = Color(0.15, 0.45, 0.12)
			_size = 28.0
			harvest_work_duration = 3.0
			output_resource_id = &"wood"
			output_amount = 5
		ObjectType.ROCK:
			blocks_movement = true
			_color = Color(0.45, 0.42, 0.38)
			_size = 24.0
			harvest_work_duration = 4.0
			output_resource_id = &"stone"
			output_amount = 3
		ObjectType.BUSH:
			blocks_movement = false
			_color = Color(0.13, 0.36, 0.11)   # cimenden koyu -> ayirt edilir
			_size = 24.0
			harvest_work_duration = 2.0
			output_resource_id = &"food"
			output_amount = 3
	queue_redraw()


func _draw() -> void:
	# 2.5D: bulundugu hucrenin yuksekligi kadar yukari ciz (zemine otursun)
	if _world != null:
		draw_set_transform(Vector2(0, -_world.elev_lift_px(cell)))
	var half := _size * 0.5
	match object_type:
		ObjectType.TREE:
			# Gövde
			draw_rect(Rect2(-3, -half + 14, 6, 14), Color(0.4, 0.28, 0.12), true)
			# Taç
			draw_circle(Vector2(0, -half + 8), half * 0.7, _color)
		ObjectType.ROCK:
			draw_rect(Rect2(-half, -half * 0.6, _size, _size * 0.6), _color, true)
			draw_rect(Rect2(-half, -half * 0.6, _size, _size * 0.6), Color(0, 0, 0, 0.3), false, 1.0)
		ObjectType.BUSH:
			# golge + koyu yaprak + acik vurgu + belirgin meyveler (okunur yemek kaynagi)
			draw_circle(Vector2(1, 3), half * 0.9, Color(0, 0, 0, 0.28))
			draw_circle(Vector2(0, 0), half * 0.88, _color)
			draw_circle(Vector2(-4, -4), half * 0.55, _color.lightened(0.10))
			draw_arc(Vector2(0, 0), half * 0.88, 0, TAU, 22, Color(0.06, 0.16, 0.05), 1.8)
			for off in [Vector2(-5, -3), Vector2(4, -2), Vector2(-1, 5), Vector2(5, 4)]:
				draw_circle(off, 2.6, Color(0.80, 0.12, 0.08))
