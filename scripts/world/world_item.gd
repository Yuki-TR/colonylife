class_name WorldItem
extends Node2D

@export var resource_id: StringName = &""
@export var amount: int = 1

const ITEM_SIZE: float = 12.0

var _color: Color = Color(0.6, 0.4, 0.2)
var _world: WorldGrid = null


func setup(p_resource_id: StringName, p_amount: int, cell: Vector2i, world: WorldGrid) -> void:
	resource_id = p_resource_id
	amount = p_amount
	_world = world
	global_position = world.cell_to_world(cell)


func set_display_color(c: Color) -> void:
	_color = c
	queue_redraw()


func _draw() -> void:
	# 2.5D zemin oturtma
	if _world != null:
		draw_set_transform(Vector2(0, -_world.elev_lift_px(_world.world_to_cell(global_position))))
	var half := ITEM_SIZE * 0.5
	draw_rect(Rect2(-half, -half, ITEM_SIZE, ITEM_SIZE), _color, true)
	draw_rect(Rect2(-half, -half, ITEM_SIZE, ITEM_SIZE), Color(0, 0, 0, 0.5), false, 1.0)
