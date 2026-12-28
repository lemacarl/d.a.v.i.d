class_name ActorGoalMarker
extends Node2D
## "Go here": a bouncing gold arrow over a place, with an optional row of pips that shows how much of the
## job is done. A flat marker, no words, drawn over the 3D view.

const GOLD: Color = Color(1.0, 0.85, 0.3)

## Pips under the arrow (0 = none) and how many are filled.
var total: int = 0
var done: int = 0:
	set(v):
		if done != v:
			done = v
			_pop = 1.0
var arrow: bool = true
var _clock: float = 0.0
var _pop: float = 0.0


func _ready() -> void:
	z_index = 6


func _process(delta: float) -> void:
	_clock += delta
	_pop = maxf(0.0, _pop - delta * 2.0)
	queue_redraw()


func _draw() -> void:
	if arrow:
		var y: float = -34.0 - absf(sin(_clock * 3.0)) * 18.0
		var pts: PackedVector2Array = PackedVector2Array([Vector2(-14, y - 46), Vector2(14, y - 46), Vector2(14, y - 18), Vector2(34, y - 18), Vector2(0, y + 18), Vector2(-34, y - 18), Vector2(-14, y - 18)])
		draw_colored_polygon(pts, GOLD)
		pts.append(pts[0])
		draw_polyline(pts, Color(0.2, 0.13, 0.05), 5.0)
	if total <= 0:
		return
	var gap: float = 38.0
	var w: float = gap * float(total)
	draw_rect(Rect2(-w * 0.5 - 8.0, -24.0, w + 16.0, 44.0), Color(0.08, 0.06, 0.08, 0.7))
	for i in total:
		var c: Vector2 = Vector2(-w * 0.5 + gap * (float(i) + 0.5), -2.0)
		draw_arc(c, 13.0, 0.0, TAU, 20, Color(1.0, 0.95, 0.8, 0.8), 3.0)
		if i < done:
			var r: float = 11.0 + (6.0 * _pop if i == done - 1 else 0.0)
			draw_circle(c, r, GOLD)
