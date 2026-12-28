class_name MirrorShapes
extends RefCounted
## 3D stand-ins for terrain and props that stages build from plain shapes: ColorRects and Line2Ds that
## carry a `role` meta (set where the stage makes them), the maze board, trees and houses. A shape with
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
				node.add_child(MirrorShapes.prisms([MirrorShapes.rect_ground(view, r)], 0.5, Color(0.42, 0.37, 0.33), Color(0.5, 0.45, 0.4)))
			&"men":
				var m: Node3D = Kit3D.person({"height": 0.85, "robe": Color(0.22, 0.22, 0.3), "hat": &"wrap", "hat_color": Color(0.3, 0.3, 0.36)})
				m.position = foot
				node.add_child(m)
			&"boy":
				var by: Node3D = Kit3D.person({"height": 0.7, "robe": Color(0.75, 0.6, 0.45), "hair": Color(0.3, 0.2, 0.1)})
				by.position = foot
				node.add_child(by)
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

	func _cave(r: Rect2, c: Color) -> void:
		# A rock cliff with the cave mouth (the rect) dark inside it.
		# The mouth is an arch: straight sides under a round top, with a pen line round it.
		for edge in [[10.0, Color(0.09, 0.07, 0.07), 0.015], [0.0, c, 0.02]]:
			var e: Rect2 = r.grow(edge[0])
			var top: float = minf(e.size.y * 0.5, e.size.x * 0.5)
			var mouth: PackedVector3Array = PackedVector3Array([view.ground(e.end), view.ground(Vector2(e.position.x, e.end.y))])
			for i in 13:
				var a: float = PI * float(i) / 12.0
				mouth.append(view.ground(Vector2(e.get_center().x - cos(a) * e.size.x * 0.5, e.position.y + top - sin(a) * top)))
			node.add_child(Kit3D.ground_poly(mouth, edge[1], edge[2], &"plain"))
		var back: Rect2 = Rect2(r.position.x - 60.0, r.position.y - 30.0, r.size.x + 120.0, 40.0)
		node.add_child(MirrorShapes.prisms([MirrorShapes.rect_ground(view, back)], 2.2, Color(0.4, 0.34, 0.3), Color(0.5, 0.43, 0.36)))
		var arch: Node3D = Kit3D.boulder(1.0, Color(0.42, 0.36, 0.32))
		arch.scale = Vector3(view.ground(r.position).distance_to(view.ground(Vector2(r.end.x, r.position.y))) * 0.45, 1.6, 1.2)
		arch.position = view.ground(Vector2(r.position.x - 30.0, r.position.y + 10.0))
		node.add_child(arch)
		var arch2: Node3D = arch.duplicate()
		arch2.position = view.ground(Vector2(r.end.x + 30.0, r.position.y + 10.0))
		node.add_child(arch2)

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


## 4.3: the tunnels and the water shaft. Low walls built once from the wall array.
class MazeBoard extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var b: ActorMazeBoard = src as ActorMazeBoard
		var n: Node3D = Node3D.new()
		var o: Vector2 = view.plane_pos(b)
		var walls: Array = []
		var floor_a: Array = []
		var floor_b: Array = []
		for y in b.rows:
			for x in b.cols:
				var r: Rect2 = Rect2(o + Vector2(float(x), float(y)) * b.tile, Vector2(b.tile, b.tile))
				if b.walls[y * b.cols + x] != 0:
					walls.append(MirrorShapes.rect_ground(view, r))
				elif (x + y) % 2 == 0:
					floor_a.append(r)
				else:
					floor_b.append(r)
		n.add_child(MirrorShapes.prisms(walls, 0.55, Color(0.33, 0.29, 0.3), Color(0.46, 0.41, 0.4)))
		n.add_child(MirrorShapes.tiles(view, floor_a, Color(0.6, 0.52, 0.4)))
		n.add_child(MirrorShapes.tiles(view, floor_b, Color(0.65, 0.56, 0.43)))
		if b.goal_cell.x >= 0:
			var c: Vector2 = o + (Vector2(b.goal_cell) + Vector2(0.5, 0.5)) * b.tile
			var shaft: MeshInstance3D = Kit3D.ground_poly(MirrorShapes.rect_ground(view, Rect2(c - Vector2.ONE * b.tile * 0.45, Vector2.ONE * b.tile * 0.9)), Color(0.05, 0.12, 0.2), 0.02)
			n.add_child(shaft)
			var water: Node3D = Node3D.new()
			water.position = view.ground(c) + Vector3(0, 0.03, 0)
			n.add_child(water)
			Kit3D.ground_ring(water, b.tile * 0.4 * view.m_per_px(c), Color(0.35, 0.65, 0.95))
			for i in 3:
				Kit3D.part(water, Kit3D.box_mesh(), Color(0.6, 0.45, 0.25), Vector3(0, 0.25 + 0.25 * float(i), -0.2), Vector3(0.5, 0.05, 0.08))
			Kit3D.part(water, Kit3D.box_mesh(), Color(0.5, 0.36, 0.2), Vector3(-0.25, 0.4, -0.2), Vector3(0.05, 0.85, 0.05))
			Kit3D.part(water, Kit3D.box_mesh(), Color(0.5, 0.36, 0.2), Vector3(0.25, 0.4, -0.2), Vector3(0.05, 0.85, 0.05))
		return n

	func sync(_delta: float) -> void:
		node.visible = src.is_visible_in_tree()


## A falling rock (4.3): seen dropping from the guard's height onto its marked tile.
class FallingRock extends Mirror3D:
	var _start: Vector2 = Vector2.INF

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Kit3D.boulder(0.5 * k(), Color(0.46, 0.44, 0.43))
		Kit3D.blob_shadow(n, 0.3)
		return n

	func sync(delta: float) -> void:
		super(delta)
		if not src.is_visible_in_tree():
			_start = Vector2.INF
			return
		var p: Vector2 = view.plane_pos(src)
		if _start.x == INF:
			_start = p
		var fall: float = float(view.stage.get("_fall_px")) if view.stage.get("_fall_px") != null else 260.0
		var land: Vector2 = _start + Vector2(0, fall)
		var above: float = maxf(land.y - p.y, 0.0)
		node.position = view.ground(Vector2(p.x, land.y)) + Vector3(0, above * view.m_per_px(land), 0)
		node.rotation = Vector3(view.clock * 3.0, 0, view.clock * 2.0)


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
		_door = Kit3D.part(n, Kit3D.box_mesh(), Color(1.0, 0.88, 0.45), Vector3(0, 55.0 * m, 100.0 * m + 0.03), Vector3(70.0 * m, 110.0 * m, 0.04))
		_door.material_override = Kit3D.mat(Color(1.0, 0.88, 0.45))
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
