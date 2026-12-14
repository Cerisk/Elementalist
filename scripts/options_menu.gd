extends Node2D
## OPTIONS MENU (opened from the main menu). Three tabs:
##   Display  - resolution, window mode, VSync
##   Audio    - Master / Music / Ambient / Sound Effects / Main Menu & Pause volume sliders
##   Controls - primary + secondary key/mouse binding for every action
## All values live in settings.gd and are applied + saved the moment they change.
##
## Keyboard: Tab switch tab, Up/Down move, Left/Right adjust, Enter select/rebind,
## Delete clear a binding, Esc back. Mouse works everywhere (click, drag sliders).

signal closed

const Audio = preload("res://scripts/audio.gd")

const Settings = preload("res://scripts/settings.gd")

const TABS := ["Display", "Audio", "Controls"]
const PANEL := Rect2(150, 112, 980, 540)
const TEXT := Color(0.92, 0.90, 1.0)
const TEXT_DIM := Color(0.62, 0.60, 0.72)
const OUTLINE := Color(0.04, 0.03, 0.09)
const VIOLET := Color(0.45, 0.38, 0.68)
const ACCENT := Color(0.75, 0.68, 0.98)
const TAB_COLORS := [Color(0.30, 0.58, 0.98), Color(0.62, 0.48, 0.92), Color(0.85, 0.62, 0.25)]

var bg: Texture2D
var penguin: Texture2D
var tab := 0
var row := 0 # focused row in the current tab (items, then Reset, then Back)
var col := 0 # Controls tab: 0 = primary, 1 = secondary
var waiting := false # capturing a new key for wait_action / wait_slot
var wait_action := ""
var wait_slot := 0
var dragging := -1 # audio slider index being dragged
var _msg := ""
var _msg_t := 0.0
var _t := 0.0
var _beep: AudioStreamPlayer
var in_game := false # opened from the pause menu: draw over the frozen game instead of the menu art


func _ready() -> void:
	bg = load("res://assets/ui/main_menu_bg.png")
	penguin = load("res://assets/sprites/penguin_engineer.png")
	process_mode = Node.PROCESS_MODE_ALWAYS # usable while the game is paused
	_beep = AudioStreamPlayer.new()
	_beep.bus = "Menu"
	_beep.stream = _make_beep()
	add_child(_beep)
	visible = false


func open(from_game := false) -> void:
	in_game = from_game
	visible = true
	tab = 0
	row = 0
	col = 0
	waiting = false
	dragging = -1


func close() -> void:
	waiting = false
	dragging = -1
	visible = false
	closed.emit()


## Short procedural tone used to preview each audio bus (no sound files needed).
func _make_beep() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.14)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var env := 1.0 - float(i) / n
		var s := sin(TAU * 660.0 * i / rate) * 0.45 * env * env
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _preview(bus: String) -> void:
	_beep.bus = bus
	_beep.play()


# ================================================================== layout

func _item_count() -> int:
	return [3, Settings.BUSES.size(), Settings.ACTIONS.size()][tab]


func _row_count() -> int:
	return _item_count() + 2 # + Reset + Back


func _tab_rect(i: int) -> Rect2:
	return Rect2(PANEL.position.x + 30 + i * 190, PANEL.position.y + 18, 176, 38)


func _content_x() -> float:
	return PANEL.position.x + 70


func _row_rect(i: int) -> Rect2:
	var x := _content_x()
	var w := PANEL.size.x - 140
	match tab:
		0:
			return Rect2(x, PANEL.position.y + 92 + i * 62, w, 48)
		1:
			return Rect2(x, PANEL.position.y + 86 + i * 64, w, 48)
		_:
			return Rect2(x, PANEL.position.y + 108 + i * 34, w, 30)


func _value_rect(i: int) -> Rect2: # Display tab: "< value >" box
	var r := _row_rect(i)
	return Rect2(r.end.x - 400, r.position.y + 4, 400, r.size.y - 8)


func _slider_rect(i: int) -> Rect2: # Audio tab: slider track (hit area is taller)
	var r := _row_rect(i)
	return Rect2(r.position.x + 330, r.position.y + 10, 420, 28)


func _cell_rect(i: int, c: int) -> Rect2: # Controls tab: binding cells
	var r := _row_rect(i)
	return Rect2(r.position.x + 330 + c * 250, r.position.y + 1, 236, r.size.y - 2)


func _reset_rect() -> Rect2:
	return Rect2(PANEL.position.x + 40, PANEL.end.y - 60, 250, 42)


func _back_rect() -> Rect2:
	return Rect2(PANEL.end.x - 210, PANEL.end.y - 60, 170, 42)


func _is_reset(r: int) -> bool:
	return r == _item_count()


func _is_back(r: int) -> bool:
	return r == _item_count() + 1


# ================================================================== actions

func _adjust(r: int, d: int) -> void:
	if r >= _item_count():
		return
	match tab:
		0:
			if r == 0:
				var avail := Settings.available_resolutions()
				var pos := avail.find(Settings.resolution_index)
				pos = clampi((pos if pos >= 0 else 0) + d, 0, avail.size() - 1)
				Settings.resolution_index = avail[pos]
			elif r == 1:
				Settings.window_mode = posmod(Settings.window_mode + d, Settings.WINDOW_MODES.size())
			else:
				Settings.vsync = not Settings.vsync
			Settings.apply_display()
			Settings.save()
			Audio.ui("select")
		1:
			var bus: String = Settings.BUSES[r]["bus"]
			Settings.set_volume(bus, Settings.volumes[bus] + d * 5)
			_preview(bus)
		2:
			col = clampi(col + d, 0, 1)


func _activate(r: int) -> void:
	if _is_back(r):
		Audio.ui("back")
		close()
		return
	if _is_reset(r) or tab != 0: # Display-tab values play it themselves in _adjust()
		Audio.ui("select")
	if _is_reset(r):
		match tab:
			0: Settings.reset_display()
			1: Settings.reset_audio()
			2: Settings.reset_bindings()
		_toast("%s settings reset to defaults" % TABS[tab])
	elif tab == 0:
		_adjust(r, 1)
	elif tab == 2:
		waiting = true
		wait_action = Settings.ACTIONS[r][0]
		wait_slot = col


func _toast(s: String) -> void:
	_msg = s
	_msg_t = 3.0


func _finish_rebind(slot) -> void:
	waiting = false
	_toast(Settings.rebind(wait_action, wait_slot, slot))


# ================================================================== input

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var m := get_local_mouse_position()
	# ---- capturing a new binding
	if waiting:
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_ESCAPE:
					waiting = false
					_toast("Rebinding cancelled")
				KEY_DELETE, KEY_BACKSPACE:
					_finish_rebind(null)
				_:
					_finish_rebind(["key", event.physical_keycode])
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.pressed:
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
				return
			_finish_rebind(["mouse", event.button_index])
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed:
		match event.physical_keycode:
			KEY_ESCAPE:
				Audio.ui("back")
				close()
			KEY_TAB:
				tab = (tab + (-1 if event.shift_pressed else 1) + TABS.size()) % TABS.size()
				row = 0
				Audio.ui("select")
			KEY_UP, KEY_W:
				row = (row + _row_count() - 1) % _row_count()
				Audio.ui("up")
			KEY_DOWN, KEY_S:
				row = (row + 1) % _row_count()
				Audio.ui("down")
			KEY_LEFT, KEY_A:
				_adjust(row, -1)
			KEY_RIGHT, KEY_D:
				_adjust(row, 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_activate(row)
			KEY_DELETE, KEY_BACKSPACE:
				if tab == 2 and row < _item_count():
					wait_action = Settings.ACTIONS[row][0]
					wait_slot = col
					_finish_rebind(null)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if dragging >= 0:
			_drag_slider(dragging, m.x)
		else:
			_hover(m)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_click(m)
		elif dragging >= 0:
			_preview(Settings.BUSES[dragging]["bus"])
			dragging = -1
		get_viewport().set_input_as_handled()


func _hover(m: Vector2) -> void:
	var before := row
	_hover_row(m)
	if row != before:
		Audio.ui("up" if row < before else "down")


func _hover_row(m: Vector2) -> void:
	for i in _item_count():
		if _row_rect(i).grow(4).has_point(m):
			row = i
			if tab == 2:
				for c in 2:
					if _cell_rect(i, c).has_point(m):
						col = c
			return
	if _reset_rect().has_point(m):
		row = _item_count()
	elif _back_rect().has_point(m):
		row = _item_count() + 1


func _click(m: Vector2) -> void:
	for i in TABS.size():
		if _tab_rect(i).has_point(m):
			if tab != i:
				Audio.ui("select")
			tab = i
			row = 0
			return
	if _reset_rect().has_point(m):
		_activate(_item_count())
		return
	if _back_rect().has_point(m):
		Audio.ui("back")
		close()
		return
	for i in _item_count():
		match tab:
			0:
				var v := _value_rect(i)
				if v.has_point(m):
					row = i
					_adjust(i, -1 if m.x < v.get_center().x else 1)
					return
			1:
				if _slider_rect(i).grow(6).has_point(m):
					row = i
					dragging = i
					_drag_slider(i, m.x)
					return
			2:
				for c in 2:
					if _cell_rect(i, c).has_point(m):
						row = i
						col = c
						_activate(i)
						return


func _drag_slider(i: int, x: float) -> void:
	var r := _slider_rect(i)
	var v := clampf((x - r.position.x) / r.size.x, 0.0, 1.0)
	var bus: String = Settings.BUSES[i]["bus"]
	var value := int(round(v * 100.0))
	if value != Settings.volumes[bus]:
		Settings.volumes[bus] = value
		Settings.apply_audio()
		Settings.save()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_msg_t -= delta
	queue_redraw()


# ================================================================== drawing

func _box(r: Rect2, bg_c: Color, border: Color, width := 2, radius := 6) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_c
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	draw_style_box(sb, r)


func _diamond(c: Vector2, r: float, col_: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col_)


func _text(pos: Vector2, s: String, size: int, c: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 5) -> void:
	var font := ThemeDB.fallback_font
	draw_string_outline(font, pos, s, align, width, size, outline, OUTLINE)
	draw_string(font, pos, s, align, width, size, c)


func _button(r: Rect2, label: String, focused: bool, accent: Color) -> void:
	_box(r, Color(accent, 0.30) if focused else Color(0.10, 0.09, 0.18, 0.9), accent if focused else VIOLET, 2, 6)
	_text(Vector2(r.position.x, r.position.y + r.size.y / 2.0 + 7), label, 19, Color.WHITE if focused else TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _draw() -> void:
	# background: main-menu art, or the dimmed frozen game when opened from the pause menu
	if in_game:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.06, 0.88))
	else:
		var s: float = max(1280.0 / bg.get_width(), 720.0 / bg.get_height())
		var size := Vector2(bg.get_width(), bg.get_height()) * s
		draw_texture_rect(bg, Rect2(Vector2(640, 360) - size / 2.0, size), false)
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.02, 0.06, 0.55))
	_text(Vector2(0, 84), "OPTIONS", 48, Color(0.95, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 1280, 10)

	# panel
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.05, 0.11, 0.86)
	sb.border_color = Color(VIOLET, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	draw_style_box(sb, PANEL)
	for corner in [PANEL.position, Vector2(PANEL.end.x, PANEL.position.y), PANEL.end, Vector2(PANEL.position.x, PANEL.end.y)]:
		_diamond(corner, 6.0, ACCENT)

	# tabs
	for i in TABS.size():
		var r := _tab_rect(i)
		var on := i == tab
		_box(r, Color(TAB_COLORS[i], 0.35) if on else Color(0.10, 0.09, 0.18, 0.9), TAB_COLORS[i] if on else VIOLET, 2, 6)
		_text(Vector2(r.position.x, r.position.y + 26), TABS[i], 20, Color.WHITE if on else TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	draw_line(Vector2(PANEL.position.x + 24, PANEL.position.y + 66), Vector2(PANEL.end.x - 24, PANEL.position.y + 66), Color(VIOLET, 0.6), 1.0)
	draw_string(ThemeDB.fallback_font, Vector2(PANEL.end.x - 300, PANEL.position.y + 42), "Tab: switch tabs", HORIZONTAL_ALIGNMENT_RIGHT, 270, 12, TEXT_DIM)

	match tab:
		0: _draw_display()
		1: _draw_audio()
		2: _draw_controls()

	# focus cursor: the Penguin Engineer walking toward the camera beside the focused row
	var focus_r: Rect2
	if _is_reset(row):
		focus_r = _reset_rect()
	elif _is_back(row):
		focus_r = _back_rect()
	else:
		focus_r = _row_rect(row)
	if not waiting:
		var feet := Vector2(focus_r.position.x - 26, focus_r.get_center().y + 15)
		draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
		draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_texture_rect_region(penguin, Rect2(feet + Vector2(-15, -32), Vector2(36, 32)), Rect2((int(_t * 8.0) % 4) * 18, 0, 18, 16))

	# bottom buttons + message
	var reset_label: String = ["Reset Display", "Reset Audio", "Reset Controls"][tab]
	_button(_reset_rect(), reset_label, _is_reset(row), Color(0.95, 0.45, 0.35))
	_button(_back_rect(), "Back", _is_back(row), ACCENT)
	if _msg_t > 0.0:
		var a: float = clamp(_msg_t, 0.0, 1.0)
		_text(Vector2(_reset_rect().end.x + 10, PANEL.end.y - 33), _msg, 15, Color(1.0, 0.92, 0.6, a), HORIZONTAL_ALIGNMENT_CENTER, _back_rect().position.x - _reset_rect().end.x - 20, 4)
	draw_string(ThemeDB.fallback_font, Vector2(0, 690), "Up/Down: move  -  Left/Right: change  -  Enter: select / rebind  -  Del: clear binding  -  Esc: back", HORIZONTAL_ALIGNMENT_CENTER, 1280, 13, Color(0.85, 0.82, 0.96, 0.8))
	draw_string(ThemeDB.fallback_font, Vector2(0, 708), "Settings are saved automatically.", HORIZONTAL_ALIGNMENT_CENTER, 1280, 12, Color(0.75, 0.72, 0.88, 0.6))


func _row_bg(i: int) -> void:
	var r := _row_rect(i)
	if i == row:
		_box(r.grow(2), Color(TAB_COLORS[tab], 0.14), Color(TAB_COLORS[tab], 0.75), 1, 5)
	elif i % 2 == 0:
		draw_rect(r, Color(1, 1, 1, 0.03))


func _draw_display() -> void:
	var labels := ["Resolution", "Window Mode", "VSync"]
	var values := [Settings.resolution_label(Settings.resolution_index), Settings.WINDOW_MODES[Settings.window_mode],
		"On" if Settings.vsync else "Off"]
	for i in 3:
		_row_bg(i)
		var r := _row_rect(i)
		_text(Vector2(r.position.x + 16, r.position.y + 31), labels[i], 21, TEXT)
		var v := _value_rect(i)
		var focused := i == row
		_box(v, Color(0.08, 0.08, 0.15, 0.95), TAB_COLORS[0] if focused else VIOLET, 2, 5)
		_text(Vector2(v.position.x, v.position.y + 27), values[i], 19, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, v.size.x)
		var ac := ACCENT if focused else TEXT_DIM
		draw_colored_polygon(PackedVector2Array([v.position + Vector2(22, v.size.y / 2), v.position + Vector2(34, v.size.y / 2 - 8), v.position + Vector2(34, v.size.y / 2 + 8)]), ac)
		draw_colored_polygon(PackedVector2Array([Vector2(v.end.x - 22, v.position.y + v.size.y / 2), Vector2(v.end.x - 34, v.position.y + v.size.y / 2 - 8), Vector2(v.end.x - 34, v.position.y + v.size.y / 2 + 8)]), ac)
	if Settings.window_mode != 0:
		var r0 := _row_rect(0)
		draw_string(ThemeDB.fallback_font, Vector2(r0.position.x + 16, r0.end.y + 10), "Fullscreen uses your monitor's resolution; this size applies in Windowed mode.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT_DIM)
	var r2 := _row_rect(2)
	if Settings.is_embedded():
		var note := Rect2(r2.position.x, r2.end.y + 62, r2.size.x, 80)
		_box(note, Color(0.25, 0.18, 0.05, 0.6), Color(1.0, 0.78, 0.3, 0.8), 1, 5)
		_text(Vector2(note.position.x + 16, note.position.y + 25), "Running inside the Godot editor's embedded Game view:", 15, Color(1.0, 0.85, 0.45), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		draw_string(ThemeDB.fallback_font, Vector2(note.position.x + 16, note.position.y + 46), "Resolution and Window Mode are saved, but only apply when the game runs in its own window.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT)
		draw_string(ThemeDB.fallback_font, Vector2(note.position.x + 16, note.position.y + 64), "To test them: Game tab (top of the editor) > uncheck \"Embed Game on Next Play\", then run again.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT)
	draw_string(ThemeDB.fallback_font, Vector2(r2.position.x + 16, r2.end.y + 40), "The game always renders at 1280x720 and scales to fit, so every resolution shows the same view.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, TEXT_DIM)


func _draw_audio() -> void:
	for i in Settings.BUSES.size():
		_row_bg(i)
		var r := _row_rect(i)
		var bus: String = Settings.BUSES[i]["bus"]
		var v: int = Settings.volumes[bus]
		_text(Vector2(r.position.x + 16, r.position.y + 31), Settings.BUSES[i]["label"], 20, TEXT)
		var s := _slider_rect(i)
		var track := Rect2(s.position.x, s.get_center().y - 5, s.size.x, 10)
		var c: Color = TAB_COLORS[1].lightened(0.15) if i != 0 else Color(0.95, 0.8, 0.45)
		_box(track, Color(0.12, 0.11, 0.2), Color(0, 0, 0, 0.6), 1, 4)
		if v > 0:
			_box(Rect2(track.position, Vector2(track.size.x * v / 100.0, track.size.y)), c, Color(0, 0, 0, 0), 0, 4)
		var knob := Vector2(track.position.x + track.size.x * v / 100.0, track.get_center().y)
		_diamond(knob, 11.0, OUTLINE)
		_diamond(knob, 9.0, Color.WHITE if (i == row or i == dragging) else c.lightened(0.3))
		var label := "Muted" if v == 0 else "%d%%" % v
		_text(Vector2(s.end.x + 24, r.position.y + 31), label, 19, TEXT_DIM if v == 0 else Color.WHITE)


func _draw_controls() -> void:
	var x := _content_x()
	var hy := PANEL.position.y + 96
	_text(Vector2(x + 16, hy), "Action", 15, TEXT_DIM)
	_text(Vector2(_cell_rect(0, 0).position.x, hy), "Primary", 15, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, _cell_rect(0, 0).size.x)
	_text(Vector2(_cell_rect(0, 1).position.x, hy), "Secondary", 15, TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, _cell_rect(0, 1).size.x)
	for i in Settings.ACTIONS.size():
		_row_bg(i)
		var r := _row_rect(i)
		var action: String = Settings.ACTIONS[i][0]
		_text(Vector2(r.position.x + 16, r.position.y + 22), Settings.ACTIONS[i][1], 17, TEXT)
		for c in 2:
			var cell := _cell_rect(i, c)
			var is_wait := waiting and wait_action == action and wait_slot == c
			var focused := i == row and c == col
			var border := Color(1.0, 0.85, 0.35) if is_wait else (TAB_COLORS[2] if focused else VIOLET)
			_box(cell, Color(0.08, 0.08, 0.15, 0.95), border, 2 if (focused or is_wait) else 1, 4)
			var label := Settings.slot_label(Settings.bindings[action][c])
			var lc := Color.WHITE
			if is_wait:
				label = "Press a key or button..."
				lc = Color(1.0, 0.85, 0.35, 0.6 + 0.4 * sin(_t * 8.0))
			elif label == "-":
				lc = TEXT_DIM
			_text(Vector2(cell.position.x, cell.position.y + 20), label, 15, lc, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x, 4)
	if waiting:
		_text(Vector2(0, PANEL.end.y - 76), "Esc to cancel  -  Delete to clear this binding", 13, Color(1.0, 0.85, 0.35), HORIZONTAL_ALIGNMENT_CENTER, 1280, 4)
