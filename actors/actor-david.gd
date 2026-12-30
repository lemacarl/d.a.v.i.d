class_name ActorDavid
extends Node2D
## Placeholder David: a tan head over a blue tunic with a staff. Pure drawing, no logic.

const SKIN: Color = Color(0.87, 0.68, 0.5)
const TUNIC: Color = Color(0.25, 0.4, 0.75)
const STAFF: Color = Color(0.5, 0.33, 0.15)

var radius: float = 30.0
## &"" for the shepherd (staff and sling); &"fugitive" once he runs from Saul (Chapter 3): a dark cloak and
## a spear, no staff; &"court" in Saul's palace (3.2): the same clothes, nothing in his hands; &"mighty" for one of his mighty men
## (4.4b): armour and a helmet in the 3D view; &"king" from Chapter 4: a crown and a long robe. Set before the 3D view attaches (param `costume`).
var costume: StringName = &""
## How much bigger than usual the 3D view draws him, for stages with large figures (3.2, 4.4). Set before it attaches.
var tall: float = 1.0
## A spear in his hand whatever he wears (param `spear`).
var armed: bool = false
var facing: Vector2 = Vector2.RIGHT
## 0..1: his spear is thrust forward (set by a jab, eases back).
var thrust: float = 0.0


## Out of breath, bent over his spear (5.6).
var bent: bool = false
## So many men high above the ground, below 0 in water; only the 3D view shows it.
var lift: float = 0.0


func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.01 or dir.is_equal_approx(facing):
		return
	facing = dir.normalized()
	queue_redraw()


func has_spear() -> bool:
	return armed or costume == &"fugitive"


## Blinks while invulnerable after a hit.
func set_flash(on: bool) -> void:
	modulate.a = 0.45 if on else 1.0


func _draw() -> void:
	draw_rect(Rect2(-radius * 0.7, -radius * 0.2, radius * 1.4, radius * 1.2), TUNIC)
	draw_circle(Vector2(0, -radius * 0.55), radius * 0.5, SKIN)
	if costume == &"court":
		return
	if has_spear():
		var grip: Vector2 = facing * radius * (0.4 + 1.6 * thrust)
		draw_line(grip - facing * radius * 1.4, grip + facing * radius * 1.8, STAFF, 6.0)
		draw_circle(grip + facing * radius * 1.8, 7.0, Color(0.8, 0.8, 0.85))
		return
	draw_line(facing * radius * 0.9 + Vector2(0, radius), facing * radius * 0.9 + Vector2(0, -radius * 1.2), STAFF, 5.0)
