class_name ActorReachRing
extends Node2D
## The sling's reach around David: a faint dashed ring on the ground. It stays a flat 2D marker in the
## 3D view (the play plane maps to the screen exactly, so the ring shows the true reach). `pulse()`
## flashes it when OK finds nothing close enough to aim at.

const DASHES: int = 48
const PULSE_SEC: float = 0.5

var radius: float = 500.0
var color: Color = Color(1.0, 0.92, 0.6)
## Solid ring (a target marker) instead of dashes.
var solid: bool = false
var _pulse_left: float = 0.0


func _ready() -> void:
	z_index = -1


func pulse() -> void:
	_pulse_left = PULSE_SEC
	set_process(true)
	queue_redraw()


func pulsing() -> bool:
	return _pulse_left > 0.0


func _process(delta: float) -> void:
	_pulse_left = maxf(0.0, _pulse_left - delta)
	queue_redraw()
	if _pulse_left <= 0.0:
		set_process(false)


func _draw() -> void:
	var k: float = _pulse_left / PULSE_SEC
	var c: Color = Color(color.r, color.g, color.b, 0.22 + 0.6 * k)
	var w: float = 4.0 + 6.0 * k
	if solid:
		draw_circle(Vector2.ZERO, radius, Color(color.r, color.g, color.b, 0.18 + 0.2 * k))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color.r, color.g, color.b, 0.85), 6.0)
		return
	for i in DASHES:
		if i % 2 == 1:
			continue
		var a0: float = TAU * float(i) / float(DASHES)
		var a1: float = TAU * float(i + 1) / float(DASHES)
		draw_arc(Vector2.ZERO, radius, a0, a1, 4, c, w)
