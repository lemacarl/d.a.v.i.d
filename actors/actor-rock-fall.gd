class_name ActorRockFall
extends Node2D
## 4.3: a rock dropped from the city wall. A red circle on the ground closes in while the rock falls, and it lands
## in the middle when the time is up. The stage applies the hit; this node only keeps the time and draws.

const RADIUS: float = 88.0

## Seconds until it lands; the rock is out of play below `-LIE_SEC`.
var left: float = -10.0
var total: float = 1.0
const LIE_SEC: float = 0.5


func drop(at: Vector2, sec: float) -> void:
	position = at
	left = sec
	total = maxf(sec, 0.05)
	visible = true
	queue_redraw()


func is_free() -> bool:
	return left <= -LIE_SEC


## 1 when it leaves the wall, 0 on the ground.
func height() -> float:
	return clampf(left / total, 0.0, 1.0)


## Returns true in the frame it lands.
func advance(delta: float) -> bool:
	if is_free():
		return false
	var before: float = left
	left -= delta
	if is_free():
		visible = false
	queue_redraw()
	return before > 0.0 and left <= 0.0


func _draw() -> void:
	if left > 0.0:
		draw_circle(Vector2.ZERO, RADIUS, Color(1.0, 0.15, 0.1, 0.22))
		draw_circle(Vector2.ZERO, RADIUS * (1.0 - height()), Color(1.0, 0.15, 0.1, 0.3))
		draw_arc(Vector2.ZERO, RADIUS, 0.0, TAU, 40, Color(1.0, 0.3, 0.2, 0.95), 6.0)
	if not View3D.active:
		draw_circle(Vector2(0, -400.0 * height()), 30.0, Color(0.46, 0.44, 0.43))
