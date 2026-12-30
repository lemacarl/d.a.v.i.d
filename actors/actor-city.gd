class_name ActorCity
extends Node2D
## 4.3: the walled city of Jerusalem along the top of the field. The node stands at the foot of its gate. The stage
## opens the gate and raises the banner; the 3D view builds towers, gate, houses and the men on the wall.

const WALL: Color = Color(0.66, 0.58, 0.45)

var open: float = 0.0:
	set(v):
		if open != v:
			open = v
			queue_redraw()
## 0..1: David's banner over the gate.
var banner: float = 0.0
## The men on the wall lift a rock.
var throwing: bool = false


func _draw() -> void:
	if View3D.active:
		return
	draw_rect(Rect2(-1000, -260, 2000, 260), WALL)
	draw_rect(Rect2(-70, -170, 140, 170), Color(0.12, 0.09, 0.08))
	if open < 1.0:
		draw_rect(Rect2(-70, -170, 70.0 * (1.0 - open), 170), Color(0.42, 0.28, 0.16))
		draw_rect(Rect2(70.0 * open, -170, 70.0 * (1.0 - open), 170), Color(0.42, 0.28, 0.16))
