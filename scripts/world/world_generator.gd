class_name WorldGenerator
extends RefCounted

## Seed'li dunya uretici (Faz 1).
## Ayni seed -> birebir ayni harita. Uretim sonrasi spawn'dan BFS ile
## erisilebilirlik dogrulanir; kaynaklar yetersizse turetilmis yeni seed'le
## yeniden denenir (deterministik: attempt sayisi seed'den turetilir).

const ATTEMPT_LIMIT := 12

# Arazi lekeleri (random-walk blob)
const LAKE_COUNT := 3
const LAKE_MIN := 16
const LAKE_MAX := 34
const SAND_COUNT := 3
const SAND_MIN := 12
const SAND_MAX := 26
const DIRT_COUNT := 4
const DIRT_MIN := 12
const DIRT_MAX := 28

# Yukseklik (Faz 2B)
const HILL_COUNT := 5
const HILL_PEAK_MIN := 2
const HILL_PEAK_MAX := 4
const HILL_RADIUS_MIN := 3
const HILL_RADIUS_MAX := 6
const PEAK_ELEV_MAX := 4

# Nehirler
const RIVER_COUNT := 2
const RIVER_SOURCE_MIN_ELEV := 3

# Dogal nesneler
const TREE_CLUSTERS := 7
const TREE_CLUSTER_MIN := 2
const TREE_CLUSTER_MAX := 6
const ROCK_COUNT := 8
const BUSH_CLUSTERS := 4
const BUSH_CLUSTER_MIN := 2
const BUSH_CLUSTER_MAX := 4

# Kabul esikleri (oynanabilir baslangic garantisi)
const MIN_REACHABLE_CELLS := 300
const MIN_TREES := 5
const MIN_ROCKS := 3
const MIN_BUSHES := 4

var rng := RandomNumberGenerator.new()


## Donen sozluk:
## { ok, tiles:PackedByteArray, trees:Array[Vector2i], rocks:Array[Vector2i],
##   spawn:Vector2i, seed_used:int }
func generate(map_size: Vector2i, base_seed: int) -> Dictionary:
	var last := {}
	for attempt in range(ATTEMPT_LIMIT):
		var used := base_seed + attempt * 7919
		last = _generate_once(map_size, used)
		if last["ok"]:
			return last
	print("[WorldGen] Uyari: %d denemede tum kriterler saglanamadi" % ATTEMPT_LIMIT)
	return last


func _generate_once(map_size: Vector2i, used_seed: int) -> Dictionary:
	rng.seed = used_seed

	var tiles := PackedByteArray()
	tiles.resize(map_size.x * map_size.y)
	var elev := PackedByteArray()
	elev.resize(map_size.x * map_size.y)

	# --- Arazi lekeleri ---
	for spec in [
		{"type": WorldGrid.TileType.DIRT, "count": DIRT_COUNT, "lo": DIRT_MIN, "hi": DIRT_MAX},
		{"type": WorldGrid.TileType.SAND, "count": SAND_COUNT, "lo": SAND_MIN, "hi": SAND_MAX},
		{"type": WorldGrid.TileType.WATER, "count": LAKE_COUNT, "lo": LAKE_MIN, "hi": LAKE_MAX},
	]:
		for i in range(spec["count"]):
			_grow_blob(tiles, map_size, spec["type"], rng.randi_range(spec["lo"], spec["hi"]))

	# --- Yukseklik: konik tepeler (ust uste binenler dik kenar uretir) ---
	for i in range(HILL_COUNT):
		_grow_hill(elev, map_size,
			rng.randi_range(HILL_PEAK_MIN, HILL_PEAK_MAX),
			rng.randi_range(HILL_RADIUS_MIN, HILL_RADIUS_MAX))
	# garantili ana dag: nehir kaynagi ve cikilaz zirve icin taban garantisi
	_grow_hill(elev, map_size, PEAK_ELEV_MAX,
		rng.randi_range(HILL_RADIUS_MAX - 1, HILL_RADIUS_MAX + 1))

	# --- Garantili cikmaz zirve: dik halka + tek dogal rampa ---
	var peak_ok := _carve_unclimbable_peak(elev, map_size, tiles)
	if not peak_ok:
		return _fail(tiles, elev, [], [], [], Vector2i(-1, -1), used_seed)

	# --- Nehirler: yuksekten akar, alcakta durur ---
	var rivers := _carve_rivers(tiles, elev, map_size)

	# --- Nesne yerlesimi ---
	var occupied := {}   # Vector2i -> true (nesne hücreleri)
	var trees: Array[Vector2i] = []
	var rocks: Array[Vector2i] = []
	var bushes: Array[Vector2i] = []

	for i in range(TREE_CLUSTERS):
		var center := _rand_land_cell(map_size, tiles, occupied)
		if center.x < 0:
			continue
		var cluster := rng.randi_range(TREE_CLUSTER_MIN, TREE_CLUSTER_MAX)
		trees.append(center)
		occupied[center] = true
		for j in range(cluster - 1):
			var pos := center + Vector2i(rng.randi_range(-2, 2), rng.randi_range(-2, 2))
			if _is_land(tiles, map_size, pos) and not occupied.has(pos):
				trees.append(pos)
				occupied[pos] = true

	for i in range(ROCK_COUNT):
		var pos := _rand_land_cell(map_size, tiles, occupied)
		if pos.x >= 0:
			rocks.append(pos)
			occupied[pos] = true

	for i in range(BUSH_CLUSTERS):
		var center := _rand_land_cell(map_size, tiles, occupied)
		if center.x < 0:
			continue
		var cluster := rng.randi_range(BUSH_CLUSTER_MIN, BUSH_CLUSTER_MAX)
		bushes.append(center)
		occupied[center] = true
		for j in range(cluster - 1):
			var pos := center + Vector2i(rng.randi_range(-1, 1), rng.randi_range(-1, 1))
			if _is_land(tiles, map_size, pos) and not occupied.has(pos):
				bushes.append(pos)
				occupied[pos] = true

	# --- Spawn arama (merkezden disa spiral) ---
	var spawn := _find_spawn(map_size, tiles, occupied)
	if spawn == Vector2i(-1, -1):
		return _fail(tiles, elev, trees, rocks, bushes, spawn, used_seed)

	# --- Erisilebilirlik (BFS) + kaynak filtresi ---
	var reachable := _flood_fill(map_size, tiles, occupied, spawn)
	if reachable.size() < MIN_REACHABLE_CELLS:
		return _fail(tiles, elev, trees, rocks, bushes, spawn, used_seed)

	trees = trees.filter(func(cell: Vector2i) -> bool:
		return _has_reachable_neighbor(reachable, cell))
	rocks = rocks.filter(func(cell: Vector2i) -> bool:
		return _has_reachable_neighbor(reachable, cell))
	bushes = bushes.filter(func(cell: Vector2i) -> bool:
		return _has_reachable_neighbor(reachable, cell))

	if trees.size() < MIN_TREES or rocks.size() < MIN_ROCKS or bushes.size() < MIN_BUSHES:
		return _fail(tiles, elev, trees, rocks, bushes, spawn, used_seed)

	return {
		"ok": true,
		"tiles": tiles,
		"elev": elev,
		"trees": trees,
		"rocks": rocks,
		"bushes": bushes,
		"spawn": spawn,
		"seed_used": used_seed,
		"unclimbable_peak": peak_ok,
		"river_cells": rivers,
	}


func _fail(
	tiles: PackedByteArray,
	elev: PackedByteArray,
	trees: Array[Vector2i],
	rocks: Array[Vector2i],
	bushes: Array[Vector2i],
	spawn: Vector2i,
	used_seed: int
) -> Dictionary:
	return {
		"ok": false,
		"tiles": tiles,
		"elev": elev,
		"trees": trees,
		"rocks": rocks,
		"bushes": bushes,
		"spawn": spawn,
		"seed_used": used_seed,
		"unclimbable_peak": false,
		"river_cells": 0,
	}


# === YARDIMCILAR ===

## Konik tepe: merkezde zirve, disa dogru duzelen; mevcut degerden yuksekse yazar.
func _grow_hill(elev: PackedByteArray, map_size: Vector2i, peak: int, radius: int) -> void:
	var cx := rng.randi_range(radius + 1, map_size.x - radius - 2)
	var cy := rng.randi_range(radius + 1, map_size.y - radius - 2)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var dist := int(sqrt(float(dx * dx + dy * dy)))
			var h := peak - int((dist * peak) / max(radius, 1))
			if h <= 0:
				continue
			var x := cx + dx
			var y := cy + dy
			if x < 0 or y < 0 or x >= map_size.x or y >= map_size.y:
				continue
			var i := y * map_size.x + x
			if h > elev[i]:
				elev[i] = h


## Bir tepenin etrafina |dh|>=2 halka kazir (cikilaz olur), tek rastgele rampa birakir.
func _carve_unclimbable_peak(elev: PackedByteArray, map_size: Vector2i, tiles: PackedByteArray) -> bool:
	# en yuksek hucreyi bul (deterministik: ilk bulunan en yuksek)
	var best := Vector2i(-1, -1)
	var best_h := 0
	for y in range(2, map_size.y - 2):
		for x in range(2, map_size.x - 2):
			var hv := int(elev[y * map_size.x + x])
			if hv > best_h:
				best_h = hv
				best = Vector2i(x, y)
	if best.x < 0 or best_h < 3:
		return false

	var ring_h := maxi(best_h - 2, 0)
	# plateau cevresindeki halkayi asagi cek -> dik kenar
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			if absi(dx) != 2 and absi(dy) != 2:
				continue   # sadece halka (kenar kareleri)
			var cell := best + Vector2i(dx, dy)
			if cell.x < 1 or cell.y < 1 or cell.x >= map_size.x - 1 or cell.y >= map_size.y - 1:
				continue
			elev[cell.y * map_size.x + cell.x] = ring_h

	# tek rampa: rastgele yon; halkadan disari dogru her adim -1
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	]
	var ramp_dir := dirs[rng.randi_range(0, 3)]
	var cur := best + ramp_dir * 2
	var step_h := ring_h
	while step_h > 0:
		step_h -= 1
		cur += ramp_dir
		if cur.x < 1 or cur.y < 1 or cur.x >= map_size.x - 1 or cur.y >= map_size.y - 1:
			break
		elev[cur.y * map_size.x + cur.x] = step_h
		# rampayi 2 genislikte kaz (yumuşak gecis)
		var side := cur + Vector2i(ramp_dir.y, ramp_dir.x)
		if side.x >= 1 and side.y >= 1 and side.x < map_size.x - 1 and side.y < map_size.y - 1:
			elev[side.y * map_size.x + side.x] = step_h
	# rampa uzerindeki suyu kurula (nehir rampayi bozmasin)
	var dry := best + ramp_dir * 2
	for s in range(6):
		var c2 := dry + ramp_dir * s
		if c2.x > 0 and c2.y > 0 and c2.x < map_size.x - 1 and c2.y < map_size.y - 1:
			tiles[c2.y * map_size.x + c2.x] = WorldGrid.TileType.GRASS
	return true


## Yuksek kaynaklardan alcaga dogru akantili nehir kazisi.
func _carve_rivers(tiles: PackedByteArray, elev: PackedByteArray, map_size: Vector2i) -> int:
	var carved := 0
	for r in range(RIVER_COUNT):
		var source := Vector2i(-1, -1)
		for tries in range(80):
			var cand := Vector2i(rng.randi_range(2, map_size.x - 3), rng.randi_range(2, map_size.y - 3))
			if int(elev[cand.y * map_size.x + cand.x]) >= RIVER_SOURCE_MIN_ELEV \
					and tiles[cand.y * map_size.x + cand.x] != WorldGrid.TileType.WATER:
				source = cand
				break
		if source.x < 0:
			continue

		var cur := source
		var steps := 0
		while steps < map_size.x + map_size.y:
			steps += 1
			tiles[cur.y * map_size.x + cur.x] = WorldGrid.TileType.WATER
			carved += 1
			# kiyi kumu sansi
			for d in DIRS4:
				var bank: Vector2i = cur + d
				if bank.x < 1 or bank.y < 1 or bank.x >= map_size.x - 1 or bank.y >= map_size.y - 1:
					continue
				var bi := bank.y * map_size.x + bank.x
				if tiles[bi] == WorldGrid.TileType.GRASS and rng.randf() < 0.30:
					tiles[bi] = WorldGrid.TileType.SAND

			# en dusuk komşuya ak (esitlikte rastgele)
			var next := Vector2i(-1, -1)
			var next_h := 999
			for d in DIRS4:
				var n: Vector2i = cur + d
				if n.x < 1 or n.y < 1 or n.x >= map_size.x - 1 or n.y >= map_size.y - 1:
					continue
				var ni := n.y * map_size.x + n.x
				if tiles[ni] == WorldGrid.TileType.WATER:
					next = Vector2i(-1, -1)   # var olan suya karsildi, dur
					next_h = -1
					break
				var nh := int(elev[ni])
				if nh < next_h or (nh == next_h and rng.randf() < 0.5):
					next_h = nh
					next = n
			if next.x < 0:
				break   # cukur / mevcut su / sinir -> nehir biter
			cur = next
	return carved


const DIRS4: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]


func _grow_blob(tiles: PackedByteArray, map_size: Vector2i, type: int, target_size: int) -> void:
	var start := Vector2i(rng.randi_range(2, map_size.x - 3), rng.randi_range(2, map_size.y - 3))
	var cells: Array[Vector2i] = [start]
	var in_blob := {start: true}
	while cells.size() < target_size:
		var base: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var dir: Array[Vector2i] = [
			Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		]
		var next: Vector2i = base + dir[rng.randi_range(0, 3)]
		if not _inside(next, map_size):
			continue
		if not in_blob.has(next):
			in_blob[next] = true
			cells.append(next)
	for c in cells:
		tiles[c.y * map_size.x + c.x] = type


func _rand_land_cell(map_size: Vector2i, tiles: PackedByteArray, occupied: Dictionary) -> Vector2i:
	for tries in range(60):
		var pos := Vector2i(rng.randi_range(1, map_size.x - 2), rng.randi_range(1, map_size.y - 2))
		if _is_land(tiles, map_size, pos) and not occupied.has(pos):
			return pos
	return Vector2i(-1, -1)


func _is_land(tiles: PackedByteArray, map_size: Vector2i, cell: Vector2i) -> bool:
	if not _inside(cell, map_size):
		return false
	return tiles[cell.y * map_size.x + cell.x] != WorldGrid.TileType.WATER


func _inside(cell: Vector2i, map_size: Vector2i) -> bool:
	return cell.x >= 1 and cell.y >= 1 and cell.x < map_size.x - 1 and cell.y < map_size.y - 1


func _find_spawn(map_size: Vector2i, tiles: PackedByteArray, occupied: Dictionary) -> Vector2i:
	var center := map_size / 2
	var best := Vector2i(-1, -1)
	var best_dist := 999999999
	# merkezden artan halkalar; ilk bulunan yerine MERKEZE EN YAKIN uygun hucre
	for radius in range(0, maxi(map_size.x, map_size.y) / 2):
		for dx in range(-radius, radius + 1):
			for dy in range(-radius, radius + 1):
				if maxi(abs(dx), abs(dy)) != radius:
					continue
				var cell: Vector2i = center + Vector2i(dx, dy)
				if not _inside(cell, map_size):
					continue
				var idx := cell.y * map_size.x + cell.x
				var blocked_tile := WorldGrid.tile_blocks(tiles[idx])
				if blocked_tile or occupied.has(cell):
					continue
				var d := dx * dx + dy * dy
				if d < best_dist:
					best_dist = d
					best = cell
		if best.x >= 0 and best_dist <= radius * radius:
			break   # bu halkada bulundu; daha uzak halkalara bakma
	return best


func _flood_fill(
	map_size: Vector2i,
	tiles: PackedByteArray,
	occupied: Dictionary,
	start: Vector2i
) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for d in dirs:
			var nxt: Vector2i = cur + d
			if nxt.x < 0 or nxt.y < 0 or nxt.x >= map_size.x or nxt.y >= map_size.y:
				continue
			if seen.has(nxt):
				continue
			var idx := nxt.y * map_size.x + nxt.x
			if WorldGrid.tile_blocks(tiles[idx]) or occupied.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return seen


## Nesnenin kendisi engelli; yanindaki en az bir hucre erisilebilir olmali.
func _has_reachable_neighbor(reachable: Dictionary, cell: Vector2i) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if reachable.has(cell + d):
			return true
	return false
