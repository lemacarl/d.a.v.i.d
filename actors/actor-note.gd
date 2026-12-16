class_name ActorNote
extends Node2D
## One harp note: a large soft glowing orb with a sparkle cross. Pooled and reused by StageRhythm.

const RADIUS: float = 56.0

## A shadow note (the troubled mood): a dark, smoky orb that must NOT be played.
var shadow: bool = false:
	set(v):
		if v != shadow:
			shadow = v
			queue_redraw()


func _draw() -> void:
	if shadow:
		draw_circle(Vector2.ZERO, RADIUS * 1.45, Color(0.25, 0.1, 0.35, 0.25))
		draw_circle(Vector2.ZERO, RADIUS, Color(0.18, 0.1, 0.26))
		draw_circle(Vector2.ZERO, RADIUS * 0.6, Color(0.32, 0.16, 0.42))
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 32, Color(0.6, 0.35, 0.75, 0.9), 5.0)
		draw_line(Vector2(-RADIUS * 0.5, -RADIUS * 0.5), Vector2(RADIUS * 0.5, RADIUS * 0.5), Color(0.75, 0.55, 0.9, 0.8), 6.0)
		draw_line(Vector2(-RADIUS * 0.5, RADIUS * 0.5), Vector2(RADIUS * 0.5, -RADIUS * 0.5), Color(0.75, 0.55, 0.9, 0.8), 6.0)
		return
	draw_circle(Vector2.ZERO, RADIUS * 1.55, Color(1.0, 0.85, 0.35, 0.12))
	draw_circle(Vector2.ZERO, RADIUS * 1.25, Color(1.0, 0.88, 0.45, 0.25))
	draw_circle(Vector2.ZERO, RADIUS, Color(1.0, 0.97, 0.82))
	draw_circle(Vector2.ZERO, RADIUS * 0.62, Color(1.0, 1.0, 1.0))
	draw_circle(Vector2(-RADIUS * 0.25, -RADIUS * 0.25), RADIUS * 0.18, Color(0.55, 0.8, 1.0, 0.9))
	var arm: float = RADIUS * 1.5
	draw_line(Vector2(-arm, 0.0), Vector2(arm, 0.0), Color(1.0, 0.95, 0.7, 0.55), 5.0)
	draw_line(Vector2(0.0, -arm), Vector2(0.0, arm), Color(1.0, 0.95, 0.7, 0.55), 5.0)
