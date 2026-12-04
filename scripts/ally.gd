extends "res://scripts/entity.gd"
## AI teammate: the Penguin Engineer. Exists so team mechanics have something
## to act on: Water heals/shields it, Wind's Gale Burst supercharges its bolts
## and Tailwind doubles its fire rate + makes bolts home.
## When downed it gets back up after a few seconds.
##
## Sprite: assets/sprites/penguin_engineer.png - 4x4 grid of 18x16 frames
## (rows: down, up, left, right; 4 walk frames each), drawn at 1.5x so it is
## about 1/3 the height of the heroes.

const FIRE_EVERY := 1.0
const RANGE := 460.0
const REVIVE_TIME := 6.0
const DISPLAY_NAME := "Engineer"
const WINDUP := 0.25 # stops moving to throw (same casting rule as everyone)

var player
var shoot_cd := 0.5
var windup_t := 0.0
var windup_target = null
var downed_t := 0.0


func setup(w, p) -> void:
	world = w
	player = p
	team = "player"
	max_hp = 100.0
	hp = max_hp
	base_speed = 200.0
	radius = 9.0
	body_color = Color(0.85, 0.85, 0.9)
	sheet = load("res://assets/sprites/penguin_engineer.png")
	frame_size = Vector2(18, 16)
	feet_y = 16.0
	sprite_scale = 1.5
	row_for_dir = [0, 2, 3, 1]          # sheet rows are down, up, left, right
	anchor_x = [7.5, 9.5, 6.5, 7.5]     # feet position per facing (the wrench sticks out to one side)
	idle_col = 0
	walk_cols = [0, 1, 2, 3]
	cast_col = 1
	height_px = 26.0
	add_to_group("friendly")
	z_index = 2


func _process(delta: float) -> void:
	if dead:
		downed_t -= delta
		if downed_t <= 0.0:
			dead = false
			hp = max_hp * 0.5
			add_to_group("friendly")
			world.spawn_text(position, DISPLAY_NAME + " is back!", Color(0.8, 1, 0.8))
		queue_redraw()
		return
	var mult := status_tick(delta)
	if dead:
		return
	# winding up a throw: rooted (stun interrupts)
	if windup_t > 0.0:
		if mult <= 0.0:
			windup_t = 0.0
		else:
			windup_t -= delta
			cast_t = 0.12
			if windup_t <= 0.0 and is_instance_valid(windup_target) and not windup_target.dead:
				var dir: Vector2 = (windup_target.position - position).normalized()
				world.spawn_projectile({"team": "player", "pos": position + dir * 16.0, "vel": dir * 600.0,
					"damage": 10.0, "radius": 4.0, "life": 1.0, "color": Color(0.78, 0.82, 0.88), "shape": "bolt", "height": 14.0})
		move_with(Vector2.ZERO, delta)
		if is_instance_valid(windup_target):
			update_anim(delta, Vector2.ZERO, windup_target.position - position)
		queue_redraw()
		return
	# follow the player, staying a little behind and to the side
	var vel := Vector2.ZERO
	if is_instance_valid(player) and not player.dead:
		var anchor: Vector2 = player.position + Vector2(-38, 30)
		var to := anchor - position
		if to.length() > 30.0:
			vel = to.normalized() * base_speed * min(1.0, to.length() / 80.0)
	move_with(vel * mult, delta)
	var face_to = world.nearest_enemy(position, RANGE)
	update_anim(delta, vel * mult, (face_to.position - position) if face_to else vel)
	# throw: stop first, then wind up
	shoot_cd -= delta * (2.0 if world.tailwind_active() else 1.0)
	if mult > 0.0 and shoot_cd <= 0.0:
		var t = world.nearest_enemy(position, RANGE)
		if t:
			shoot_cd = FIRE_EVERY
			windup_t = WINDUP / (2.0 if world.tailwind_active() else 1.0)
			windup_target = t
	queue_redraw()


func on_death() -> void:
	downed_t = REVIVE_TIME
	remove_from_group("friendly")
	world.spawn_text(position, DISPLAY_NAME + " is down!", Color(1, 0.5, 0.5))


func _draw() -> void:
	draw_ground_layer()
	View.upright(self)
	if dead:
		draw_sprite(0.3)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-20, -height_px - 6), "%.0fs" % max(downed_t, 0.0), HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Color(1, 1, 1, 0.8))
	else:
		draw_sprite()
		draw_overhead()
		draw_hp_bar()
	View.ground(self)
