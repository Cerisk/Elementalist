extends Node2D
## A piece of terrain with height: permanent boulders, or Earth's Stone Wall pillars.
## Blocks movement for everyone and blocks enemy projectiles (see world.gd).

const View = preload("res://scripts/view.gd")

var world
var r := 28.0 # collision radius on the ground
var life := -1.0 # seconds left; -1 = permanent
var temp := false # true for Earth wall pillars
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
	else:
		# boulder
		var h := r * 1.5
		var c := Color(0.45, 0.42, 0.38)
		View.ellipse(self, Vector2(0, -h * 0.45), r * 1.05, h * 0.62, c.darkened(0.3))
		View.ellipse(self, Vector2(-r * 0.08, -h * 0.55), r * 0.95, h * 0.55, c)
		View.ellipse(self, Vector2(-r * 0.3, -h * 0.8), r * 0.45, h * 0.18, c.lightened(0.25))
		draw_line(Vector2(r * 0.1, -h * 0.5), Vector2(r * 0.45, -h * 0.2), Color(0, 0, 0, 0.25), 2.0)
	View.ground(self)
