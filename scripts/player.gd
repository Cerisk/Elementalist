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

var attack_lock_t := 0.0 # (legacy, unused)

# Casting - core mechanic (see Elements.CASTING): no moving while winding up / dashing / channeling
var casting := "" # slot currently winding up ("" = none)
var cast_total := 0.0
var cast_elapsed := 0.0
var channel_t := 0.0 # > 0 while channeling (Healing Spring)
var channel_total := 0.0
var channel_zone = null
var dash_cancellable := false
var _stand_msg_t := 0.0

# Aether (energy for abilities - numbers in Elements.AETHER)
var aether := 100.0
var max_aether := 100.0
var aether_regen := 1.0
var aether_fail_t := 0.0 # > 0 briefly after trying to cast without enough Aether (HUD flash)
var _aether_msg_t := 0.0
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
	max_aether = Elements.aether_max(id)
	aether = max_aether # start full
	aether_regen = Elements.aether_regen(id)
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
	aether = minf(max_aether, aether + aether_regen * delta)
	aether_fail_t -= delta
	_aether_msg_t -= delta
	_stand_msg_t -= delta
	if autotest:
		auto_t += delta
	var mult := status_tick(delta)
	if dead:
		return

	var to_aim := get_aim_point() - position
	if to_aim.length() > 1.0:
		aim_dir = to_aim.normalized()

	var input_dir := read_move_input()
	var moving := input_dir.length() > 0.1
	update_anim(delta, dash_vel if dash_t > 0.0 else (Vector2.ZERO if is_busy() else input_dir), aim_dir)

	# a stun interrupts wind-ups and channels
	if mult <= 0.0 and (casting != "" or channel_t > 0.0):
		_interrupt("Interrupted!")

	# ---- dodging / dashing: moving cancels it
	if dash_t > 0.0:
		if moving and dash_cancellable:
			_cancel_dash()
		else:
			dash_t -= delta
			move_with(dash_vel, delta)
			_dash_contact()
			if dash_t <= 0.0:
				_on_dash_end()
			queue_redraw()
			return

	# ---- winding up an ability: moving cancels it (Aether + cooldown are already spent)
	if casting != "":
		if moving:
			_interrupt("Cancelled!")
		else:
			cast_elapsed += delta
			cast_t = 0.12 # hold the cast pose
			move_with(Vector2.ZERO, delta) # rooted (knockback still applies)
			if cast_elapsed >= cast_total:
				_release_cast()
			queue_redraw()
			return

	# ---- channeling: works only while standing still
	if channel_t > 0.0:
		if moving:
			_interrupt("Channel broken!")
		else:
			channel_t -= delta
			cast_t = 0.12
			move_with(Vector2.ZERO, delta)
			if channel_t <= 0.0:
				_end_channel(false)
			queue_redraw()
			return

	# ---- free: move OR start an ability (never both)
	move_dir = input_dir
	var spd := base_speed * mult
	if tailwind_t > 0.0:
		spd *= 1.3
	move_with(move_dir * spd, delta)

	if element_id == "water" and moving:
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


## Movement keys currently held (autotest: alternates between moving and standing still).
func read_move_input() -> Vector2:
	if autotest:
		if fmod(auto_t, 1.8) < 0.6:
			return Vector2(cos(auto_t * 1.3), sin(auto_t * 0.9))
		return Vector2.ZERO
	return Input.get_vector("move_left", "move_right", "move_up", "move_down")


func is_busy() -> bool:
	return casting != "" or dash_t > 0.0 or channel_t > 0.0


func _autotest_inputs(delta: float) -> void:
	if read_move_input().length() > 0.1:
		return # autotest plays by the rules: only casts while standing still
	var target = world.nearest_enemy(position, 2000.0)
	if target:
		auto_aim = target.position
	try_use("attack")
	if fmod(auto_t, 2.0) < delta * 3.0:
		try_use("skill_1")
	if fmod(auto_t + 1.0, 3.0) < delta * 3.0:
		try_use("skill_2")
	if fmod(auto_t + 0.5, 1.5) < delta * 3.0:
		try_use("dodge")


func try_use(slot: String) -> bool:
	if cds[slot] > 0.0 or is_busy():
		return false
	if Elements.CASTING["block_start_while_moving"] and read_move_input().length() > 0.1:
		if _stand_msg_t <= 0.0:
			_stand_msg_t = 1.2
			world.spawn_text(position, "Stand still to cast", Color(0.85, 0.85, 0.95), height_px + 26.0)
		return false
	var cost := Elements.aether_cost(element_id, slot)
	if aether < cost:
		aether_fail_t = 0.35
		if _aether_msg_t <= 0.0:
			_aether_msg_t = 0.9
			world.spawn_text(position, "Not enough Aether", Color(0.86, 0.78, 0.52), height_px + 26.0)
		return false
	aether -= cost # paid up front: a cancelled cast still costs Aether...
	cds[slot] = el[slot]["cooldown"] # ...and still goes on cooldown
	world.ability_used(element_id, slot)
	casting = slot
	cast_total = Elements.cast_time(element_id, slot)
	cast_elapsed = 0.0
	if cast_total <= 0.0:
		_release_cast()
	return true


## Wind-up finished: the ability actually happens.
func _release_cast() -> void:
	var slot := casting
	casting = ""
	if slot != "dodge":
		cast_t = 0.18
	call("_%s_%s" % [element_id, slot])


## Cancel whatever is in progress (wind-up or channel). Aether/cooldown are NOT refunded.
func _interrupt(reason: String) -> void:
	var what := ""
	if casting != "":
		what = el[casting]["name"]
		casting = ""
		cast_t = 0.0
	if channel_t > 0.0:
		what = el["skill_2"]["name"] if what == "" else what
		_end_channel(true)
	if what != "":
		world.ability_cancelled(element_id)
		world.spawn_text(position, reason, Color(1.0, 0.55, 0.45), height_px + 26.0)


func _cancel_dash() -> void:
	dash_t = 0.0
	dash_end_action = "" # e.g. Tidal Surge leaves no pool when cut short
	invuln_t = 0.0
	world.ability_cancelled(element_id)
	world.spawn_text(position, "Cancelled!", Color(1.0, 0.55, 0.45), height_px + 26.0)


func start_channel(seconds: float, zone = null) -> void:
	channel_t = seconds
	channel_total = seconds
	channel_zone = zone


func _end_channel(broken: bool) -> void:
	channel_t = 0.0
	if broken and is_instance_valid(channel_zone):
		channel_zone.duration = minf(channel_zone.duration, channel_zone._t + 0.3) # fade out now
	channel_zone = null


func can_afford(slot: String) -> bool:
	return aether >= Elements.aether_cost(element_id, slot)


func cooldown_ratio(slot: String) -> float:
	return cds[slot] / el[slot]["cooldown"]


# ---------------------------------------------------------------- helpers

## Dodges go toward the cursor (you have to be standing still to start one).
func _dodge_dir() -> Vector2:
	return aim_dir


func start_dash(dir: Vector2, distance: float, duration: float, damage := 0.0, knockback := 0.0, end_action := "") -> void:
	dash_t = duration
	dash_vel = dir * (distance / duration)
	dash_damage = damage
	dash_knockback = knockback
	dash_hits.clear()
	dash_end_action = end_action
	dash_cancellable = true # moving during a dodge/dash cancels it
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


## Basic-attack projectile: travels exactly BASE_RANGE x range_mult (measured from the hero),
## with its speed going from speed_start_mult to speed_end_mult (x AIR_SPEED) over that distance.
func _ranged_cfg(a: Dictionary, dir: Vector2, extra: Dictionary) -> Dictionary:
	var muzzle := 18.0
	var v0: float = Elements.AIR_SPEED * a["speed_start_mult"]
	var cfg := {"team": "player", "pos": position + dir * muzzle, "vel": dir * v0,
		"max_range": Elements.attack_range(element_id) - muzzle, "speed_start": v0,
		"speed_end": Elements.AIR_SPEED * a["speed_end_mult"], "life": 5.0}
	cfg.merge(extra, true)
	return cfg


# ================================================================== EARTH

func _earth_attack() -> void:
	var a: Dictionary = el["attack"]
	var half := deg_to_rad(a["half_angle_deg"])
	for e in world.enemies():
		var to: Vector2 = e.position - position
		if to.length() <= Elements.attack_range("earth") + e.radius and abs(aim_dir.angle_to(to)) <= half:
			e.take_damage(a["damage"], position, a["knockback"])
	world.spawn_effect({"kind": "arc", "pos": position, "dir": aim_dir, "radius": Elements.attack_range("earth"),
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
	world.spawn_projectile(_ranged_cfg(a, dir, {"damage": a["damage"], "radius": 4.0, "color": el["accent"], "shape": "blade"}))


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
	world.spawn_projectile(_ranged_cfg(a, aim_dir, {"damage": a["damage"], "radius": 7.0, "color": el["accent"], "pierce": 1,
		"slow": a["slow"], "slow_time": a["slow_time"]}))


func _water_skill_1() -> void:
	var s: Dictionary = el["skill_1"]
	start_dash(aim_dir, s["distance"], s["duration"], s["damage"], s["knockback"], "tidal_pool")
	world.spawn_effect({"kind": "ring", "pos": position, "radius": 40.0, "color": el["accent"], "dur": 0.25})


func _water_skill_2() -> void:
	var s: Dictionary = el["skill_2"]
	var zone = world.spawn_zone({"pos": position, "radius": s["radius"], "duration": s["channel"],
		"heal_ps": s["heal"], "slow": s["slow"], "color": el["color"]})
	start_channel(s["channel"], zone) # lasts only while you keep still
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
	world.spawn_projectile(_ranged_cfg(a, aim_dir, {"damage": a["damage"], "radius": 8.0, "color": el["color"],
		"explode_radius": a["explode_radius"], "dot_frac": a["dot_frac"], "dot_time": a["dot_time"]}))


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
	_draw_cast_bar()
	View.ground(self)


## Wind-up bar (fills) / channel bar (drains) above the hero.
func _draw_cast_bar() -> void:
	var k := -1.0
	var col: Color = el["accent"]
	if casting != "" and cast_total > 0.0:
		k = cast_elapsed / cast_total
	elif channel_t > 0.0:
		k = channel_t / channel_total
		col = Color(0.6, 0.9, 1.0)
	if k < 0.0:
		return
	var w := 44.0
	var p := Vector2(-w / 2.0, -height_px - 18.0)
	draw_rect(Rect2(p - Vector2(1, 1), Vector2(w + 2, 7)), Color(0, 0, 0, 0.75))
	draw_rect(Rect2(p, Vector2(w * clampf(k, 0.0, 1.0), 5)), col)
