extends "res://scripts/entity.gd"
## Enemy archetypes. Add a new one by adding a case to TYPES and, if it
## needs new behaviour, a branch in _process().

const TYPES := {
	"grunt": {"hp": 42.0, "speed": 115.0, "radius": 14.0, "damage": 10.0, "knock": 160.0,
		"color": Color(0.80, 0.22, 0.28), "score": 10},
	"spitter": {"hp": 32.0, "speed": 95.0, "radius": 13.0, "damage": 6.0, "knock": 100.0,
		"color": Color(0.62, 0.30, 0.85), "score": 15, "range": 260.0, "shoot_every": 1.8,
		"shot_damage": 9.0, "shot_speed": 260.0},
	"brute": {"hp": 280.0, "speed": 62.0, "radius": 26.0, "damage": 26.0, "knock": 320.0,
		"color": Color(0.50, 0.12, 0.12), "score": 60, "defense": 0.1},
}

var kind := "grunt"
var cfg: Dictionary
var attack_cd := 0.0
var strafe_sign := 1.0
var bob_t := 0.0
var face := Vector2.DOWN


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
	if target and mult > 0.0:
		var to: Vector2 = target.position - position
		var d := to.length()
		var dir: Vector2 = to / max(d, 0.001)
		if kind == "spitter":
			var r: float = cfg["range"]
			if d > r + 30.0:
				vel = dir * base_speed
			elif d < r - 50.0:
				vel = -dir * base_speed
			else:
				vel = dir.orthogonal() * base_speed * 0.6 * strafe_sign
			if attack_cd <= 0.0 and d < 520.0:
				attack_cd = cfg["shoot_every"]
				world.spawn_projectile({"team": "enemy", "pos": position + dir * (radius + 4),
					"vel": dir * cfg["shot_speed"], "damage": cfg["shot_damage"], "radius": 6.0,
					"life": 3.0, "color": Color(0.85, 0.5, 1.0)})
		else:
			vel = dir * base_speed
		# melee contact damage (all types)
		if d <= radius + target.radius + 4.0 and attack_cd <= 0.0:
			target.take_damage(cfg["damage"], position, cfg["knock"])
			attack_cd = 0.9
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


func on_death() -> void:
	world.on_enemy_killed(self)
	queue_free()


## Enemy sheets (tools/generate_enemies.py): 4 animation frames in one row, facing right,
## bottom edge = ground. Mirrored when facing left.
func _draw() -> void:
	draw_ground_layer()
	var fw := sheet.get_width() / 4.0
	var fh := float(sheet.get_height())
	var col := int(bob_t * 8.0) % 4
	var flip := -1.0 if face.x < 0.0 else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0 / View.DEPTH))
	draw_texture_rect_region(sheet, Rect2(-fw / 2.0, -fh + 2.0, fw, fh), Rect2(col * fw, 0, fw, fh), sprite_modulate())
	View.upright(self)
	draw_overhead()
	if hp < max_hp:
		draw_hp_bar()
	View.ground(self)
