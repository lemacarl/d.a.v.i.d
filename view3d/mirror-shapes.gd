class_name MirrorShapes
extends RefCounted
## 3D stand-ins for terrain and props that stages build from plain shapes: ColorRects and Line2Ds that
## carry a `role` meta (set where the stage makes them), the city, trees and houses. A shape with
## no role stays 2D (warning bands, goal zones, lane glows): those are markers and the screen-exact
## mapping keeps them in place.


## The four ground corners of a canvas rectangle.
static func rect_ground(view: View3D, r: Rect2) -> PackedVector3Array:
	return PackedVector3Array([view.ground(r.position), view.ground(Vector2(r.end.x, r.position.y)), view.ground(r.end), view.ground(Vector2(r.position.x, r.end.y))])


## A ColorRect's rectangle on the play plane.
static func canvas_rect(view: View3D, c: Control) -> Rect2:
	return Rect2(view.plane_pos(c), c.size * c.get_global_transform().get_scale())


## Builds walls standing up from ground footprints (each footprint a quad of 4 ground points), in one
## mesh with drawn edges.
static func prisms(footprints: Array, height: float, side: Color, top: Color) -> MeshInstance3D:
	var pen: Ink3D.Pen = Ink3D.Pen.new()
	var up: Vector3 = Vector3(0, height, 0)
	for fp in footprints:
		var q: PackedVector3Array = fp
		pen.hexa(side, PackedVector3Array([q[0], q[1], q[2], q[3], q[0] + up, q[1] + up, q[2] + up, q[3] + up]), Transform3D.IDENTITY, true, top)
	return Ink3D.instance(pen.painted({}))


## Many flat canvas rectangles on the ground as one mesh (a maze floor).
static func tiles(view: View3D, rects: Array, c: Color) -> MeshInstance3D:
	var v: PackedVector3Array = PackedVector3Array()
	var idx: PackedInt32Array = PackedInt32Array()
	for r in rects:
		var at: int = v.size()
		for p in rect_ground(view, r):
			v.append(p + Vector3(0, 0.01, 0))
		idx.append_array(PackedInt32Array([at, at + 1, at + 2, at, at + 2, at + 3]))
	var n: PackedVector3Array = PackedVector3Array()
	n.resize(v.size())
	n.fill(Vector3.UP)
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Ink3D.ground(c, &"earth")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A ground patch, boulder, bush, pool, cave or other piece, chosen by the ColorRect's role.
class Patch extends Mirror3D:
	var role: StringName = &"ground"
	var _rect: Rect2 = Rect2()
	var _color: Color = Color.BLACK

	func _init(s: CanvasItem, v: View3D, r: StringName) -> void:
		super(s, v)
		role = r
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		return Node3D.new()

	func sync(delta: float) -> void:
		var r: Rect2 = MirrorShapes.canvas_rect(view, src as Control)
		var c: Color = (src as ColorRect).color
		if not r.is_equal_approx(_rect) or c != _color:
			_rect = r
			_color = c
			for ch in node.get_children():
				ch.free()
			_make(r, c)
		node.visible = src.is_visible_in_tree() and alpha() > 0.02
		update(delta)

	func _make(r: Rect2, c: Color) -> void:
		var center: Vector2 = r.get_center()
		var foot: Vector3 = view.ground(Vector2(center.x, r.end.y))
		var width_m: float = view.ground(Vector2(r.position.x, r.end.y)).distance_to(view.ground(Vector2(r.end.x, r.end.y)))
		var depth_m: float = view.ground(Vector2(center.x, r.position.y)).distance_to(foot)
		match role:
			&"rock":
				var b: Node3D = Kit3D.boulder(1.0, c.lightened(0.1))
				b.scale = Vector3(width_m * 0.95, maxf(width_m, depth_m) * 0.75, depth_m * 1.1)
				b.position = view.ground(center)
				node.add_child(b)
			&"pillar":
				var p: Node3D = Kit3D.boulder(1.0, c.lightened(0.15))
				p.scale = Vector3(width_m, width_m * 2.2, maxf(depth_m, width_m * 0.8))
				p.position = view.ground(center)
				node.add_child(p)
			&"brush":
				for i in 3:
					var bu: Node3D = Kit3D.bush(width_m * 0.5, c.lightened(0.05 * float(i)))
					bu.position = view.ground(center + Vector2((float(i) - 1.0) * r.size.x * 0.28, (0.2 if i == 1 else -0.1) * r.size.y))
					node.add_child(bu)
			&"food":
				var fb: Node3D = Kit3D.bush(width_m * 0.7, Color(0.25, 0.5, 0.22))
				fb.position = view.ground(center)
				node.add_child(fb)
				for i in 5:
					var a: float = TAU * float(i) / 5.0
					var fr: MeshInstance3D = Kit3D.part(fb, Kit3D.sphere_mesh(), Color(0.85, 0.3, 0.3) if i % 2 == 0 else Color(0.95, 0.75, 0.25), Vector3(cos(a) * width_m * 0.3, width_m * 0.35, sin(a) * width_m * 0.3), Vector3.ONE * width_m * 0.12)
					fr.name = "Fruit%d" % i
			&"water-pool":
				_pool(r, width_m)
			&"cave":
				_cave(r, c)
			&"ledge":
				pass # the cave's hill stands here
			&"goal-hill":
				_goal_hill(r)
			&"goal-road":
				_goal_road(r, c)
			&"goal-gate":
				_goal_gate(r, c)
			&"goal-camp":
				_goal_camp(r, c)
			&"shaft":
				_shaft(r, c)
			&"well":
				_well(r, c)
			&"men":
				var m: Node3D = Kit3D.person({"height": 0.95 * k(), "robe": Color(0.22, 0.22, 0.3), "hat": &"wrap", "hat_color": Color(0.3, 0.3, 0.36)})
				m.position = foot
				node.add_child(m)
			&"water":
				var w: MeshInstance3D = Kit3D.ground_poly(MirrorShapes.rect_ground(view, r), c.lightened(0.05), 0.02, &"water")
				node.add_child(w)
				# Ripples: pale flat discs that drift along the stream.
				for i in 7:
					var rp: MeshInstance3D = Kit3D.ground_ring(node, 0.35, Color(0.7, 0.85, 1.0, 0.5))
					rp.name = "Ripple%d" % i
					rp.set_meta(&"u", float(i) / 7.0)
					rp.set_meta(&"v", 0.2 + 0.6 * fmod(float(i) * 0.37, 1.0))
			&"table":
				node.add_child(MirrorShapes.prisms([MirrorShapes.rect_ground(view, r)], 0.55, c.darkened(0.25), c))
			&"seat":
				node.add_child(MirrorShapes.prisms([MirrorShapes.rect_ground(view, r)], 0.25, c.darkened(0.2), c.lightened(0.1)))
			_:
				node.add_child(Kit3D.ground_poly(MirrorShapes.rect_ground(view, r), c, 0.005 + 0.002 * float(src.get_index() % 5)))

	## A spring: an uneven round pool with a dark bank and stones along it.
	func _pool(r: Rect2, width_m: float) -> void:
		for edge in [[1.0, Color(0.2, 0.17, 0.14), 0.025, &"plain"], [0.9, Color(0.3, 0.55, 0.85), 0.03, &"water"]]:
			var rim: PackedVector3Array = PackedVector3Array()
			for i in 20:
				var a: float = TAU * float(i) / 20.0
				var k: float = float(edge[0]) * (0.94 + 0.06 * sin(a * 3.0 + 1.0))
				rim.append(view.ground(r.get_center() + Vector2(cos(a), sin(a)) * r.size * 0.5 * k))
			node.add_child(Kit3D.ground_poly(rim, edge[1], edge[2], edge[3]))
		for i in 7:
			var a: float = TAU * (float(i) + 0.3) / 7.0
			var rk: Node3D = Kit3D.boulder(width_m * (0.15 + 0.03 * float(i * 2 % 3)), Color(0.55, 0.52, 0.48))
			rk.position = view.ground(r.get_center() + Vector2(cos(a), sin(a)) * r.size * 0.5)
			node.add_child(rk)

	## The far hill (3.8): a grassy rise with rocks behind the place where David calls out, and trodden earth.
	func _goal_hill(r: Rect2) -> void:
		var foot: Vector3 = view.ground(r.get_center())
		var w: float = view.ground(r.position).distance_to(view.ground(Vector2(r.end.x, r.position.y)))
		node.add_child(Kit3D.ground_poly(_round(foot, w * 0.52, w * 0.4), Color(0.44, 0.38, 0.29), 0.018))
		var hill: Node3D = Node3D.new()
		var green: Color = Color(0.36, 0.45, 0.3)
		Kit3D._limb(hill, "goal-hill", _draw_goal_hill, {"c": green, "lit": green.lightened(0.1), "stone": Color(0.55, 0.52, 0.47)}, w)
		hill.position = foot
		node.add_child(hill)

	static func _draw_goal_hill(p: Ink3D.Pen) -> void:
		p.loft("c", [[Vector3(0.05, -0.03, -0.85), 0.95, 0.6, 0.04], [Vector3(0.05, 0.25, -0.88), 0.82, 0.5, 0.05], [Vector3(0.03, 0.5, -0.92), 0.5, 0.32, 0.05], [Vector3(0.0, 0.62, -0.94), 0.05, 0.05]], 16, 8)
		p.loft("lit", [[Vector3(0.6, -0.03, -0.5), 0.4, 0.3, 0.04], [Vector3(0.6, 0.16, -0.52), 0.32, 0.24, 0.05], [Vector3(0.6, 0.28, -0.54), 0.04, 0.04]], 12, 4)
		for q in [Vector3(-0.55, 0.05, -0.36), Vector3(0.12, 0.05, -0.3), Vector3(-0.2, 0.5, -0.72)]:
			p.loft("stone", [[q + Vector3(0, -0.08, 0), 0.12, 0.1], [q + Vector3(0, 0.02, 0), 0.13, 0.11], [q + Vector3(0.01, 0.1, 0), 0.03, 0.03]], 8, 2)

	## The way out: a worn dirt road that runs off the field at the right, with stones along it.
	func _goal_road(r: Rect2, c: Color) -> void:
		var pts: PackedVector3Array = PackedVector3Array()
		var y: float = r.get_center().y
		for q in [Vector2(r.position.x - 60.0, y - 14.0), Vector2(r.position.x + 40.0, y - 58.0), Vector2(r.end.x, y - 66.0), Vector2(r.end.x + 400.0, y - 110.0), Vector2(r.end.x + 400.0, y + 50.0), Vector2(r.end.x, y + 60.0), Vector2(r.position.x + 30.0, y + 54.0), Vector2(r.position.x - 50.0, y + 18.0)]:
			pts.append(view.ground(q))
		node.add_child(Kit3D.ground_poly(pts, c, 0.018))
		for i in 5:
			var q: Vector2 = Vector2(r.position.x + 10.0 + 58.0 * float(i), y + (-82.0 if i % 2 == 0 else 78.0))
			var rk: Node3D = Kit3D.boulder(0.35 + 0.1 * float(i * 2 % 3), Color(0.62, 0.58, 0.52))
			rk.position = view.ground(q)
			node.add_child(rk)

	## A town gate in the wall on the right (3.2b): two towers with open doors, and the road between them.
	func _goal_gate(r: Rect2, c: Color) -> void:
		var road: Rect2 = Rect2(r.position.x - 40.0, r.position.y + 30.0, r.size.x + 460.0, r.size.y - 60.0)
		node.add_child(Kit3D.ground_poly(MirrorShapes.rect_ground(view, road), c, 0.018))
		var stone: Color = Color(0.6, 0.56, 0.52)
		var walls: Array = []
		var tops: Array = []
		for y in [r.position.y - 90.0, r.end.y - 10.0]:
			walls.append(MirrorShapes.rect_ground(view, Rect2(r.position.x + 20.0, y, 130.0, 100.0)))
		node.add_child(MirrorShapes.prisms(walls, 2.1, stone, stone.lightened(0.12)))
		for y in [r.position.y - 700.0, r.end.y + 90.0]:
			tops.append(MirrorShapes.rect_ground(view, Rect2(r.position.x + 55.0, y, 60.0, 610.0)))
		node.add_child(MirrorShapes.prisms(tops, 1.4, stone.darkened(0.12), stone))
		for y in [r.position.y + 12.0, r.end.y - 26.0]:
			node.add_child(MirrorShapes.prisms([MirrorShapes.rect_ground(view, Rect2(r.position.x + 90.0, y, 110.0, 14.0))], 1.5, Color(0.45, 0.3, 0.18), Color(0.5, 0.35, 0.2)))

	## David's men wait here (3.9): trodden earth, a fire, tents and armed men on guard.
	func _goal_camp(r: Rect2, c: Color) -> void:
		var foot: Vector3 = view.ground(r.get_center())
		var w: float = view.ground(r.position).distance_to(view.ground(Vector2(r.end.x, r.position.y)))
		node.add_child(Kit3D.ground_poly(_round(foot, w * 0.68, w * 0.62), c, 0.012))
		for q in [[Vector2(-40.0, -175.0), 1.7, 0.4], [Vector2(-115.0, 215.0), 1.6, 1.9]]:
			var t: Node3D = Kit3D.tent(float(q[1]) * k(), Color(0.62, 0.5, 0.36))
			t.position = view.ground(r.get_center() + (q[0] as Vector2))
			t.rotation.y = float(q[2])
			node.add_child(t)
		for q in [Vector2(105.0, -110.0), Vector2(75.0, 145.0)]:
			var m: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": Color(0.24, 0.42, 0.66), "hat": &"wrap", "hat_color": Color(0.8, 0.74, 0.6), "beard": Color(0.2, 0.14, 0.1), "spear": true, "shield": true})
			m.position = view.ground(r.get_center() + q)
			m.rotation.y = PI * 0.4
			node.add_child(m)

	## The water shaft under the city (4.3): water runs out of a dark hole between rocks.
	func _shaft(r: Rect2, c: Color) -> void:
		_pool(Rect2(r.position + Vector2(10.0, 45.0), Vector2(r.size.x - 20.0, r.size.y - 30.0)), k())
		var foot: Vector3 = view.ground(Vector2(r.get_center().x, r.position.y + 40.0))
		var arch: Node3D = Node3D.new()
		var rock: Color = Color(0.56, 0.5, 0.42)
		Kit3D._limb(arch, "shaft", _draw_shaft, {"c": rock, "lit": rock.lightened(0.1), "deep": rock.darkened(0.15), "in": Color(0.07, 0.06, 0.08), "water": c}, k())
		arch.position = foot
		node.add_child(arch)

	static func _draw_shaft(p: Ink3D.Pen) -> void:
		p.loft("c", [[Vector3(0, -0.03, -0.42), 0.8, 0.4, 0.05], [Vector3(0, 0.5, -0.44), 0.74, 0.36, 0.06], [Vector3(0, 0.95, -0.48), 0.45, 0.24, 0.05], [Vector3(0, 1.12, -0.5), 0.05, 0.05]], 14, 7)
		for i in 6:
			var y0: float = 0.75 * float(i) / 6.0
			var half: float = 0.27 if y0 < 0.45 else 0.27 * sqrt(maxf(0.0, 1.0 - pow((y0 - 0.45) / 0.34, 2.0)))
			p.box("in", Vector3(0, y0 + 0.06, 0.0), Vector3(half * 2.0, 0.13, 0.1), Vector3.ZERO, false)
		for i in 7:
			var a: float = PI * float(i) / 6.0
			var at: Vector3 = Vector3(-cos(a) * 0.34, 0.3 + sin(a) * 0.5, 0.05)
			var s: float = 0.12 + 0.02 * float(i * 3 % 4)
			p.loft("lit" if i % 2 == 0 else "deep", [[at + Vector3(0, -s, 0), s * 0.6, s * 0.7], [at, s, s], [at + Vector3(0, s * 0.8, 0), s * 0.5, s * 0.5], [at + Vector3(0, s, 0), 0.02, 0.02]], 8)
		p.box("water", Vector3(0, 0.05, 0.2), Vector3(0.36, 0.06, 0.4), Vector3.ZERO, false)

	## The well of Bethlehem (4.4b): a ring of stones, two posts and a beam with a rope and a jar.
	func _well(r: Rect2, c: Color) -> void:
		var n: Node3D = Node3D.new()
		Kit3D._limb(n, "stone-well", _draw_well, {"c": Color(0.66, 0.6, 0.5), "lit": Color(0.76, 0.7, 0.6), "wood": Kit3D.WOOD, "rope": Color(0.8, 0.68, 0.42), "jar": Color(0.68, 0.42, 0.26), "water": c}, 1.15 * k())
		n.position = view.ground(Vector2(r.get_center().x, r.end.y - 20.0))
		node.add_child(n)

	static func _draw_well(p: Ink3D.Pen) -> void:
		p.rod("water", Vector3(0, 0.2, 0), 0.3, 0.4, 0.4, Vector3.ZERO, 16, false)
		for row in 3:
			for i in 12:
				var a: float = TAU * (float(i) + 0.5 * float(row % 2)) / 12.0
				p.box("lit" if (i + row) % 3 == 0 else "c", Vector3(sin(a) * 0.46, 0.08 + 0.155 * float(row), cos(a) * 0.46), Vector3(0.25, 0.15, 0.17), Vector3(0, a, 0))
		for side in [-1.0, 1.0]:
			p.rod("wood", Vector3(side * 0.5, 0.65, 0), 1.3, 0.045, 0.04)
		p.rod("wood", Vector3(0, 1.24, 0), 1.2, 0.045, 0.045, Vector3(0, 0, PI * 0.5))
		p.rod("rope", Vector3(0, 0.98, 0), 0.5, 0.015, 0.015)
		p.ball("jar", Vector3(0, 0.68, 0), Vector3(0.22, 0.26, 0.22), 10)

	static func _round(at: Vector3, rx: float, rz: float) -> PackedVector3Array:
		var out: PackedVector3Array = PackedVector3Array()
		for i in 20:
			var a: float = TAU * float(i) / 20.0
			out.append(at + Vector3(cos(a) * rx, 0, sin(a) * rz) * (1.0 + 0.05 * sin(a * 3.0 + 1.0)))
		return out

	## The cave of Adullam: a rocky hill with a standing arch of stones in its front, dark inside, and trodden
	## earth before it. The rect is the ground around the mouth; the hill stands on its upper half.
	func _cave(r: Rect2, c: Color) -> void:
		var w: float = view.ground(Vector2(r.position.x, r.end.y)).distance_to(view.ground(r.end))
		var mid: Vector2 = Vector2(r.get_center().x, r.position.y + r.size.y * 0.52)
		var foot: Vector3 = view.ground(mid)
		var floor_pts: PackedVector3Array = PackedVector3Array()
		for i in 18:
			var a: float = TAU * float(i) / 18.0
			floor_pts.append(foot + Vector3(cos(a) * w * (0.62 + 0.05 * sin(a * 3.0)), 0, w * 0.2 + sin(a) * w * 0.62))
		node.add_child(Kit3D.ground_poly(floor_pts, Color(0.36, 0.29, 0.21), 0.012))
		var rock: Color = Color(0.5, 0.44, 0.37)
		var hill: Node3D = Node3D.new()
		hill.name = "CaveHill"
		Kit3D._limb(hill, "cave-hill", _draw_cave_hill, {"c": rock, "lit": rock.lightened(0.12), "deep": rock.darkened(0.16), "in": c.darkened(0.35), "grass": Color(0.33, 0.42, 0.22)}, w)
		hill.position = foot
		node.add_child(hill)

	## Unit size: the mouth is 0.72 wide and 0.95 high, its sill at the origin, open to +z.
	static func _draw_cave_hill(p: Ink3D.Pen) -> void:
		p.loft("c", [
			[Vector3(0, -0.03, -1.05), 1.5, 0.95, 0.05], [Vector3(-0.03, 0.4, -1.04), 1.46, 0.9, 0.06], [Vector3(-0.05, 0.85, -1.0), 1.26, 0.8, 0.05],
			[Vector3(-0.1, 1.25, -1.05), 0.92, 0.62, 0.06], [Vector3(-0.14, 1.52, -1.1), 0.5, 0.36, 0.05], [Vector3(-0.16, 1.62, -1.1), 0.05, 0.05]], 18, 9)
		p.loft("deep", [
			[Vector3(-1.05, -0.03, -0.35), 0.62, 0.5, 0.05], [Vector3(-1.05, 0.4, -0.36), 0.6, 0.48, 0.06], [Vector3(-1.02, 0.75, -0.4), 0.4, 0.32, 0.05], [Vector3(-1.0, 0.92, -0.42), 0.04, 0.04]], 12, 3)
		p.loft("lit", [
			[Vector3(1.0, -0.03, -0.38), 0.55, 0.44, 0.05], [Vector3(1.0, 0.3, -0.38), 0.55, 0.44, 0.06], [Vector3(0.96, 0.62, -0.42), 0.36, 0.3, 0.05], [Vector3(0.94, 0.78, -0.44), 0.04, 0.04]], 12, 3)
		p.loft("grass", [[Vector3(-0.16, 1.5, -1.08), 0.42, 0.3, 0.12], [Vector3(-0.17, 1.64, -1.1), 0.36, 0.26, 0.14], [Vector3(-0.18, 1.74, -1.1), 0.05, 0.05]], 16, 4, false, true)
		# The dark inside: an arch that stands up, set back between the stones.
		for i in 7:
			var y0: float = 0.95 * float(i) / 7.0
			var half: float = 0.36 if y0 < 0.55 else 0.36 * sqrt(maxf(0.0, 1.0 - pow((y0 - 0.55) / 0.42, 2.0)))
			p.box("in", Vector3(0, y0 + 0.07, 0.0), Vector3(half * 2.0, 0.145, 0.12), Vector3.ZERO, false)
		# The stones of the arch.
		for i in 9:
			var a: float = PI * float(i) / 8.0
			var at: Vector3 = Vector3(-cos(a) * 0.44, 0.56 + sin(a) * 0.47, 0.0)
			var s: float = 0.15 + 0.025 * float(i * 3 % 4)
			p.loft("lit" if i % 3 == 1 else ("deep" if i % 3 == 2 else "c"), [[at + Vector3(0, -s, 0), s * 0.5, s * 0.7], [at + Vector3(0, -s * 0.3, 0), s, s * 1.2], [at + Vector3(0, s * 0.5, 0), s * 0.85, s], [at + Vector3(0, s, 0), 0.02, 0.02]], 8)
		for side in [-1.0, 1.0]:
			for i in 2:
				var at: Vector3 = Vector3(side * (0.46 + 0.02 * float(i)), 0.13 + 0.27 * float(i), 0.02)
				var s: float = 0.19 - 0.02 * float(i)
				p.loft("c" if (i == 0) == (side > 0.0) else "deep", [[at + Vector3(0, -s, 0), s * 0.8, s], [at + Vector3(0, 0, 0), s, s * 1.15], [at + Vector3(0, s * 0.7, 0), s * 0.8, s * 0.9], [at + Vector3(0, s, 0), 0.02, 0.02]], 8)

	func update(_d: float) -> void:
		if role == &"water":
			for ch in node.get_children():
				if ch.has_meta(&"u"):
					var u: float = fmod(float(ch.get_meta(&"u")) + view.clock * 0.03, 1.0)
					var vv: float = float(ch.get_meta(&"v"))
					var p: Vector2 = _rect.position + Vector2(_rect.size.x * u, _rect.size.y * vv)
					(ch as Node3D).position = view.ground(p) + Vector3(0, 0.03, 0)
					(ch as Node3D).scale = Vector3(0.6 + 0.3 * sin(view.clock + u * 9.0), 0.15, 0.4)


## A wide ground line (the dark path in Saul's camp): a strip along its points, screen-exact.
class Path extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var l: Line2D = src as Line2D
		var off: Vector2 = view.plane_pos(l)
		var half: float = l.width * 0.5
		var pts: PackedVector2Array = l.points
		for i in pts.size() - 1:
			var a: Vector2 = pts[i] + off
			var b: Vector2 = pts[i + 1] + off
			var nrm: Vector2 = (b - a).normalized().orthogonal() * half
			n.add_child(Kit3D.ground_poly(PackedVector3Array([view.ground(a - nrm), view.ground(b - nrm), view.ground(b + nrm), view.ground(a + nrm)]), l.default_color.lightened(0.12), 0.015))
		for p in pts:
			var ring: PackedVector3Array = PackedVector3Array()
			for k in 16:
				ring.append(view.ground(p + off + Vector2.from_angle(TAU * float(k) / 16.0) * half))
			n.add_child(Kit3D.ground_poly(ring, l.default_color.lightened(0.12), 0.016))
		return n

	func sync(_delta: float) -> void:
		node.visible = src.is_visible_in_tree()


## A tent drawn as a triangle (Polygon2D with role tent): a 3D tent on the triangle's base.
class Tent extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var poly: PackedVector2Array = (src as Polygon2D).polygon
		var off: Vector2 = view.plane_pos(src)
		var base_mid: Vector2 = (poly[0] + poly[2]) * 0.5 + off
		var w: float = view.ground(poly[0] + off).distance_to(view.ground(poly[2] + off))
		var t: Node3D = Kit3D.tent(w * 0.8, (src as Polygon2D).color.darkened(0.15))
		t.position = view.ground(base_mid)
		t.rotation.y = 0.3
		return t

	func sync(_delta: float) -> void:
		node.visible = src.is_visible_in_tree()


## The basket of loaves David carries (2.2): on his head.
class Basket extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var h: float = 1.0 * k()
		Kit3D.part(n, Kit3D.cyl_mesh(), Color(0.7, 0.5, 0.2), Vector3(0, 0.94, 0) * h, Vector3(0.34, 0.1, 0.34) * h)
		for i in 3:
			Kit3D.part(n, Kit3D.sphere_mesh(), Color(0.85, 0.62, 0.3), Vector3((float(i) - 1.0) * 0.09, 1.0, 0.0) * h, Vector3(0.12, 0.08, 0.18) * h)
		return n

	func feet() -> Vector2:
		return view.plane_pos(src.get_parent() as CanvasItem)


## 4.3: Jerusalem on its hill. A long wall with battlements and towers, a gate with two doors, houses
## climbing the hill behind it, and Jebusites on the wall who laugh and drop rocks.
class City extends Mirror3D:
	const HIGH: float = 1.12
	var _doors: Array[Node3D] = []
	var _men: Array[Node3D] = []
	var _flag: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false
		auto_scale = false

	func _at(x: float, y: float) -> Vector3:
		return view.ground(Vector2(x, y)) - view.ground(view.plane_pos(src))

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var u: float = k()
		var h: float = HIGH * u
		var stone: Color = Color(0.74, 0.65, 0.5)
		var pen: Ink3D.Pen = Ink3D.Pen.new()
		var gate: Vector3 = Vector3.ZERO
		var half: float = _at(StageBattle.GATE.x + 80.0, StageBattle.GATE.y).x
		var end: float = 11.0 * u
		var deep: float = 0.8 * u
		for side in [-1.0, 1.0]:
			var mid: float = side * (half + end) * 0.5
			pen.box("wall", Vector3(mid, h * 0.5, -deep * 0.5), Vector3(end - half, h, deep), Vector3.ZERO, true)
			var x: float = half + 0.95 * u
			while x < end:
				pen.box("top", Vector3(side * x, h + 0.13 * u, -0.08 * u), Vector3(0.32 * u, 0.28 * u, 0.18 * u))
				x += 0.6 * u
			# Drawn courses of stone.
			var rng: RandomNumberGenerator = RandomNumberGenerator.new()
			rng.seed = 5 if side > 0.0 else 8
			for i in 46:
				pen.box("line", Vector3(side * rng.randf_range(half + 1.0 * u, end), rng.randf_range(0.1, 0.92) * h, 0.004), Vector3(rng.randf_range(0.16, 0.34) * u, 0.1 * u, 0.02 * u), Vector3.ZERO, true, Vector2.ONE, false)
			# The gate tower, and two more along the wall.
			for t in [[half + 0.42 * u, 0.84, 1.45, 0.2], [half + 3.6 * u, 1.0, 1.35, 0.3], [half + 6.9 * u, 1.0, 1.35, 0.3]]:
				var tx: float = side * float(t[0])
				var tw: float = float(t[1]) * u
				var th: float = float(t[2]) * h
				var out: float = float(t[3]) * u
				pen.box("tower", Vector3(tx, th * 0.5, out - tw * 0.55), Vector3(tw, th, tw * 1.1))
				for i in 3:
					pen.box("top", Vector3(tx + (float(i) - 1.0) * tw * 0.36, th + 0.1 * u, out - 0.09 * u), Vector3(tw * 0.24, 0.24 * u, 0.18 * u))
				pen.box("dark", Vector3(tx, th * 0.66, out), Vector3(0.1 * u, 0.34 * u, 0.03 * u))
		# The way in, dark behind the doors, under a lintel with battlements.
		pen.box("dark", gate + Vector3(0, h * 0.4, -deep * 0.8), Vector3(half * 2.0, h * 0.8, 0.05), Vector3.ZERO, false)
		pen.box("wall", Vector3(0, h * 0.98, -deep * 0.35), Vector3(half * 2.0, h * 0.42, deep * 0.8))
		for i in 3:
			pen.box("top", Vector3((float(i) - 1.0) * half * 0.62, h * 1.19 + 0.12 * u, 0.0), Vector3(0.26 * u, 0.26 * u, 0.18 * u))
		n.add_child(Ink3D.instance(pen.painted({"wall": stone, "tower": stone.lightened(0.07), "top": stone.lightened(0.14), "line": stone.darkened(0.12), "dark": Color(0.13, 0.1, 0.09)}), false))
		for side in [-1.0, 1.0]:
			var hinge: Node3D = Node3D.new()
			hinge.position = Vector3(side * half * 0.96, 0, -0.16 * u)
			var door: Ink3D.Pen = Ink3D.Pen.new()
			door.box("wood", Vector3(-side * half * 0.47, h * 0.38, 0), Vector3(half * 0.94, h * 0.76, 0.1 * u))
			for i in 3:
				door.box("iron", Vector3(-side * half * 0.47, h * (0.14 + 0.24 * float(i)), 0.055 * u), Vector3(half * 0.9, 0.06 * u, 0.02 * u))
			hinge.add_child(Ink3D.instance(door.painted({"wood": Color(0.45, 0.29, 0.16), "iron": Color(0.25, 0.22, 0.22)})))
			hinge.set_meta(&"side", side)
			n.add_child(hinge)
			_doors.append(hinge)
		# Houses of the city on the hill behind the wall.
		var hill: RandomNumberGenerator = RandomNumberGenerator.new()
		hill.seed = 12
		for row in 3:
			var hx: float = -10.0 * u + float(row) * 0.7 * u
			while hx < 10.0 * u:
				var wide: float = hill.randf_range(1.3, 1.9) * u
				var hs: Node3D = Kit3D.house(wide, hill.randf_range(1.0, 1.5) * u, 1.3 * u, [Color(0.82, 0.72, 0.54), Color(0.75, 0.64, 0.48), Color(0.86, 0.78, 0.62)][hill.randi() % 3])
				hs.position = Vector3(hx, (0.35 + 0.6 * float(row)) * u, -(1.7 + 1.5 * float(row)) * u)
				n.add_child(hs)
				hx += wide + hill.randf_range(0.1, 0.5) * u
		for i in 6:
			var m: Node3D = Kit3D.person({"height": 0.95 * u, "robe": Color(0.62, 0.42, 0.16), "hat": &"helmet", "hat_color": Color(0.5, 0.46, 0.44), "beard": Color(0.12, 0.09, 0.08)})
			m.position = Vector3([-6.2, -4.0, -2.0, 2.0, 4.1, 6.3][i] * u, h, -0.42 * u)
			var rock: Node3D = Kit3D.boulder(0.34 * u, Color(0.46, 0.44, 0.43))
			rock.name = "Rock"
			rock.position = Vector3(0, 1.12 * u, 0.05 * u)
			m.add_child(rock)
			n.add_child(m)
			_men.append(m)
		_flag = Node3D.new()
		_flag.position = Vector3(0, h * 1.18, -0.3 * u)
		var fp: Ink3D.Pen = Ink3D.Pen.new()
		fp.rod("pole", Vector3(0, 0.75 * u, 0), 1.5 * u, 0.035 * u, 0.03 * u)
		fp.box("cloth", Vector3(0.42 * u, 1.18 * u, 0), Vector3(0.8 * u, 0.5 * u, 0.03 * u))
		fp.ball("sign", Vector3(0.42 * u, 1.18 * u, 0.02 * u), Vector3(0.24, 0.24, 0.04) * u)
		_flag.add_child(Ink3D.instance(fp.painted({"pole": Kit3D.WOOD, "cloth": Color(0.25, 0.4, 0.75), "sign": Color(0.96, 0.82, 0.35)})))
		n.add_child(_flag)
		return n

	func update(delta: float) -> void:
		var c: ActorCity = src as ActorCity
		for d in _doors:
			d.rotation.y = lerp_angle(d.rotation.y, float(d.get_meta(&"side")) * 1.75 * c.open, minf(1.0, delta * 6.0))
		for i in _men.size():
			var m: Node3D = _men[i]
			var up: bool = c.throwing and i % 2 == int(view.clock * 0.4) % 2
			m.visible = c.banner <= 0.0
			Kit3D.arms_up(m, 1.0 if up else 0.0)
			(m.get_node("Rock") as Node3D).visible = up
			# They laugh at David from up there.
			m.rotation.x = 0.0 if up else 0.07 * sin(view.clock * 7.0 + float(i) * 1.7)
		var f: float = c.banner
		_flag.scale = _flag.scale.lerp(Vector3.ONE * maxf(f, 0.001), minf(1.0, delta * 5.0)) if f > 0.0 else Vector3.ONE * 0.001
		_flag.rotation.y = 0.18 * sin(view.clock * 2.4)


## 4.3: a rock on its way down from the wall onto its red circle.
class RockFall extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var b: Node3D = Kit3D.boulder(0.55 * k(), Color(0.5, 0.47, 0.45))
		b.name = "Rock"
		n.add_child(b)
		return n

	func update(_d: float) -> void:
		var r: ActorRockFall = src as ActorRockFall
		var b: Node3D = node.get_node("Rock") as Node3D
		var up: float = r.height()
		b.position = Vector3(0, 3.4 * up * up + 0.02, -2.0 * up) * k()
		b.rotation = Vector3(view.clock * 5.0, 0, view.clock * 3.0) if up > 0.0 else Vector3.ZERO


## 4.4: a tree in the valley of Rephaim, swaying from its foot.
class ValleyTree extends Mirror3D:
	var _glow: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false
		auto_scale = false

	func build() -> Node3D:
		var t: ActorTree = src as ActorTree
		var h: float = t.tree_height * view.m_per_px(feet())
		var n: Node3D = Kit3D.tree(h, Color(0.2, 0.45, 0.22))
		Kit3D.blob_shadow(n, h * 0.3)
		return n

	func update(_d: float) -> void:
		node.rotation.z = -(src as Node2D).rotation


## 4.7: Mephibosheth's house; the door glows once the way is open.
class VillagerHouse extends Mirror3D:
	var _door: MeshInstance3D = null
	var _plain: MeshInstance3D = null
	var _dark: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false
		auto_scale = false

	func build() -> Node3D:
		var m: float = view.m_per_px(feet())
		var n: Node3D = Kit3D.house(260.0 * m, 170.0 * m * 1.1, 200.0 * m)
		var hv: ActorVillagerHouse = src as ActorVillagerHouse
		_plain = Kit3D.part(n, Kit3D.box_mesh(), hv.door, Vector3(0, 55.0 * m, 100.0 * m + 0.02), Vector3(70.0 * m, 110.0 * m, 0.03))
		_dark = Kit3D.part(n, Kit3D.box_mesh(), hv.door.darkened(0.6), Vector3(0, 55.0 * m, 100.0 * m + 0.025), Vector3(70.0 * m, 110.0 * m, 0.035))
		_door = Kit3D.bright_box(n, Color(1.0, 0.88, 0.45), Vector3(0, 55.0 * m, 100.0 * m + 0.03), Vector3(70.0 * m, 110.0 * m, 0.04))
		n.position.z = -100.0 * m
		var root: Node3D = Node3D.new()
		root.add_child(n)
		return root

	func update(_d: float) -> void:
		var hv: ActorVillagerHouse = src as ActorVillagerHouse
		_door.visible = hv.open
		_dark.visible = hv.knocked and not hv.open
		_plain.visible = not hv.knocked and not hv.open


## The bear's warning lane (1.4): a red band on the ground with chevrons running the way it will charge.
class ChargeLane extends Mirror3D:
	var _band: MeshInstance3D = null
	var _band_mat: ShaderMaterial = null
	var _chev: Array[Node3D] = []
	var _key: String = ""

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false
		auto_scale = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		for i in 14:
			var c: Node3D = Node3D.new()
			Kit3D.part(c, Kit3D.box_mesh(), Color(1.0, 0.95, 0.75), Vector3(-0.18, 0.03, 0.22), Vector3(0.12, 0.04, 0.6), Vector3(0, 0.7, 0))
			Kit3D.part(c, Kit3D.box_mesh(), Color(1.0, 0.95, 0.75), Vector3(0.18, 0.03, 0.22), Vector3(0.12, 0.04, 0.6), Vector3(0, -0.7, 0))
			n.add_child(c)
			_chev.append(c)
		return n

	func sync(_delta: float) -> void:
		var l: ActorChargeLane = src as ActorChargeLane
		node.visible = src.is_visible_in_tree()
		if not node.visible:
			return
		var o: Vector2 = view.plane_pos(src)
		var key: String = "%s|%s|%s|%s" % [o, l.length, l.half_height, l.strong]
		if key != _key:
			_key = key
			if _band != null:
				_band.free()
			var r: Rect2 = Rect2(o.x, o.y - l.half_height, l.length, l.half_height * 2.0)
			_band = Kit3D.ground_poly(MirrorShapes.rect_ground(view, r), Color(1.0, 0.12, 0.1, 0.5), 0.02)
			_band_mat = _band.material_override as ShaderMaterial
			node.add_child(_band)
			for e in [r.position.y, r.end.y]:
				var edge: MeshInstance3D = Kit3D.ground_poly(MirrorShapes.rect_ground(view, Rect2(r.position.x, e - 5.0, r.size.x, 10.0)), Color(1.0, 0.85, 0.15), 0.025)
				_band.add_child(edge)
		var t: float = view.clock
		var pulse: float = 0.5 + 0.5 * sin(t * 9.0)
		var a: float = ((0.58 if l.strong else 0.38) + 0.14 * pulse) * (0.5 if l.dimmed else 1.0)
		_band_mat.set_shader_parameter(&"paint", Color(1.0, 0.12, 0.1, a))
		var spacing: float = ActorChargeLane.SPACING
		var n: int = mini(int(l.length / spacing), _chev.size())
		var slide: float = t * ActorChargeLane.SLIDE_PX_PER_SEC
		for i in _chev.size():
			var c: Node3D = _chev[i]
			c.visible = i < n
			if not c.visible:
				continue
			var x: float = fposmod(slide + float(i) * spacing, l.length)
			if l.dir < 0.0:
				x = l.length - x
			var p: Vector2 = o + Vector2(x, 0)
			c.position = view.ground(p)
			c.rotation.y = view.yaw_for(p, Vector2(l.dir, 0))
			c.scale = Vector3.ONE * view.size_at(p) * (1.25 if l.strong else 1.0)
