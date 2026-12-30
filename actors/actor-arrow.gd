class_name ActorArrow
extends Node2D
## An archer's arrow: it flies straight along his red lane until a rock or the edge stops it. The stage decides whom it hits.

var dir: Vector2 = Vector2.LEFT
var speed: float = 950.0
var _left: float = 0.0


func _init() -> void:
	visible = false


func fly(from: Vector2, along: Vector2, reach: float, px_per_sec: float) -> void:
	position = from
	dir = along
	_left = reach
	speed = px_per_sec
	visible = reach > 1.0
	queue_redraw()


func advance(delta: float) -> void:
	var step: float = minf(speed * delta, _left)
	position += dir * step
	_left -= step
	if _left <= 0.0:
		visible = false


func _draw() -> void:
	draw_line(-dir * 40.0, Vector2.ZERO, Color(0.4, 0.28, 0.15), 6.0)
