class_name Flourish
extends Control
## A gold line with a small crown in the middle, under the headings of the menus.

const GOLD: Color = Color(0.93, 0.74, 0.36)
const INK: Color = Color(0.14, 0.08, 0.13)


func _init(width: float = 640.0) -> void:
	custom_minimum_size = Vector2(width, 32)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c: Vector2 = size * 0.5
	for side in [-1.0, 1.0]:
		var near: Vector2 = c + Vector2(40.0 * side, 0)
		var far: Vector2 = c + Vector2(c.x * side, 0)
		draw_polyline_colors([near, far], [INK, Color(INK, 0.0)], 7.0)
		draw_polyline_colors([near, far], [GOLD, Color(GOLD, 0.0)], 3.0)
		draw_circle(near, 5.0, GOLD)
	draw_crown(self, c)


static func draw_crown(on: CanvasItem, at: Vector2) -> void:
	var crown: PackedVector2Array = PackedVector2Array()
	for p in [Vector2(-20, 13), Vector2(-25, -9), Vector2(-11, 1), Vector2(0, -14), Vector2(11, 1), Vector2(25, -9), Vector2(20, 13)]:
		crown.append(at + p)
	on.draw_colored_polygon(crown, GOLD)
	crown.append(crown[0])
	on.draw_polyline(crown, INK, 3.0)
