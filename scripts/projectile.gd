extends Node2D

const View = preload("res://scripts/view.gd")
## Generic projectile used by the player, the ally and enemies.
## Configured from a Dictionary in world.spawn_projectile().
## Wind's Gale Burst calls reflect() / boost() on these.

var world
var team := "player" # who it belongs to: "player" hits enemies, "enemy" hits friendlies
var vel := Vector2.ZERO
var damage := 10.0
var radius := 5.0
var life := 1.5
var pierce := 0
var color := Color.WHITE
var shape := "orb" # "orb", "blade", "arrow"
var explode_radius := 0.0
var knockback := 0.0
var stun := 0.0
var slow := 0.0
var slow_time := 0.0
var burn_dps := 0.0
var burn_time := 0.0
var height := 26.0 # how high above the ground it flies (screen px)
## Range-limited travel (basic attacks): flies exactly `max_range`, speed changing linearly
## from speed_start to speed_end over that distance. max_range = 0 -> old behaviour (vel + life).
var max_range := 0.0
var speed_start := 0.0
var speed_end := 0.0
var traveled := 0.0
## Stacking DoT applied to everything this projectile damages (Fire's Kindling).
var dot_frac := 0.0
var dot_time := 0.0
var boosted := false
var reflected := false
var _hit := {}
var _done := false


func configure(w, cfg: Dictionary) -> void:
	world = w
	for k in cfg:
		if k == "pos":
			position = cfg[k]
		elif k in self:
			set(k, cfg[k])
	add_to_group("projectiles")
	z_index = 2


func reflect(from_pos: Vector2, mult: float, new_color: Color) -> void:
	team = "player"
	reflected = true
	max_range = 0.0
	var dir := (position - from_pos).normalized()
	if dir == Vector2.ZERO:
		dir = -vel.normalized()
	vel = dir * vel.length() * mult
	damage *= mult
	life = max(life, 1.2)
	color = new_color
	_hit.clear()


func boost(mult: float) -> void:
	boosted = true
	vel *= mult
	speed_start *= mult
	speed_end *= mult
	damage *= mult
	pierce += 1
	life *= 1.2
	max_range *= 1.2


func _process(delta: float) -> void:
	if _done:
		return
	life -= delta
	# Wind's Tailwind: friendly projectiles home in on the nearest enemy.
	if team == "player" and world.tailwind_active():
		var t = world.nearest_enemy(position, 380.0)
		if t:
			var want: float = vel.angle_to(t.position - position)
			vel = vel.rotated(clamp(want, -7.0 * delta, 7.0 * delta))
	if max_range > 0.0:
		var spd := lerpf(speed_start, speed_end, clampf(traveled / max_range, 0.0, 1.0))
		vel = vel.normalized() * spd
		traveled += spd * delta
		if traveled >= max_range: # reached the end of its range
			position += vel * delta * (1.0 - (traveled - max_range) / maxf(spd * delta, 0.001))
			finish()
			return
	position += vel * delta
	if life <= 0.0 or not world.arena.has_point(position):
		finish()
		return
	# terrain (rocks / Earth walls) blocks enemy shots
	if team == "enemy" and world.point_blocked(position, radius):
		finish()
		return
	var targets: Array = world.enemies() if team == "player" else world.friendlies()
	for t in targets:
		if t.dead or _hit.has(t.get_instance_id()):
			continue
		if position.distance_to(t.position) <= radius + t.radius:
			_hit[t.get_instance_id()] = true
			if explode_radius > 0.0:
				finish()
				return
			t.take_damage(damage, position - vel.normalized() * 10.0, knockback)
			if dot_frac > 0.0 and not t.dead: t.apply_dot(damage * dot_frac, dot_time)
			if stun > 0.0: t.apply_stun(stun)
			if slow > 0.0: t.apply_slow(slow, slow_time)
			if burn_dps > 0.0: t.apply_burn(burn_dps, burn_time)
			if pierce <= 0:
				finish()
				return
			pierce -= 1
	queue_redraw()


func finish() -> void:
	if _done:
		return
	_done = true
	if explode_radius > 0.0:
		var tgt := "enemy" if team == "player" else "friendly"
		var hits: Array = world.damage_area(position, explode_radius, damage, tgt, knockback, stun, slow, slow_time,
			burn_dps, burn_time, dot_frac <= 0.0)
		if dot_frac > 0.0:
			for t in hits:
				if not t.dead:
					t.apply_dot(damage * dot_frac, dot_time)
		world.spawn_effect({"kind": "burst", "pos": position, "radius": explode_radius, "color": color, "dur": 0.25})
		world.shake(1.5)
	queue_free()


func _draw() -> void:
	View.shadow(self, radius + 2.0, 0.3)
	View.upright(self)
	var o := Vector2(0, -height)
	var a := View.screen_dir(vel).angle()
	var pts := func(arr: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in arr:
			out.append(o + (p as Vector2).rotated(a))
		return out
	match shape:
		"blade":
			draw_colored_polygon(pts.call([Vector2(10, 0), Vector2(-6, -5), Vector2(-2, 0), Vector2(-6, 5)]), color)
		"bolt":
			# spinning hex bolt / gear thrown by the Penguin Engineer
			var spin := Time.get_ticks_msec() / 60.0
			for i in 6:
				var ang := spin + i * TAU / 6.0
				draw_circle(o + Vector2(cos(ang), sin(ang)) * (radius + 1.0), 1.6, color.darkened(0.2))
			draw_circle(o, radius + 0.5, Color(0.15, 0.14, 0.2))
			draw_circle(o, radius, color)
			draw_circle(o, radius * 0.4, Color(0.15, 0.14, 0.2))
		"arrow":
			var tail: PackedVector2Array = pts.call([Vector2(-10, 0), Vector2(8, 0)])
			draw_line(tail[0], tail[1], color, 2.0)
			draw_colored_polygon(pts.call([Vector2(12, 0), Vector2(6, -4), Vector2(6, 4)]), color)
		_:
			draw_circle(o, radius + 3, Color(color, 0.3))
			draw_circle(o, radius, color)
			draw_circle(o + Vector2(-radius * 0.3, -radius * 0.3), radius * 0.35, Color(1, 1, 1, 0.5))
	if boosted or reflected:
		draw_arc(o, radius + 6, 0, TAU, 16, Color(1, 1, 1, 0.8), 1.5)
	View.ground(self)
