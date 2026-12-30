class_name ActorMeter
extends Node2D
## A bar over a person or a place: how much breath, courage or time is left. A flat marker, no words.

const WARN: Color = Color(1.0, 0.3, 0.2)

var width: float = 150.0
var color: Color = Color(0.45, 0.85, 0.45):
	set(v):
		if v != color:
			color = v
			queue_redraw()
## Shakes and glows red: this one needs help.
var calling: bool = false
var value: float = 1.0:
	set(v):
		if not is_equal_approx(value, v):
			value = clampf(v, 0.0, 1.0)
			queue_redraw()
var _clock: float = 0.0


func _ready() -> void:
	z_index = 6


func _process(delta: float) -> void:
	_clock += delta
	if calling:
		queue_redraw()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(_clock * 9.0) if calling else 0.0
	var box: Rect2 = Rect2(-width * 0.5, -13.0, width, 26.0)
	draw_rect(box.grow(6.0 + 6.0 * pulse), Color(1.0, 0.25, 0.15, 0.9) if calling else Color(0.08, 0.06, 0.08, 0.85))
	draw_rect(box, Color(0.2, 0.17, 0.17))
	draw_rect(Rect2(box.position, Vector2(width * value, 26.0)), color.lerp(WARN, clampf(1.6 - value * 3.0, 0.0, 1.0)))
