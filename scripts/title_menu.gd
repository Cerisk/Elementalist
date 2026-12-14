extends Node2D
## MAIN MENU (title screen) shown when the game launches.
## Background: assets/ui/main_menu_bg.png (the four heroes walking their elemental
## paths toward the shadowed spire). Emits `chosen(id)`; main.gd decides what happens.
##
## To wire up a "coming soon" option later: set "enabled": true below and handle its
## id in main.gd -> _on_title_chosen().

signal chosen(id: String)

const Audio = preload("res://scripts/audio.gd")

const OPTIONS := [
	{"id": "single", "label": "Single Player", "enabled": false, "hint": "Story campaign - coming soon"},
	{"id": "survival", "label": "Survival", "enabled": true, "hint": "Choose your element and survive the waves"},
	{"id": "multi", "label": "Multiplayer", "enabled": false, "hint": "Play with friends - coming soon"},
	{"id": "options", "label": "Options", "enabled": true, "hint": "Resolution, audio levels and key bindings"},
	{"id": "exit", "label": "Exit", "enabled": true, "hint": "Close the game"},
]
## Accent per option, cycling through the four element colors (Exit = spire violet).
const ACCENTS := [Color(0.85, 0.62, 0.25), Color(0.95, 0.36, 0.22), Color(0.30, 0.58, 0.98),
	Color(0.62, 0.48, 0.92), Color(0.55, 0.50, 0.70)]
const ELEMENT_COLORS := [Color(0.85, 0.62, 0.25), Color(0.95, 0.36, 0.22), Color(0.30, 0.58, 0.98), Color(0.62, 0.48, 0.92)]

const PANEL := Rect2(470, 168, 340, 226)
const ITEM_H := 42.0
const TEXT := Color(0.92, 0.90, 1.0)
const TEXT_DIM := Color(0.56, 0.55, 0.66)
const OUTLINE := Color(0.04, 0.03, 0.09)

var bg: Texture2D
var penguin: Texture2D # cursor: Penguin Engineer walking toward the camera
var selected := 1 # start on Survival
var _t := 0.0
var _toast := ""
var _toast_t := 0.0
var _embers: Array = []


func _ready() -> void:
	bg = load("res://assets/ui/main_menu_bg.png")
	penguin = load("res://assets/sprites/penguin_engineer.png")
	for i in 46:
		_embers.append(_new_ember(true))


func _new_ember(anywhere := false) -> Dictionary:
	return {
		"pos": Vector2(randf_range(0, 1280), randf_range(0, 720) if anywhere else randf_range(700, 740)),
		"vel": Vector2(randf_range(-8, 8), randf_range(-32, -12)),
		"color": ELEMENT_COLORS[randi() % 4],
		"size": [2.0, 2.0, 3.0][randi() % 3],
		"phase": randf() * TAU,
	}


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_toast_t -= delta
	for e in _embers:
		e["pos"] += e["vel"] * delta + Vector2(sin(_t * 1.3 + e["phase"]) * 6.0 * delta, 0)
		if e["pos"].y < 120.0:
			e.merge(_new_ember(), true)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_UP, KEY_W:
				selected = (selected + OPTIONS.size() - 1) % OPTIONS.size()
				Audio.ui("up")
			KEY_DOWN, KEY_S:
				selected = (selected + 1) % OPTIONS.size()
				Audio.ui("down")
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_activate(selected)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var i := _item_at(get_local_mouse_position())
		if i >= 0 and i != selected:
			Audio.ui("up" if i < selected else "down")
			selected = i
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _item_at(get_local_mouse_position())
		if i >= 0:
			selected = i
			_activate(i)
			get_viewport().set_input_as_handled()


func _activate(i: int) -> void:
	var opt: Dictionary = OPTIONS[i]
	Audio.ui("select")
	if not opt["enabled"]:
		_toast = "%s is coming soon!" % opt["label"]
		_toast_t = 2.0
		return
	chosen.emit(opt["id"])


func _item_rect(i: int) -> Rect2:
	return Rect2(PANEL.position.x + 14, PANEL.position.y + 13 + i * ITEM_H, PANEL.size.x - 28, ITEM_H - 4)


func _item_at(p: Vector2) -> int:
	for i in OPTIONS.size():
		if _item_rect(i).has_point(p):
			return i
	return -1


# ------------------------------------------------------------------ drawing

func _diamond(c: Vector2, r: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)


func _text(pos: Vector2, s: String, width: float, size: int, col: Color, outline := 6) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, outline, OUTLINE)
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_CENTER, width, size, col)


func _draw() -> void:
	# background: cover-fit with a very slow "breathing" zoom
	var zoom := 1.0 + 0.012 * (1.0 - cos(_t * 0.25))
	var s: float = max(1280.0 / bg.get_width(), 720.0 / bg.get_height()) * zoom
	var size := Vector2(bg.get_width(), bg.get_height()) * s
	draw_texture_rect(bg, Rect2(Vector2(640, 360) - size / 2.0, size), false)
	# vignette: darken the sky behind the title and the very bottom edge
	for i in 14:
		draw_rect(Rect2(0, i * 10, 1280, 10), Color(0.02, 0.02, 0.06, 0.42 * (1.0 - i / 14.0)))
		draw_rect(Rect2(0, 720 - (i + 1) * 6, 1280, 6), Color(0.02, 0.02, 0.06, 0.5 * (1.0 - i / 14.0)))
	# drifting elemental embers
	for e in _embers:
		var a := 0.45 + 0.4 * sin(_t * 3.0 + e["phase"])
		draw_rect(Rect2(e["pos"], Vector2(e["size"], e["size"])), Color(e["color"], a))

	# title
	var glow := 0.5 + 0.5 * sin(_t * 1.6)
	_text(Vector2(0, 104), "ELEMENTALIST", 1280, 72, Color(0.95, 0.92, 1.0), 14)
	draw_line(Vector2(470, 126), Vector2(810, 126), Color(0.75, 0.70, 0.95, 0.5), 2.0)
	for i in 4:
		var c := Vector2(565 + i * 50, 126)
		_diamond(c, 8.0, OUTLINE)
		_diamond(c, 6.0, ELEMENT_COLORS[i].lerp(Color.WHITE, 0.15 * glow))

	# options panel (dark glass with violet frame, like the spire's storm ring)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.11, 0.78)
	sb.border_color = Color(0.45, 0.38, 0.68, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 10
	draw_style_box(sb, PANEL)
	for corner in [PANEL.position, Vector2(PANEL.end.x, PANEL.position.y), PANEL.end, Vector2(PANEL.position.x, PANEL.end.y)]:
		_diamond(corner, 6.0, Color(0.75, 0.68, 0.98))

	for i in OPTIONS.size():
		var opt: Dictionary = OPTIONS[i]
		var r := _item_rect(i)
		var sel := i == selected
		var acc: Color = ACCENTS[i]
		if sel:
			# glowing selection bar in the option's element color
			var bar := StyleBoxFlat.new()
			bar.bg_color = Color(acc, 0.28 + 0.08 * glow)
			bar.border_color = Color(acc, 0.9)
			bar.set_border_width_all(1)
			bar.set_corner_radius_all(5)
			draw_style_box(bar, r)
			var pulse := 2.0 * sin(_t * 5.0)
			_diamond(Vector2(r.position.x + 16 + pulse, r.get_center().y), 6.0, acc.lightened(0.2))
			# Penguin Engineer cursor: front-facing walk cycle (row 0), drawn at 2x just left of the panel
			var pf := int(_t * 8.0) % 4
			var feet := Vector2(PANEL.position.x - 26, r.get_center().y + 15)
			draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
			draw_circle(Vector2.ZERO, 13.0, Color(0, 0, 0, 0.45))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			draw_texture_rect_region(penguin, Rect2(feet + Vector2(-15, -32), Vector2(36, 32)), Rect2(pf * 18, 0, 18, 16))
			_diamond(Vector2(r.end.x - 16 - pulse, r.get_center().y), 6.0, acc.lightened(0.2))
		var col := TEXT if opt["enabled"] else TEXT_DIM
		if sel and opt["enabled"]:
			col = Color.WHITE
		_text(Vector2(r.position.x, r.position.y + 28), opt["label"], r.size.x, 24, col, 6)
		if not opt["enabled"]:
			var tag := Rect2(r.end.x - 58, r.position.y + 11, 40, 16)
			if sel:
				tag.position.x -= 14
			draw_rect(tag, Color(0.25, 0.22, 0.38, 0.9))
			draw_string(ThemeDB.fallback_font, tag.position + Vector2(0, 12), "SOON", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 10, Color(0.8, 0.76, 0.95))

	# hint for the highlighted option + controls
	var hint: String = OPTIONS[selected]["hint"]
	_text(Vector2(0, 690), hint, 1280, 18, Color(0.88, 0.86, 0.98), 5)
	draw_string(ThemeDB.fallback_font, Vector2(0, 712), "W/S or arrows to move  -  Enter or click to select", HORIZONTAL_ALIGNMENT_CENTER, 1280, 12, Color(0.75, 0.72, 0.88, 0.7))

	# "coming soon" toast
	if _toast_t > 0.0:
		var a: float = clamp(_toast_t * 2.0, 0.0, 1.0)
		var tr := Rect2(490, 408, 300, 36)
		var tb := StyleBoxFlat.new()
		tb.bg_color = Color(0.08, 0.06, 0.16, 0.9 * a)
		tb.border_color = Color(0.75, 0.68, 0.98, a)
		tb.set_border_width_all(2)
		tb.set_corner_radius_all(6)
		draw_style_box(tb, tr)
		draw_string(ThemeDB.fallback_font, tr.position + Vector2(0, 24), _toast, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x, 16, Color(1, 1, 1, a))
