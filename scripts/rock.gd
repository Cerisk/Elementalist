extends Node2D
## A piece of terrain with height: permanent boulders, or Earth's Stone Wall pillars.
## Blocks movement for everyone and blocks enemy projectiles (see world.gd).

const View = preload("res://scripts/view.gd")

var world
var r := 28.0 # collision radius on the ground
var life := -1.0 # seconds left; -1 = permanent
var temp := false # true for Earth wall pillars
var style := "" # arena theme for permanent rocks: earth | wind | water | fire ("" = plain stone)
var _rise := 0.0
var _seed := 0.0


func setup(w, pos: Vector2, radius: float, lifetime: float) -> void:
	world = w
	position = pos
	r = radius
	life = lifetime
	temp = lifetime > 0.0
	_rise = 0.0 if temp else 1.0
	_seed = randf() * 10.0
	z_index = 2


func _process(delta: float) -> void:
	if _rise < 1.0:
		_rise = min(1.0, _rise + delta * 6.0)
		queue_redraw()
	if temp:
		life -= delta
		if life <= 0.0:
			world.obstacles.erase(self)
			queue_free()
		elif life < 1.0:
			queue_redraw()


func _draw() -> void:
	View.shadow(self, r * 1.15, 0.4)
	View.upright(self)
	var alpha: float = clamp(life, 0.3, 1.0) if temp and life < 1.0 else 1.0
	if temp:
		# Earth pillar: front face + lit top
		var h := r * 2.4 * _rise
		var base := Color(0.55, 0.40, 0.24, alpha)
		View.ellipse(self, Vector2(0, 0), r, r * 0.45, base.darkened(0.25)) # rounded bottom
		draw_rect(Rect2(-r, -h, r * 2.0, h), base)
		draw_rect(Rect2(r * 0.4, -h, r * 0.6, h), Color(0, 0, 0, 0.18 * alpha)) # side shade
		for i in 3:
			var y := -h * (0.25 + i * 0.25)
			draw_line(Vector2(-r, y), Vector2(r, y + 3), Color(0, 0, 0, 0.15 * alpha), 1.5)
		View.ellipse(self, Vector2(0, -h), r, r * 0.45, Color(0.78, 0.62, 0.38, alpha))
	elif style == "wind":
		_draw_column()
	else:
		_draw_boulder()
	View.ground(self)


## Themed boulder (Sunbaked Canyon sandstone, Tidepool barnacle rock, Molten Caldera obsidian).
func _draw_boulder() -> void:
	var h := r * 1.5
	var c: Color = {"earth": Color(0.74, 0.50, 0.30), "water": Color(0.36, 0.41, 0.47), "fire": Color(0.17, 0.12, 0.14)}.get(style, Color(0.45, 0.42, 0.38))
	if style == "water": # wet foam ring at the base
		View.ellipse(self, Vector2(0, -2), r * 1.25, r * 0.5, Color(1, 1, 1, 0.45))
	View.ellipse(self, Vector2(0, -h * 0.45), r * 1.05, h * 0.62, c.darkened(0.35))
	View.ellipse(self, Vector2(-r * 0.08, -h * 0.55), r * 0.95, h * 0.55, c)
	View.ellipse(self, Vector2(-r * 0.3, -h * 0.8), r * 0.45, h * 0.18, c.lightened(0.25) if style != "fire" else Color(0.42, 0.32, 0.45))
	match style:
		"earth": # sandstone strata
			for k in 3:
				var y := -h * (0.3 + k * 0.18)
				draw_line(Vector2(-r * 0.85, y), Vector2(r * 0.85, y + 2), Color(0.55, 0.34, 0.20, 0.8), 2.0)
		"water": # barnacles + hanging seaweed
			var rr := _lrng()
			for k in 9:
				draw_circle(Vector2(rr.randf_range(-r * 0.7, r * 0.7), -h * rr.randf_range(0.2, 0.75)), rr.randf_range(1.5, 2.8), Color(0.88, 0.88, 0.84))
			for side in [-1, 1]:
				var pts := PackedVector2Array()
				for k in 6:
					pts.append(Vector2(side * (r * 0.8 - k), -h * 0.7 + k * 6) + Vector2(sin(k * 1.4) * 2.0, 0))
				draw_polyline(pts, Color(0.20, 0.50, 0.26), 3.0)
		"fire": # glowing lava cracks
			draw_polyline(PackedVector2Array([Vector2(-r * 0.6, -h * 0.7), Vector2(-r * 0.2, -h * 0.45), Vector2(-r * 0.35, -h * 0.2)]), Color(1.0, 0.5, 0.12), 2.0)
			draw_polyline(PackedVector2Array([Vector2(r * 0.15, -h * 0.85), Vector2(r * 0.3, -h * 0.55), Vector2(r * 0.6, -h * 0.4)]), Color(1.0, 0.5, 0.12), 2.0)
		_:
			draw_line(Vector2(r * 0.1, -h * 0.5), Vector2(r * 0.45, -h * 0.2), Color(0, 0, 0, 0.25), 2.0)


## Cloudtop Sanctuary obstacle: a broken marble column on a puff of cloud.
func _draw_column() -> void:
	var h := r * 2.6
	var w := r * 0.68
	for k in 5: # cloud puff around the base
		View.ellipse(self, Vector2((k - 2) * r * 0.45, -2), r * 0.55, r * 0.3, Color(0.86, 0.87, 0.98))
	draw_rect(Rect2(-r * 0.95, -r * 0.55, r * 1.9, r * 0.55), Color(0.84, 0.84, 0.92)) # plinth
	draw_rect(Rect2(-r * 0.95, -r * 0.55, r * 1.9, 4), Color(0.96, 0.96, 1.0))
	draw_rect(Rect2(-w, -h, w * 2, h - r * 0.55), Color(0.95, 0.95, 1.0)) # shaft
	for k in 4: # fluting
		var x := -w + (k + 1) * (w * 2) / 5.0
		draw_line(Vector2(x, -h + 6), Vector2(x, -r * 0.6), Color(0.80, 0.80, 0.92), 2.0)
	draw_rect(Rect2(-w, -h * 0.62, w * 2, 5), Color(0.92, 0.78, 0.40)) # gold band
	draw_rect(Rect2(w * 0.45, -h, w * 0.55, h - r * 0.55), Color(0, 0, 0, 0.08)) # side shade
	draw_colored_polygon(PackedVector2Array([Vector2(-w, -h), Vector2(-w * 0.4, -h - 9), Vector2(0, -h - 3), # broken top
		Vector2(w * 0.5, -h - 12), Vector2(w, -h - 4), Vector2(w, -h + 2), Vector2(-w, -h + 2)]), Color(0.95, 0.95, 1.0))


func _lrng() -> RandomNumberGenerator:
	var rr := RandomNumberGenerator.new()
	rr.seed = int(position.x * 7 + position.y * 13)
	return rr
