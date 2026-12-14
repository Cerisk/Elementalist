extends RefCounted
## SETTINGS - display, audio and key bindings.
##
## * main.gd calls Settings.load_and_apply() once at startup (creates the input actions,
##   audio buses and window setup), options_menu.gd edits the values, and every change is
##   saved immediately to user://settings.cfg
##   (Windows: %APPDATA%\Godot\app_userdata\Elementalist\settings.cfg).
## * Everything is static, so any script can `preload("res://scripts/settings.gd")` and read it.
##
## AUDIO: these buses are created at startup; a sound just sets its AudioStreamPlayer's `bus` to one
## of the names below ("Music", "Ambient", "VFX", "Menu") and the sliders control it automatically.
## Menu/pause music and menu sounds use "Menu", the stage ambience uses "Ambient" (see audio.gd).

const PATH := "user://settings.cfg"

# ------------------------------------------------------------------ display
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const WINDOW_MODES := ["Windowed", "Fullscreen", "Exclusive Fullscreen"]

# ------------------------------------------------------------------ audio
const BUSES := [
	{"bus": "Master", "label": "Master Volume"},
	{"bus": "Music", "label": "Music"},
	{"bus": "Ambient", "label": "Ambient"},
	{"bus": "VFX", "label": "Sound Effects (VFX)"},
	{"bus": "Menu", "label": "Main Menu / Pause"},
]
const DEFAULT_VOLUMES := {"Master": 80, "Music": 70, "Ambient": 70, "VFX": 80, "Menu": 70}

# ------------------------------------------------------------------ controls
## Rebindable actions in the order the Controls tab lists them.
const ACTIONS := [
	["move_up", "Move Up"], ["move_down", "Move Down"], ["move_left", "Move Left"], ["move_right", "Move Right"],
	["attack", "Basic Attack"], ["skill_1", "Skill 1"], ["skill_2", "Skill 2"], ["dodge", "Dodge"],
	["restart", "Restart Run"], ["back", "Back / Pause"],
]
## Each action has 2 slots (primary, secondary). A slot is null or [type, code]:
## ["key", physical keycode] or ["mouse", mouse button index].
const DEFAULT_BINDINGS := {
	"move_up": [["key", KEY_W], ["key", KEY_UP]],
	"move_down": [["key", KEY_S], ["key", KEY_DOWN]],
	"move_left": [["key", KEY_A], ["key", KEY_LEFT]],
	"move_right": [["key", KEY_D], ["key", KEY_RIGHT]],
	"attack": [["mouse", MOUSE_BUTTON_LEFT], ["key", KEY_J]],
	"skill_1": [["mouse", MOUSE_BUTTON_RIGHT], ["key", KEY_Q]],
	"skill_2": [["key", KEY_E], ["key", KEY_L]],
	"dodge": [["key", KEY_SPACE], ["key", KEY_SHIFT]],
	"restart": [["key", KEY_R], null],
	"back": [["key", KEY_ESCAPE], null],
}

static var resolution_index := 0
static var window_mode := 0
static var vsync := true
static var volumes: Dictionary = {}
static var bindings: Dictionary = {}


# ================================================================== load / save

static func load_and_apply() -> void:
	_ensure_buses()
	volumes = DEFAULT_VOLUMES.duplicate()
	bindings = DEFAULT_BINDINGS.duplicate(true)
	var cf := ConfigFile.new()
	if FileAccess.file_exists(PATH) and cf.load(PATH) == OK:
		resolution_index = clampi(cf.get_value("display", "resolution_index", 0), 0, RESOLUTIONS.size() - 1)
		window_mode = clampi(cf.get_value("display", "window_mode", 0), 0, WINDOW_MODES.size() - 1)
		vsync = cf.get_value("display", "vsync", true)
		for b in volumes:
			volumes[b] = clampi(cf.get_value("audio", b, volumes[b]), 0, 100)
		for a in ACTIONS:
			var v = cf.get_value("controls", a[0], null)
			if v is Array and v.size() == 2:
				bindings[a[0]] = v
	apply_display()
	apply_audio()
	apply_bindings()


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("display", "resolution_index", resolution_index)
	cf.set_value("display", "window_mode", window_mode)
	cf.set_value("display", "vsync", vsync)
	for b in volumes:
		cf.set_value("audio", b, volumes[b])
	for a in ACTIONS:
		cf.set_value("controls", a[0], bindings[a[0]])
	cf.save(PATH)


# ================================================================== display

static func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


## True when the game is running inside the Godot editor's embedded Game view (Godot 4.4+).
## Godot does not let an embedded game resize/move its window or change window mode, so those
## settings are saved but only applied in a separate window (Game tab > uncheck
## "Embed Game on Next Play") or in an exported build.
static func is_embedded() -> bool:
	return Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")


## Indices into RESOLUTIONS that fit on the current monitor (always includes 1280x720).
static func available_resolutions() -> Array:
	var out := []
	var screen := Vector2i(100000, 100000)
	if not is_headless():
		screen = DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	for i in RESOLUTIONS.size():
		var r: Vector2i = RESOLUTIONS[i]
		if i == 0 or (r.x <= screen.x and r.y <= screen.y):
			out.append(i)
	return out


static func resolution_label(i: int) -> String:
	var r: Vector2i = RESOLUTIONS[i]
	return "%d x %d" % [r.x, r.y]


static func apply_display() -> void:
	if is_headless():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	if is_embedded():
		return # window size / mode can't be changed while embedded in the editor (see is_embedded)
	match window_mode:
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var size: Vector2i = RESOLUTIONS[resolution_index]
			var scr := DisplayServer.window_get_current_screen()
			var ss := DisplayServer.screen_get_size(scr)
			size = Vector2i(mini(size.x, ss.x), mini(size.y, ss.y))
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(DisplayServer.screen_get_position(scr) + (ss - size) / 2)


# ================================================================== audio

static func _ensure_buses() -> void:
	for b in BUSES:
		var name: String = b["bus"]
		if AudioServer.get_bus_index(name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, name)
			AudioServer.set_bus_send(idx, "Master")


static func apply_audio() -> void:
	for b in volumes:
		var idx := AudioServer.get_bus_index(b)
		if idx == -1:
			continue
		var v: float = volumes[b] / 100.0
		AudioServer.set_bus_mute(idx, v <= 0.0)
		AudioServer.set_bus_volume_db(idx, linear_to_db(max(v, 0.0001)))


static func set_volume(bus: String, value: int) -> void:
	volumes[bus] = clampi(value, 0, 100)
	apply_audio()
	save()


# ================================================================== controls

static func make_event(slot) -> InputEvent:
	if slot == null:
		return null
	if slot[0] == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = slot[1]
		return mb
	var k := InputEventKey.new()
	k.physical_keycode = slot[1]
	return k


static func apply_bindings() -> void:
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for slot in bindings[action]:
			var ev := make_event(slot)
			if ev:
				InputMap.action_add_event(action, ev)


static func action_name(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return action


## Bind `slot` to action/slot index. Any other action using the same key/button loses it
## (so one key never triggers two actions). Returns a message for the UI.
static func rebind(action: String, slot_index: int, slot) -> String:
	var msg := "%s set to %s" % [action_name(action), slot_label(slot)]
	if slot != null:
		for a in ACTIONS:
			var other: String = a[0]
			for i in 2:
				if (other != action or i != slot_index) and bindings[other][i] == slot:
					bindings[other][i] = null
					msg = "%s moved from %s to %s" % [slot_label(slot), a[1], action_name(action)]
	else:
		msg = "%s binding cleared" % action_name(action)
	bindings[action][slot_index] = slot
	apply_bindings()
	save()
	return msg


static func reset_bindings() -> void:
	bindings = DEFAULT_BINDINGS.duplicate(true)
	apply_bindings()
	save()


static func reset_audio() -> void:
	volumes = DEFAULT_VOLUMES.duplicate()
	apply_audio()
	save()


static func reset_display() -> void:
	resolution_index = 0
	window_mode = 0
	vsync = true
	apply_display()
	save()


## Full name of a binding slot, e.g. "W", "Space", "Mouse Left", or "-" when empty.
static func slot_label(slot) -> String:
	if slot == null:
		return "-"
	if slot[0] == "mouse":
		match int(slot[1]):
			MOUSE_BUTTON_LEFT: return "Mouse Left"
			MOUSE_BUTTON_RIGHT: return "Mouse Right"
			MOUSE_BUTTON_MIDDLE: return "Mouse Middle"
			MOUSE_BUTTON_XBUTTON1: return "Mouse Back"
			MOUSE_BUTTON_XBUTTON2: return "Mouse Forward"
			_: return "Mouse %d" % slot[1]
	return OS.get_keycode_string(slot[1])


## Compact label for HUDs, e.g. "LMB", "RMB/Q", "SPACE".
static func short_label(action: String) -> String:
	var parts := []
	for slot in bindings.get(action, []):
		if slot != null:
			parts.append(short_label_of(slot))
	return "/".join(parts) if parts.size() > 0 else "UNBOUND"


## Primary binding only (for compact hints like "WASD move").
static func primary_label(action: String) -> String:
	for slot in bindings.get(action, []):
		if slot != null:
			return short_label_of(slot)
	return "?"


static func short_label_of(slot) -> String:
	if slot[0] == "mouse":
		return {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}.get(int(slot[1]), "M%d" % slot[1])
	return OS.get_keycode_string(slot[1]).to_upper()
