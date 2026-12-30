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
		"zion":
			# Inside the gate: a paved yard before the tower of the fortress.
			Sets3D.look(view, &"day")
			Sets3D.ground_plane(view.scenery, Color(0.62, 0.55, 0.42))
			_wall(view, Color(0.74, 0.65, 0.48))
			_houses(view)
			put(view, tower(2.5, man(view), Color(0.8, 0.7, 0.52)), Vector2(1500, 350))
		"camp":
			Sets3D.look(view, &"dusk")
			Sets3D.ground_plane(view.scenery, Color(0.42, 0.42, 0.28))
			Sets3D.scatter_grass(view, view.scenery, Rect2(0, 150, 1920, 800), 90, Color(0.34, 0.42, 0.24))
			for i in 7:
				put(view, Kit3D.tent(1.75 * man(view), Color(0.62, 0.3, 0.22).darkened(0.07 * float(i % 3))), Vector2(170 + 262 * i, 205 + 40 * (i % 2)), 0.15 * float(i % 3 - 1))
			for i in 2:
				put(view, Props3D.campfire(0.5 * man(view)), Vector2(560 + 620 * i, 350))
			_wood(view, Rect2(1660, 420, 260, 560), 12)
			_stones(view, Color(0.5, 0.45, 0.38), 1010.0)
		"chase-1":
			_open(view, &"dawn", Color(0.72, 0.74, 0.5), Color(0.5, 0.6, 0.32))
			_evening(view)
			_wood(view, Rect2(-60, 60, 1500, 90), 13)
			_stones(view, Color(0.58, 0.54, 0.45), 1010.0)
		"chase-2":
			_open(view, &"day", Color(0.6, 0.54, 0.34), Color(0.5, 0.5, 0.28))
			_cliffs(view, Color(0.62, 0.56, 0.44))
		"gezer":
			_open(view, &"day", Color(0.58, 0.52, 0.36), Color(0.46, 0.5, 0.28))
			_cliffs(view, Color(0.62, 0.56, 0.44))
			_side_gate(view, Color(0.78, 0.68, 0.5))
		"zobah":
			_open(view, &"day", Color(0.7, 0.58, 0.4), Color(0.58, 0.54, 0.32), 40)
			_cliffs(view, Color(0.68, 0.55, 0.42), 70.0)
		"salt":
			_open(view, &"day", Color(0.86, 0.83, 0.76), Color(0.7, 0.66, 0.5), 14)
			_ledge(view, Color(0.62, 0.5, 0.4))
			_stones(view, Color(0.86, 0.8, 0.7), 1010.0)
		"ammon":
			_open(view, &"day", Color(0.56, 0.53, 0.36), Color(0.44, 0.5, 0.27))
			_cliffs(view, Color(0.6, 0.54, 0.44), 70.0)
			_side_gate(view, Color(0.66, 0.56, 0.46))
		"jordan":
			_open(view, &"dawn", Color(0.62, 0.72, 0.46), Color(0.42, 0.6, 0.3), 0)
			for r in [Rect2(0, 150, 470, 860), Rect2(1390, 150, 530, 860)]:
				Sets3D.scatter_grass(view, view.scenery, r, 40, Color(0.42, 0.6, 0.3))
			_evening(view)
			_river(view, 520.0, 1330.0)
		"helam":
			_open(view, &"day", Color(0.62, 0.55, 0.36), Color(0.5, 0.52, 0.28), 70)
			_cliffs(view, Color(0.58, 0.52, 0.44), 70.0)
		"gob":
			_open(view, &"dusk", Color(0.74, 0.7, 0.54), Color(0.55, 0.54, 0.32))
			_evening(view)
			_cliffs(view, Color(0.62, 0.55, 0.5), 80.0)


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


## Low warm light that still shows every colour: these are long battles, not a passing mood.
static func _evening(view: View3D) -> void:
	view.env.ambient_light_color = Color(0.85, 0.76, 0.76)
	view.env.ambient_light_energy = 0.75
	view.sun.light_color = Color(1.0, 0.87, 0.7)
	view.sun.light_energy = 1.1
	view.sun.rotation.x = deg_to_rad(-38.0)


static func _open(view: View3D, mood: StringName, ground: Color, grass: Color, tufts: int = 90) -> void:
	Sets3D.look(view, mood)
	Sets3D.ground_plane(view.scenery, ground)
	Sets3D.scatter_grass(view, view.scenery, Rect2(0, 150, 1920, 860), tufts, grass)


## Low stones along the near edge, that hide nobody.
static func _stones(view: View3D, c: Color, row: float) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var x: float = -60.0
	while x < 2000.0:
		put(view, Kit3D.boulder(rng.randf_range(0.3, 0.55) * man(view), c.lightened(rng.randf_range(0.0, 0.1))), Vector2(x, row + rng.randf_range(-14, 14)), rng.randf() * TAU)
		x += rng.randf_range(90.0, 200.0)


## Mulberry trees, about two men high.
static func _wood(view: View3D, r: Rect2, count: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	for i in count:
		var at: Vector2 = r.position + Vector2(fmod(0.13 + 0.618 * float(i), 1.0) * r.size.x, (float(i) + 0.5) / float(count) * r.size.y)
		put(view, Kit3D.tree(rng.randf_range(2.1, 2.7) * man(view), Color(0.24, 0.42, 0.22).lightened(rng.randf_range(0.0, 0.1))), at, rng.randf() * TAU)


## A straight cliff behind a narrow valley, with a ledge a man high where archers stand (y about 285).
static func _ledge(view: View3D, c: Color) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	for layer in 2:
		var x: float = -80.0
		while x < 2010.0:
			var size: float = (rng.randf_range(2.6, 3.1) if layer == 0 else rng.randf_range(1.2, 1.35)) * man(view)
			put(view, Kit3D.boulder(size, c.lightened(rng.randf_range(0.0, 0.1)).darkened(0.08 * float(layer))), Vector2(x, (150.0 if layer == 0 else 335.0) + rng.randf_range(-8, 8)), rng.randf() * TAU)
			x += rng.randf_range(150.0, 230.0) if layer == 0 else rng.randf_range(85.0, 120.0)


## A wall with battlements along the far side, 1.9 men high.
static func _wall(view: View3D, c: Color) -> void:
	var h: float = 1.9 * man(view)
	for i in 9:
		put(view, wall_piece(h, c.darkened(0.04 * float(i % 2))), Vector2(-60 + 255 * i, 150))


static func _houses(view: View3D) -> void:
	for q in [[Vector2(110, 330), 1.95], [Vector2(420, 262), 1.95]]:
		put(view, Kit3D.house(1.9 * man(view), float(q[1]) * man(view), 1.4 * man(view)), q[0])
	_stones(view, Color(0.68, 0.6, 0.46), 1015.0)


static func wall_piece(h: float, c: Color) -> Node3D:
	var n: Node3D = Kit3D.model("war-wall", func(p: Ink3D.Pen) -> void:
		p.box("c", Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.3))
		for i in 3:
			p.box("c", Vector3(-0.3 + 0.3 * float(i), 0.97, 0.08), Vector3(0.17, 0.14, 0.12))
		for q in [[-0.25, 0.25], [0.15, 0.55], [0.28, 0.2]]:
			p.box("dark", Vector3(q[0], q[1], 0.152), Vector3(0.18, 0.1, 0.004), Vector3.ZERO, true), {"c": c, "dark": c.darkened(0.1)})
	n.scale = Vector3.ONE * h
	return n


## A square tower `h` high (in metres) with a door 1.2 men high; `men` is its height in men.
static func tower(men: float, u: float, c: Color, door: bool = true) -> Node3D:
	var h: float = men * u
	var d: float = 1.2 / men
	var n: Node3D = Kit3D.model("war-tower|%.2f|%s" % [men, door], func(p: Ink3D.Pen) -> void:
		p.box("c", Vector3(0, 0.45, 0), Vector3(0.52, 0.9, 0.46), Vector3.ZERO, true, Vector2(0.9, 0.9))
		p.box("c", Vector3(0, 0.9, 0), Vector3(0.54, 0.06, 0.48))
		for x in [-0.2, 0.0, 0.2]:
			p.box("c", Vector3(x, 0.97, 0.2), Vector3(0.11, 0.09, 0.08))
		if door:
			p.box("dark", Vector3(0, d * 0.5, 0.231), Vector3(0.21, d, 0.012))
			p.box("trim", Vector3(0, d + 0.015, 0.235), Vector3(0.27, 0.035, 0.03))
		for x in [-0.12, 0.12]:
			p.box("dark", Vector3(x, 0.72, 0.21), Vector3(0.05, 0.1, 0.012)), {"c": c, "trim": c.darkened(0.25), "dark": Color(0.2, 0.14, 0.1)})
	n.scale = Vector3.ONE * h
	return n


## A city wall down the right edge with its gate in the middle: the gate is 1.6 men high.
static func _side_gate(view: View3D, c: Color) -> void:
	var m: float = man(view)
	for y in [40.0, 150.0, 960.0, 1060.0]:
		put(view, wall_piece(2.0 * m, c), Vector2(1845, y), -PI * 0.5)
	for y in [285.0, 850.0]:
		put(view, tower(2.7, m, c.lightened(0.06), false), Vector2(1845, y), -PI * 0.5)
	var arch: Node3D = Kit3D.model("war-gate", func(p: Ink3D.Pen) -> void:
		p.box("c", Vector3(0, 1.98, -0.05), Vector3(2.5, 0.36, 0.4))
		p.box("dark", Vector3(0, 0.9, 0.0), Vector3(2.5, 1.8, 0.05)), {"c": c, "dark": Color(0.24, 0.17, 0.12)})
	arch.scale = Vector3.ONE * m
	put(view, arch, Vector2(1850, 540), -PI * 0.5)


## The Jordan, running down the screen between `x0` and `x1`, with reeds on its banks.
static func _river(view: View3D, x0: float, x1: float) -> void:
	var pts: PackedVector3Array = PackedVector3Array()
	var back: PackedVector3Array = PackedVector3Array()
	for i in 13:
		var y: float = -60.0 + 100.0 * float(i)
		pts.append(view.ground(Vector2(x0 + 22.0 * sin(float(i) * 1.7), y)))
		back.append(view.ground(Vector2(x1 + 22.0 * sin(float(i) * 1.3 + 1.0), y)))
	back.reverse()
	pts.append_array(back)
	view.scenery.add_child(Kit3D.ground_poly(pts, Color(0.3, 0.5, 0.62), 0.004, &"water"))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	for i in 26:
		var y: float = 80.0 + 950.0 * rng.randf()
		var x: float = x0 - rng.randf_range(20, 70) if i % 2 == 0 else x1 + rng.randf_range(20, 70)
		put(view, Kit3D.model("reeds", func(p: Ink3D.Pen) -> void:
			for j in 6:
				p.rod("c", Vector3(0.07 * (float(j) - 2.5), 0.28, 0.05 * sin(float(j) * 2.0)), 0.56 - 0.05 * absf(float(j) - 2.5), 0.014, 0.006, Vector3(0, 0, -0.09 * (float(j) - 2.5)), 4, false), {"c": Color(0.36, 0.5, 0.24)}), Vector2(x, y)).scale *= man(view)
