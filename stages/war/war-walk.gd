class_name WarWalk
extends WarPart
## Lamb: no enemies, so a part is a walk to `lamb` (or its banner), and the whole story of the part is told there.


func prepare() -> void:
	build_scene()
	build_scene("lambScene")


func goal() -> Vector2:
	return at("lamb", war.banner.position + Vector2(120, 0))


func step(_delta: float) -> void:
	if war.david.position.distance_to(goal()) <= StageBattle.REACH_PX:
		tell_all()
		done = true
