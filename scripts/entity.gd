extends Node2D

const View = preload("res://scripts/view.gd")
## Base class for anything with HP that moves around the arena
## (player, ally, enemies). Handles damage, shields, status effects
## (stun / slow / burn / knockback) and collision with the arena.

var world # world.gd
var team := "enemy" # "player" (player + allies) or "enemy"
var radius := 16.0
var max_hp := 100.0
var hp := 100.0
var base_speed := 100.0
var defense := 0.0 # fraction of incoming damage blocked (negative = takes extra)
var knockback_immune := false
var shield := 0.0
var dead := false
var body_color := Color.WHITE
var height_px := 40.0 # on-screen height of the standing figure (for HP bars / text)

# status effects
var stun_t := 0.0
var slow_t := 0.0
var slow_amt := 0.0
var burn_t := 0.0
var burn_dps := 0.0
var dots: Array = [] # stacking damage-over-time instances: {"dps": float, "t": seconds left}
var knock := Vector2.ZERO
var flash_t := 0.0
var invuln_t := 0.0


func take_damage(amount: float, from_pos = null, knockback: float = 0.0) -> void:
	if dead or invuln_t > 0.0:
		return
	amount *= (1.0 - defense)
	if shield > 0.0:
		var absorbed: float = min(shield, amount)
		shield -= absorbed
		amount -= absorbed
	hp -= amount
	flash_t = 0.1
	if amount >= 1.0:
		var c := Color(1, 0.9, 0.5) if team == "enemy" else Color(1, 0.4, 0.4)
		world.spawn_text(position + Vector2(randf_range(-8, 8), 0), str(int(round(amount))), c, height_px + 12.0)
	if knockback > 0.0 and not knockback_immune and from_pos != null:
		var dir: Vector2 = position - from_pos
		if dir.length() < 0.01:
			dir = Vector2.RIGHT.rotated(randf() * TAU)
		knock += dir.normalized() * knockback
	if hp <= 0.0:
		hp = 0.0
		die()


func heal(amount: float) -> void:
	if dead:
		return
	hp = min(max_hp, hp + amount)


func die() -> void:
	if dead:
		return
	dead = true
	on_death()


func on_death() -> void:
	queue_free()


func apply_stun(t: float) -> void:
	stun_t = max(stun_t, t)


func apply_slow(amount: float, t: float) -> void:
	slow_amt = max(slow_amt, amount) if slow_t > 0.0 else amount
	slow_t = max(slow_t, t)


## Stacking DoT: deals exactly `total` damage spread over `duration` seconds (each call stacks).
func apply_dot(total: float, duration: float) -> void:
	if dead or duration <= 0.0:
		return
	dots.append({"dps": total / duration, "t": duration})


func apply_burn(dps: float, t: float) -> void:
	burn_dps = max(burn_dps, dps)
	burn_t = max(burn_t, t)


## Ticks timers/DoTs. Returns a movement multiplier (0 while stunned).
func status_tick(delta: float) -> float:
	flash_t -= delta
	invuln_t -= delta
	if burn_t > 0.0:
		burn_t -= delta
		hp -= burn_dps * delta * (1.0 - defense)
		if hp <= 0.0:
			hp = 0.0
			die()
			return 0.0
	if not dots.is_empty():
		for d in dots:
			hp -= d["dps"] * minf(delta, d["t"]) * (1.0 - defense)
			d["t"] -= delta
		dots = dots.filter(func(d): return d["t"] > 0.0)
		if hp <= 0.0:
			hp = 0.0
			die()
			return 0.0
	if stun_t > 0.0:
		stun_t -= delta
		return 0.0
	if slow_t > 0.0:
		slow_t -= delta
		return 1.0 - slow_amt
	return 1.0


func move_with(vel: Vector2, delta: float) -> void:
	position += (vel + knock) * delta
	knock = knock.move_toward(Vector2.ZERO, 1100.0 * delta)
	world.resolve_position(self)


## Ground-level visuals: shadow + status rings around the feet.
func draw_ground_layer() -> void:
	View.shadow(self, radius * 1.1)
	if shield > 0.0:
		draw_arc(Vector2.ZERO, radius + 7, 0, TAU, 40, Color(0.6, 0.9, 1.0, 0.9), 3.0)
	if slow_t > 0.0:
		draw_arc(Vector2.ZERO, radius + 3, 0, TAU, 32, Color(0.4, 0.6, 1.0, 0.8), 2.0)
	if burn_t > 0.0 or not dots.is_empty():
		draw_arc(Vector2.ZERO, radius + 4, 0, TAU, 32, Color(1.0, 0.5, 0.1, 0.6 + 0.4 * sin(Time.get_ticks_msec() / 60.0)), 2.5)


## Overhead visuals (screen space, call after View.upright): stun stars.
func draw_overhead() -> void:
	if stun_t > 0.0:
		for i in 3:
			var a := Time.get_ticks_msec() / 200.0 + i * TAU / 3.0
			draw_circle(Vector2(cos(a) * 12.0, sin(a) * 4.0 - height_px - 4.0), 3.0, Color(1, 1, 0.3))


## Color to multiply sprites by (white flash on hit, transparency).
func sprite_modulate(alpha: float = 1.0) -> Color:
	if flash_t > 0.0:
		return Color(2.5, 2.5, 2.5, alpha)
	return Color(1, 1, 1, alpha)


# ---------------------------------------------------------------- sprite sheets
# Hero sheets: 6 columns (idle, walk 1-4, cast) x 4 rows (down, left, right, up),
# 64x80 px frames with the feet at y=76, drawn 1:1.
# Built by tools/import_character_sheet.py from docs/art_character_sprite_sheet.png.
const WALK_FPS := 8.0
var sheet: Texture2D
## Sheet layout - defaults match the hero sheets; other characters override these in setup().
var frame_size := Vector2(64, 80)     # one frame, in sheet pixels
var feet_y := 76.0                    # y of the feet inside a frame
var sprite_scale := 1.0               # on-screen scale
var row_for_dir := [0, 1, 2, 3]       # sheet row used for facing down, left, right, up
var anchor_x := [32.0, 32.0, 32.0, 32.0]  # x of the feet inside a frame, per facing
var idle_col := 0
var walk_cols := [1, 2, 3, 4]
var cast_col := 5
var facing_row := 0
var anim_t := 0.0
var cast_t := 0.0


func update_anim(delta: float, move: Vector2, face: Vector2) -> void:
	cast_t -= delta
	if face.length() > 0.1:
		var d := View.screen_dir(face)
		if abs(d.x) > abs(d.y):
			facing_row = 2 if d.x > 0.0 else 1
		else:
			facing_row = 0 if d.y > 0.0 else 3
	anim_t = anim_t + delta if move.length() > 0.1 else 0.0


func draw_sprite(alpha: float = 1.0) -> void:
	if sheet == null:
		return
	var col: int = idle_col
	if cast_t > 0.0:
		col = cast_col
	elif anim_t > 0.0:
		col = walk_cols[int(anim_t * WALK_FPS) % walk_cols.size()]
	var row: int = row_for_dir[facing_row]
	var size := frame_size * sprite_scale
	var ax: float = anchor_x[facing_row] * sprite_scale
	draw_texture_rect_region(sheet, Rect2(Vector2(-ax, -feet_y * sprite_scale), size),
		Rect2(Vector2(col, row) * frame_size, frame_size), sprite_modulate(alpha))


func draw_hp_bar() -> void:
	var w: float = clamp(radius * 2.4, 22.0, 40.0)
	var p := Vector2(-w / 2, -height_px - 10)
	draw_rect(Rect2(p, Vector2(w, 4)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(p, Vector2(w * hp / max_hp, 4)), Color(0.9, 0.2, 0.2))
	if shield > 0.0:
		draw_rect(Rect2(p + Vector2(0, -3), Vector2(min(w, w * shield / max_hp), 2)), Color(0.6, 0.9, 1.0))
