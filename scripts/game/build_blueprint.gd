class_name BuildBlueprint
extends RefCounted

enum BuildingType {
	WALL,
	FLOOR,
	STOCKPILE,
	WORKSHOP,
	DAM,
	STAIRS,
}

const BUILDING_DEFS: Dictionary = {
	&"wall": {"type": BuildingType.WALL, "cost": {&"wood": 2}, "work_duration": 3.0, "blocks": true},
	&"floor": {"type": BuildingType.FLOOR, "cost": {&"wood": 1}, "work_duration": 2.0, "blocks": false},
	&"stockpile": {"type": BuildingType.STOCKPILE, "cost": {}, "work_duration": 1.0, "blocks": false},
	&"workshop": {
		"type": BuildingType.WORKSHOP, "cost": {&"wood": 5}, "work_duration": 5.0, "blocks": true,
		"inputs": {&"wood": 2}, "produces": &"plank", "produces_amount": 1, "produce_time": 3.0,
	},
	# Baraj: yalnizca SU uzerine kurulur; nehri bloklar (akis simu Faz sonrasi)
	&"dam": {"type": BuildingType.DAM, "cost": {&"wood": 3}, "work_duration": 4.0, "blocks": true, "requires_water": true},
	# Merdiven: dik kenari (|dh|>=2) olan hucreye kurulur; ucurum gecisi acar
	&"stairs": {"type": BuildingType.STAIRS, "cost": {&"wood": 2}, "work_duration": 2.0, "blocks": false, "requires_cliff": true},
}

var building_id: StringName
var cells: Array[Vector2i] = []


func _init(p_id: StringName = &"wall") -> void:
	building_id = p_id


func get_def() -> Dictionary:
	return BUILDING_DEFS.get(building_id, {})


func get_cost() -> Dictionary:
	return get_def().get("cost", {})


func get_work_duration() -> float:
	return get_def().get("work_duration", 2.0)


func is_blocking() -> bool:
	return get_def().get("blocks", false)


func add_cell(cell: Vector2i) -> void:
	if cell not in cells:
		cells.append(cell)


func remove_cell(cell: Vector2i) -> void:
	cells.erase(cell)


func clear() -> void:
	cells.clear()


static func get_available_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for key in BUILDING_DEFS:
		ids.append(key)
	return ids
