extends Node2D
## On-screen UI: HP / shield, Aether, ability cooldowns + costs, ally HP, wave + score, banners.

var world
var banner_text := ""
var banner_color := Color.WHITE
var banner_t := 0.0

const Settings = preload("res://scripts/settings.gd")
const SLOTS := ["attack", "skill_1", "skill_2", "dodge"] # key labels come from Settings (rebindable)
const Elements = preload("res://scripts/elements.gd")
const AETHER_GOLD := Color(0.74, 0.67, 0.44) # greyish gold
const AETHER_BG := Color(0.15, 0.14, 0.10)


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
	draw_string(font, Vector2(20, 23), "%s  -  %s" % [el["name"].to_upper(), el["role"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, el["accent"])
	# HP bar
	var bar := Rect2(20, 30, 300, 18)
	draw_rect(bar, Color(0.2, 0.05, 0.05))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.hp / p.max_hp, bar.size.y)), Color(0.85, 0.2, 0.2))
	if p.shield > 0.0:
		draw_rect(Rect2(bar.position, Vector2(min(bar.size.x, bar.size.x * p.shield / p.max_hp), 5)), Color(0.6, 0.9, 1.0))
	draw_rect(bar, Color(1, 1, 1, 0.4), false, 1.0)
	draw_string(font, bar.position + Vector2(8, 14), "%d / %d" % [int(ceil(p.hp)), int(p.max_hp)], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	# Aether bar (below HP)
	var ab := Rect2(20, 51, 300, 14)
	draw_rect(ab, AETHER_BG)
	draw_rect(Rect2(ab.position, Vector2(ab.size.x * p.aether / p.max_aether, ab.size.y)), AETHER_GOLD)
	draw_rect(Rect2(ab.position, Vector2(ab.size.x * p.aether / p.max_aether, 3)), AETHER_GOLD.lightened(0.25))
	var flash: bool = p.aether_fail_t > 0.0
	draw_rect(ab, Color(1.0, 0.35, 0.3, 0.9) if flash else Color(1, 1, 1, 0.35), false, 2.0 if flash else 1.0)
	var atxt := "%d / %d" % [int(floor(p.aether)), int(p.max_aether)]
	for pair in [["Aether", HORIZONTAL_ALIGNMENT_LEFT, 8.0], [atxt, HORIZONTAL_ALIGNMENT_RIGHT, 0.0]]:
		var pos := ab.position + Vector2(pair[2], 11)
		draw_string_outline(font, pos, pair[0], pair[1], ab.size.x - 8, 11, 3, Color(0.10, 0.08, 0.04))
		draw_string(font, pos, pair[0], pair[1], ab.size.x - 8, 11, Color(1.0, 0.95, 0.80))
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
		var slot: String = SLOTS[i]
		var key: String = Settings.short_label(slot)
		var r := Rect2(start_x + i * (w + 10), 640, w, 60)
		var affordable: bool = p.can_afford(slot)
		var ready: bool = p.cds[slot] <= 0.0 and affordable
		draw_rect(r, Color(0, 0, 0, 0.6))
		var ratio: float = p.cooldown_ratio(slot)
		if ratio > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)), Color(1, 1, 1, 0.12))
		# winding up / channeling this ability: fill the slot with its progress
		var active: bool = p.casting == slot or (slot == "skill_2" and p.channel_t > 0.0)
		if active:
			var prog: float = (p.cast_elapsed / maxf(p.cast_total, 0.01)) if p.casting == slot else (p.channel_t / maxf(p.channel_total, 0.01))
			draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(prog, 0.0, 1.0), r.size.y)), Color(el["accent"], 0.35))
		draw_rect(r, Color.WHITE if active else (el["accent"] if ready else (Color(0.4, 0.4, 0.4) if affordable else Color(0.62, 0.30, 0.26))), false, 2.0)
		# Aether cost (gold diamond + number), red when you can't afford it
		var cost := Elements.aether_cost(p.element_id, slot)
		var cc := AETHER_GOLD if affordable else Color(0.95, 0.42, 0.36)
		var cpos := r.position + Vector2(w - 30, 52)
		draw_colored_polygon(PackedVector2Array([cpos + Vector2(0, -5), cpos + Vector2(4, 0), cpos + Vector2(0, 5), cpos + Vector2(-4, 0)]), cc)
		draw_string(font, cpos + Vector2(7, 4), "%d" % int(cost), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, cc)
		draw_string(font, r.position + Vector2(8, 20), key, HORIZONTAL_ALIGNMENT_LEFT, w - 56, 12, Color(0.75, 0.75, 0.75))
		draw_string(font, r.position + Vector2(8, 42), el[slot]["name"], HORIZONTAL_ALIGNMENT_LEFT, w - 40, 15, Color.WHITE if ready else Color(0.6, 0.6, 0.6))
		if not ready and p.cds[slot] > 0.2:
			draw_string(font, r.position + Vector2(w - 40, 20), "%.1f" % p.cds[slot], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.8))

	draw_string(font, Vector2(20, 712), "Move: %s  |  Mouse aim  |  %s restart  |  %s pause" % [
		"/".join([Settings.primary_label("move_up"), Settings.primary_label("move_left"), Settings.primary_label("move_down"), Settings.primary_label("move_right")]),
		Settings.primary_label("restart"), Settings.primary_label("back")], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.35))

	# --- banner
	if banner_t > 0.0 and banner_text != "":
		var alpha: float = clamp(banner_t, 0.0, 1.0)
		draw_rect(Rect2(0, 300, 1280, 90), Color(0, 0, 0, 0.5 * alpha))
		draw_string(font, Vector2(0, 360), banner_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 44, Color(banner_color, alpha))
		if world.state == "victory" or world.state == "defeat":
			draw_string(font, Vector2(0, 385), "Press %s to play again, or %s for the pause menu" % [Settings.primary_label("restart"), Settings.primary_label("back")], HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color(1, 1, 1, 0.8))
