class_name ActorChariot
extends Node2D
## A war chariot with two horses and two men. WarChariots drives it along its red lane; this node only keeps what it
## does, and the 3D view (MirrorWar.Chariot) draws it. The node is its middle.

enum State { AWAY, WAIT, CHARGE, TURN, STUCK, WRECK }

## Middle to the horses' noses, and half its width (horses, wheels).
const HALF_LEN: float = 165.0
const HALF_WIDTH: float = 62.0

var state: State = State.AWAY
## -1 goes left, 1 goes right.
var dir: float = -1.0
var look: StringName = &"syrian"
## The captain rides in this one.
var boss: bool = false
## 0..1: the horses have broken free and run (a wreck).
var free: float = 0.0


func _draw() -> void:
	if state != State.AWAY and not View3D.active:
		draw_rect(Rect2(-HALF_LEN, -40, HALF_LEN * 2.0, 80), Color(0.5, 0.35, 0.2))
