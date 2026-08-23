class_name ResourceDB
extends RefCounted

# Kaynak tanim veritabani: id -> ResourceDef
const WOOD: ResourceDef = preload("res://data/resource_wood.tres")
const STONE: ResourceDef = preload("res://data/resource_stone.tres")
const FOOD: ResourceDef = preload("res://data/resource_food.tres")
const PLANK: ResourceDef = preload("res://data/resource_plank.tres")

static var _defs: Dictionary = {
	&"wood": WOOD,
	&"stone": STONE,
	&"food": FOOD,
	&"plank": PLANK,
}


static func get_def(id: StringName) -> ResourceDef:
	return _defs.get(id) as ResourceDef


static func has_def(id: StringName) -> bool:
	return _defs.has(id)


static func color_for(id: StringName) -> Color:
	var def := get_def(id)
	if def == null:
		return Color.MAGENTA
	return def.color


static func display_name(id: StringName) -> String:
	var def := get_def(id)
	if def == null:
		return "?"
	return def.display_name


static func all_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _defs:
		out.append(id)
	return out
