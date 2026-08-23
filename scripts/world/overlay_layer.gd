class_name OverlayLayer
extends Node2D

## Dunya uzerindeki TUM gorsel isaretleri EN USTTE cizer.
## Neden ayri katman: Game node'unun _draw'i World karoalarinin ALTINDA kaliyor;
## bu yuzden depo/isaretler gorunmuyordu. Bu node sahnede EN SON eklenir ->
## her seyin ustunde cizer.

var game: Node = null   # Game referansi (data kaynagi)

const TILE := 32.0


func _draw() -> void:
	if game == null:
		return
	var world: WorldGrid = game.world
	_draw_stockpile(world)
	_draw_designations(world)
	_draw_paths(world)


# === DEPO BOLGESI ===

func _draw_stockpile(world: WorldGrid) -> void:
	var sp = game.stockpile
	if sp.cells.size() == 0:
		return
	# zemin tonu
	for cell in sp.cells:
		var pos := world.cell_to_world(cell) - Vector2(0, world.elev_lift_px(cell))
		draw_rect(Rect2(pos - Vector2(16, 16), Vector2(TILE, TILE)), Color(0.95, 0.80, 0.30, 0.22), true)
	# doluluk tiklari: yuklu hucrelerde dolgu derinlestir
	for cell in sp.cells:
		var load_v := int(sp.cell_loads.get(cell, 0))
		if load_v > 0:
			var ratio: float = clamp(float(load_v) / float(sp.capacity_per_cell), 0.0, 1.0)
			var pos2 := world.cell_to_world(cell) - Vector2(0, world.elev_lift_px(cell))
			var hh := TILE * 0.55 * ratio
			draw_rect(Rect2(pos2.x - 13, pos2.y + 13 - hh, 26, hh), Color(0.72, 0.52, 0.16, 0.45), true)
	# dis cerceve
	var minc: Vector2i = sp.cells[0]
	var maxc: Vector2i = sp.cells[0]
	for cell in sp.cells:
		minc = Vector2i(mini(minc.x, cell.x), mini(minc.y, cell.y))
		maxc = Vector2i(maxi(maxc.x, cell.x), maxi(maxc.y, cell.y))
	var tl := world.cell_to_world(minc) - Vector2(16, 16) - Vector2(0, world.elev_lift_px(minc))
	var br := world.cell_to_world(maxc) + Vector2(16, 16) - Vector2(0, world.elev_lift_px(maxc))
	draw_rect(Rect2(tl, br - tl), Color(1.0, 0.85, 0.35, 0.95), false, 2.5)
	# etiket plakasi
	var label := "Depo"
	var font := ThemeDB.fallback_font
	var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11)
	draw_rect(Rect2(tl + Vector2(-1, -ts.y - 6), ts + Vector2(8, 4)), Color(0.08, 0.06, 0.02, 0.75))
	draw_string(font, tl + Vector2(3, -5), label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(1, 0.96, 0.75))


# === EMIR ISARETLERI ===

func _draw_designations(world: WorldGrid) -> void:
	var cancel_mode: bool = game.input_mode == 3   # InputMode.CANCEL
	# kesim: kirmizi X (iptal modunda hedef vurgusuyla)
	for cell in game.designated_harvest_cells:
		var pos := world.cell_to_world(cell)
		var half := 12.0
		draw_line(pos + Vector2(-half, -half), pos + Vector2(half, half), Color(1.0, 0.25, 0.2, 0.95), 3.0)
		draw_line(pos + Vector2(half, -half), pos + Vector2(-half, half), Color(1.0, 0.25, 0.2, 0.95), 3.0)
		if cancel_mode:
			draw_circle(pos + Vector2(10, -10), 5.5, Color(1, 1, 1, 0.9))
			draw_arc(pos + Vector2(10, -10), 5.5, 0, TAU, 16, Color(0.8, 0.1, 0.05), 2.0)

	# insa: mavi kare; malzeme bekleyenlerde AMBER kesikli cerceve + "odun?" etiketi
	for cell in game.build_designation_cells:
		var pos2 := world.cell_to_world(cell)
		var rect := Rect2(pos2 - Vector2(14, 14), Vector2(28, 28))
		var job = game.build_job_at(cell)
		if job != null and job.needs_materials:			# kesikli cerceve (4 kosegen)
			var c := Color(1.0, 0.72, 0.15, 0.95)
			var a := rect.position
			var b := rect.position + Vector2(rect.size.x, 0)
			var cc := rect.position + rect.size
			var d := rect.position + Vector2(0, rect.size.y)
			draw_dashed_line(a, b, c, 3.0, 5.0)
			draw_dashed_line(b, cc, c, 3.0, 5.0)
			draw_dashed_line(cc, d, c, 3.0, 5.0)
			draw_dashed_line(d, a, c, 3.0, 5.0)
			var warn := "! odun"
			var f := ThemeDB.fallback_font
			var ts := f.get_string_size(warn, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10)
			var lp := pos2 + Vector2(-ts.x * 0.5, -22.0)
			draw_rect(Rect2(lp + Vector2(-2, -2), ts + Vector2(4, 4)), Color(0.08, 0.05, 0, 0.8))
			draw_string(f, lp, warn, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, c)
		else:
			draw_rect(rect, Color(0.35, 0.70, 1.0, 0.30), true)
			draw_rect(rect, Color(0.40, 0.78, 1.0, 0.95), false, 2.5)

	# surukleme dikdortgeni onizlemesi (game deger vermiyorsa sifirlar -> cizim yok)
	var start_w: Vector2 = game.drag_preview_start()
	var end_w: Vector2 = game.drag_preview_end()
	if start_w != end_w:
		var tl := Vector2(minf(start_w.x, end_w.x), minf(start_w.y, end_w.y))
		var sz := Vector2(absf(end_w.x - start_w.x), absf(end_w.y - start_w.y))
		var col := Color.YELLOW if game.input_mode == 1 else Color.CYAN
		draw_rect(Rect2(tl, sz), Color(col.r, col.g, col.b, 0.20), true)
		draw_rect(Rect2(tl, sz), col, false, 2.0)


# === YOL ONIZLEME (kare aralikli noktalar + net hedef) ===

func _draw_paths(world: WorldGrid) -> void:
	for c in game.colonists:
		if c.state != c.State.MOVING:
			continue
		# TD-15: SADECE oyuncu emirleri yol cizer (MOVE/HARVEST/BUILD).
		# Otonom tasima/yeme yuruyusleri iz birakmaz -> fantom emir algisi olmasin.
		if c.current_job == null:
			continue
		var jt: int = c.current_job.type
		if not (jt == Job.Type.MOVE or jt == Job.Type.HARVEST or jt == Job.Type.BUILD):
			continue
		var wps: PackedVector2Array = c._waypoints
		if wps.size() < 2:
			continue
		# kalan segment boyunca her ~14px'e bir nokta (yukseklige gore lift)
		var step_dot := 14.0
		var carry := 0.0
		for i in range(c._seg_index, wps.size()):
			var a: Vector2 = wps[i - 1]
			var b: Vector2 = wps[i]
			if i == c._seg_index:
				a = c.global_position   # bulundugu yerden basla
			var seg_len := a.distance_to(b)
			var travelled := 0.0
			while travelled + (step_dot - carry) <= seg_len:
				travelled += step_dot - carry
				carry = 0.0
				var p := a.lerp(b, travelled / max(seg_len, 0.001))
				p.y -= world.elev_lift_px(world.world_to_cell(p))
				draw_circle(p, 2.6, Color(1, 0.92, 0.35, 0.95))
				draw_circle(p, 1.2, Color(0.25, 0.15, 0, 0.9))
			carry += seg_len - travelled
		# hedef: beyaz konturlu yesil isaret
		var dest: Vector2 = wps[wps.size() - 1]
		dest.y -= world.elev_lift_px(world.world_to_cell(dest))
		draw_circle(dest, 7.0, Color(0.1, 0.6, 0.2, 0.85))
		draw_arc(dest, 7.0, 0, TAU, 24, Color.WHITE, 2.0, true)
		var s := 3.5
		draw_line(dest + Vector2(-s, -s), dest + Vector2(s, s), Color.WHITE, 2.0)
		draw_line(dest + Vector2(-s, s), dest + Vector2(s, -s), Color.WHITE, 2.0)
