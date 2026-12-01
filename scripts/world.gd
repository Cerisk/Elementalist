extends Node2D
## The arena: owns the player, ally, enemies, wave spawning, terrain,
## and shared helper functions abilities call (damage_area, spawn_*, delay...).

signal exit_to_menu

const Player = preload("res://scripts/player.gd")
const Ally = preload("res://scripts/ally.gd")
const Enemy = preload("res://scripts/enemy.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Zone = preload("res://scripts/zone.gd")
const Effect = preload("res://scripts/effect.gd")
const Hud = preload("res://scripts/hud.gd")
const Rock = preload("res://scripts/rock.gd")
const View = preload("res://scripts/view.gd")

## Each wave = enemy kind -> count. Extend freely.
const WAVES := [
	{"grunt": 5},
	{"grunt": 6, "spitter": 3},
	{"grunt": 6, "spitter": 4, "brute": 1},
]

var element_id := "fire"
var autotest := false
## Arena in GROUND units. On screen y is squashed by View.DEPTH (0.8),
## so this 650-tall ground area appears ~520 px tall (screen y 96..616).
var arena := Rect2(40, 120, 1200, 650)
var obstacles: Array = [] # rock.gd nodes (boulders + Earth walls)
var player
var ally
var hud

var state := "intermission" # intermission | fighting | victory | defeat
var wave_idx := -1
var state_t := 2.0
var spawn_queue: Array = []
var spawn_t := 0.0
var kills := 0
var score := 0
var elapsed := 0.0
var shake_amt := 0.0
var stats := {} # ability usage counts (used by autotest)


func _ready() -> void:
	# 3/4 view: squash the ground plane and depth-sort children by their y (feet)
	scale = Vector2(1.0, View.DEPTH)
	y_sort_enabled = true
	# a few permanent rocks so terrain matters
	for p in [Vector2(400, 310), Vector2(880, 600), Vector2(640, 690), Vector2(980, 290), Vector2(290, 640)]:
		add_obstacle(p, 28.0, -1.0)

	player = Player.new()
	player.setup(self, element_id)
	player.autotest = autotest
	player.position = Vector2(640, 460)
	add_child(player)

	ally = Ally.new()
	ally.setup(self, player)
	ally.position = Vector2(590, 500)
	add_child(ally)

	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.world = self
	layer.add_child(hud)


func _process(delta: float) -> void:
	elapsed += delta
	match state:
		"intermission":
			state_t -= delta
			if state_t <= 0.0:
				_start_wave(wave_idx + 1)
		"fighting":
			spawn_t -= delta
			if spawn_queue.size() > 0 and spawn_t <= 0.0:
				spawn_t = 0.35
				_spawn_enemy(spawn_queue.pop_front())
			if spawn_queue.is_empty() and enemies().is_empty():
				if wave_idx >= WAVES.size() - 1:
					state = "victory"
					hud.banner("VICTORY!", Color(1, 0.9, 0.4), 999.0)
				else:
					state = "intermission"
					state_t = 2.5
					hud.banner("Wave %d cleared" % (wave_idx + 1), Color(0.7, 1, 0.7), 2.0)

	# screen shake
	shake_amt = move_toward(shake_amt, 0.0, 30.0 * delta)
	position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		var w = load("res://scripts/world.gd").new()
		w.element_id = element_id
		get_parent().start_world(w)
	elif event.is_action_pressed("back"):
		exit_to_menu.emit()


func _start_wave(i: int) -> void:
	wave_idx = i
	state = "fighting"
	spawn_queue.clear()
	var wave: Dictionary = WAVES[i]
	for kind in wave:
		for n in wave[kind]:
			spawn_queue.append(kind)
	spawn_queue.shuffle()
	hud.banner("Wave %d / %d" % [i + 1, WAVES.size()], Color(1, 1, 1), 1.5)


func _spawn_enemy(kind: String) -> void:
	var e = Enemy.new()
	e.setup(self, kind)
	# spawn on a random arena edge, away from the player
	var p := Vector2.ZERO
	for attempt in 10:
		var side := randi() % 4
		match side:
			0: p = Vector2(randf_range(arena.position.x, arena.end.x), arena.position.y + 20)
			1: p = Vector2(randf_range(arena.position.x, arena.end.x), arena.end.y - 20)
			2: p = Vector2(arena.position.x + 20, randf_range(arena.position.y, arena.end.y))
			_: p = Vector2(arena.end.x - 20, randf_range(arena.position.y, arena.end.y))
		if p.distance_to(player.position) > 300.0:
			break
	e.position = p
	add_child(e)
	spawn_effect({"kind": "ring", "pos": p, "radius": 30.0, "color": e.body_color, "dur": 0.4})


# =========================================================== queries

func enemies() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.dead)


func friendlies() -> Array:
	return get_tree().get_nodes_in_group("friendly").filter(func(f): return not f.dead)


func projectiles() -> Array:
	return get_tree().get_nodes_in_group("projectiles")


func nearest_enemy(from: Vector2, max_dist: float = INF):
	return _nearest(enemies(), from, max_dist)


func nearest_friendly(from: Vector2):
	return _nearest(friendlies(), from, INF)


func _nearest(list: Array, from: Vector2, max_dist: float):
	var best = null
	var best_d := max_dist
	for n in list:
		var d := from.distance_to(n.position)
		if d < best_d:
			best_d = d
			best = n
	return best


func tailwind_active() -> bool:
	return is_instance_valid(player) and player.tailwind_t > 0.0


func point_blocked(p: Vector2, r: float) -> bool:
	for o in obstacles:
		if p.distance_to(o.position) < o.r + r:
			return true
	return false


## Push an entity out of rocks/walls and keep it inside the arena.
func resolve_position(ent) -> void:
	for o in obstacles:
		var d: Vector2 = ent.position - o.position
		var minimum: float = o.r + ent.radius
		if d.length() < minimum:
			if d.length() < 0.01:
				d = Vector2.RIGHT
			ent.position = o.position + d.normalized() * minimum
	ent.position.x = clamp(ent.position.x, arena.position.x + ent.radius, arena.end.x - ent.radius)
	ent.position.y = clamp(ent.position.y, arena.position.y + ent.radius, arena.end.y - ent.radius)


# =========================================================== actions (used by abilities)

## Damage + status to every target of `target_team` ("enemy"/"friendly") in a circle.
func damage_area(center: Vector2, r: float, dmg: float, target_team := "enemy", knockback := 0.0,
		stun := 0.0, slow := 0.0, slow_time := 0.0, burn_dps := 0.0, burn_time := 0.0) -> int:
	var list := enemies() if target_team == "enemy" else friendlies()
	var hits := 0
	for t in list:
		if t.position.distance_to(center) <= r + t.radius:
			hits += 1
			t.take_damage(dmg, center, knockback)
			if t.dead:
				continue
			if stun > 0.0: t.apply_stun(stun)
			if slow > 0.0: t.apply_slow(slow, slow_time)
			if burn_dps > 0.0: t.apply_burn(burn_dps, burn_time)
	# Fire passive: everything Fire hits burns
	if target_team == "enemy" and element_id == "fire" and burn_dps <= 0.0:
		for t in list:
			if not t.dead and t.position.distance_to(center) <= r + t.radius:
				t.apply_burn(3.0, 2.0)
	return hits


func spawn_projectile(cfg: Dictionary):
	var p = Projectile.new()
	p.configure(self, cfg)
	add_child(p)
	return p


func spawn_zone(cfg: Dictionary):
	var z = Zone.new()
	z.configure(self, cfg)
	add_child(z)
	return z


func spawn_effect(cfg: Dictionary) -> void:
	var e = Effect.new()
	e.configure(cfg)
	add_child(e)


## Floating text. `pos` is a ground position (usually feet); `lift` = screen px above it.
func spawn_text(pos: Vector2, txt: String, color: Color, lift := 70.0) -> void:
	spawn_effect({"kind": "text", "pos": pos, "text": txt, "color": color, "dur": 0.7, "lift": lift})


## Adds a rock pillar/boulder. life = -1 for permanent terrain.
func add_obstacle(pos: Vector2, r: float, life: float) -> void:
	var rock = Rock.new()
	rock.setup(self, pos, r, life)
	add_child(rock)
	obstacles.append(rock)
	for n in enemies() + friendlies():
		resolve_position(n)


func delay(t: float, fn: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(func():
		if is_instance_valid(self) and is_inside_tree():
			fn.call())


func shake(amount: float) -> void:
	shake_amt = max(shake_amt, amount)


# =========================================================== events

func ability_used(el_id: String, slot: String) -> void:
	var key := "%s.%s" % [el_id, slot]
	stats[key] = stats.get(key, 0) + 1


func on_enemy_killed(e) -> void:
	kills += 1
	score += Enemy.TYPES[e.kind]["score"]
	spawn_effect({"kind": "burst", "pos": e.position, "radius": e.radius * 1.6, "color": e.body_color, "dur": 0.3})


func on_player_died() -> void:
	state = "defeat"
	hud.banner("DEFEATED", Color(1, 0.3, 0.3), 999.0)


# =========================================================== drawing (floor + back wall)

func _draw() -> void:
	# back wall (stands up from the top edge of the arena, drawn in screen units)
	var wall_h := 46.0 / View.DEPTH
	var wall := Rect2(arena.position.x, arena.position.y - wall_h, arena.size.x, wall_h)
	draw_rect(wall, Color(0.30, 0.28, 0.30))
	var bh := 12.0 / View.DEPTH
	var row := 0
	var y := wall.position.y
	while y < arena.position.y - 1.0:
		var off := 0.0 if row % 2 == 0 else 24.0
		var x := wall.position.x - off
		while x < wall.end.x:
			draw_rect(Rect2(max(x, wall.position.x), y, min(46.0, wall.end.x - max(x, wall.position.x)), bh - 2.0 / View.DEPTH), Color(0.38, 0.35, 0.37))
			x += 48.0
		y += bh
		row += 1
	draw_rect(Rect2(wall.position.x, wall.position.y - 3, wall.size.x, 6), Color(0.5, 0.47, 0.48))
	# floor: checkered stone tiles - on the squashed ground they read as a tilted floor
	var tile := 50.0
	var ty := arena.position.y
	var j := 0
	while ty < arena.end.y:
		var tx := arena.position.x
		var i := 0
		while tx < arena.end.x:
			var c := Color(0.22, 0.25, 0.20) if (i + j) % 2 == 0 else Color(0.20, 0.23, 0.18)
			draw_rect(Rect2(tx, ty, min(tile, arena.end.x - tx), min(tile, arena.end.y - ty)), c)
			tx += tile
			i += 1
		ty += tile
		j += 1
	# shadow cast by the back wall + front ledge
	draw_rect(Rect2(arena.position.x, arena.position.y, arena.size.x, 18), Color(0, 0, 0, 0.25))
	draw_rect(arena, Color(0.45, 0.45, 0.4, 0.7), false, 3.0)
	draw_rect(Rect2(arena.position.x, arena.end.y, arena.size.x, 16.0 / View.DEPTH), Color(0.15, 0.14, 0.15))
