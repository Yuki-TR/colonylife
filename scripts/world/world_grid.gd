class_name WorldGrid
extends Node2D

enum TileType {
	GRASS = 0,
	STONE_WALL = 1,
	WOOD_FLOOR = 2,
	WATER = 3,
	SAND = 4,
	DIRT = 5,
	STAIRS = 6,
	DAM = 7,
	WORKSHOP = 8,
}

const TILE_PX := 32
const TEX_GRASS: Texture2D = preload("res://assets/tiles/grass.png")
const TEX_STONE_WALL: Texture2D = preload("res://assets/tiles/stone_wall.png")
const TEX_WOOD_FLOOR: Texture2D = preload("res://assets/tiles/wood_floor.png")
const TEX_DIRT: Texture2D = preload("res://assets/tiles/dirt.png")
const TEX_WATER: Texture2D = preload("res://assets/tiles/water.png")
const TEX_SAND: Texture2D = preload("res://assets/tiles/sand.png")

# YUKSEKLİK ASSETLERI (TD-18): her seviye icin pisirilmis cimen varyanti.
# Modulate yerine gercek texture -> fark ekranda net okunur.
const ELEV_LEVELS := 5
var _grass_variants: Array[Texture2D] = []

## Perspektif (2.5D): her yukseklik seviyesi bu kadar piksel yukari cizilir.
const ELEV_STEP := 12.0

@export var map_size: Vector2i = Vector2i(50, 50)
@export var grid_line_color: Color = Color(0, 0, 0, 0.08)
@export var draw_grid_lines: bool = true

# 0 = grass, 1 = stone (blocked), 2 = wood floor. Satır bazlı yan yana düz PackedByteArray.
var _tiles: PackedByteArray = PackedByteArray()
# Yukseklik haritasi (0..N seviye). |dh|<=1 egim yurunebilir, ustu ucurum.
var _elev: PackedByteArray = PackedByteArray()

var pathfinder: GridPathfinder = GridPathfinder.new()


func _ready() -> void:
	_tiles.resize(map_size.x * map_size.y)
	for i in range(_tiles.size()):
		_tiles[i] = 0
	_elev.resize(map_size.x * map_size.y)

	pathfinder.configure(map_size, Vector2i(TILE_PX, TILE_PX))
	_build_elev_variants()
	queue_redraw()


## Cimen texture'sindan 5 seviyelik varyant uretir (aciklik + sicaklik kaymasi).
func _build_elev_variants() -> void:
	_grass_variants.clear()
	var base_img: Image = TEX_GRASS.get_image()
	if base_img == null:
		push_warning("Elevasyon varyanti icin grass.png imaji alinamadi")
		return
	if base_img.is_compressed():
		base_img.decompress()
	for lvl in range(ELEV_LEVELS):
		var img := base_img.duplicate() as Image
		var f := 1.0 + float(lvl) * 0.19   # seviye kontrasti (teras okunurlugu)
		for py in range(img.get_height()):
			for px in range(img.get_width()):
				var c := img.get_pixel(px, py)
				img.set_pixel(px, py, Color(
					minf(c.r * f, 1.0),
					minf(c.g * f * 1.01, 1.0),
					clampf(c.b * f * 0.94, 0.0, 1.0),
					c.a
				))
		_grass_variants.append(ImageTexture.create_from_image(img))


func _tile_texture(tile_type: int) -> Texture2D:
	match tile_type:
		TileType.STONE_WALL:
			return TEX_STONE_WALL
		TileType.WOOD_FLOOR:
			return TEX_WOOD_FLOOR
		TileType.WATER:
			return TEX_WATER
		TileType.SAND:
			return TEX_SAND
		TileType.DIRT:
			return TEX_DIRT
	return TEX_GRASS


## Su, duvar, baraj ve atolye hareketi engeller; diger zeminler yurunebilir.
static func tile_blocks(tile_type: int) -> bool:
	return (
		tile_type == TileType.STONE_WALL
		or tile_type == TileType.WATER
		or tile_type == TileType.DAM
		or tile_type == TileType.WORKSHOP
	)


func _draw() -> void:
	var s := float(TILE_PX)
	# --- 1. GECIS: zemin (yukseklige gore kalkmis) ---
	for y in range(map_size.y):
		for x in range(map_size.x):
			var cell := Vector2i(x, y)
			var t := get_cell_type(cell)
			var tex := _tile_texture(t)
			var h := float(get_elev(cell))
			var hi := int(h)
			var pos := Vector2(float(x) * s, float(y) * s - h * ELEV_STEP)
			if t == TileType.GRASS and _grass_variants.size() == ELEV_LEVELS:
				draw_texture_rect(_grass_variants[hi], Rect2(pos, Vector2(s, s)), false)
			else:
				var b := 1.0 + h * 0.06
				draw_texture_rect(tex, Rect2(pos, Vector2(s, s)), false, Color(b, b, b))

	# --- 2. GECIS: yukseklik yuzleri + yapilar + konturlar (ustte) ---
	_draw_elevation_faces()
	for y in range(map_size.y):
		for x in range(map_size.x):
			var cell2 := Vector2i(x, y)
			var t2 := get_cell_type(cell2)
			var pos2 := Vector2(float(x) * s, float(y) * s - float(get_elev(cell2)) * ELEV_STEP)
			match t2:
				TileType.STAIRS: _draw_stairs_overlay(pos2)
				TileType.DAM: _draw_dam_overlay(pos2)
				TileType.WORKSHOP: _draw_workshop_overlay(pos2)

	if not draw_grid_lines:
		return

	var w := float(map_size.x * TILE_PX)
	var h2 := float(map_size.y * TILE_PX)
	for x in range(map_size.x + 1):
		var px := float(x * TILE_PX)
		draw_line(Vector2(px, 0), Vector2(px, h2), grid_line_color, 1.0)
	for y2 in range(map_size.y + 1):
		var py := float(y2 * TILE_PX)
		draw_line(Vector2(0, py), Vector2(w, py), grid_line_color, 1.0)


## Perspektifin kalbi: guney/dogu bakan KAYALIK YUZLER.
## Yuksek hucrenin altinda kalan dusuk alana tas blok yuzu cizilir.
func _draw_elevation_faces() -> void:
	var s := float(TILE_PX)
	for y in range(map_size.y):
		for x in range(map_size.x):
			var cell := Vector2i(x, y)
			var eh := int(get_elev(cell))
			if eh == 0:
				continue
			var lift := float(eh) * ELEV_STEP
			var px := float(x) * s
			var py := float(y) * s - lift

			# GUNEY YUZU (kameraya bakan ana kayalik)
			if y < map_size.y - 1:
				var dh_s := eh - int(get_elev(cell + Vector2i(0, 1)))
				if dh_s > 0:
					var fh := float(dh_s) * ELEV_STEP + 6.0
					var ry := py + s - 4.0
					draw_rect(Rect2(px, ry, s, fh), Color(0.23, 0.19, 0.14))
					# katman cizgileri (tas dokusu)
					var rows := int(fh / 7.0)
					for i in range(rows):
						var ly := ry + 3.0 + float(i) * 7.0
						var shade := 0.30 if i % 2 == 0 else 0.26
						draw_line(Vector2(px + 1.0, ly), Vector2(px + s - 1.0, ly),
							Color(shade, shade * 0.85, shade * 0.65), 2.0)
					# platform kenari: acik yesil rim (teras basamagini keskinlestirir)
					draw_line(Vector2(px, ry), Vector2(px + s, ry), Color(0.58, 0.78, 0.38), 2.5)

			# DOGU YUZU: yalnizca GERCEK ucurumda (|dh|>=2); Delta1 teraslar
			# icin ince seritler plato icinde "[ ]" artigi uretiyordu (cilama)
			if x < map_size.x - 1:
				var dh_e := eh - int(get_elev(cell + Vector2i(1, 0)))
				if dh_e > 1:
					var fw := minf(float(dh_e) * ELEV_STEP, 12.0)
					draw_rect(Rect2(px + s - 3.0, py + s - 4.0, fw, s),
						Color(0.18, 0.15, 0.11))

			# BATI YUZU: ayni kural, yalniz ucurumda
			if x > 0:
				var dh_w := eh - int(get_elev(cell + Vector2i(-1, 0)))
				if dh_w > 1:
					draw_rect(Rect2(px - 2.0, py + s - 4.0, 5.0, s),
						Color(0.20, 0.17, 0.12))


## Merdiven: tahta basamak cizgileri
func _draw_stairs_overlay(pos: Vector2) -> void:
	var col := Color(0.45, 0.32, 0.18, 0.9)
	for i in range(3):
		var yy := pos.y + 6.0 + float(i) * 8.0
		draw_line(Vector2(pos.x + 4.0, yy), Vector2(pos.x + TILE_PX - 4.0, yy), col, 3.0)


## Baraj: su uzerine tas/kazik duvar
func _draw_dam_overlay(pos: Vector2) -> void:
	draw_rect(Rect2(pos + Vector2(2, 8), Vector2(TILE_PX - 4, TILE_PX - 14)), Color(0.42, 0.40, 0.38), true)
	draw_rect(Rect2(pos + Vector2(2, 8), Vector2(TILE_PX - 4, TILE_PX - 14)), Color(0.22, 0.20, 0.18), false, 2.0)
	draw_line(Vector2(pos.x + 6, pos.y + 12), Vector2(pos.x + TILE_PX - 6, pos.y + 12), Color(0.30, 0.28, 0.26), 2.0)


## Atolye: tezgah + testere + odun yigini
func _draw_workshop_overlay(pos: Vector2) -> void:
	# tezgah
	draw_rect(Rect2(pos + Vector2(4, 10), Vector2(TILE_PX - 8, 12)), Color(0.55, 0.38, 0.20), true)
	draw_rect(Rect2(pos + Vector2(4, 10), Vector2(TILE_PX - 8, 12)), Color(0.30, 0.19, 0.10), false, 1.5)
	# testere bıçağı
	draw_line(Vector2(pos.x + 6, pos.y + 16), Vector2(pos.x + TILE_PX - 6, pos.y + 13), Color(0.75, 0.75, 0.80), 2.0)
	# odun yığını
	draw_rect(Rect2(pos + Vector2(6, 4), Vector2(8, 4)), Color(0.45, 0.30, 0.15), true)
	draw_rect(Rect2(pos + Vector2(16, 3), Vector2(8, 4)), Color(0.50, 0.34, 0.17), true)


func world_to_cell(world_position: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_position.x / float(TILE_PX))),
		int(floor(world_position.y / float(TILE_PX)))
	)


## TD-24: gorunum-farkinda hucre secimi (perspektifin ters projeksiyonu).
## Render her hucreyi elev * ELEV_STEP piksel yukari cizer; bu fonksiyon ayni
## projeksiyonu tersine cevirerek tiklamanin GORUNEN kareye dusmesini saglar.
## Kurallar:
##  - Yatayda kayma yok: x dogrudan bolme.
##  - Dikeyde aday satir penceresi taranir; TAM bant isabetinde ekranda SONRADAN
##    cizilen (daha alt satirdaki) hucre kazanir.
##  - Hicbir banda tam isabet yoksa tiklama bir ucurum YUZUNEDIR; yuz ust
##    terasin guney kenarina ait oldugundan UST teras hucresi doner.
##  - Harita disi x'te eski duz-bolme davranisi korunur (cagiran zaten savunmaci).
func pick_visual_cell(world_position: Vector2) -> Vector2i:
	var s := float(TILE_PX)
	var cx := int(floor(world_position.x / s))
	var cy0 := int(floor(world_position.y / s))
	if cx < 0 or cx >= map_size.x:
		return Vector2i(cx, cy0)

	var r_lo := maxi(cy0 - ELEV_LEVELS, 0)
	var r_hi := mini(cy0 + ELEV_LEVELS, map_size.y - 1)

	# 1) tam bant isabeti: en alt satirdan geriye dogru ilk isabet
	for r in range(r_hi, r_lo - 1, -1):
		var top := float(r * TILE_PX) - float(get_elev(Vector2i(cx, r))) * ELEV_STEP
		if world_position.y >= top and world_position.y < top + s:
			return Vector2i(cx, r)

	# 2) ucurum yuzu boslugu: _draw_elevation_faces ile ayni geometri
	#    (yuz bandin ~4px uzerinden baslayip dh*ELEV_STEP+6 asagi uzanir)
	for r in range(r_hi, r_lo - 1, -1):
		var cell := Vector2i(cx, r)
		var e := get_elev(cell)
		var bottom := float(r * TILE_PX) - float(e) * ELEV_STEP + s
		var below := get_elev(Vector2i(cx, r + 1)) if r + 1 < map_size.y else -1
		var dh := e - below
		if dh > 0:
			var face_top := bottom - 4.0
			var face_bottom := bottom + float(dh) * ELEV_STEP + 6.0
			if world_position.y >= face_top and world_position.y < face_bottom:
				return cell

	# 3) fallback: duz bolme (eski davranis)
	return Vector2i(cx, cy0)


func cell_to_world(cell: Vector2i) -> Vector2:
	return Vector2(
		float(cell.x * TILE_PX) + float(TILE_PX) * 0.5,
		float(cell.y * TILE_PX) + float(TILE_PX) * 0.5
	)


func set_cell_type(cell: Vector2i, tile_type: int) -> void:
	if not is_cell_inside(cell):
		return
	_tiles[cell.y * map_size.x + cell.x] = tile_type
	set_cell_blocked(cell, tile_blocks(tile_type))
	pathfinder.set_stairs(cell, tile_type == TileType.STAIRS)
	queue_redraw()


## Ureticiden gelen tam haritayi tek seferde uygular; pathfinder'i toplu tazeler.
## elev bos gecilirse tum yukseklikler 0 kabul edilir.
func apply_tiles(tiles: PackedByteArray, elev: PackedByteArray = PackedByteArray()) -> void:
	if tiles.size() != map_size.x * map_size.y:
		push_error("apply_tiles boyut uyusmazligi: %d" % tiles.size())
		return
	_tiles = tiles
	var n := map_size.x * map_size.y
	if elev.size() == n:
		_elev = elev
	else:
		_elev.resize(n)
	pathfinder.set_heights(_elev)
	for y in range(map_size.y):
		for x in range(map_size.x):
			var i := y * map_size.x + x
			pathfinder.set_blocked(Vector2i(x, y), tile_blocks(_tiles[i]))
			pathfinder.set_stairs(Vector2i(x, y), _tiles[i] == TileType.STAIRS)
	queue_redraw()


func get_elev(cell: Vector2i) -> int:
	if not is_cell_inside(cell):
		return 0
	return _elev[cell.y * map_size.x + cell.x]


## Hucrenin perspektif kalkma miktarini piksel olarak verir.
func elev_lift_px(cell: Vector2i) -> float:
	return float(get_elev(cell)) * ELEV_STEP


## Bu hucrede merdiven kurmaya deger mi: en az bir dik kenar (|dh|>=2) komsusu var mi?
func has_cliff_edge_at(cell: Vector2i) -> bool:
	var h := int(get_elev(cell))
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if is_cell_inside(cell + d) and absi(h - int(get_elev(cell + d))) >= 2:
			return true
	return false


func get_cell_type(cell: Vector2i) -> int:
	if not is_cell_inside(cell):
		return -1
	return _tiles[cell.y * map_size.x + cell.x]


func set_cell_blocked(cell: Vector2i, blocked: bool) -> void:
	pathfinder.set_blocked(cell, blocked)


func is_cell_inside(cell: Vector2i) -> bool:
	return (
		cell.x >= 0
		and cell.y >= 0
		and cell.x < map_size.x
		and cell.y < map_size.y
	)


func is_walkable(cell: Vector2i) -> bool:
	if not is_cell_inside(cell):
		return false
	return not pathfinder.is_blocked(cell)


# İki kare arasında en-kısa A* path alıp düz parçalara sadeleştirir (string-pulling)
# Sonuç: world uzayında Vector2 waypoint listesi (düz parçaların köşeleri)
func get_smooth_path(
	from_cell: Vector2i,
	to_cell: Vector2i
) -> PackedVector2Array:
	var raw: Array[Vector2i] = pathfinder.get_path(from_cell, to_cell)
	if raw.size() == 0:
		return PackedVector2Array()
	var cells: PackedVector2Array = pathfinder.simplify_path(raw)
	var world_points := PackedVector2Array()
	for cell in cells:
		world_points.append(cell_to_world(cell))
	return world_points
