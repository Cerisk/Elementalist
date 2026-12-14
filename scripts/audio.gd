extends Node
## AUDIO - background music / ambience and the menu sounds.
##
## main.gd creates one of these at startup. Everything else talks to it through static
## functions, so any script can do:
##     const Audio = preload("res://scripts/audio.gd")
##     Audio.ui("up")             # menu sound (only call this from menu code)
##     Audio.play_track("cave")   # cross-fade to another track
##
## Tracks (assets/audio/music, looping is set in each file's .import: loop_mode=2 "Forward"):
##   "menu"  main_menu.wav    - title screen, character select, options     -> "Menu" bus
##   "pause" pause_menu.wav   - pause menu (and options opened from it)       -> "Menu" bus
##   "cave"  cave_ambient.wav - the demo level                                -> "Ambient" bus
## Menu sounds (assets/audio/ui), all on the "Menu" bus:
##   "up" wind, "down" water, "select" earth, "back" fire
## Bus volumes are the sliders in Options > Audio (scripts/settings.gd).

const TRACKS := {
	"menu": {"path": "res://assets/audio/music/main_menu.wav", "bus": "Menu", "db": -4.0},
	"pause": {"path": "res://assets/audio/music/pause_menu.wav", "bus": "Menu", "db": -5.0},
	"cave": {"path": "res://assets/audio/music/cave_ambient.wav", "bus": "Ambient", "db": 0.0},
}
const UI_SOUNDS := {
	"up": "res://assets/audio/ui/move_up_wind.wav",
	"down": "res://assets/audio/ui/move_down_water.wav",
	"select": "res://assets/audio/ui/select_earth.wav",
	"back": "res://assets/audio/ui/back_fire.wav",
}
const UI_DB := -6.0
const FADE := 0.6 # seconds for a cross-fade between tracks
const SILENT_DB := -50.0

static var _inst: Node = null

var current := ""            # track id that is playing (or "")
var _players := {}           # track id -> AudioStreamPlayer
var _tweens := {}            # track id -> Tween
var _ui_players: Array = []  # small pool so quick key presses can overlap
var _ui_streams := {}
var _ui_next := 0
var _held := ""              # track paused (not stopped) underneath the current one


func _ready() -> void:
	_inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS # keeps playing while the game is paused
	for id in TRACKS:
		var p := AudioStreamPlayer.new()
		var s = load(TRACKS[id]["path"])
		_ensure_loop(s)
		p.stream = s
		p.bus = TRACKS[id]["bus"]
		p.volume_db = SILENT_DB
		add_child(p)
		_players[id] = p
	for id in UI_SOUNDS:
		_ui_streams[id] = load(UI_SOUNDS[id])
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = "Menu"
		p.volume_db = UI_DB
		add_child(p)
		_ui_players.append(p)


func _exit_tree() -> void:
	if _inst == self:
		_inst = null
	for p in get_children(): # stop cleanly so nothing is left playing when the game quits
		if p is AudioStreamPlayer:
			p.stop()
			p.stream = null


## Safety net in case a .import file lost its loop setting.
func _ensure_loop(s) -> void:
	if s is AudioStreamWAV and s.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(s.get_length() * s.mix_rate)


# ------------------------------------------------------------------ static API

## Cross-fade to a track ("menu", "pause", "cave", or "" for silence). No-op if already playing.
static func play_track(id: String) -> void:
	if _inst:
		_inst._switch(id, false)


## Like play_track, but the current track is only paused (e.g. the cave under the pause menu)
## and picks up where it left off on resume_held().
static func play_over(id: String) -> void:
	if _inst:
		_inst._switch(id, true)


## Stop the overlay track and fade the held one back in.
static func resume_held() -> void:
	if _inst:
		_inst._resume_held()


## Menu sound: "up" (wind), "down" (water), "select" (earth), "back" (fire).
static func ui(kind: String) -> void:
	if _inst:
		_inst._play_ui(kind)


## Silence everything right away (call before get_tree().quit() so no stream is left mid-play).
static func stop_all() -> void:
	if _inst:
		for p in _inst.get_children():
			if p is AudioStreamPlayer:
				p.stop()


static func now_playing() -> String:
	return _inst.current if _inst else ""


# ------------------------------------------------------------------ internals

func _switch(id: String, hold_current: bool) -> void:
	if id == current:
		return
	if current != "":
		if hold_current:
			_held = current
			_fade(current, SILENT_DB, FADE * 0.5, "pause")
		else:
			_fade(current, SILENT_DB, FADE, "stop")
	if not hold_current:
		if _held != "" and _held != id:
			_players[_held].stop()
			_players[_held].stream_paused = false
		_held = ""
	current = id
	if id != "":
		var p: AudioStreamPlayer = _players[id]
		if p.stream_paused:
			p.stream_paused = false
		elif not p.playing:
			p.volume_db = SILENT_DB
			p.play()
		_fade(id, TRACKS[id]["db"], FADE, "")


func _resume_held() -> void:
	if _held == "":
		_switch("", false)
		return
	var back := _held
	_held = ""
	if current != "":
		_fade(current, SILENT_DB, FADE * 0.5, "stop")
	current = back
	var p: AudioStreamPlayer = _players[back]
	p.stream_paused = false
	if not p.playing:
		p.play()
	_fade(back, TRACKS[back]["db"], FADE, "")


func _fade(id: String, to_db: float, time: float, then: String) -> void:
	if _tweens.has(id) and _tweens[id].is_valid():
		_tweens[id].kill()
	var p: AudioStreamPlayer = _players[id]
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(p, "volume_db", to_db, time)
	match then:
		"stop":
			tw.tween_callback(func(): if current != id: p.stop())
		"pause":
			tw.tween_callback(func(): if current != id: p.stream_paused = true)
	_tweens[id] = tw


func _play_ui(kind: String) -> void:
	if not _ui_streams.has(kind):
		return
	var p: AudioStreamPlayer = _ui_players[_ui_next]
	_ui_next = (_ui_next + 1) % _ui_players.size()
	p.stream = _ui_streams[kind]
	p.play()
