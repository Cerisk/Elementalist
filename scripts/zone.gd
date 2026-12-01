extends Node2D
## Persistent ground area: healing pools (Water), burning ground (Fire), etc.
## Heals friendlies and/or damages + slows enemies standing inside each frame.

var world
var radius := 60.0
var duration := 3.0
var heal_ps := 0.0 # heal per second to friendlies
var dps := 0.0 # damage per second to enemies
var slow := 0.0 # slow applied to enemies inside
var color := Color.WHITE
var _t := 0.0


func configure(w, cfg: Dictionary) -> void:
	world = w
	for k in cfg:
		if k == "pos":
			position = cfg[k]
		elif k in self:
			set(k, cfg[k])
	z_index = 1


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	if heal_ps > 0.0:
		for f in world.friendlies():
			if f.position.distance_to(position) <= radius + f.radius * 0.5:
				f.heal(heal_ps * delta)
	if dps > 0.0 or slow > 0.0:
		for e in world.enemies():
			if e.position.distance_to(position) <= radius + e.radius * 0.5:
				if dps > 0.0:
					e.hp -= dps * delta * (1.0 - e.defense)
					if e.hp <= 0.0:
						e.die()
				if slow > 0.0:
					e.apply_slow(slow, 0.2)
	queue_redraw()


func _draw() -> void:
	var fade: float = clamp((duration - _t) / 0.5, 0.0, 1.0)
	var pulse := 0.05 * sin(_t * 6.0)
	draw_circle(Vector2.ZERO, radius, Color(color, (0.22 + pulse) * fade))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(color, 0.7 * fade), 2.0)
	if heal_ps > 0.0:
		# little "+" signs to read as healing
		for i in 4:
			var a := _t * 1.5 + i * TAU / 4.0
			var p := Vector2(cos(a), sin(a)) * radius * 0.55
			draw_line(p + Vector2(-4, 0), p + Vector2(4, 0), Color(0.7, 1, 0.7, fade), 2.0)
			draw_line(p + Vector2(0, -4), p + Vector2(0, 4), Color(0.7, 1, 0.7, fade), 2.0)
