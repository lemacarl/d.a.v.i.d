class_name ActorProp
extends Node2D
## A thing on the battlefield that something happens to: an idol to burn, golden shields to take, a jar of water, a
## horn, a lamp. `state` runs 0..1 (burnt, taken, lit); the 3D view draws it (MirrorWar.Prop).

var kind: StringName = &""
var state: float = 0.0
## Drawn size, 1 = as big as a man is tall where that makes sense for the thing.
var size: float = 1.0
var facing: Vector2 = Vector2.DOWN


func _init(what: StringName = &"", at: Vector2 = Vector2.ZERO, how_big: float = 1.0) -> void:
	kind = what
	position = at
	size = how_big


func _draw() -> void:
	draw_circle(Vector2.ZERO, 34.0 * size, Color(0.6, 0.45, 0.25))
