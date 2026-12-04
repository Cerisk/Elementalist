extends RefCounted
## ARENA THEMES - one Survival stage per element, chosen from the hero's element.
##
##   earth -> Sunbaked Canyon     : arid ochre ground, cracks, pebbles, dry brush, mesas + mountains
##   wind  -> Cloudtop Sanctuary  : cloud island with a wind sigil, marble ruins, sky + floating isles
##   water -> Tidepool Shore      : beach island, tide pools, shells, starfish, ocean + sea stacks
##   fire  -> Molten Caldera      : basalt with glowing lava cracks, magma pools, lava sea + volcano
##
## Everything is drawn procedurally (no image files) in the same chunky pixel style:
##   draw_static()  - called once by world.gd: backdrop, surroundings, floor, decorations, rim
##   draw_fx()      - called every frame by theme_fx.gd (above the floor, below characters):
##                    lava glow, embers, waves/foam, wind streaks, dust...
##   rock_style()   - tells rock.gd how to draw the permanent obstacles for this stage.
## Coordinates: the World node is squashed vertically (View.DEPTH), so ground features use
## ground coordinates; sky/backdrop/standing things switch to screen pixels with View.upright().
## Decorations use a fixed random seed per stage, so every run of a stage looks the same.

const View = preload("res://scripts/view.gd")
const D := View.DEPTH

const THEMES := {
	"earth": {"name": "Sunbaked Canyon", "color": Color(0.95, 0.75, 0.45)},
	"wind": {"name": "Cloudtop Sanctuary", "color": Color(0.86, 0.82, 1.0)},
	"water": {"name": "Tidepool Shore", "color": Color(0.6, 0.85, 1.0)},
	"fire": {"name": "Molten Caldera", "color": Color(1.0, 0.6, 0.3)},
}

var id := "earth"
var arena: Rect2 # ground coordinates
var sa: Rect2 # arena in screen pixels
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var cracks: Array = [] # PackedVector2Array polylines (ground)
var pools: Array = [] # each pool = Array of [Vector2 center, float radius] circles (ground)
var bits: Array = [] # small decorations {k: kind, p: ground pos, s: size, ...}
var motes: Array = [] # animated ambient particles
var streaks: Array = [] # wind streaks / wave dashes
var _t := 0.0


func _init(theme_id: String, arena_rect: Rect2) -> void:
	id = theme_id if THEMES.has(theme_id) else "earth"
	arena = arena_rect
	sa = Rect2(arena.position.x, arena.position.y * D, arena.size.x, arena.size.y * D)
	rng.seed = {"earth": 101, "wind": 202, "water": 303, "fire": 404}[id]
	noise.seed = rng.seed
	noise.frequency = 0.011
	_generate()


func display_name() -> String:
	return THEMES[id]["name"]


func banner_color() -> Color:
	return THEMES[id]["color"]


func rock_style() -> String:
	return id


# ================================================================== generation

func _rp(margin := 30.0) -> Vector2:
	return Vector2(rng.randf_range(arena.position.x + margin, arena.end.x - margin),
		rng.randf_range(arena.position.y + margin, arena.end.y - margin))


func _crack(start: Vector2, segs: int, seg_len: float) -> PackedVector2Array:
	var pts := PackedVector2Array([start])
	var dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
	var p := start
	for i in segs:
		dir = dir.rotated(rng.randf_range(-0.9, 0.9))
		p += dir * rng.randf_range(seg_len * 0.6, seg_len * 1.25)
		p.x = clampf(p.x, arena.position.x + 6, arena.end.x - 6)
		p.y = clampf(p.y, arena.position.y + 6, arena.end.y - 6)
		pts.append(p)
	return pts


func _add_cracks(n: int, segs_min: int, segs_max: int, seg_len: float) -> void:
	for i in n:
		var c := _crack(_rp(20), rng.randi_range(segs_min, segs_max), seg_len)
		cracks.append(c)
		if rng.randf() < 0.55 and c.size() > 2: # branch
			cracks.append(_crack(c[rng.randi_range(1, c.size() - 1)], rng.randi_range(2, 4), seg_len * 0.7))


func _add_pools(n: int, rmin: float, rmax: float) -> void:
	for i in n:
		var c := _rp(110)
		var blob := []
		for k in rng.randi_range(2, 4):
			blob.append([c + Vector2(rng.randf_range(-36, 36), rng.randf_range(-22, 22)), rng.randf_range(rmin, rmax)])
		pools.append(blob)


func _generate() -> void:
	match id:
		"earth":
			_add_cracks(24, 4, 8, 16.0)
			for i in 170: bits.append({"k": "pebble", "p": _rp(8), "s": rng.randf_range(1.5, 4.0)})
			for i in 34: bits.append({"k": "tuft", "p": _rp(14), "s": rng.randf_range(0.7, 1.2)})
			for i in 9: bits.append({"k": "shrub", "p": _rp(40), "s": rng.randf_range(0.8, 1.2)})
			for i in 42: motes.append({"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(80, 700)), "v": rng.randf_range(14, 34), "ph": rng.randf() * TAU})
		"wind":
			for i in 42: bits.append({"k": "blob", "p": _rp(0), "s": rng.randf_range(24, 64), "hi": rng.randf() < 0.35})
			for i in 16: streaks.append({"p": _rp(0), "len": rng.randf_range(60, 150), "v": rng.randf_range(120, 220), "ph": rng.randf() * TAU})
			for i in 6: motes.append({"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(84, 140)), "v": rng.randf_range(6, 14), "s": rng.randf_range(10, 20)})
		"water":
			_add_pools(6, 18.0, 34.0)
			for i in 26: bits.append({"k": "shell", "p": _rp(16), "s": rng.randf_range(3.0, 5.0), "pink": rng.randf() < 0.5, "a": rng.randf() * TAU})
			for i in 8: bits.append({"k": "star", "p": _rp(30), "s": rng.randf_range(6.0, 9.0), "a": rng.randf() * TAU})
			for i in 12: bits.append({"k": "weed", "p": _rp(30), "s": rng.randf_range(0.8, 1.3), "a": rng.randf() * TAU})
			for i in 90: bits.append({"k": "grain", "p": _rp(4), "s": rng.randf_range(1.0, 2.0)})
			for i in 40:
				var p := Vector2(rng.randf_range(0, 1280), rng.randf_range(sa.position.y + 4, 716))
				if not sa.grow(26).has_point(p):
					streaks.append({"p": p, "len": rng.randf_range(10, 26), "v": rng.randf_range(8, 18), "ph": rng.randf() * TAU})
		"fire":
			_add_cracks(30, 4, 9, 18.0)
			_add_pools(5, 12.0, 24.0)
			for i in 130: bits.append({"k": "ash", "p": _rp(4), "s": rng.randf_range(1.0, 2.2)})
			for i in 14: bits.append({"k": "shard", "p": _rp(30), "s": rng.randf_range(0.8, 1.3)})
			for i in 60: motes.append(_new_ember(true))


func _new_ember(anywhere := false) -> Dictionary:
	return {"p": Vector2(rng.randf_range(0, 1280), rng.randf_range(60, 720) if anywhere else rng.randf_range(600, 730)),
		"v": Vector2(rng.randf_range(-10, 10), rng.randf_range(-48, -20)), "life": rng.randf_range(2.0, 6.0),
		"s": [2.0, 2.0, 3.0][rng.randi() % 3], "hot": rng.randf() < 0.4}


# ================================================================== helpers (screen space)

static func _lrng(seed_: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	return r


func _sp(p: Vector2) -> Vector2: # ground -> screen
	return Vector2(p.x, p.y * D)


func _grad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color, step := 4) -> void:
	var y := r.position.y
	while y < r.end.y:
		var k := (y - r.position.y) / maxf(r.size.y, 1.0)
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, minf(step, r.end.y - y)), top.lerp(bottom, k))
		y += step


func _ridge(ci: CanvasItem, r: RandomNumberGenerator, base_y: float, hmin: float, hmax: float, step: float, col: Color) -> void:
	var pts := PackedVector2Array([Vector2(0, base_y)])
	var x := 0.0
	var up := true
	while x <= 1280.0:
		var h := r.randf_range(hmin, hmax) * (1.0 if up else 0.55)
		pts.append(Vector2(x, base_y - h))
		up = not up
		x += step * r.randf_range(0.6, 1.4)
	pts.append(Vector2(1280, base_y - r.randf_range(hmin, hmax) * 0.5))
	pts.append(Vector2(1280, base_y))
	ci.draw_colored_polygon(pts, col)


func _puff(ci: CanvasItem, c: Vector2, rad: float, col: Color, shade: Color) -> void:
	ci.draw_circle(c + Vector2(0, rad * 0.25), rad, shade)
	ci.draw_circle(c + Vector2(-rad * 0.75, rad * 0.25), rad * 0.7, shade)
	ci.draw_circle(c + Vector2(rad * 0.8, rad * 0.3), rad * 0.65, shade)
	ci.draw_circle(c, rad, col)
	ci.draw_circle(c + Vector2(-rad * 0.75, rad * 0.15), rad * 0.68, col)
	ci.draw_circle(c + Vector2(rad * 0.8, rad * 0.2), rad * 0.62, col)
	ci.draw_circle(c + Vector2(-rad * 0.3, -rad * 0.35), rad * 0.45, col.lightened(0.15))


func _noise_tiles(ci: CanvasItem, shades: Array, cell: float) -> void:
	var y := arena.position.y
	while y < arena.end.y:
		var x := arena.position.x
		while x < arena.end.x:
			var n := noise.get_noise_2d(x, y)
			var idx := 1
			if n < -0.18:
				idx = 0
			elif n > 0.22:
				idx = 2
			ci.draw_rect(Rect2(x, y, minf(cell, arena.end.x - x), minf(cell, arena.end.y - y)), shades[idx])
			x += cell
		y += cell


func _star(c: Vector2, r: float, a: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var rr := r if i % 2 == 0 else r * 0.42
		var ang := a + i * TAU / 10.0
		pts.append(c + Vector2(cos(ang), sin(ang)) * rr)
	return pts


func _hex(c: Vector2, r: float, rot: float, squash := 1.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var ang := rot + i * TAU / 6.0
		pts.append(c + Vector2(cos(ang) * r, sin(ang) * r * squash))
	return pts


# ================================================================== static drawing

func draw_static(ci: CanvasItem) -> void:
	View.upright(ci) # screen pixels
	call("_bg_" + id, ci)
	View.ground(ci) # ground units
	call("_floor_" + id, ci)
	View.upright(ci)
	call("_standing_" + id, ci)
	call("_rim_" + id, ci)
	View.ground(ci)


# ------------------------------------------------------------------ EARTH: Sunbaked Canyon

func _bg_earth(ci: CanvasItem) -> void:
	var r := _lrng(11)
	var hz := sa.position.y
	_grad(ci, Rect2(0, 0, 1280, hz), Color(0.90, 0.56, 0.32), Color(0.99, 0.84, 0.58))
	ci.draw_circle(Vector2(1010, 78), 52, Color(1, 0.92, 0.62, 0.22))
	ci.draw_circle(Vector2(1010, 78), 30, Color(1, 0.94, 0.72))
	_ridge(ci, r, hz, 34, 78, 34, Color(0.80, 0.52, 0.38)) # far mountains
	_ridge(ci, r, hz, 18, 44, 26, Color(0.70, 0.43, 0.30)) # nearer peaks
	for m in [[90, 260, 42], [560, 700, 34], [930, 1160, 48]]: # flat-topped mesas
		var x0: float = m[0]
		var x1: float = m[1]
		var top: float = hz - m[2]
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, hz), Vector2(x0 + 14, top), Vector2(x1 - 14, top), Vector2(x1, hz)]), Color(0.60, 0.35, 0.23))
		ci.draw_line(Vector2(x0 + 14, top + 1), Vector2(x1 - 14, top + 1), Color(0.82, 0.55, 0.36), 2.0)
		for k in 3:
			var yy := top + 8 + k * 9
			ci.draw_line(Vector2(x0 + 12 - k * 2, yy), Vector2(x1 - 12 + k * 2, yy), Color(0.52, 0.30, 0.20), 1.0)
	# canyon rock around the arena
	_grad(ci, Rect2(0, hz, 1280, 720 - hz), Color(0.52, 0.34, 0.22), Color(0.33, 0.21, 0.15))
	var y := hz + 6.0
	while y < 720:
		var pts := PackedVector2Array()
		var x := 0.0
		while x <= 1280:
			pts.append(Vector2(x, y + r.randf_range(-2, 2)))
			x += 40
		ci.draw_polyline(pts, Color(0.62, 0.42, 0.28, 0.35), 1.0)
		y += r.randf_range(8, 14)


func _floor_earth(ci: CanvasItem) -> void:
	_noise_tiles(ci, [Color(0.74, 0.56, 0.35), Color(0.79, 0.61, 0.39), Color(0.84, 0.67, 0.44)], 20)
	for c in cracks:
		var lo := PackedVector2Array()
		for p in c:
			lo.append(p + Vector2(0, 2))
		ci.draw_polyline(lo, Color(0.92, 0.78, 0.55, 0.6), 1.0)
		ci.draw_polyline(c, Color(0.40, 0.25, 0.15), 2.5)
	for b in bits:
		if b["k"] == "pebble":
			ci.draw_circle(b["p"], b["s"], Color(0.52, 0.38, 0.26))
			ci.draw_circle(b["p"] - Vector2(b["s"], b["s"]) * 0.3, b["s"] * 0.4, Color(0.86, 0.72, 0.52))


func _standing_earth(ci: CanvasItem) -> void:
	for b in bits:
		var p := _sp(b["p"])
		var s: float = b["s"]
		match b["k"]:
			"tuft":
				for k in [-1, 0, 1]:
					ci.draw_line(p, p + Vector2(k * 4 * s, -8 * s - abs(k) * -2), Color(0.78, 0.66, 0.34), 1.5)
			"shrub": # dead desert brush
				var c := Color(0.45, 0.30, 0.18)
				ci.draw_line(p, p + Vector2(0, -12 * s), c, 2.0)
				ci.draw_line(p + Vector2(0, -6 * s), p + Vector2(-7 * s, -13 * s), c, 1.5)
				ci.draw_line(p + Vector2(0, -8 * s), p + Vector2(6 * s, -15 * s), c, 1.5)
				ci.draw_line(p + Vector2(-4 * s, -10 * s), p + Vector2(-9 * s, -9 * s), c, 1.0)


func _rim_earth(ci: CanvasItem) -> void:
	var b := sa.end.y
	ci.draw_rect(Rect2(sa.position.x, b, sa.size.x, 20), Color(0.56, 0.36, 0.22))
	for k in 3:
		ci.draw_line(Vector2(sa.position.x, b + 5 + k * 5), Vector2(sa.end.x, b + 5 + k * 5), Color(0.44, 0.27, 0.17), 1.0)
	ci.draw_line(Vector2(sa.position.x, b), Vector2(sa.end.x, b), Color(0.92, 0.78, 0.52), 2.0)
	ci.draw_rect(Rect2(sa.position.x - 1, sa.position.y, sa.size.x + 2, sa.size.y + 20), Color(0.30, 0.19, 0.12, 0.8), false, 2.0)


# ------------------------------------------------------------------ WIND: Cloudtop Sanctuary

func _bg_wind(ci: CanvasItem) -> void:
	var r := _lrng(22)
	var hz := sa.position.y
	_grad(ci, Rect2(0, 0, 1280, 420), Color(0.36, 0.56, 0.92), Color(0.80, 0.90, 1.0))
	_grad(ci, Rect2(0, 420, 1280, 300), Color(0.80, 0.90, 1.0), Color(0.62, 0.74, 0.96))
	for k in 4:
		ci.draw_circle(Vector2(1070, 64), 70 - k * 14, Color(1, 1, 0.92, 0.10 + k * 0.05))
	for isle in [[190, 104, 1.0], [520, 82, 0.6], [1180, 116, 0.8]]: # floating islands
		var c := Vector2(isle[0], isle[1])
		var s: float = isle[2]
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-46, 0) * s, c + Vector2(46, 0) * s, c + Vector2(20, 22) * s,
			c + Vector2(4, 44) * s, c + Vector2(-14, 24) * s]), Color(0.52, 0.48, 0.62))
		ci.draw_set_transform(Vector2(c.x, c.y / D), 0.0, Vector2(1, 0.32 / D))
		ci.draw_circle(Vector2.ZERO, 48 * s, Color(0.42, 0.66, 0.42))
		ci.draw_circle(Vector2(0, -4), 44 * s, Color(0.58, 0.82, 0.52))
		View.upright(ci)
	for x in range(-20, 1300, 46): # cloud bank on the horizon
		_puff(ci, Vector2(x, hz - 4 + r.randf_range(-6, 4)), r.randf_range(18, 28), Color(0.98, 0.98, 1.0), Color(0.82, 0.84, 0.97))
	for x in range(-30, 1320, 70): # cloud sea below the island
		_puff(ci, Vector2(x, 690 + r.randf_range(-12, 14)), r.randf_range(34, 52), Color(0.97, 0.97, 1.0), Color(0.80, 0.82, 0.96))


func _floor_wind(ci: CanvasItem) -> void:
	var base := Color(0.94, 0.95, 1.0)
	var shade := Color(0.84, 0.86, 0.97)
	# fluffy edge: puffs all around the border (shade first for a soft underside)
	var step := 34.0
	var x := arena.position.x
	while x <= arena.end.x:
		for yy in [arena.position.y, arena.end.y]:
			ci.draw_circle(Vector2(x, yy + 10), 30, shade)
		x += step
	var y := arena.position.y
	while y <= arena.end.y:
		for xx in [arena.position.x, arena.end.x]:
			ci.draw_circle(Vector2(xx, y + 10), 28, shade)
		y += step
	x = arena.position.x
	while x <= arena.end.x:
		for yy in [arena.position.y, arena.end.y]:
			ci.draw_circle(Vector2(x, yy), 28, base)
		x += step
	y = arena.position.y
	while y <= arena.end.y:
		for xx in [arena.position.x, arena.end.x]:
			ci.draw_circle(Vector2(xx, y), 26, base)
		y += step
	ci.draw_rect(arena, base)
	for b in bits:
		if b["k"] == "blob":
			ci.draw_circle(b["p"], b["s"], Color(1, 1, 1, 0.5) if b["hi"] else Color(shade, 0.22))
	# wind sigil in the middle
	var c := arena.get_center()
	var lav := Color(0.70, 0.64, 0.94, 0.75)
	ci.draw_arc(c, 160, 0, TAU, 64, lav, 4.0)
	ci.draw_arc(c, 108, 0, TAU, 56, Color(lav, 0.5), 2.0)
	for k in 6:
		var a0 := k * TAU / 6.0
		ci.draw_arc(c, 70, a0, a0 + 1.0, 12, lav, 3.0)
		ci.draw_arc(c + Vector2(cos(a0 + 1.0), sin(a0 + 1.0)) * 46, 24, a0 + 1.0, a0 + 3.2, 10, Color(lav, 0.6), 2.0)
	for k in 4:
		var p := c + Vector2.RIGHT.rotated(k * TAU / 4.0) * 160
		ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12), p + Vector2(9, 0), p + Vector2(0, 12), p + Vector2(-9, 0)]), Color(0.62, 0.52, 0.92))


func _standing_wind(_ci: CanvasItem) -> void:
	pass


func _rim_wind(_ci: CanvasItem) -> void:
	pass


# ------------------------------------------------------------------ WATER: Tidepool Shore

func _bg_water(ci: CanvasItem) -> void:
	var r := _lrng(33)
	var hz := sa.position.y
	var sea := hz - 40.0
	_grad(ci, Rect2(0, 0, 1280, sea), Color(0.48, 0.74, 0.96), Color(0.86, 0.94, 1.0))
	for k in 5:
		_puff(ci, Vector2(r.randf_range(60, 1220), r.randf_range(70, sea - 30)), r.randf_range(10, 18), Color(1, 1, 1, 0.9), Color(0.86, 0.92, 1.0, 0.9))
	# sea stacks + lighthouse
	ci.draw_colored_polygon(PackedVector2Array([Vector2(90, sea + 6), Vector2(104, sea - 46), Vector2(132, sea - 54), Vector2(150, sea - 30), Vector2(160, sea + 6)]), Color(0.36, 0.44, 0.54))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(1090, sea + 6), Vector2(1098, sea - 30), Vector2(1150, sea - 38), Vector2(1170, sea + 6)]), Color(0.36, 0.44, 0.54))
	var lx := 1128.0
	var ly := sea - 36.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(lx - 8, ly), Vector2(lx + 8, ly), Vector2(lx + 5, ly - 46), Vector2(lx - 5, ly - 46)]), Color(0.96, 0.96, 0.94))
	for k in 2:
		ci.draw_rect(Rect2(lx - 7 + k, ly - 14 - k * 18, 14 - k * 2, 7), Color(0.85, 0.25, 0.22))
	ci.draw_rect(Rect2(lx - 6, ly - 54, 12, 8), Color(1.0, 0.92, 0.55))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(lx - 8, ly - 54), Vector2(lx + 8, ly - 54), Vector2(lx, ly - 62)]), Color(0.85, 0.25, 0.22))
	# ocean everywhere around the island
	_grad(ci, Rect2(0, sea, 1280, 720 - sea), Color(0.22, 0.52, 0.74), Color(0.08, 0.30, 0.52))
	for i in 70:
		var p := Vector2(r.randf_range(0, 1280), r.randf_range(sea + 4, 716))
		if not sa.grow(20).has_point(p):
			ci.draw_line(p, p + Vector2(r.randf_range(8, 20), 0), Color(0.55, 0.80, 0.95, 0.45), 2.0)


func _floor_water(ci: CanvasItem) -> void:
	_noise_tiles(ci, [Color(0.84, 0.76, 0.56), Color(0.88, 0.80, 0.60), Color(0.91, 0.84, 0.65)], 20)
	for k in 4: # damp sand near the waterline
		ci.draw_rect(arena.grow(-k * 9 - 4), Color(0.66, 0.58, 0.42, 0.20), false, 9.0)
	for b in bits:
		if b["k"] == "grain":
			ci.draw_circle(b["p"], b["s"], Color(0.74, 0.66, 0.48))
	for blob in pools:
		for c in blob: ci.draw_circle(c[0], c[1] + 6, Color(0.70, 0.64, 0.48))
		for c in blob: ci.draw_circle(c[0], c[1] + 3, Color(0.78, 0.90, 0.88))
		for c in blob: ci.draw_circle(c[0], c[1], Color(0.30, 0.63, 0.73))
		for c in blob: ci.draw_circle(c[0] + Vector2(2, 3), c[1] * 0.55, Color(0.20, 0.50, 0.64))
	for b in bits:
		var p: Vector2 = b["p"]
		var s: float = b["s"]
		match b["k"]:
			"shell":
				var col := Color(0.96, 0.74, 0.74) if b["pink"] else Color(0.97, 0.95, 0.90)
				var pts := PackedVector2Array([p])
				for i in 7:
					var a: float = b["a"] - 1.2 + i * 0.4
					pts.append(p + Vector2(cos(a), sin(a)) * s)
				ci.draw_colored_polygon(pts, col)
				ci.draw_polyline(pts, col.darkened(0.3), 1.0)
			"star":
				ci.draw_colored_polygon(_star(p, s, b["a"]), Color(0.95, 0.52, 0.28))
				ci.draw_circle(p, s * 0.3, Color(0.80, 0.36, 0.20))
			"weed":
				for k in 3:
					var pts := PackedVector2Array()
					for i in 6:
						pts.append(p + Vector2(i * 4 * s, sin(i * 1.3 + k) * 3 + k * 4).rotated(b["a"]))
					ci.draw_polyline(pts, Color(0.22, 0.46, 0.26), 2.0)


func _standing_water(_ci: CanvasItem) -> void:
	pass


func _rim_water(ci: CanvasItem) -> void:
	var b := sa.end.y
	ci.draw_rect(Rect2(sa.position.x, b, sa.size.x, 12), Color(0.64, 0.56, 0.40))
	ci.draw_line(Vector2(sa.position.x, b), Vector2(sa.end.x, b), Color(0.95, 0.90, 0.74), 2.0)


# ------------------------------------------------------------------ FIRE: Molten Caldera

func _bg_fire(ci: CanvasItem) -> void:
	var r := _lrng(44)
	var hz := sa.position.y
	_grad(ci, Rect2(0, 0, 1280, hz), Color(0.10, 0.03, 0.05), Color(0.42, 0.12, 0.06))
	for k in 9: # smoke
		ci.draw_circle(Vector2(r.randf_range(0, 1280), r.randf_range(10, 70)), r.randf_range(20, 46), Color(0.22, 0.10, 0.10, 0.55))
	_ridge(ci, r, hz, 14, 46, 30, Color(0.12, 0.06, 0.07))
	# volcano with glowing crater and lava streams
	var top := 34.0
	ci.draw_colored_polygon(PackedVector2Array([Vector2(420, hz), Vector2(560, top + 20), Vector2(598, top + 4), Vector2(682, top + 4),
		Vector2(720, top + 20), Vector2(860, hz)]), Color(0.16, 0.07, 0.08))
	ci.draw_set_transform(Vector2(640, (top + 4) / D), 0.0, Vector2(1, 0.3 / D))
	ci.draw_circle(Vector2.ZERO, 42, Color(1.0, 0.42, 0.10))
	ci.draw_circle(Vector2.ZERO, 24, Color(1.0, 0.80, 0.30))
	View.upright(ci)
	for s in [[606, -1], [640, 0], [670, 1]]:
		var pts := PackedVector2Array()
		var p := Vector2(s[0], top + 6)
		for i in 9:
			pts.append(p)
			p += Vector2(s[1] * r.randf_range(4, 14) + r.randf_range(-5, 5), (hz - top) / 9.0)
		ci.draw_polyline(pts, Color(1.0, 0.45, 0.10), 3.0)
		ci.draw_polyline(pts, Color(1.0, 0.82, 0.35), 1.0)
	# lava sea around the platform, with dark crust plates
	_grad(ci, Rect2(0, hz, 1280, 720 - hz), Color(0.98, 0.48, 0.10), Color(0.72, 0.20, 0.05))
	var y := hz + 4.0
	var row := 0
	while y < 730:
		var x := -10.0 + (23.0 if row % 2 == 1 else 0.0)
		while x < 1300:
			var c := Vector2(x + r.randf_range(-6, 6), y + r.randf_range(-4, 4))
			if not sa.grow(8).has_point(c):
				ci.draw_colored_polygon(_hex(c, r.randf_range(14, 20), r.randf() * 0.5, 0.72), Color(0.26, 0.09, 0.06))
			x += 46
		y += 30
		row += 1


func _floor_fire(ci: CanvasItem) -> void:
	_noise_tiles(ci, [Color(0.16, 0.12, 0.13), Color(0.20, 0.15, 0.15), Color(0.24, 0.18, 0.17)], 20)
	for b in bits:
		if b["k"] == "ash":
			ci.draw_circle(b["p"], b["s"], Color(0.38, 0.34, 0.34))
	for blob in pools:
		for c in blob: ci.draw_circle(c[0], c[1] + 5, Color(0.08, 0.05, 0.05))
		for c in blob: ci.draw_circle(c[0], c[1], Color(0.95, 0.38, 0.08))
		for c in blob: ci.draw_circle(c[0], c[1] * 0.5, Color(1.0, 0.78, 0.30))
	for c in cracks:
		ci.draw_polyline(c, Color(0.07, 0.04, 0.04), 5.0)
		ci.draw_polyline(c, Color(0.92, 0.36, 0.08), 2.5)


func _standing_fire(ci: CanvasItem) -> void:
	for b in bits:
		if b["k"] == "shard": # obsidian shards
			var p := _sp(b["p"])
			var s: float = b["s"]
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 0) * s, p + Vector2(-1, -14) * s, p + Vector2(5, 0) * s]), Color(0.08, 0.06, 0.10))
			ci.draw_line(p + Vector2(-1, -13) * s, p + Vector2(-3, -2) * s, Color(0.55, 0.40, 0.70), 1.0)


func _rim_fire(ci: CanvasItem) -> void:
	var b := sa.end.y
	ci.draw_rect(Rect2(sa.position.x, b, sa.size.x, 18), Color(0.12, 0.08, 0.09))
	ci.draw_line(Vector2(sa.position.x, b + 18), Vector2(sa.end.x, b + 18), Color(1.0, 0.55, 0.15), 2.0)
	ci.draw_line(Vector2(sa.position.x, b), Vector2(sa.end.x, b), Color(0.40, 0.30, 0.30), 2.0)
	ci.draw_rect(Rect2(sa.position.x - 1, sa.position.y, sa.size.x + 2, sa.size.y + 18), Color(1.0, 0.45, 0.10, 0.7), false, 2.0)


# ================================================================== animated FX (every frame)

func update(delta: float) -> void:
	_t += delta
	match id:
		"earth":
			for m in motes:
				m["p"].x += m["v"] * delta
				m["p"].y += sin(_t * 0.8 + m["ph"]) * 6.0 * delta
				if m["p"].x > 1290:
					m["p"].x = -10
		"wind":
			for s in streaks:
				s["p"].x += s["v"] * delta
				if s["p"].x > arena.end.x:
					s["p"] = Vector2(arena.position.x - s["len"], rng.randf_range(arena.position.y + 10, arena.end.y - 10))
			for m in motes:
				m["p"].x -= m["v"] * delta
				if m["p"].x < -60:
					m["p"].x = 1340
		"fire":
			for i in motes.size():
				var m: Dictionary = motes[i]
				m["p"] += m["v"] * delta + Vector2(sin(_t * 2.0 + i) * 8.0 * delta, 0)
				m["life"] -= delta
				if m["life"] <= 0.0 or m["p"].y < 60:
					motes[i] = _new_ember()


func draw_fx(ci: CanvasItem) -> void:
	match id:
		"earth":
			View.upright(ci)
			for m in motes:
				ci.draw_rect(Rect2(m["p"], Vector2(2, 2)), Color(0.98, 0.88, 0.66, 0.45))
		"wind":
			for s in streaks: # ground coords
				var a := 0.5 * clampf(sin((s["p"].x - arena.position.x) / arena.size.x * PI), 0.0, 1.0)
				ci.draw_line(s["p"], s["p"] + Vector2(s["len"], 0), Color(1, 1, 1, a), 2.0)
				ci.draw_line(s["p"] + Vector2(s["len"] * 0.3, 6), s["p"] + Vector2(s["len"] * 0.8, 6), Color(1, 1, 1, a * 0.6), 1.0)
			View.upright(ci)
			for m in motes: # small clouds drifting in the sky
				_puff(ci, m["p"], m["s"], Color(1, 1, 1, 0.85), Color(0.86, 0.88, 1.0, 0.85))
		"water":
			for blob in pools: # shimmer on the tide pools
				for k in blob.size():
					var c: Array = blob[k]
					var off := Vector2(sin(_t * 1.3 + k) * c[1] * 0.4, cos(_t * 0.9 + k * 2.0) * c[1] * 0.3)
					ci.draw_line(c[0] + off - Vector2(6, 0), c[0] + off + Vector2(6, 0), Color(1, 1, 1, 0.55), 2.0)
			View.upright(ci)
			for s in streaks: # ocean wave dashes bobbing
				var o := sin(_t * 1.5 + s["ph"]) * 6.0
				ci.draw_line(s["p"] + Vector2(o, 0), s["p"] + Vector2(o + s["len"], 0), Color(0.62, 0.86, 0.98, 0.55), 2.0)
			_foam(ci)
		"fire":
			var pulse := 0.5 + 0.5 * sin(_t * 2.2)
			for i in cracks.size(): # glowing lava cracks
				var a := 0.25 + 0.35 * (0.5 + 0.5 * sin(_t * 2.0 + i * 0.7))
				ci.draw_polyline(cracks[i], Color(1.0, 0.75, 0.25, a), 1.5)
			for blob in pools:
				for c in blob:
					ci.draw_circle(c[0], c[1] * (0.35 + 0.1 * pulse), Color(1.0, 0.95, 0.6, 0.5))
			View.upright(ci)
			for m in motes:
				var col := Color(1.0, 0.85, 0.35) if m["hot"] else Color(1.0, 0.45, 0.12)
				col.a = clampf(m["life"] / 2.0, 0.0, 0.9)
				ci.draw_rect(Rect2(m["p"], Vector2(m["s"], m["s"])), col)
	View.ground(ci)


## White foam lapping around the beach island (screen space).
func _foam(ci: CanvasItem) -> void:
	var r := sa.grow(5)
	var pts := PackedVector2Array()
	var step := 14.0
	var i := 0
	var x := r.position.x
	while x <= r.end.x: # top edge
		pts.append(Vector2(x, r.position.y - 3 - 3 * sin(_t * 2.0 + i * 0.7))); x += step; i += 1
	var y := r.position.y
	while y <= r.end.y + 12: # right edge
		pts.append(Vector2(r.end.x + 3 + 3 * sin(_t * 2.0 + i * 0.7), y)); y += step; i += 1
	x = r.end.x
	while x >= r.position.x: # bottom edge
		pts.append(Vector2(x, r.end.y + 12 + 3 * sin(_t * 2.0 + i * 0.7))); x -= step; i += 1
	y = r.end.y + 12
	while y >= r.position.y: # left edge
		pts.append(Vector2(r.position.x - 3 - 3 * sin(_t * 2.0 + i * 0.7), y)); y -= step; i += 1
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(1, 1, 1, 0.75), 3.0)
