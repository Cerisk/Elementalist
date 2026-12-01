extends Node2D
## On-screen UI: HP / shield, ability cooldowns, ally HP, wave + score, banners.

var world
var banner_text := ""
var banner_color := Color.WHITE
var banner_t := 0.0

const SLOTS := [["attack", "LMB"], ["skill_1", "RMB/Q"], ["skill_2", "E"], ["dodge", "SPACE"]]


func banner(txt: String, c: Color, dur: float) -> void:
	banner_text = txt
	banner_color = c
	banner_t = dur


func _process(delta: float) -> void:
	banner_t -= delta
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var p = world.player
	if p == null:
		return
	var el: Dictionary = p.el
	# --- top bar
	draw_rect(Rect2(0, 0, 1280, 70), Color(0, 0, 0, 0.45))
	draw_string(font, Vector2(20, 28), "%s  -  %s" % [el["name"].to_upper(), el["role"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, el["accent"])
	# HP bar
	var bar := Rect2(20, 38, 300, 18)
	draw_rect(bar, Color(0.2, 0.05, 0.05))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.hp / p.max_hp, bar.size.y)), Color(0.85, 0.2, 0.2))
	if p.shield > 0.0:
		draw_rect(Rect2(bar.position, Vector2(min(bar.size.x, bar.size.x * p.shield / p.max_hp), 5)), Color(0.6, 0.9, 1.0))
	draw_rect(bar, Color(1, 1, 1, 0.4), false, 1.0)
	draw_string(font, bar.position + Vector2(8, 14), "%d / %d" % [int(ceil(p.hp)), int(p.max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# ally
	var a = world.ally
	var ally_txt := "%s: DOWN (%.0fs)" % [a.DISPLAY_NAME, max(a.downed_t, 0.0)] if a.dead else "%s: %d / %d" % [a.DISPLAY_NAME, int(ceil(a.hp)), int(a.max_hp)]
	draw_string(font, Vector2(340, 52), ally_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.85, 0.85, 0.9))
	# wave / score
	var wave_n: int = max(world.wave_idx + 1, 1)
	draw_string(font, Vector2(1060, 28), "Wave %d / %d" % [wave_n, world.WAVES.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	draw_string(font, Vector2(1060, 52), "Score %d   Kills %d" % [world.score, world.kills], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.8, 0.8, 0.8))
	if p.tailwind_t > 0.0:
		draw_string(font, Vector2(560, 52), "TAILWIND %.1fs" % p.tailwind_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, el["accent"])

	# --- ability bar (bottom center)
	var w := 150.0
	var start_x := 640.0 - (w * 4 + 30) / 2.0
	for i in SLOTS.size():
		var slot: String = SLOTS[i][0]
		var key: String = SLOTS[i][1]
		var r := Rect2(start_x + i * (w + 10), 640, w, 60)
		var ready: bool = p.cds[slot] <= 0.0
		draw_rect(r, Color(0, 0, 0, 0.6))
		var ratio: float = p.cooldown_ratio(slot)
		if ratio > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), Color(1, 1, 1, 0.12))
		draw_rect(r, el["accent"] if ready else Color(0.4, 0.4, 0.4), false, 2.0)
		draw_string(font, r.position + Vector2(8, 20), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.75, 0.75))
		draw_string(font, r.position + Vector2(8, 42), el[slot]["name"], HORIZONTAL_ALIGNMENT_LEFT, w - 12, 15, Color.WHITE if ready else Color(0.6, 0.6, 0.6))
		if not ready and p.cds[slot] > 0.2:
			draw_string(font, r.position + Vector2(w - 40, 20), "%.1f" % p.cds[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))

	draw_string(font, Vector2(20, 712), "WASD move  |  Mouse aim  |  R restart  |  Esc menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.35))

	# --- banner
	if banner_t > 0.0 and banner_text != "":
		var alpha: float = clamp(banner_t, 0.0, 1.0)
		draw_rect(Rect2(0, 300, 1280, 90), Color(0, 0, 0, 0.5 * alpha))
		draw_string(font, Vector2(0, 360), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 44, Color(banner_color, alpha))
		if world.state == "victory" or world.state == "defeat":
			draw_string(font, Vector2(0, 385), "Press R to play again or Esc to choose another element", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color(1, 1, 1, 0.8))
