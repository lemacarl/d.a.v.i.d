class_name MirrorScenes
extends RefCounted
## 3D sets for the drawn scenes: the 1.1 dawn hills, Jesse's house (1.5), the 4.8 night hills, Saul's
## harp room (1.6, 3.2) and the ark parade (4.5). Each set is built once around the camera of its stage
## and animated from the public fields its 2D scene node keeps. People and sheep that the scene owns as
## child nodes get their own mirrors; the rest (sun, lamps, Saul, the parade) is built here.
## The harp room and the parade keep drawing their play markers in 2D (note highway, hit zone, D-pad,
## the sun bar): only their scenery moves to 3D.


## A scene node: the set sits at the world origin and is never moved with the node.
## The 2D node stays on its canvas layer (its own _draw skips the scenery while View3D.active), so
## its unmirrored 2D children (the anointing oil and glow, rescue sparkles) keep drawing.
class SceneSet extends Mirror3D:
	## The set brings its own sky: the stage's base sky is hidden while the set shows.
	var own_sky: bool = false

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false
		hide_2d = false

	func sync(delta: float) -> void:
		if node == null:
			return
		node.visible = src.is_visible_in_tree()
		if own_sky:
			var base: Node3D = view.scenery.get_node_or_null("Sky") as Node3D
			if base != null:
				base.visible = not node.visible
		update(delta)


class Hills extends SceneSet:
	var _sun: MeshInstance3D = null
	var _halo: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		own_sky = true

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		Sets3D.sky(view, n, Color(0.45, 0.62, 0.85), Color(1.0, 0.82, 0.55))
		Sets3D.far_hills(view, n, Color(0.55, 0.68, 0.55), Color(0.4, 0.6, 0.38))
		Sets3D.ground_plane(n, Color(0.36, 0.6, 0.27))
		# The rock the boy sits on, a little behind his knees.
		var rock: Node3D = Kit3D.boulder(0.6, Color(0.56, 0.54, 0.5))
		rock.position = view.ground(Vector2(400, 756))
		n.add_child(rock)
		Sets3D.scatter_grass(view, n, Rect2(80, 700, 1760, 360), 40, Color(0.25, 0.48, 0.2))
		for x in [140.0, 1780.0, 1900.0]:
			var t: Node3D = Kit3D.tree(4.0, Color(0.24, 0.5, 0.24))
			t.position = view.ground(Vector2(x, 650))
			n.add_child(t)
		# Sun and halo sit in front of the far hills (they are ~110 m out), as the 2D disc does.
		_sun = Kit3D.orb(2.3, Color(1.0, 0.93, 0.62))
		n.add_child(_sun)
		_halo = Kit3D.orb(4.6, Color(1.0, 0.85, 0.5, 0.25))
		_halo.material_override = Kit3D.glow_mat(Color(1.0, 0.8, 0.45, 0.35))
		n.add_child(_halo)
		# The 2D sun (Polygon2D children) is shown by the 3D sun; the rest of the 2D children draw.
		for c in src.get_children():
			if c is Polygon2D:
				(c as Polygon2D).visibility_layer = 0
		return n

	func update(_d: float) -> void:
		var sun2d: Node2D = null
		for c in src.get_children():
			if c is Polygon2D:
				sun2d = c
		if sun2d != null:
			var p: Vector3 = view.on_ray(view.plane_pos(sun2d), 70.0)
			_sun.position = p
			_halo.position = p


class NightHills extends SceneSet:
	var _star: MeshInstance3D = null
	var _sheep: Array[Node3D] = []

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		own_sky = true

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		Sets3D.sky(view, n, Color(0.03, 0.04, 0.14), Color(0.16, 0.18, 0.4))
		Sets3D.far_hills(view, n, Color(0.08, 0.12, 0.2), Color(0.06, 0.1, 0.16))
		# Low hills, so the star stands over Bethlehem and clear of the verse above it.
		for h in ["HillBack", "HillFront"]:
			(n.get_node(h) as Node3D).scale.y *= 0.3
		Sets3D.ground_plane(n, Color(0.07, 0.13, 0.12))
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 11
		for i in 60:
			var o: MeshInstance3D = Kit3D.orb(0.35 + rng.randf() * 0.3, Color(1.0, 1.0, 0.9))
			o.position = view.on_ray(Vector2(rng.randf_range(0, 1920), rng.randf_range(0, 520)), 150.0)
			n.add_child(o)
		_star = Kit3D.orb(2.2, Color(1.0, 0.97, 0.8))
		# Nearer than 140 m: at that depth something in the set covered it. Scale below keeps its size.
		_star.position = view.on_ray(ActorArkNightHills.STAR_POS, 110.0)
		n.add_child(_star)
		var halo: MeshInstance3D = Kit3D.orb(9.0, Color(1.0, 0.92, 0.55))
		halo.material_override = Kit3D.glow_mat(Color(1.0, 0.92, 0.55, 0.1))
		_star.add_child(halo)
		halo.scale = Vector3.ONE * 2.6
		# Long thin rays: a bright one down toward Bethlehem, short ones across.
		for q in [[Vector3(0.16, 4.6, 0.1), 0.0], [Vector3(0.14, 3.0, 0.1), PI * 0.5], [Vector3(0.1, 1.9, 0.1), PI * 0.25], [Vector3(0.1, 1.9, 0.1), -PI * 0.25]]:
			var ray: MeshInstance3D = Kit3D.orb(1.0, Color(1.0, 0.96, 0.78))
			ray.scale = q[0]
			ray.rotation.z = q[1]
			_star.add_child(ray)
		for p in ActorArkNightHills.SHEEP_SPOTS:
			var s: Node3D = Kit3D.sheep()
			s.scale = Vector3.ONE * 1.1
			s.position = view.ground(p)
			s.rotation.y = 1.2 + p.x * 0.01
			# Resting: lying down.
			s.get_node("Body").position.y = -0.12
			n.add_child(s)
			_sheep.append(s)
		var light: OmniLight3D = Sets3D.lamp()
		light.light_color = Color(1.0, 0.92, 0.7)
		light.light_energy = 1.2
		light.omni_range = 30.0
		light.position = view.ground(Vector2(960, 860)) + Vector3(0, 8, 0)
		n.add_child(light)
		return n

	func update(_d: float) -> void:
		_star.scale = Vector3.ONE * 4.7 * (1.0 + 0.06 * sin(view.clock * 2.0))
		for i in _sheep.size():
			_sheep[i].scale = Vector3.ONE * 1.1 * Vector3(1.0, 1.0 + 0.03 * sin(view.clock * 1.4 + float(i)), 1.0)


class House extends SceneSet:
	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var wall_z: float = view.ground(Vector2(960, 732)).z
		Sets3D.ground_plane(n, Color(0.55, 0.38, 0.24))
		# Back wall with beams, two windows and the bright doorway on the right.
		var wall: Node3D = Sets3D.wall(view, n, wall_z, Color(0.8, 0.62, 0.42))
		for x in [18.0, 658.0, 1298.0]:
			Sets3D.on_wall(view, wall, wall_z, Rect2(x, 0, 36, 730), Color(0.5, 0.34, 0.2), 0.12)
		Sets3D.on_wall(view, wall, wall_z, Rect2(0, 0, 1920, 80), Color(0.42, 0.28, 0.17), 0.2)
		for x in [760.0, 1060.0]:
			Sets3D.on_wall(view, wall, wall_z, Rect2(x - 8, 142, 156, 176), Color(0.42, 0.28, 0.17), 0.05)
			Sets3D.on_wall(view, wall, wall_z, Rect2(x, 150, 140, 160), Color(0.72, 0.87, 0.95), 0.07, true)
		Sets3D.on_wall(view, wall, wall_z, Rect2(1580, 300, 230, 430), Color(0.36, 0.23, 0.13), 0.05)
		Sets3D.on_wall(view, wall, wall_z, Rect2(1600, 320, 190, 410), Color(1.0, 0.93, 0.72), 0.07, true)
		# Rug, table with bowls, floor boards.
		n.add_child(Kit3D.ground_poly(PackedVector3Array([view.ground(Vector2(470, 760)), view.ground(Vector2(1560, 760)), view.ground(Vector2(1660, 840)), view.ground(Vector2(380, 840))]), Color(0.62, 0.25, 0.22), 0.01))
		n.add_child(Kit3D.ground_poly(PackedVector3Array([view.ground(Vector2(510, 770)), view.ground(Vector2(1520, 770)), view.ground(Vector2(1600, 830)), view.ground(Vector2(430, 830))]), Color(0.78, 0.55, 0.3), 0.012))
		var tp: Vector3 = view.ground(Vector2(150, 750))
		var table: Node3D = Node3D.new()
		table.position = tp
		n.add_child(table)
		Kit3D.part(table, Kit3D.box_mesh(), Color(0.45, 0.3, 0.17), Vector3(0, 0.75, 0), Vector3(2.2, 0.12, 0.9))
		for x in [-0.9, 0.9]:
			Kit3D.part(table, Kit3D.box_mesh(), Color(0.4, 0.26, 0.15), Vector3(x, 0.37, 0), Vector3(0.12, 0.75, 0.12))
		var bowl: Node3D = Kit3D.jar(0.35, Color(0.7, 0.4, 0.25))
		bowl.position = Vector3(-0.4, 0.8, 0)
		table.add_child(bowl)
		var bowl2: Node3D = Kit3D.jar(0.3, Color(0.85, 0.7, 0.4))
		bowl2.position = Vector3(0.45, 0.8, 0)
		table.add_child(bowl2)
		var lamp: OmniLight3D = Sets3D.lamp()
		lamp.light_color = Color(1.0, 0.85, 0.6)
		lamp.light_energy = 1.0
		lamp.omni_range = 14.0
		lamp.position = view.ground(Vector2(960, 800)) + Vector3(0, 3.0, 0)
		n.add_child(lamp)
		return n


class HarpRoom extends SceneSet:
	var _flames: Array[MeshInstance3D] = []
	var _glows: Array[OmniLight3D] = []
	var _saul_head: Node3D = null
	var _saul: Node3D = null
	var _spear: Node3D = null
	var _px: float = 0.01
	var _david: Node3D = null
	var _harp: Node3D = null
	var _hand: Vector3 = Vector3.ZERO

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var wall_z: float = view.ground(Vector2(960, 600)).z
		Sets3D.ground_plane(n, Color(0.34, 0.21, 0.13), &"plain")
		var wall: Node3D = Sets3D.wall(view, n, wall_z, Color(0.42, 0.3, 0.24))
		for x in [70.0, 1790.0]:
			var col: Vector3 = view.ground(Vector2(x + 30.0, 790))
			Kit3D.part(n, Kit3D.cyl_mesh(), Color(0.55, 0.42, 0.3), col + Vector3(0, 3.0, 0), Vector3(0.7, 6.0, 0.7))
		# Purple hangings behind the throne.
		Sets3D.on_wall(view, wall, wall_z, Rect2(1560, 120, 300, 620), Color(0.35, 0.15, 0.4), 0.05)
		for i in ActorHarpRoom.LAMPS:
			var x: float = 330.0 + float(i) * 250.0
			var base: Vector3 = Sets3D.wall_point(view, Vector2(x, 300.0), wall_z) + Vector3(0, 0, 0.3)
			Kit3D.part(n, Kit3D.cyl_mesh(), Color(0.3, 0.25, 0.22), base + Vector3(0, 0.35, 0), Vector3(0.12, 0.7, 0.12))
			Kit3D.part(n, Kit3D.cyl_mesh(), Color(0.55, 0.45, 0.25), base + Vector3(0, 0.72, 0), Vector3(0.4, 0.1, 0.4))
			var flame: MeshInstance3D = Kit3D.orb(0.16, Color(1.0, 0.85, 0.4))
			flame.position = base + Vector3(0, 0.9, 0)
			n.add_child(flame)
			_flames.append(flame)
			var l: OmniLight3D = Sets3D.lamp()
			l.light_color = Color(1.0, 0.72, 0.35)
			l.omni_range = 5.0
			l.position = base + Vector3(0, 1.0, 0.6)
			n.add_child(l)
			_glows.append(l)
		# Saul on his throne.
		var tp: Vector3 = view.ground(Vector2(1700, 745))
		var m: float = view.m_per_px(Vector2(1700, 745))
		var throne: Node3D = Node3D.new()
		throne.position = tp
		n.add_child(throne)
		Kit3D.part(throne, Kit3D.box_mesh(), Color(0.5, 0.3, 0.2), Vector3(0, 330.0 * m * 0.5, -0.3), Vector3(220.0 * m, 330.0 * m, 0.3))
		Kit3D.part(throne, Kit3D.box_mesh(), Color(0.5, 0.3, 0.2), Vector3(0, 0.3, 0), Vector3(200.0 * m, 0.6, 0.8))
		_saul = Kit3D.person({"height": 300.0 * m, "robe": Color(0.62, 0.3, 0.7), "hat": &"crown", "beard": Color(0.35, 0.25, 0.18), "sash": Color(1.0, 0.82, 0.25)})
		_saul.position = Vector3(0, 0.15, 0.1)
		throne.add_child(_saul)
		_saul_head = _saul.get_node("Body/Head")
		_px = m
		_spear = Kit3D.spear(330.0 * m)
		_spear.visible = false
		n.add_child(_spear)
		# David with the harp on the left.
		var dm: float = view.m_per_px(Vector2(250, 690))
		var look: Dictionary = {"robe": Color(0.25, 0.4, 0.75), "hair": Color(0.45, 0.22, 0.1)}
		if (src as ActorHarpRoom).grown:
			look = StorySets.WARRIOR
		_david = Kit3D.person(look.merged({"height": 230.0 * dm}))
		_david.position = view.ground(Vector2(250, 690))
		_david.rotation.y = 0.5
		n.add_child(_david)
		_harp = Kit3D.harp_model(120.0 * dm)
		_harp.position = Vector3(0.2, 0.25, 0.25) * 230.0 * dm
		_david.add_child(_harp)
		return n

	func update(_d: float) -> void:
		var r: ActorHarpRoom = src as ActorHarpRoom
		var b: float = r.shown
		view.env.ambient_light_energy = 0.55 + 0.6 * b
		for i in _flames.size():
			var power: float = clampf(b * float(ActorHarpRoom.LAMPS) - float(i), 0.0, 1.0)
			var lit: bool = b > float(i) / float(ActorHarpRoom.LAMPS) + 0.0001
			_flames[i].visible = lit
			var flick: float = 1.0 + 0.1 * sin(r.clock * 9.0 + float(i) * 1.7)
			_flames[i].scale = Vector3.ONE * 0.32 * flick
			_glows[i].light_energy = (0.5 + 1.5 * power) * flick if lit else 0.0
		# Saul's head lifts from his hands as the music brightens the room.
		_saul_head.rotation.x = lerpf(0.6, 0.0, b)
		Kit3D.arms_up(_saul, lerpf(0.55, 0.0, b))
		_david.visible = not r.dodging
		if r.dodging:
			_throw(r)
		_harp.rotation.z = -0.1 * r.pluck
		_david.get_node("Body").position.y = 0.05 * r.pluck

	## Saul on his feet, throwing like a man: he turns side on and steps back, the arm goes back over his
	## shoulder with the point toward David, then he steps in, the arm whips over and follows through.
	func _throw(r: ActorHarpRoom) -> void:
		var h: float = 300.0 * _px
		var body: Node3D = _saul.get_node("Body") as Node3D
		var back: float = smoothstep(0.08, 0.7, r.throwing)
		var whip: float = smoothstep(0.86, 1.0, r.throwing)
		var after: float = clampf(r.released / 0.3, 0.0, 1.0)
		var calm: float = smoothstep(0.55, 1.2, r.released)
		var step: float = 0.0
		var arm: Vector2 = Vector2(0.5, 0.25)
		var other: Vector2 = Vector2(0.15, 0.3)
		var lean: float = 0.0
		var turn: float = 0.0
		if r.throwing > 0.0:
			arm = Vector2(lerpf(lerpf(0.5, 3.7, back), 2.2, whip), lerpf(0.25, 0.4, back))
			other = Vector2(lerpf(0.15, 1.5, back) * (1.0 - 0.7 * whip), 0.25)
			lean = lerpf(-0.24 * back, 0.16, whip)
			turn = lerpf(-0.5 * back, 0.25, whip)
			step = lerpf(-0.22 * back, 0.18, whip)
		elif r.released < 1.2:
			arm = Vector2(lerpf(2.2, 0.35, after), lerpf(0.4, -0.35, after)).lerp(Vector2(0.1, 0.15), calm)
			other = Vector2(lerpf(0.45, -0.4, after), 0.35).lerp(Vector2(0.15, 0.3), calm)
			lean = lerpf(lerpf(0.16, 0.42, after), 0.0, calm)
			turn = lerpf(lerpf(0.25, 0.55, after), 0.0, calm)
			step = lerpf(0.18 + 0.2 * after, 0.0, calm)
		var feet_at: Vector2 = Vector2(1450.0, 770.0)
		var aim: Vector2 = r.flight_to if r.flight >= 0.0 else Vector2(960.0, 840.0)
		var yaw_to: float = view.yaw_for(feet_at, aim - feet_at)
		var ahead: Vector3 = Vector3(sin(yaw_to), 0, cos(yaw_to))
		var at: Vector3 = view.ground(feet_at) + ahead * step * h
		_saul.position = at - (_saul.get_parent() as Node3D).position
		_saul.rotation.y = yaw_to + turn
		body.rotation.x = lean
		_saul_head.rotation = Vector3(-lean * 0.7, -turn * 0.8, 0)
		Props3D.arms(_saul, arm, other)
		# The spear lies level over his hand, its point toward David.
		var grip: Vector3 = (Props3D.arm(_saul, "R").transform * (Props3D.HAND * h))
		var hand: Vector3 = at + Basis(Vector3.UP, _saul.rotation.y) * (body.transform * grip)
		var len: float = 330.0 * _px
		_spear.visible = r.armed or r.flight >= 0.0
		if r.armed:
			var over: float = back if r.throwing > 0.0 else 0.0
			var dir: Vector3 = (ahead + Vector3(0, lerpf(1.6, -0.12, over), 0)).normalized()
			_point_spear(hand + dir * len * lerpf(0.55, 0.45, over), dir)
			_hand = hand
			return
		if r.flight < 0.0:
			return
		var to: Vector3 = view.ground(r.flight_to)
		var chest: Vector3 = to + Vector3(0, 0.12, 0)
		var way: Vector3 = chest - _hand
		if r.flight <= 1.0:
			var lift: float = 0.35
			var p: Vector3 = _hand + way * r.flight + Vector3(0, 4.0 * lift * r.flight * (1.0 - r.flight), 0)
			_point_spear(p, (way + Vector3(0, 4.0 * lift * (1.0 - 2.0 * r.flight), 0)).normalized())
		else:
			# Stuck in the floor, still shaking.
			var shake: float = 0.08 * sin(r.clock * 45.0) * maxf(0.0, 1.0 - r.released)
			_point_spear(to + Vector3(0, -0.08, 0), (way.normalized() + Vector3(shake, -0.9, 0)).normalized())

	## Puts the spear's point at `tip`, flying along `dir` (the model points along -x from its tip).
	func _point_spear(tip: Vector3, dir: Vector3) -> void:
		var x: Vector3 = -dir
		var z: Vector3 = x.cross(Vector3.UP).normalized()
		_spear.transform = Transform3D(Basis(x, z.cross(x), z), tip)


class Parade extends SceneSet:
	var _david: Node3D = null
	var _ark: Node3D = null
	var _dancers: Array[Node3D] = []
	var _musicians: Array[Node3D] = []

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		var p: ActorParade = src as ActorParade
		var n: Node3D = Node3D.new()
		Sets3D.sky(view, n, Color(0.55, 0.72, 0.92), Color(0.95, 0.88, 0.7))
		Sets3D.far_hills(view, n, Color(0.66, 0.6, 0.45), Color(0.55, 0.52, 0.38))
		Sets3D.ground_plane(n, Color(0.62, 0.45, 0.28))
		# The city wall of Jerusalem in the distance.
		Sets3D.city(view, n, 640.0)
		# Bunting on a rope across the sky.
		for k in 12:
			var x: float = 100.0 + float(k) * 150.0
			var flag: MeshInstance3D = Kit3D.part(n, Kit3D.prism_mesh(), ActorArrowNote.COLORS[k % 4], view.on_ray(Vector2(x + 30.0, 150.0), 18.0), Vector3(0.9, 1.0, 0.05), Vector3(PI, 0, 0))
			flag.name = "Flag%d" % k
		# The ark on poles, carried by four priests.
		_ark = Node3D.new()
		_ark.position = view.ground(Vector2(960, 790))
		n.add_child(_ark)
		var am: float = view.m_per_px(Vector2(960, 790))
		for k in 4:
			var pr: Node3D = Kit3D.person({"height": 105.0 * am / 0.88, "robe": Color(0.92, 0.9, 0.85), "hat": &"cap"})
			pr.position = Vector3((-130.0 + 86.6 * float(k)) * am, 0, (0.3 if k % 2 == 0 else -0.3))
			Kit3D.arms_up(pr, 0.45)
			_ark.add_child(pr)
		var box: Node3D = Node3D.new()
		box.position = Vector3(0, 105.0 * am * 0.72, 0)
		_ark.add_child(box)
		Kit3D.part(box, Kit3D.box_mesh(), Color(0.95, 0.78, 0.25), Vector3(0, 35.0 * am, 0), Vector3(180.0, 70.0, 100.0) * am)
		Kit3D.part(box, Kit3D.box_mesh(), Color(1.0, 0.92, 0.55), Vector3(0, 72.0 * am, 0), Vector3(186.0, 8.0, 106.0) * am)
		for side in [-1.0, 1.0]:
			Kit3D.part(box, Kit3D.cyl_mesh(), Kit3D.WOOD, Vector3(0, 10.0 * am, side * 60.0 * am), Vector3(6.0 * am, 300.0 * am, 6.0 * am), Vector3(0, 0, PI * 0.5))
		for k in 2:
			Kit3D.part(box, Kit3D.prism_mesh(), Color(1.0, 0.9, 0.5), Vector3((-28.0 + 56.0 * float(k)) * am, 98.0 * am, 0), Vector3(44.0, 45.0, 30.0) * am)
		# Dancers and musicians (shown as they join).
		var fig: float = ActorParade.FIGURE_H
		for i in mini(p.max_dancers, ActorParade.FIGURE_HARD_CAP):
			var at: Vector2 = p.spot(i)
			var robe: Color = ActorArrowNote.COLORS[i % 4].darkened(0.25)
			var d: Node3D = Kit3D.person({"height": fig * (0.9 if i % 2 == 0 else 0.82) / 0.88 * view.m_per_px(at), "robe": robe, "hat": &"veil" if i % 3 == 0 else &"", "hat_color": robe.lightened(0.4)})
			d.position = view.ground(at)
			d.visible = false
			n.add_child(d)
			_dancers.append(d)
		for i in p.max_musicians:
			var at2: Vector2 = Vector2(150.0 + 1620.0 * float(i) / float(maxi(1, p.max_musicians - 1)), 760.0)
			var mu: Node3D = Kit3D.person({"height": fig * 0.7 / 0.88 * view.m_per_px(at2), "robe": Color(0.55, 0.4, 0.2), "harp": i % 2 == 1, "hat": &"wrap"})
			mu.position = view.ground(at2)
			mu.visible = false
			n.add_child(mu)
			_musicians.append(mu)
		var dm: float = view.m_per_px(Vector2(960, 930))
		_david = Kit3D.person({"height": fig * 1.25 / 0.88 * dm, "robe": Color(0.92, 0.92, 0.9), "sash": Color(0.25, 0.4, 0.75), "hair": Color(0.45, 0.22, 0.1), "beard": Color(0.45, 0.22, 0.1)})
		_david.position = view.ground(Vector2(960, 930))
		n.add_child(_david)
		return n

	func update(_d: float) -> void:
		var p: ActorParade = src as ActorParade
		var t: float = p.clock
		_ark.position.y = 0.04 * sin(t * 3.0)
		for i in _dancers.size():
			var d: Node3D = _dancers[i]
			d.visible = i < p.dancers
			if d.visible:
				d.get_node("Body").position.y = absf(sin(t * 6.0 + float(i) * 0.9)) * 0.15
				d.rotation.y = sin(t * 2.0 + float(i)) * 0.6
				Kit3D.arms_up(d, 0.7 + 0.3 * sin(t * 6.0 + float(i)))
		for i in _musicians.size():
			_musicians[i].visible = i < p.musicians
			_musicians[i].rotation.y = sin(t * 3.0 + float(i)) * 0.2
		var lift: float = 1.0 + p.dance
		_david.get_node("Body").position.y = absf(sin(t * 7.0)) * 0.22 * lift
		_david.rotation.y = sin(t * 3.5) * 0.5
		var pose: int = p.press_dir if p.press_glow > 0.0 else -1
		var body: Node3D = _david.get_node("Body")
		var l: Node3D = body.get_node("ArmL")
		var r: Node3D = body.get_node("ArmR")
		match pose:
			ActorArrowNote.Dir.DOWN:
				l.rotation.z = -0.5
				r.rotation.z = 0.5
			ActorArrowNote.Dir.LEFT:
				l.rotation.z = -1.6
				r.rotation.z = 2.6
			ActorArrowNote.Dir.RIGHT:
				l.rotation.z = -2.6
				r.rotation.z = 1.6
			_:
				Kit3D.arms_up(_david, 0.9)
