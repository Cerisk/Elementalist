extends Node2D
## Draws the animated part of the current arena theme every frame (lava glow, embers, foam,
## wind streaks, dust). Sits above the floor and below characters (z_index 1). Pauses with the game.

var theme # arena_theme.gd instance


func _ready() -> void:
	z_index = 1


func _process(delta: float) -> void:
	theme.update(delta)
	queue_redraw()


func _draw() -> void:
	theme.draw_fx(self)
