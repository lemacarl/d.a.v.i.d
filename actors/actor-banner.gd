class_name ActorBanner
extends Node2D
## A banner on its pole. David's goes up at the start of every part of a battle: from there he starts again.

const BLUE: Color = Color(0.25, 0.4, 0.75)

## 0 lies furled at the foot of the pole, 1 flies.
var up: float = 0.0
var color: Color = BLUE


func raise(delta: float) -> void:
	if up < 1.0:
		up = minf(1.0, up + delta * 1.2)
		queue_redraw()


func _draw() -> void:
	draw_line(Vector2.ZERO, Vector2(0, -190), Color(0.4, 0.28, 0.15), 8.0)
	draw_rect(Rect2(4, -190.0 * up, 90, 56), color)
