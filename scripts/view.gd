extends RefCounted
## 3/4 ("2.5D") VIEW HELPERS
##
## How the illusion works:
##  * All gameplay happens on a flat GROUND PLANE (positions, collisions, radii).
##  * The World node is scaled by (1, DEPTH), so the ground is squashed vertically:
##    circles on the ground (AoE, zones, shadows) automatically appear as ellipses,
##    which reads as a tilted floor.
##  * Things that STAND UP (characters, rocks, text, HP bars, flying projectiles)
##    call upright() before drawing, which cancels the squash so they're drawn
##    as normal screen-space sprites rising from their feet.
##  * World has y_sort_enabled, so things lower on screen draw in front.

const DEPTH := 0.8


## Switch drawing to screen-space units anchored at the node's ground position
## (y negative = up off the ground, in screen pixels).
static func upright(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 1.0 / DEPTH))


## Back to ground-plane units.
static func ground(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Filled ellipse in SCREEN units (center relative to feet, y up = negative).
## Leaves the canvas in upright() mode.
static func ellipse(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color) -> void:
	ci.draw_set_transform(Vector2(center.x, center.y / DEPTH), 0.0, Vector2(1.0, ry / (rx * DEPTH)))
	ci.draw_circle(Vector2.ZERO, rx, color)
	upright(ci)


## Soft shadow under something standing on (or flying above) the ground.
static func shadow(ci: CanvasItem, r: float, alpha := 0.35) -> void:
	ellipse(ci, Vector2.ZERO, r, r * 0.45, Color(0, 0, 0, alpha))
	ground(ci)


## Convert a ground-plane direction to its on-screen direction (for rotating art).
static func screen_dir(v: Vector2) -> Vector2:
	return Vector2(v.x, v.y * DEPTH)
