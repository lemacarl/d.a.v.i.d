class_name ActorCampLoad
extends Node2D
## Food or water that David carries (3.5 day 1), drawn as a flat marker over his head so it is easy to see.

var kind: StringName = &"food":
	set(v):
		if kind != v:
			kind = v
			queue_redraw()


func _ready() -> void:
	z_index = 5


func _draw() -> void:
	draw_circle(Vector2.ZERO, 24.0, Color(0.1, 0.08, 0.1, 0.7))
	if kind == &"food":
		draw_circle(Vector2(-5, 3), 11.0, Color(0.88, 0.6, 0.28))
		draw_circle(Vector2(7, 3), 10.0, Color(0.95, 0.7, 0.36))
		return
	draw_circle(Vector2(0, 5), 11.0, Color(0.35, 0.65, 1.0))
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(0, -17), Vector2(9, 0)]), Color(0.35, 0.65, 1.0))
