class_name WarSets
extends RefCounted
## The places of the King's battles (StageWar): ground, light and what stands round the field. The backdrop cue
## `war-<place>` picks one, so a battle can move to another place between two parts.

static func show(view: View3D, place: String) -> void:
	for c in view.scenery.get_children():
		c.free()
	Sets3D.field_camera(view)
	match place:
		"rephaim":
			Sets3D.look(view, &"day")
			Sets3D.ground_plane(view.scenery, Color(0.55, 0.52, 0.32))
			Sets3D.scatter_grass(view, view.scenery, Rect2(0, 150, 1920, 800), 90, Color(0.42, 0.5, 0.24))
			_cliffs(view, Color(0.6, 0.55, 0.45))
			_camp(view, Color(0.62, 0.3, 0.22))


static func put(view: View3D, item: Node3D, at: Vector2, yaw: float = 0.0) -> Node3D:
	item.position = view.ground(at)
	item.scale *= view.size_at(at)
	item.rotation.y = yaw
	view.scenery.add_child(item)
	return item


## A man's height in metres at the middle of the field (as Mirror3D.k): everything is measured by it.
static func man(view: View3D) -> float:
	return view.m_ref / 0.0102 * 1.8


## Rocky banks along both sides of a valley: tall ones behind the field, and low stones in front that hide nobody.
static func _cliffs(view: View3D, c: Color, top: float = 95.0, bottom: float = 960.0) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 23
	for row in [top, bottom]:
		var x: float = -80.0
		var back: bool = row < 540.0
		while x < 2010.0:
			var b: Node3D = Kit3D.boulder((rng.randf_range(1.1, 1.8) if back else rng.randf_range(0.35, 0.6)) * man(view), c.lightened(rng.randf_range(0.0, 0.1)))
			put(view, b, Vector2(x, row + rng.randf_range(-16, 16)), rng.randf() * TAU)
			x += rng.randf_range(130.0, 210.0) if back else rng.randf_range(60.0, 150.0)


## The enemy's tents down the right edge, open towards the field.
static func _camp(view: View3D, c: Color) -> void:
	for q in [[Vector2(1840, 260), -0.25], [Vector2(1905, 500), 0.05], [Vector2(1865, 760), 0.2]]:
		put(view, Kit3D.tent(1.75 * man(view), c), q[0], float(q[1]) - PI * 0.4)
