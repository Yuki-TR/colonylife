class_name GridPathfinder
extends RefCounted

## Ozel grid A* (Faz 2B): AStarGrid2D yukseklik/egim kurallarini desteklemedigi
## icin ic A* yazildi. Dis API ayni kalipta; kolonist kodu degismedi.
##
## Gecis kurallari:
##  - Katı hucreler (duvar/su/nesne) asla gecilmez.
##  - Iki hucre arasindaki yukseklik farki |dh| <= 1 ise yurunur (egim).
##  - Uclaridan biri MERDIVEN ise |dh| <= 2'ye kadar cikilir (ucurum gecisi).
##  - Kose kesme yasak: kosegen icin iki dik komsu da acik olmali.

const COST_STRAIGHT := 10
const COST_DIAG := 14
const MAX_STEP_NORMAL := 1
const MAX_STEP_STAIRS := 2

const DIRS_STRAIGHT: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
]
const DIRS_DIAG: Array[Vector2i] = [
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]

var _w := 0
var _h := 0
var _blocked := PackedByteArray()
var _height := PackedByteArray()
var _stairs := PackedByteArray()

# A* calisma tamponlari (her cagrida yeniden boyutlanir)
var _g_score := PackedInt32Array()
var _came_from := PackedInt32Array()
var _closed := PackedByteArray()
var _heap_f := PackedInt32Array()
var _heap_i := PackedInt32Array()

const INF := 0x3FFFFFFF


func configure(map_size: Vector2i, _cell_size: Vector2i = Vector2i(32, 32)) -> void:
	_w = map_size.x
	_h = map_size.y
	var n := _w * _h
	_blocked.resize(n)
	_height.resize(n)
	_stairs.resize(n)
	for i in range(n):
		_blocked[i] = 0
		_height[i] = 0
		_stairs[i] = 0


func set_blocked(cell: Vector2i, blocked: bool) -> void:
	if not is_in_bounds(cell):
		return
	_blocked[cell.y * _w + cell.x] = 1 if blocked else 0


func is_blocked(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return true
	return _blocked[cell.y * _w + cell.x] == 1


func set_heights(heights: PackedByteArray) -> void:
	if heights.size() != _w * _h:
		push_error("set_heights boyut uyusmazligi: %d" % heights.size())
		return
	_height = heights


func set_stairs(cell: Vector2i, stairs: bool) -> void:
	if not is_in_bounds(cell):
		return
	_stairs[cell.y * _w + cell.x] = 1 if stairs else 0


func is_stairs(cell: Vector2i) -> bool:
	if not is_in_bounds(cell):
		return false
	return _stairs[cell.y * _w + cell.x] == 1


func is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _w and cell.y < _h


## Iki komsu hucre arasindaki gecis kurali (egim + merdiven + katilik).
func _can_step(ia: int, ib: int) -> bool:
	if _blocked[ia] == 1 or _blocked[ib] == 1:
		return false
	var limit := MAX_STEP_NORMAL
	if _stairs[ia] == 1 or _stairs[ib] == 1:
		limit = MAX_STEP_STAIRS
	return absi(int(_height[ia]) - int(_height[ib])) <= limit


@warning_ignore("integer_division")
func get_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	if not is_in_bounds(from_cell) or not is_in_bounds(to_cell):
		return []
	if is_blocked(to_cell):
		return []
	var start := from_cell.y * _w + from_cell.x
	var goal := to_cell.y * _w + to_cell.x
	if start == goal:
		return [from_cell]

	var n := _w * _h
	if _g_score.size() != n:
		_g_score.resize(n)
		_came_from.resize(n)
		_closed.resize(n)
	for i in range(n):
		_g_score[i] = INF
		_came_from[i] = -1
		_closed[i] = 0

	_heap_f.clear()
	_heap_i.clear()
	_g_score[start] = 0
	_heap_push(_heuristic(start, goal), start)

	var found := false
	while _heap_i.size() > 0:
		var cur := _heap_pop()
		if _closed[cur] == 1:
			continue
		_closed[cur] = 1
		if cur == goal:
			found = true
			break

		var cx := cur % _w
		var cy := cur / _w

		# dik komsular
		for d in DIRS_STRAIGHT:
			_try_neighbor(cur, cx, cy, d.x, d.y, goal, false)
		# kosegenler: kose kesme yasak (iki dik komsu da acik olmali)
		for d in DIRS_DIAG:
			_try_neighbor(cur, cx, cy, d.x, d.y, goal, true)

	if not found:
		return []

	# hedeften geri sar
	var path: Array[Vector2i] = []
	var node := goal
	while node != -1:
		path.append(Vector2i(node % _w, node / _w))
		if node == start:
			break
		node = _came_from[node]
	path.reverse()
	return path


func _try_neighbor(cur: int, cx: int, cy: int, dx: int, dy: int, goal: int, diagonal: bool) -> void:
	var nx := cx + dx
	var ny := cy + dy
	if nx < 0 or ny < 0 or nx >= _w or ny >= _h:
		return
	var ni := ny * _w + nx
	if _closed[ni] == 1:
		return
	if diagonal:
		var orth_a := (cy + dy) * _w + cx        # dik komsu 1
		var orth_b := cy * _w + (cx + dx)        # dik komsu 2
		if _blocked[orth_a] == 1 or _blocked[orth_b] == 1:
			return
		if not _can_step(cur, orth_a) or not _can_step(cur, orth_b):
			return
	if not _can_step(cur, ni):
		return
	var cost := COST_DIAG if diagonal else COST_STRAIGHT
	var ng := _g_score[cur] + cost
	if ng < _g_score[ni]:
		_g_score[ni] = ng
		_came_from[ni] = cur
		_heap_push(ng + _heuristic(ni, goal), ni)


@warning_ignore("integer_division")
func _heuristic(a: int, b: int) -> int:
	var dx := absi((a % _w) - (b % _w))
	var dy := absi((a / _w) - (b / _w))
	return COST_DIAG * mini(dx, dy) + COST_STRAIGHT * (maxi(dx, dy) - mini(dx, dy))


# === IKILI YIGIN (min-heap, f'ye gore) ===

@warning_ignore("integer_division")
func _heap_push(f: int, i: int) -> void:
	_heap_f.append(f)
	_heap_i.append(i)
	var c := _heap_i.size() - 1
	while c > 0:
		var p := (c - 1) / 2
		if _heap_f[p] <= _heap_f[c]:
			break
		_swap_heap(c, p)
		c = p


func _heap_pop() -> int:
	var last := _heap_i.size() - 1
	var top := _heap_i[0]
	_swap_heap(0, last)
	_heap_f.resize(last)
	_heap_i.resize(last)
	var p := 0
	while true:
		var l := p * 2 + 1
		var r := p * 2 + 2
		var m := p
		if l < _heap_i.size() and _heap_f[l] < _heap_f[m]:
			m = l
		if r < _heap_i.size() and _heap_f[r] < _heap_f[m]:
			m = r
		if m == p:
			break
		_swap_heap(m, p)
		p = m
	return top


func _swap_heap(a: int, b: int) -> void:
	var tf := _heap_f[a]
	_heap_f[a] = _heap_f[b]
	_heap_f[b] = tf
	var ti := _heap_i[a]
	_heap_i[a] = _heap_i[b]
	_heap_i[b] = ti


## Bresenham LOS: her ardışık adım çifti _can_step kuralına uymalı.
## (String-pulling sadeleştirmesi bunu kullanır; yükseklik kurallarına saygılı.)
func line_of_sight(from_cell: Vector2i, to_cell: Vector2i) -> bool:
	if not is_in_bounds(from_cell) or not is_in_bounds(to_cell):
		return false
	var ia := from_cell.y * _w + from_cell.x
	var ib := to_cell.y * _w + to_cell.x
	if _blocked[ia] == 1 or _blocked[ib] == 1:
		return false

	var x0 := from_cell.x
	var y0 := from_cell.y
	var x1 := to_cell.x
	var y1 := to_cell.y
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var prev := ia
	var limit := 10000
	while limit > 0:
		limit -= 1
		var cur := y0 * _w + x0
		if cur != prev and not _can_step(prev, cur):
			return false
		prev = cur
		if x0 == x1 and y0 == y1:
			return true
		var e2 := 2 * err
		if e2 >= dy:
			if x0 == x1:
				return true
			err += dy
			x0 += sx
		if e2 <= dx:
			if y0 == y1:
				return true
			err += dx
			y0 += sy
	return false


func simplify_path(raw_path: Array[Vector2i]) -> PackedVector2Array:
	var points := PackedVector2Array()
	if raw_path.size() == 0:
		return points
	if raw_path.size() == 1:
		points.append(raw_path[0])
		return points

	var n := raw_path.size()
	var anchor := 0
	points.append(raw_path[anchor])

	# Greedy: her anchor'dan ileri dogru en uzak gorunur nokta
	while anchor < n - 1:
		var farthest := anchor + 1
		var j := n - 1
		while j > anchor:
			if line_of_sight(raw_path[anchor], raw_path[j]):
				farthest = j
				break
			j -= 1
		points.append(raw_path[farthest])
		anchor = farthest

	return points
