class_name ActorGiant
extends Node2D
## Ishbi-benob, the last giant (5.6). WarGiant decides what he does; this node keeps it and draws his red circle and the
## gold ring that says "now". The node is his feet.

enum State { WALK, AIM, STUCK, HURT, LOOM, FALL }

const SPOT: float = 95.0
## David's spear reaches him from this far (he is wide).
const REACH: float = 215.0

var state: State = State.WALK
var heading: Vector2 = Vector2.LEFT
## Where his spear will come down (play plane).
var spot: Vector2 = Vector2.ZERO
## 0..1: how far the blow, the fall or the lifted spear has come.
var t: float = 0.0
## A blow just rang off his armour (1 fading to 0).
var rang: float = 0.0


func _draw() -> void:
	match state:
		State.AIM:
			var at: Vector2 = spot - position
			draw_circle(at, SPOT * clampf(t, 0.05, 1.0), Color(1.0, 0.15, 0.1, 0.42))
			draw_arc(at, SPOT, 0.0, TAU, 40, Color(1.0, 0.8, 0.2, 0.95), 6.0)
		State.STUCK:
			draw_arc(Vector2.ZERO, 92.0, 0.0, TAU, 40, Color(0.5, 1.0, 0.5, 0.95), 9.0)
			draw_circle(Vector2.ZERO, 92.0, Color(0.5, 1.0, 0.5, 0.2))
	if not View3D.active:
		draw_rect(Rect2(-34, -250, 68, 250), Color(0.6, 0.45, 0.2))
