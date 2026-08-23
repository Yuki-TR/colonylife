class_name StockpileZone
extends RefCounted

## Depo bolgesi (Faz 3): hucre basi kapasite, en yakin bos kare, kismi kabul.

var cells: Array[Vector2i] = []
var capacity_per_cell: int = 10

# Toplam envanter: {resource_id: amount}
var inventory: Dictionary = {}
# Hucre dolulugu: Vector2i -> int
var cell_loads: Dictionary = {}


func add_cell(cell: Vector2i) -> void:
	if cell not in cells:
		cells.append(cell)
		if not cell_loads.has(cell):
			cell_loads[cell] = 0


func remove_cell(cell: Vector2i) -> void:
	cells.erase(cell)
	cell_loads.erase(cell)


func total_capacity() -> int:
	return cells.size() * capacity_per_cell


func total_load() -> int:
	var t := 0
	for c in cells:
		t += int(cell_loads.get(c, 0))
	return t


func has_space() -> bool:
	return cells.size() > 0 and total_load() < total_capacity()


## Verilen noktaya en yakin, dolmamis depo karesi; yoksa (-1,-1).
func get_nearest_free_cell(from_cell: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d := 999999999
	for c in cells:
		if int(cell_loads.get(c, 0)) >= capacity_per_cell:
			continue
		var dx := c.x - from_cell.x
		var dy := c.y - from_cell.y
		var d := dx * dx + dy * dy
		if d < best_d:
			best_d = d
			best = c
	return best


func get_center_cell() -> Vector2i:
	if cells.is_empty():
		return Vector2i(-1, -1)
	var sum := Vector2.ZERO
	for c in cells:
		sum += Vector2(c.x, c.y)
	sum /= float(cells.size())
	return Vector2i(roundi(sum.x), roundi(sum.y))


## Belirli hucreye yukleme; hucre doluysa false.
func deposit_to(cell: Vector2i, resource_id: StringName, amount: int) -> bool:
	if cell not in cells:
		return false
	var load_v := int(cell_loads.get(cell, 0))
	if load_v >= capacity_per_cell:
		return false
	var accept := mini(amount, capacity_per_cell - load_v)
	cell_loads[cell] = load_v + accept
	inventory[resource_id] = int(inventory.get(resource_id, 0)) + accept
	return accept == amount


## Serbest hucrelere sirayla dagitarak kabul eder; KABUL EDILEN miktarı doner.
func deposit(resource_id: StringName, amount: int) -> int:
	var remaining := amount
	for c in cells:
		if remaining <= 0:
			break
		var load_v := int(cell_loads.get(c, 0))
		var room := capacity_per_cell - load_v
		if room <= 0:
			continue
		var take := mini(room, remaining)
		cell_loads[c] = load_v + take
		remaining -= take
	var accepted := amount - remaining
	if accepted > 0:
		inventory[resource_id] = int(inventory.get(resource_id, 0)) + accepted
	return accepted


func withdraw(resource_id: StringName, amount: int) -> int:
	var current := int(inventory.get(resource_id, 0))
	var actual := mini(amount, current)
	if actual <= 0:
		return 0
	inventory[resource_id] = current - actual
	if int(inventory[resource_id]) <= 0:
		inventory.erase(resource_id)
	# doluluk azalt: en yuklu hucrelerden basa dogru
	var left := actual
	while left > 0:
		var fullest := Vector2i(-1, -1)
		var max_load := -1
		for c in cells:
			var l := int(cell_loads.get(c, 0))
			if l > max_load:
				max_load = l
				fullest = c
		if fullest.x < 0 or max_load <= 0:
			break   # tutarsizlik: envanter/doluluk ayriski
		var take := mini(max_load, left)
		cell_loads[fullest] = max_load - take
		left -= take
	return actual


func has_resource(resource_id: StringName, amount: int = 1) -> bool:
	return int(inventory.get(resource_id, 0)) >= amount


func to_dict() -> Dictionary:
	var cells_arr: Array = []
	var loads_arr: Array = []
	for c in cells:
		cells_arr.append([c.x, c.y])
		loads_arr.append([c.x, c.y, int(cell_loads.get(c, 0))])
	return {
		"cells": cells_arr,
		"inventory": inventory.duplicate(),
		"loads": loads_arr,
	}


func from_dict(d: Dictionary) -> void:
	cells.clear()
	cell_loads.clear()
	for arr in d.get("cells", []):
		var c := Vector2i(int(arr[0]), int(arr[1]))
		cells.append(c)
		cell_loads[c] = 0
	inventory = {}
	for id: String in d.get("inventory", {}):
		inventory[StringName(id)] = int(d["inventory"][id])
	for triple in d.get("loads", []):
		var key := Vector2i(int(triple[0]), int(triple[1]))
		if key in cells:
			cell_loads[key] = int(triple[2])
