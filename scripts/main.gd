extends Node2D
## Entry point: sets up input bindings and the screen flow:
##   title (main menu, title_menu.gd) -> "menu" (character select) -> "game" (world.gd)
## Esc goes back one step (game -> character select -> main menu).
##
## Run with  `godot --path . -- --autotest`  to have each element play
## itself for a few seconds and print a report (useful for CI / AI agents).

const Elements = preload("res://scripts/elements.gd")
const World = preload("res://scripts/world.gd")
const TitleMenu = preload("res://scripts/title_menu.gd")

var state := "title" # title | menu (character select) | game
var title
var selected := 0
var world = null
var _t := 0.0
var _portraits := {}

# autotest
var autotest := false
var test_index := 0
var test_t := 0.0
const TEST_SECONDS := 14.0


func _ready() -> void:
	_setup_input()
	for id in Elements.ORDER:
		_portraits[id] = load(Elements.DATA[id]["portrait"])
	title = TitleMenu.new()
	title.chosen.connect(_on_title_chosen)
	add_child(title)
	if "--charselect" in OS.get_cmdline_user_args():
		_show_character_select()
	if "--autotest" in OS.get_cmdline_user_args():
		autotest = true
		print("[autotest] starting")
		_start_test(0)


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_J], "skill_1": [KEY_Q, KEY_K], "skill_2": [KEY_E, KEY_L],
		"dodge": [KEY_SPACE, KEY_SHIFT], "restart": [KEY_R], "back": [KEY_ESCAPE],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var mouse := {"attack": MOUSE_BUTTON_LEFT, "skill_1": MOUSE_BUTTON_RIGHT}
	for action in mouse:
		var mb := InputEventMouseButton.new()
		mb.button_index = mouse[action]
		InputMap.action_add_event(action, mb)


# ------------------------------------------------------------------ flow

## Main-menu option picked (see title_menu.gd OPTIONS).
func _on_title_chosen(id: String) -> void:
	match id:
		"survival":
			_show_character_select()
		"exit":
			get_tree().quit()
		_:
			pass # single / multi / options: not implemented yet


func _show_character_select() -> void:
	title.visible = false
	state = "menu"
	queue_redraw()


func _show_title() -> void:
	state = "title"
	title.visible = true
	queue_redraw()


func start_world(w) -> void:
	title.visible = false
	if world and is_instance_valid(world):
		world.queue_free()
	world = w
	world.exit_to_menu.connect(_back_to_menu)
	add_child(world)
	state = "game"
	queue_redraw()


func _start_game(id: String) -> void:
	var w = World.new()
	w.element_id = id
	start_world(w)


func _back_to_menu() -> void:
	if world and is_instance_valid(world):
		world.queue_free()
	world = null
	state = "menu"
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	if autotest:
		_autotest_tick(delta)
	if state == "menu":
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if state != "menu":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT, KEY_A: selected = (selected + 3) % 4
			KEY_RIGHT, KEY_D: selected = (selected + 1) % 4
			KEY_1: selected = 0
			KEY_2: selected = 1
			KEY_3: selected = 2
			KEY_4: selected = 3
			KEY_ENTER, KEY_SPACE, KEY_KP_ENTER: _start_game(Elements.ORDER[selected])
			KEY_ESCAPE: _show_title()
	elif event is InputEventMouseMotion:
		var i := _card_at(event.position)
		if i >= 0:
			selected = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _card_at(event.position)
		if i >= 0:
			_start_game(Elements.ORDER[i])


## Column for each character on the select screen (portrait + tab + info panel).
func _card_rect(i: int) -> Rect2:
	return Rect2(20 + i * 312, 84, 300, 562)


func _card_at(pos: Vector2) -> int:
	for i in 4:
		if _card_rect(i).has_point(pos):
			return i
	return -1


# ------------------------------------------------------------------ menu drawing
# Styled after docs/art_reference_character_select.png: light teal backdrop,
# white panels with dark-blue borders, colored name tabs.

const INK := Color(0.88, 0.90, 0.96)          # panel text (light on dark panels)
const FRAME_BLUE := Color(0.30, 0.44, 0.66)   # panel border
const PANEL_BG := Color(0.08, 0.11, 0.17, 0.94)
const PANEL_LINE := Color(0.20, 0.27, 0.38)


func _box(r: Rect2, bg: Color, border: Color, width := 3, radius := 6) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)


func _panel(r: Rect2, highlight := false) -> void:
	# double frame like the reference: dark-blue outer border, light inner line
	_box(r, PANEL_BG, Color(0.95, 0.74, 0.18) if highlight else FRAME_BLUE, 4 if highlight else 3, 7)
	var inner := r.grow(-5)
	_box(inner, Color(0, 0, 0, 0), PANEL_LINE, 1, 4)


func _draw() -> void:
	if state != "menu":
		return
	var font := ThemeDB.fallback_font
	# backdrop: dark night-sky band, then deep teal stripes fading darker toward the bottom
	draw_rect(Rect2(0, 0, 1280, 100), Color(0.07, 0.09, 0.15))
	for i in 62:
		var c := Color(0.10, 0.20, 0.24).lerp(Color(0.05, 0.10, 0.13), i / 61.0)
		if i % 2 == 0:
			c = c.darkened(0.12)
		draw_rect(Rect2(0, 100 + i * 10, 1280, 10), c)
	draw_rect(Rect2(0, 98, 1280, 3), Color(0.25, 0.42, 0.5, 0.6))
	# title
	var title := Rect2(400, 12, 480, 60)
	_panel(title)
	draw_string(font, Vector2(title.position.x, title.position.y + 41), "Choose your character.", HORIZONTAL_ALIGNMENT_CENTER, title.size.x, 30, INK)

	for i in 4:
		var id: String = Elements.ORDER[i]
		var el: Dictionary = Elements.DATA[id]
		var col := _card_rect(i)
		var sel := i == selected
		var cx := col.position.x + col.size.x / 2.0
		var ground_y := col.position.y + 222.0
		# shadow + portrait (selected character bobs)
		draw_set_transform(Vector2(cx, ground_y), 0.0, Vector2(1.0, 0.18))
		draw_circle(Vector2.ZERO, 70.0, Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2(cx, ground_y - 90.0), 0.0, Vector2(1.0, 1.3))
		draw_circle(Vector2.ZERO, 85.0, Color(el["color"], 0.16 if sel else 0.07))  # element glow
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tex: Texture2D = _portraits[id]
		var sz := tex.get_size()
		var bob: float = -abs(sin(_t * 4.0)) * 6.0 if sel else 0.0
		var tint := Color(1, 1, 1) if sel else Color(0.86, 0.88, 0.88)
		draw_texture_rect(tex, Rect2(cx - sz.x / 2.0, ground_y - sz.y + 6.0 + bob, sz.x, sz.y), false, tint)
		# name tab
		var tab := Rect2(cx - 110, col.position.y + 232, 220, 38)
		var tab_c: Color = el["color"]
		_box(tab, tab_c if sel else tab_c.darkened(0.12), tab_c.darkened(0.45), 3, 6)
		draw_string(font, Vector2(tab.position.x + 1, tab.position.y + 29), el["name"], HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, 26, Color(0, 0, 0, 0.35))
		draw_string(font, Vector2(tab.position.x, tab.position.y + 28), el["name"], HORIZONTAL_ALIGNMENT_CENTER, tab.size.x, 26, Color.WHITE)
		# info panel: bio + stats
		var p := Rect2(col.position.x, col.position.y + 278, col.size.x, 284)
		_panel(p, sel)
		var x := p.position.x + 16
		var w := p.size.x - 32
		var ink_el: Color = tab_c.lightened(0.35)
		draw_multiline_string(font, Vector2(x, p.position.y + 28), el["bio"], HORIZONTAL_ALIGNMENT_LEFT, w, 16, -1, INK)
		draw_string(font, Vector2(x, p.position.y + 84), el["role"], HORIZONTAL_ALIGNMENT_LEFT, w, 14, ink_el)
		var stats := [["HP", el["max_hp"] / 180.0], ["Speed", el["move_speed"] / 265.0],
			["Defense", (el["defense"] + 0.2) / 0.5]]
		for s in stats.size():
			var y := p.position.y + 98 + s * 19
			draw_string(font, Vector2(x, y + 10), stats[s][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
			draw_rect(Rect2(x + 64, y + 1, w - 64, 10), Color(0.17, 0.21, 0.29))
			draw_rect(Rect2(x + 64, y + 1, (w - 64) * clamp(stats[s][1], 0.05, 1.0), 10), tab_c)
			draw_rect(Rect2(x + 64, y + 1, w - 64, 10), Color(0, 0, 0, 0.45), false, 1.0)
		var ay := p.position.y + 176
		for slot in ["attack", "skill_1", "skill_2"]:
			draw_string(font, Vector2(x, ay), "- " + el[slot]["name"], HORIZONTAL_ALIGNMENT_LEFT, w, 14, INK)
			ay += 18
		draw_multiline_string(font, Vector2(x, ay + 6), el["passive"], HORIZONTAL_ALIGNMENT_LEFT, w, 12, -1, ink_el)

	# prompt box
	var prompt := Rect2(40, 654, 1200, 58)
	_panel(prompt)
	draw_string(font, Vector2(prompt.position.x + 28, prompt.position.y + 39), "Which path will you choose?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_string(font, Vector2(prompt.position.x + 600, prompt.position.y + 25), "Click a character, or A/D + Enter  (1-4 to pick)  -  Esc: main menu", HORIZONTAL_ALIGNMENT_RIGHT, 572, 13, Color(INK, 0.75))
	draw_string(font, Vector2(prompt.position.x + 600, prompt.position.y + 44), "In game: WASD move - mouse aim - LMB attack - RMB/Q skill 1 - E skill 2 - Space dodge", HORIZONTAL_ALIGNMENT_RIGHT, 572, 12, Color(INK, 0.6))


# ------------------------------------------------------------------ autotest

func _start_test(i: int) -> void:
	test_index = i
	test_t = 0.0
	var w = World.new()
	w.element_id = Elements.ORDER[i]
	w.autotest = true
	start_world(w)


func _autotest_tick(delta: float) -> void:
	test_t += delta
	# `-- --autotest --shots` also saves screenshots to user://shots/
	if "--shots" in OS.get_cmdline_user_args() and test_t >= 7.0 and test_t - delta < 7.0:
		DirAccess.make_dir_recursive_absolute("user://shots")
		var img := get_viewport().get_texture().get_image()
		var path := "user://shots/%s.png" % world.element_id
		img.save_png(path)
		print("[autotest] saved ", ProjectSettings.globalize_path(path))
	if test_t < TEST_SECONDS and not (world and world.state in ["victory", "defeat"]):
		return
	var p = world.player
	print("[autotest] %s: state=%s wave=%d kills=%d hp=%.0f/%.0f abilities=%s" % [
		world.element_id, world.state, world.wave_idx + 1, world.kills, p.hp, p.max_hp, str(world.stats)])
	if test_index + 1 < Elements.ORDER.size():
		_start_test(test_index + 1)
	else:
		print("[autotest] done")
		get_tree().quit()
