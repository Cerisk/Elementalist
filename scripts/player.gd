extends "res://scripts/entity.gd"
## The player character. Stats come from elements.gd; each ability is a
## function named _<element>_<slot>() so adding/changing an ability means
## editing one function + its numbers in elements.gd.

const Elements = preload("res://scripts/elements.gd")

var element_id := "fire"
var el: Dictionary
var cds := {"attack": 0.0, "skill_1": 0.0, "skill_2": 0.0, "dodge": 0.0}
var aim_dir := Vector2.RIGHT
var move_dir := Vector2.ZERO

# dash state (used by dodges and Water's Tidal Surge)
var dash_t := 0.0
var dash_vel := Vector2.ZERO
var dash_damage := 0.0
var dash_knockback := 0.0
var dash_hits := {}
var dash_end_action := ""

var attack_lock_t := 0.0 # heavy attacks briefly slow the player
var tailwind_t := 0.0

# Autotest: when set, abilities are fired automatically (no input needed).
var autotest := false
var auto_t := 0.0
var auto_aim := Vector2(900, 400)


func setup(w, id: String) -> void:
	world = w
	element_id = id
	el = Elements.DATA[id]
	team = "player"
	radius = 16.0
	max_hp = el["max_hp"]
	hp = max_hp
	base_speed = el["move_speed"]
	defense = el["defense"]
	knockback_immune = id == "earth"
	body_color = el["color"]
	sheet = load("res://assets/sprites/%s.png" % id)
	height_px = 66.0
	add_to_group("friendly")
	z_index = 2


func get_aim_point() -> Vector2:
	return auto_aim if autotest else world.get_local_mouse_position()


func _process(delta: float) -> void:
	if dead:
		queue_redraw()
		return
	for k in cds:
		cds[k] = max(0.0, cds[k] - delta)
	tailwind_t = max(0.0, tailwind_t - delta)
	var mult := status_tick(delta)
	if dead:
		return

	var to_aim := get_aim_point() - position
	if to_aim.length() > 1.0:
		aim_dir = to_aim.normalized()

	update_anim(delta, dash_vel if dash_t > 0.0 else move_dir, aim_dir)
	if dash_t > 0.0:
		dash_t -= delta
		move_with(dash_vel, delta)
		_dash_contact()
		if dash_t <= 0.0:
			_on_dash_end()
		queue_redraw()
		return

	if autotest:
		move_dir = Vector2(cos(auto_t * 1.3), sin(auto_t * 0.9))
	else:
		move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var spd := base_speed * mult
	if attack_lock_t > 0.0:
		attack_lock_t -= delta
		spd *= 0.35
	if tailwind_t > 0.0:
		spd *= 1.3
	move_with(move_dir * spd, delta)

	if element_id == "water" and move_dir.length() > 0.1:
		heal(el["passive_regen"] * delta)

	if mult > 0.0: # cannot act while stunned
		if autotest:
			_autotest_inputs(delta)
		else:
			if Input.is_action_pressed("attack"):
				try_use("attack")
			if Input.is_action_just_pressed("skill_1"):
				try_use("skill_1")
			if Input.is_action_just_pressed("skill_2"):
				try_use("skill_2")
			if Input.is_action_just_pressed("dodge"):
				try_use("dodge")
	queue_redraw()


func _autotest_inputs(delta: float) -> void:
	auto_t += delta
	var target = world.nearest_enemy(position, 2000.0)
	if target:
		auto_aim = target.position
	try_use("attack")
	if fmod(auto_t, 2.0) < delta:
		try_use("skill_1")
	if fmod(auto_t + 1.0, 3.0) < delta:
		try_use("skill_2")
	if fmod(auto_t + 0.5, 1.5) < delta:
		try_use("dodge")


func try_use(slot: String) -> bool:
	if cds[slot] > 0.0 or dash_t > 0.0:
		return false
	cds[slot] = el[slot]["cooldown"]
	if slot != "dodge":
		cast_t = 0.18
	call("_%s_%s" % [element_id, slot])
	world.ability_used(element_id, slot)
	return true


func cooldown_ratio(slot: String) -> float:
	return cds[slot] / el[slot]["cooldown"]


# ---------------------------------------------------------------- helpers

func _dodge_dir() -> Vector2:
	return move_dir.normalized() if move_dir.length() > 0.1 else aim_dir


func start_dash(dir: Vector2, distance: float, duration: float, damage := 0.0, knockback := 0.0, end_action := "") -> void:
	dash_t = duration
	dash_vel = dir * (distance / duration)
	dash_damage = damage
	dash_knockback = knockback
	dash_hits.clear()
	dash_end_action = end_action
	invuln_t = duration + 0.05


func _dash_contact() -> void:
	if dash_damage <= 0.0:
		return
	for e in world.enemies():
		if e.dead or dash_hits.has(e.get_instance_id()):
			continue
		if position.distance_to(e.position) <= radius + e.radius + 12.0:
			dash_hits[e.get_instance_id()] = true
			e.take_damage(dash_damage, position, dash_knockback)


func _on_dash_end() -> void:
	if dash_end_action == "tidal_pool":
		var s: Dictionary = el["skill_1"]
		world.spawn_zone({"pos": position, "radius": s["pool_radius"], "duration": s["pool_time"],
			"heal_ps": s["pool_heal"], "color": el["accent"]})
	dash_end_action = ""


# ================================================================== EARTH

func _earth_attack() -> void:
	var a: Dictionary = el["attack"]
	var half := deg_to_rad(a["half_angle_deg"])
	for e in world.enemies():
		var to: Vector2 = e.position - position
		if to.length() <= a["range"] + e.radius and abs(aim_dir.angle_to(to)) <= half:
			e.take_damage(a["damage"], position, a["knockback"])
	attack_lock_t = 0.3
	world.spawn_effect({"kind": "arc", "pos": position, "dir": aim_dir, "radius": a["range"],
		"half_angle": half, "color": el["accent"], "dur": 0.2})
	world.shake(3.0)


func _earth_skill_1() -> void:
	var s: Dictionary = el["skill_1"]
	var origin := position
	var dir := aim_dir
	for i in s["segments"]:
		var p: Vector2 = origin + dir * (40.0 + i * s["spacing"])
		world.delay(i * 0.06, func():
			world.damage_area(p, s["radius"], s["damage"], "enemy", 0.0, s["stun"])
			world.spawn_effect({"kind": "spike", "pos": p, "radius": s["radius"], "color": el["color"], "dur": 0.45})
			world.shake(2.0))


func _earth_skill_2() -> void:
	var s: Dictionary = el["skill_2"]
	var center := position + aim_dir * 95.0
	var perp := aim_dir.orthogonal()
	var n: int = s["rocks"]
	for i in n:
		var p: Vector2 = center + perp * (i - (n - 1) / 2.0) * (s["rock_radius"] * 1.7)
		world.add_obstacle(p, s["rock_radius"], s["duration"])
		world.damage_area(p, s["rock_radius"] + 10.0, s["damage"], "enemy", 250.0, 0.5)
	world.spawn_effect({"kind": "ring", "pos": center, "radius": 80.0, "color": el["accent"], "dur": 0.3})
	world.shake(4.0)


func _earth_dodge() -> void:
	var d: Dictionary = el["dodge"]
	start_dash(_dodge_dir(), d["distance"], d["duration"])


# =================================================================== WIND

func _wind_attack() -> void:
	var a: Dictionary = el["attack"]
	var dir := aim_dir.rotated(randf_range(-a["spread"], a["spread"]))
	world.spawn_projectile({"team": "player", "pos": position + dir * 18.0, "vel": dir * a["speed"],
		"damage": a["damage"], "radius": 4.0, "life": a["life"], "color": el["accent"], "shape": "blade"})


func _wind_skill_1() -> void:
	# Gale Burst: reflect enemy projectiles, supercharge friendly ones, push enemies.
	var s: Dictionary = el["skill_1"]
	for p in world.projectiles():
		if p.position.distance_to(position) > s["radius"]:
			continue
		if p.team == "enemy":
			p.reflect(position, s["reflect_mult"], el["accent"])
		elif not p.boosted:
			p.boost(s["boost_mult"])
	world.damage_area(position, s["radius"], s["damage"], "enemy", s["knockback"], 0.0, 0.4, 1.5)
	world.spawn_effect({"kind": "ring", "pos": position, "radius": s["radius"], "color": el["accent"], "dur": 0.35})


func _wind_skill_2() -> void:
	tailwind_t = el["skill_2"]["duration"]
	world.spawn_effect({"kind": "ring", "pos": position, "radius": 60.0, "color": el["accent"], "dur": 0.4})
	world.spawn_text(position, "TAILWIND!", el["accent"])


func _wind_dodge() -> void:
	var d: Dictionary = el["dodge"]
	start_dash(_dodge_dir(), d["distance"], d["duration"])


# ================================================================== WATER

func _water_attack() -> void:
	var a: Dictionary = el["attack"]
	world.spawn_projectile({"team": "player", "pos": position + aim_dir * 18.0, "vel": aim_dir * a["speed"],
		"damage": a["damage"], "radius": 7.0, "life": a["life"], "color": el["accent"], "pierce": 1,
		"slow": a["slow"], "slow_time": a["slow_time"]})


func _water_skill_1() -> void:
	var s: Dictionary = el["skill_1"]
	start_dash(aim_dir, s["distance"], s["duration"], s["damage"], s["knockback"], "tidal_pool")
	world.spawn_effect({"kind": "ring", "pos": position, "radius": 40.0, "color": el["accent"], "dur": 0.25})


func _water_skill_2() -> void:
	var s: Dictionary = el["skill_2"]
	world.spawn_zone({"pos": position, "radius": s["radius"], "duration": s["duration"],
		"heal_ps": s["heal"], "slow": s["slow"], "color": el["color"]})
	for f in world.friendlies():
		if f.position.distance_to(position) <= s["radius"]:
			f.shield = max(f.shield, s["shield"])
	world.spawn_effect({"kind": "ring", "pos": position, "radius": s["radius"], "color": el["accent"], "dur": 0.4})


func _water_dodge() -> void:
	var d: Dictionary = el["dodge"]
	start_dash(_dodge_dir(), d["distance"], d["duration"])


# =================================================================== FIRE

func _fire_attack() -> void:
	var a: Dictionary = el["attack"]
	world.spawn_projectile({"team": "player", "pos": position + aim_dir * 18.0, "vel": aim_dir * a["speed"],
		"damage": a["damage"], "radius": 8.0, "life": a["life"], "color": el["color"],
		"explode_radius": a["explode_radius"], "burn_dps": a["burn_dps"], "burn_time": a["burn_time"]})


func _fire_skill_1() -> void:
	var s: Dictionary = el["skill_1"]
	world.damage_area(position, s["radius"], s["damage"], "enemy", s["knockback"], 0.0, 0.0, 0.0,
		s["burn_dps"], s["burn_time"])
	world.spawn_effect({"kind": "burst", "pos": position, "radius": s["radius"], "color": el["color"], "dur": 0.35})
	world.spawn_effect({"kind": "ring", "pos": position, "radius": s["radius"], "color": el["accent"], "dur": 0.35})
	world.shake(5.0)


func _fire_skill_2() -> void:
	var s: Dictionary = el["skill_2"]
	var to := get_aim_point() - position
	var target := position + to.limit_length(s["range"])
	world.spawn_effect({"kind": "telegraph", "pos": target, "radius": s["radius"], "color": el["color"], "dur": s["delay"]})
	world.delay(s["delay"], func():
		world.damage_area(target, s["radius"], s["damage"], "enemy", 300.0, s["stun"], 0.0, 0.0, 6.0, 3.0)
		world.spawn_zone({"pos": target, "radius": s["ground_radius"], "duration": s["ground_time"],
			"dps": s["ground_dps"], "color": el["color"]})
		world.spawn_effect({"kind": "burst", "pos": target, "radius": s["radius"], "color": el["accent"], "dur": 0.4})
		world.shake(9.0))


func _fire_dodge() -> void:
	var d: Dictionary = el["dodge"]
	var origin := position
	world.damage_area(origin, 45.0, d["damage"], "enemy", 0.0, 0.0, 0.0, 0.0, 4.0, 2.0)
	world.spawn_effect({"kind": "burst", "pos": origin, "radius": 45.0, "color": el["color"], "dur": 0.3})
	position += _dodge_dir() * d["distance"]
	world.resolve_position(self)
	invuln_t = 0.2
	world.spawn_effect({"kind": "ring", "pos": position, "radius": 30.0, "color": el["accent"], "dur": 0.25})


# ================================================================ drawing

func on_death() -> void:
	world.on_player_died()


func _draw() -> void:
	draw_ground_layer()
	if dead:
		View.upright(self)
		draw_sprite(0.35)
		View.ground(self)
		return
	if tailwind_t > 0.0:
		var a := Time.get_ticks_msec() / 120.0
		for i in 3:
			draw_arc(Vector2.ZERO, radius + 10 + i * 5, a + i, a + i + 1.6, 12, Color(el["accent"], 0.6), 2.0)
	# aim marker on the ground
	draw_arc(aim_dir * (radius + 14), 4, 0, TAU, 12, Color(el["accent"], 0.8), 2.0)
	View.upright(self)
	draw_sprite(0.5 if invuln_t > 0.0 else 1.0)
	draw_overhead()
	View.ground(self)
