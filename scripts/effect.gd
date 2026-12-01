extends Node2D

const View = preload("res://scripts/view.gd")
## Purely visual, short-lived effects: rings, bursts, attack arcs,
## Fissure spikes, Meteor telegraphs and floating damage text.

var kind := "ring" # ring | burst | arc | spike | telegraph | text
var radius := 40.0
var color := Color.WHITE
var dur := 0.3
var dir := Vector2.RIGHT
var half_angle := 0.6
var text := ""
var lift := 70.0 # text: screen px above the feet
var _t := 0.0


func configure(cfg: Dictionary) -> void:
	for k in cfg:
		if k == "pos":
			position = cfg[k]
		elif k in self:
			set(k, cfg[k])
	# ground decals under everything; spikes y-sort with characters; text on top
	z_index = {"text": 5, "spike": 2}.get(kind, 1)


func _process(delta: float) -> void:
	_t += delta
	if kind == "text":
		position.y -= 40.0 * delta
	if _t >= dur:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var k: float = _t / dur
	match kind:
		"ring":
			draw_arc(Vector2.ZERO, radius * (0.3 + 0.7 * k), 0, TAU, 48, Color(color, 1.0 - k), 4.0)
		"burst":
			draw_circle(Vector2.ZERO, radius * (0.6 + 0.4 * k), Color(color, 0.55 * (1.0 - k)))
		"arc":
			var pts := PackedVector2Array([Vector2.ZERO])
			var base := dir.angle()
			for i in 13:
				var a := base - half_angle + (2.0 * half_angle) * i / 12.0
				pts.append(Vector2(cos(a), sin(a)) * radius)
			draw_colored_polygon(pts, Color(color, 0.55 * (1.0 - k)))
		"spike":
			View.upright(self)
			var h: float = radius * (1.0 - abs(k * 2.0 - 1.0)) * 1.2
			var c := Color(color, 1.0 - k * 0.5)
			for i in 3:
				var off := Vector2((i - 1) * radius * 0.5, 0)
				draw_colored_polygon(PackedVector2Array([off + Vector2(-8, 6), off + Vector2(0, -h), off + Vector2(8, 6)]), c)
			draw_arc(Vector2.ZERO, radius, 0, TAU, 24, Color(color, 0.4 * (1.0 - k)), 2.0)
		"telegraph":
			draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(1, 0.3, 0.1, 0.9), 2.0)
			draw_circle(Vector2.ZERO, radius * k, Color(1, 0.3, 0.1, 0.25))
			# falling meteor
			View.upright(self)
			var m := Vector2(-120, -420) * (1.0 - k)
			draw_circle(m, 14, color)
			draw_line(m, m + Vector2(-40, -80), Color(color, 0.5), 8.0)
		"text":
			View.upright(self)
			var font := ThemeDB.fallback_font
			draw_string(font, Vector2(-40, -lift), text, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color(color, 1.0 - k * k))
