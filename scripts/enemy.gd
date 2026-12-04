extends "res://scripts/entity.gd"
## Enemy archetypes. Add a new one by adding a case to TYPES and, if it
## needs new behaviour, a branch in _process().
##
## CORE MECHANIC (same as the heroes): enemies can't move and attack at the same time.
## Every attack has a telegraphed wind-up ("windup" seconds): the enemy stops, a red ring fills
## at its feet and a "!" appears. The hit only lands if the target is still in reach when the
## wind-up ends - so you can see it coming and dodge. Stuns and strong knockback interrupt it.

const TYPES := {
	"grunt": {"hp": 42.0, "speed": 115.0, "radius": 14.0, "damage": 10.0, "knock": 160.0,
		"color": Color(0.80, 0.22, 0.28), "score": 10, "windup": 0.35, "reach": 10.0, "recover": 0.9},
	"spitter": {"hp": 32.0, "speed": 95.0, "radius": 13.0, "damage": 6.0, "knock": 100.0,
		"color": Color(0.62, 0.30, 0.85), "score": 15, "range": 260.0, "shoot_every": 1.8,
		"shot_damage": 9.0, "shot_speed": 260.0, "windup": 0.5, "reach": 6.0, "recover": 0.9},
	"brute": {"hp": 280.0, "speed": 62.0, "radius": 26.0, "damage": 26.0, "knock": 320.0,
		"color": Color(0.50, 0.12, 0.12), "score": 60, "defense": 0.1, "windup": 0.7, "reach": 22.0, "recover": 1.4},
}

var kind := "grunt"
var cfg: Dictionary
var attack_cd := 0.0
var strafe_sign := 1.0
var bob_t := 0.0
var face := Vector2.DOWN
var windup_t := 0.0 # > 0 while telegraphing an attack (rooted)
var windup_kind := "" # "melee" | "shot"


func setup(w, k: String) -> void:
	world = w
	kind = k
	cfg = TYPES[k]
	team = "enemy"
	max_hp = cfg["hp"]
	hp = max_hp
	base_speed = cfg["speed"]
	radius = cfg["radius"]
	body_color = cfg["color"]
	defense = cfg.get("defense", 0.0)
	sheet = load("res://assets/sprites/enemy_%s.png" % k)
	height_px = sheet.get_height() - 4.0
	attack_cd = randf_range(0.5, 1.5)
	strafe_sign = 1.0 if randf() < 0.5 else -1.0
	add_to_group("enemies")
	z_index = 2


func _process(delta: float) -> void:
	if dead:
		return
	attack_cd -= delta
	var mult := status_tick(delta)
	if dead:
		return
	var vel := Vector2.ZERO
	var target = world.nearest_friendly(position)

	# ---- winding up an attack: rooted; stun or a big knockback interrupts it
	if windup_t > 0.0:
		if mult <= 0.0 or knock.length() > 220.0:
			windup_t = 0.0
			attack_cd = 0.6
		else:
			windup_t -= delta
			if target:
				face = (target.position - position).normalized()
			if windup_t <= 0.0:
				_release_attack(target)
		move_with(Vector2.ZERO, delta)
		queue_redraw()
		return

	if target and mult > 0.0:
		var to: Vector2 = target.position - position
		var d := to.length()
		var dir: Vector2 = to / max(d, 0.001)
		var reach: float = radius + target.radius + 4.0
		if kind == "spitter":
			var r: float = cfg["range"]
			if attack_cd <= 0.0 and d < 520.0:
				_start_windup("shot") # stop and charge the shot
			elif d > r + 30.0:
				vel = dir * base_speed
			elif d < r - 50.0:
				vel = -dir * base_speed
			else:
				vel = dir.orthogonal() * base_speed * 0.6 * strafe_sign
		elif d <= reach and attack_cd <= 0.0:
			_start_windup("melee") # stop and telegraph the hit
		else:
			vel = dir * base_speed
		if kind == "spitter" and d <= reach and attack_cd <= 0.0 and windup_t <= 0.0:
			_start_windup("melee")
	# soft separation so enemies don't stack
	for o in world.enemies():
		if o == self:
			continue
		var away: Vector2 = position - o.position
		var minimum: float = radius + o.radius
		if away.length() < minimum and away.length() > 0.01:
			vel += away.normalized() * (minimum - away.length()) * 8.0
	move_with(vel * mult, delta)
	bob_t += delta * (1.0 if vel.length() > 5.0 else 0.3) * mult
	if target:
		face = (target.position - position).normalized()
	queue_redraw()


func _start_windup(what: String) -> void:
	windup_kind = what
	windup_t = cfg["windup"]
	attack_cd = cfg["windup"] + cfg["recover"]


## Wind-up finished: the attack happens now (and can miss if the target moved away / dodged).
func _release_attack(target) -> void:
	if target == null or not is_instance_valid(target) or target.dead:
		return
	var to: Vector2 = target.position - position
	if windup_kind == "shot":
		var dir := to.normalized()
		attack_cd = cfg["shoot_every"]
		world.spawn_projectile({"team": "enemy", "pos": position + dir * (radius + 4),
			"vel": dir * cfg["shot_speed"], "damage": cfg["shot_damage"], "radius": 6.0,
			"life": 3.0, "color": Color(0.85, 0.5, 1.0)})
	else:
		if to.length() <= radius + target.radius + cfg["reach"]:
			target.take_damage(cfg["damage"], position, cfg["knock"])
		world.spawn_effect({"kind": "arc", "pos": position, "dir": to.normalized(), "radius": radius + cfg["reach"] + 14.0,
			"half_angle": 0.8, "color": Color(1.0, 0.4, 0.35), "dur": 0.15})


func on_death() -> void:
	world.on_enemy_killed(self)
	queue_free()


## Enemy sheets (tools/generate_enemies.py): 4 animation frames in one row, facing right,
## bottom edge = ground. Mirrored when facing left.
func _draw() -> void:
	draw_ground_layer()
	if windup_t > 0.0: # telegraph ring filling up at the feet
		var k := 1.0 - windup_t / maxf(cfg["windup"], 0.01)
		draw_arc(Vector2.ZERO, radius + 9.0, 0, TAU, 32, Color(1, 0.3, 0.25, 0.35), 2.0)
		draw_arc(Vector2.ZERO, radius + 9.0, -PI / 2.0, -PI / 2.0 + TAU * k, 32, Color(1, 0.35, 0.25, 0.95), 3.0)
	var fw := sheet.get_width() / 4.0
	var fh := float(sheet.get_height())
	var col := int(bob_t * 8.0) % 4
	var flip := -1.0 if face.x < 0.0 else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0 / View.DEPTH))
	draw_texture_rect_region(sheet, Rect2(-fw / 2.0, -fh + 2.0, fw, fh), Rect2(col * fw, 0, fw, fh), sprite_modulate())
	View.upright(self)
	draw_overhead()
	if windup_t > 0.0:
		var font := ThemeDB.fallback_font
		draw_string_outline(font, Vector2(-10, -height_px - 6), "!", HORIZONTAL_ALIGNMENT_CENTER, 20, 20, 4, Color(0.1, 0, 0))
		draw_string(font, Vector2(-10, -height_px - 6), "!", HORIZONTAL_ALIGNMENT_CENTER, 20, 20, Color(1, 0.35, 0.25))
	if hp < max_hp:
		draw_hp_bar()
	View.ground(self)
