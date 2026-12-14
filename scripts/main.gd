extends Node2D
## Entry point: sets up input bindings and the screen flow:
##   title (main menu, title_menu.gd) -> "menu" (character select) -> "game" (world.gd)
## In game, the Pause key (Esc by default) opens the pause menu (pause_menu.gd):
##   Resume Game / Options / Return to Main Menu. On menus, Esc goes back one step.
##
## Run with  `godot --path . -- --autotest`  to have each element play
## itself for a few seconds and print a report (useful for CI / AI agents).

const Elements = preload("res://scripts/elements.gd")
const World = preload("res://scripts/world.gd")
const TitleMenu = preload("res://scripts/title_menu.gd")
const OptionsMenu = preload("res://scripts/options_menu.gd")
const Settings = preload("res://scripts/settings.gd")
const PauseMenu = preload("res://scripts/pause_menu.gd")
const Audio = preload("res://scripts/audio.gd")

## Does opening the pause menu freeze the game in this mode? (multiplayer keeps running)
const MODE_FREEZES := {"single": true, "survival": true, "multi": false}
const MODE_NAMES := {"single": "Single Player", "survival": "Survival", "multi": "Multiplayer"}

var state := "title" # title | options | menu (character select) | game
var title
var options
var pause_menu
var ui_layer: CanvasLayer # options + pause menu draw above the game and its HUD
var options_from_pause := false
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
	Settings.load_and_apply() # input bindings, audio buses, window size (scripts/settings.gd)
	add_child(Audio.new()) # music + menu sounds (scripts/audio.gd)
	get_tree().set_auto_accept_quit(false) # closing the window goes through _quit() too
	for id in Elements.ORDER:
		_portraits[id] = load(Elements.DATA[id]["portrait"])
	title = TitleMenu.new()
	title.chosen.connect(_on_title_chosen)
	add_child(title)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui_layer)
	options = OptionsMenu.new()
	options.closed.connect(_on_options_closed)
	ui_layer.add_child(options)
	pause_menu = PauseMenu.new()
	pause_menu.resume_requested.connect(resume_game)
	pause_menu.options_requested.connect(_on_pause_options)
	pause_menu.main_menu_requested.connect(_on_pause_main_menu)
	ui_layer.add_child(pause_menu)
	if "--charselect" in OS.get_cmdline_user_args():
		_show_character_select()
	if "--autotest" in OS.get_cmdline_user_args():
		autotest = true
		print("[autotest] starting")
		_start_test(0)
	elif state != "game":
		Audio.play_track("menu")


# ------------------------------------------------------------------ flow

## Main-menu option picked (see title_menu.gd OPTIONS).
func _on_title_chosen(id: String) -> void:
	match id:
		"survival":
			_show_character_select()
		"options":
			title.visible = false
			state = "options"
			options.open()
			queue_redraw()
		"exit":
			_quit()
		_:
			pass # single / multi / options: not implemented yet


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


## Stop the music first and give the audio thread a moment to let go of it before quitting
## (quitting mid-stream makes Godot report a leaked AudioStream at exit).
func _quit() -> void:
	Audio.stop_all()
	await get_tree().create_timer(0.1, true).timeout
	get_tree().quit()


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
	world.pause_requested.connect(pause_game)
	add_child(world)
	state = "game"
	Audio.play_track("cave") # demo level ambience
	queue_redraw()


# ------------------------------------------------------------------ pause menu

func pause_game() -> void:
	if state != "game" or world == null or options.visible:
		return
	if pause_menu.visible:
		# only reachable in modes that keep running (multiplayer): the pause key toggles the menu
		if pause_menu.confirming:
			pause_menu.confirming = false
		else:
			resume_game()
		return
	var freezes: bool = MODE_FREEZES.get(world.mode, true)
	get_tree().paused = freezes
	var sub := "%s  -  %s  -  %s  -  Wave %d / %d" % [MODE_NAMES.get(world.mode, ""), world.theme.display_name(), world.player.el["name"],
		max(world.wave_idx + 1, 1), world.WAVES.size()]
	pause_menu.open(sub, freezes)
	Audio.play_over("pause") # the cave ambience is held and resumes where it left off


func resume_game() -> void:
	pause_menu.close()
	get_tree().paused = false
	Audio.resume_held()


func _on_pause_options() -> void:
	pause_menu.visible = false
	options_from_pause = true
	options.open(true)


func _on_options_closed() -> void:
	if options_from_pause:
		options_from_pause = false
		pause_menu.visible = true # back to the pause menu (game stays frozen)
	else:
		_show_title()


func _on_pause_main_menu() -> void:
	pause_menu.close()
	get_tree().paused = false
	if world and is_instance_valid(world):
		world.queue_free()
	world = null
	Audio.play_track("menu")
	_show_title()


func _start_game(id: String) -> void:
	var w = World.new()
	w.element_id = id
	w.mode = "survival" # the only playable mode so far (Single Player / Multiplayer: TODO)
	start_world(w)


func _back_to_menu() -> void:
	if world and is_instance_valid(world):
		world.queue_free()
	world = null
	state = "menu"
	Audio.play_track("menu")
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
		# menu sounds: left / previous = wind ("up"), right / next = water ("down")
		match event.physical_keycode:
			KEY_LEFT, KEY_A: _select_card((selected + 3) % 4, "up")
			KEY_RIGHT, KEY_D: _select_card((selected + 1) % 4, "down")
			KEY_1: _select_card(0)
			KEY_2: _select_card(1)
			KEY_3: _select_card(2)
			KEY_4: _select_card(3)
			KEY_ENTER, KEY_SPACE, KEY_KP_ENTER:
				Audio.ui("select")
				_start_game(Elements.ORDER[selected])
			KEY_ESCAPE:
				Audio.ui("back")
				_show_title()
	elif event is InputEventMouseMotion:
		var i := _card_at(get_local_mouse_position())
		if i >= 0:
			_select_card(i)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _card_at(get_local_mouse_position())
		if i >= 0:
			Audio.ui("select")
			_start_game(Elements.ORDER[i])


## Move the character-select highlight; plays the wind/water menu sound when it changes.
func _select_card(i: int, sound := "") -> void:
	if i == selected:
		return
	if sound == "":
		sound = "up" if i < selected else "down"
	selected = i
	Audio.ui(sound)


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
			["Defense", (el["defense"] + 0.2) / 0.5], ["Range", el["attack"]["range_mult"] / 2.5]]
		for s in stats.size():
			var y := p.position.y + 98 + s * 19
			draw_string(font, Vector2(x, y + 10), stats[s][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
			draw_rect(Rect2(x + 64, y + 1, w - 64, 10), Color(0.17, 0.21, 0.29))
			draw_rect(Rect2(x + 64, y + 1, (w - 64) * clamp(stats[s][1], 0.05, 1.0), 10), tab_c)
			draw_rect(Rect2(x + 64, y + 1, w - 64, 10), Color(0, 0, 0, 0.45), false, 1.0)
		var ay := p.position.y + 193
		for slot in ["attack", "skill_1", "skill_2"]:
			draw_string(font, Vector2(x, ay), "- " + el[slot]["name"], HORIZONTAL_ALIGNMENT_LEFT, w, 14, INK)
			ay += 18
		draw_multiline_string(font, Vector2(x, ay + 6), el["passive"], HORIZONTAL_ALIGNMENT_LEFT, w, 12, -1, ink_el)

	# prompt box
	var prompt := Rect2(40, 654, 1200, 58)
	_panel(prompt)
	draw_string(font, Vector2(prompt.position.x + 28, prompt.position.y + 39), "Which path will you choose?", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, INK)
	draw_string(font, Vector2(prompt.position.x + 600, prompt.position.y + 25), "Click a character, or A/D + Enter  (1-4 to pick)  -  Esc: main menu", HORIZONTAL_ALIGNMENT_RIGHT, 572, 13, Color(INK, 0.75))
	draw_string(font, Vector2(prompt.position.x + 600, prompt.position.y + 44), _controls_hint(), HORIZONTAL_ALIGNMENT_RIGHT, 572, 12, Color(INK, 0.6))


## One-line summary of the current key bindings (follows Options > Controls).
func _controls_hint() -> String:
	var move := "".join([Settings.primary_label("move_up"), Settings.primary_label("move_left"),
		Settings.primary_label("move_down"), Settings.primary_label("move_right")])
	if move.length() > 4:
		move = "/".join([Settings.primary_label("move_up"), Settings.primary_label("move_left"),
			Settings.primary_label("move_down"), Settings.primary_label("move_right")])
	return "In game: %s move - mouse aim - %s attack - %s skill 1 - %s skill 2 - %s dodge" % [move,
		Settings.primary_label("attack"), Settings.primary_label("skill_1"), Settings.primary_label("skill_2"), Settings.primary_label("dodge")]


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
		autotest = false
		_quit()
