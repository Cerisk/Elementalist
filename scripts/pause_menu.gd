extends Node2D
## PAUSE MENU - shown over the game when the Pause key ("back" action, Esc by default) is pressed.
## Same look as the main menu (dark glass panel, violet frame, corner gems, outlined text,
## element-colored highlight, Penguin Engineer cursor).
##
## The same three options are used in EVERY mode (Single Player, Survival, Multiplayer):
##   Resume Game | Options | Return to Main Menu (asks for confirmation first)
## Whether the game freezes is decided by main.gd per mode (MODE_FREEZES): Single Player and
## Survival freeze the game (get_tree().paused); Multiplayer will keep running.
##
## This node runs with PROCESS_MODE_ALWAYS so it works while the tree is paused.
## It only emits signals; main.gd performs the actual resume / options / quit-to-menu.

signal resume_requested
signal options_requested
signal main_menu_requested

const Audio = preload("res://scripts/audio.gd")

const OPTIONS := [
	{"id": "resume", "label": "Resume Game"},
	{"id": "options", "label": "Options"},
	{"id": "main_menu", "label": "Return to Main Menu"},
]
const CONFIRM := [
	{"id": "confirm_yes", "label": "Yes, return to menu"},
	{"id": "confirm_no", "label": "No, keep playing"},
]
# Shared with the main menu (title_menu.gd) so both menus look identical.
const ACCENTS := [Color(0.30, 0.58, 0.98), Color(0.62, 0.48, 0.92), Color(0.95, 0.36, 0.22)]
const ELEMENT_COLORS := [Color(0.85, 0.62, 0.25), Color(0.95, 0.36, 0.22), Color(0.30, 0.58, 0.98), Color(0.62, 0.48, 0.92)]
const TEXT := Color(0.92, 0.90, 1.0)
const TEXT_DIM := Color(0.62, 0.60, 0.72)
const OUTLINE := Color(0.04, 0.03, 0.09)
const ITEM_H := 42.0
const PANEL_W := 360.0
const PANEL_TOP := 300.0

var selected := 0
var confirming := false
var subtitle := "" # e.g. "Survival - Wave 2 / 3"
var frozen := true # false in modes that keep running while the menu is open (multiplayer)
var penguin: Texture2D
var _t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	penguin = load("res://assets/sprites/penguin_engineer.png")
	visible = false


func open(sub: String, freezes: bool) -> void:
	subtitle = sub
	frozen = freezes
	selected = 0
	confirming = false
	visible = true


func close() -> void:
	visible = false
	confirming = false


func _items() -> Array:
	return CONFIRM if confirming else OPTIONS


func _panel_rect() -> Rect2:
	var n := _items().size()
	var extra := 46.0 if confirming else 0.0
	return Rect2(640 - PANEL_W / 2.0, PANEL_TOP, PANEL_W, n * ITEM_H + 26 + extra)


func _item_rect(i: int) -> Rect2:
	var p := _panel_rect()
	var extra := 46.0 if confirming else 0.0
	return Rect2(p.position.x + 14, p.position.y + 13 + extra + i * ITEM_H, p.size.x - 28, ITEM_H - 4)


func _item_at(m: Vector2) -> int:
	for i in _items().size():
		if _item_rect(i).has_point(m):
			return i
	return -1


func _activate(i: int) -> void:
	var id: String = _items()[i]["id"]
	Audio.ui("back" if id == "confirm_no" else "select")
	match id:
		"resume":
			resume_requested.emit()
		"options":
			options_requested.emit()
		"main_menu":
			confirming = true
			selected = 1 # default to "No" so a double-tap can't lose the run
		"confirm_yes":
			main_menu_requested.emit()
		"confirm_no":
			confirming = false
			selected = 2


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var n := _items().size()
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE or event.is_action_pressed("back"):
			Audio.ui("back")
			if confirming:
				confirming = false
				selected = 2
			else:
				resume_requested.emit()
		else:
			match event.physical_keycode:
				KEY_UP, KEY_W:
					selected = (selected + n - 1) % n
					Audio.ui("up")
				KEY_DOWN, KEY_S:
					selected = (selected + 1) % n
					Audio.ui("down")
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_activate(selected)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var i := _item_at(get_local_mouse_position())
		if i >= 0 and i != selected:
			Audio.ui("up" if i < selected else "down")
			selected = i
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# act on release, so the click can't also trigger an attack when the game resumes
		if not event.pressed:
			var i := _item_at(get_local_mouse_position())
			if i >= 0:
				selected = i
				_activate(i)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


# ------------------------------------------------------------------ drawing (main-menu theme)

func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _text(pos: Vector2, s: String, width: float, size: int, col: Color, outline := 6) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, outline, OUTLINE)
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


func _draw() -> void:
	# dim the (frozen) game behind the menu
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.06, 0.62))
	for i in 14:
		draw_rect(Rect2(0, i * 10, 1280, 10), Color(0.02, 0.02, 0.06, 0.35 * (1.0 - i / 14.0)))

	# title + element gems (same as the main menu)
	var glow := 0.5 + 0.5 * sin(_t * 1.6)
	_text(Vector2(0, 218), "PAUSED", 1280, 64, Color(0.95, 0.92, 1.0), 12)
	draw_line(Vector2(470, 240), Vector2(810, 240), Color(0.75, 0.70, 0.95, 0.5), 2.0)
	for i in 4:
		var c := Vector2(565 + i * 50, 240)
		_diamond(c, 8.0, OUTLINE)
		_diamond(c, 6.0, ELEMENT_COLORS[i].lerp(Color.WHITE, 0.15 * glow))
	if subtitle != "":
		_text(Vector2(0, 272), subtitle, 1280, 16, Color(0.85, 0.82, 0.98), 4)

	# panel
	var panel := _panel_rect()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.11, 0.86)
	sb.border_color = Color(0.45, 0.38, 0.68, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	draw_style_box(sb, panel)
	for corner in [panel.position, Vector2(panel.end.x, panel.position.y), panel.end, Vector2(panel.position.x, panel.end.y)]:
		_diamond(corner, 6.0, Color(0.75, 0.68, 0.98))
	if confirming:
		_text(Vector2(panel.position.x, panel.position.y + 30), "Return to the main menu?", panel.size.x, 20, Color.WHITE, 5)
		draw_string(ThemeDB.fallback_font, Vector2(panel.position.x, panel.position.y + 50), "Progress in this run will be lost.", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 13, Color(1.0, 0.75, 0.6))

	var items := _items()
	for i in items.size():
		var r := _item_rect(i)
		var sel := i == selected
		var acc: Color = ACCENTS[i] if not confirming else (Color(0.95, 0.36, 0.22) if i == 0 else Color(0.30, 0.58, 0.98))
		if sel:
			var bar := StyleBoxFlat.new()
			bar.bg_color = Color(acc, 0.28 + 0.08 * glow)
			bar.border_color = Color(acc, 0.9)
			bar.set_border_width_all(1)
			bar.set_corner_radius_all(5)
			draw_style_box(bar, r)
			var pulse := 2.0 * sin(_t * 5.0)
			_diamond(Vector2(r.position.x + 16 + pulse, r.get_center().y), 6.0, acc.lightened(0.2))
			_diamond(Vector2(r.end.x - 16 - pulse, r.get_center().y), 6.0, acc.lightened(0.2))
			# Penguin Engineer cursor walking toward the camera, just left of the panel
			var feet := Vector2(panel.position.x - 26, r.get_center().y + 15)
			draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_texture_rect_region(penguin, Rect2(feet + Vector2(-15, -32), Vector2(36, 32)), Rect2((int(_t * 8.0) % 4) * 18, 0, 18, 16))
		_text(Vector2(r.position.x, r.position.y + 28), items[i]["label"], r.size.x, 22 if confirming else 24, Color.WHITE if sel else TEXT, 6)

	var hint := "Esc: back" if confirming else "Esc: resume"
	_text(Vector2(0, panel.end.y + 34), ("Game is still running  -  " if not frozen else "") + "W/S or arrows to move  -  Enter or click to select  -  " + hint, 1280, 14, Color(0.85, 0.82, 0.96), 4)
