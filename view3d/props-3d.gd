class_name Props3D
extends RefCounted
## Things people hold and use in the story scenes, and the poses that go with them. Drawn in ink like
## everything in Kit3D (sizes in metres, root on the ground or at the grip).

const CLOTH: Color = Color(0.86, 0.82, 0.72)
const BREAD: Color = Color(0.85, 0.62, 0.32)
const GOLD: Color = Color(0.92, 0.74, 0.28)
## Where a hanging arm's hand is, in body heights below the shoulder.
const HAND: Vector3 = Vector3(0, -0.32, 0.035)


# ---------------------------------------------------------------- props

## A sword held at the origin, its blade along +y. `wrapped`: rolled in a cloth.
static func sword(length: float, wrapped: bool = false) -> Node3D:
	return Kit3D.model("sword|%.2f|%s" % [length, wrapped], func(p: Ink3D.Pen) -> void:
		var u: float = length
		if wrapped:
			p.loft(CLOTH, [[Vector3(0, -0.17 * u, 0), 0.03 * u, 0.03 * u, 0.1], [Vector3(0, 0.0, 0), 0.065 * u, 0.05 * u, 0.1], [Vector3(0, 0.45 * u, 0), 0.06 * u, 0.045 * u, 0.1], [Vector3(0, 0.98 * u, 0), 0.03 * u, 0.03 * u, 0.1]], 12, 5)
			for y in [0.12, 0.42, 0.72]:
				p.hoop(Kit3D.LEATHER, Vector3(0, y * u, 0), Vector2(0.066, 0.052) * u, 0.012 * u)
			return
		p.rod(Kit3D.LEATHER, Vector3(0, -0.05 * u, 0), 0.2 * u, 0.02 * u, 0.02 * u)
		p.ball(Kit3D.BRONZE, Vector3(0, -0.16 * u, 0), Vector3.ONE * 0.06 * u, 8)
		p.box(Kit3D.BRONZE, Vector3(0, 0.06 * u, 0), Vector3(0.24, 0.04, 0.05) * u)
		p.loft(Kit3D.STEEL, [[Vector3(0, 0.08 * u, 0), 0.042 * u, 0.014 * u], [Vector3(0, 0.72 * u, 0), 0.045 * u, 0.012 * u], [Vector3(0, u, 0), 0.001, 0.001]], 6))


## A round loaf.
static func loaf(size: float) -> Node3D:
	return Kit3D.model("loaf|%.2f" % size, func(p: Ink3D.Pen) -> void:
		p.ball(BREAD, Vector3(0, size * 0.2, 0), Vector3(size, size * 0.46, size * 0.8), 12)
		for x in [-0.2, 0.0, 0.2]:
			p.box(BREAD.lightened(0.25), Vector3(x * size, size * 0.42, 0), Vector3(size * 0.05, size * 0.03, size * 0.4), Vector3(0, 0.4, 0), false))


## An open basket heaped with `food` (&"bread", &"raisins" or &"figs").
static func basket(size: float, food: StringName = &"bread") -> Node3D:
	return Kit3D.model("basket|%.2f|%s" % [size, food], func(p: Ink3D.Pen) -> void:
		var straw: Color = Color(0.7, 0.52, 0.26)
		p.loft(straw, [[Vector3(0, 0, 0), size * 0.34, size * 0.34], [Vector3(0, size * 0.2, 0), size * 0.44, size * 0.44, 0.0, 0.0, 0.9], [Vector3(0, size * 0.42, 0), size * 0.5, size * 0.5]], 14)
		p.hoop(straw.darkened(0.25), Vector3(0, size * 0.42, 0), Vector2(size, size) * 0.5, size * 0.045)
		var c: Color = {&"bread": BREAD, &"raisins": Color(0.4, 0.2, 0.3), &"figs": Color(0.5, 0.33, 0.24)}.get(food, BREAD)
		for i in 7:
			var a: float = TAU * float(i) / 6.0
			var r: float = 0.0 if i == 6 else size * 0.27
			var s: Vector3 = Vector3(0.36, 0.2, 0.28) if food == &"bread" else Vector3(0.24, 0.2, 0.24)
			p.ball(c.lightened(0.06 * float(i % 3)), Vector3(cos(a) * r, size * (0.44 if i < 6 else 0.55), sin(a) * r), s * size, 8, true, 0.0, false, Vector3(0, a, 0)))


## A tambourine, flat face along +z, held at its lower rim.
static func tambourine(size: float) -> Node3D:
	return Kit3D.model("tambourine|%.2f" % size, func(p: Ink3D.Pen) -> void:
		var c: Vector3 = Vector3(0, size * 0.5, 0)
		p.rod(Color(0.95, 0.9, 0.78), c, size * 0.16, size * 0.46, size * 0.46, Vector3(PI * 0.5, 0, 0), 16)
		p.hoop(Color(0.72, 0.3, 0.18), c, Vector2(size, size) * 0.48, size * 0.07, Vector3(PI * 0.5, 0, 0))
		for i in 6:
			var a: float = TAU * float(i) / 6.0
			p.ball(GOLD, c + Vector3(cos(a), sin(a), 0) * size * 0.5, Vector3(0.16, 0.16, 0.2) * size, 6))


## A bow standing along y at its grip, bent toward +z, with its string pulled back by `pull` (0..1).
## `arrow`: an arrow is on the string.
static func bow(size: float, pull: float, arrow: bool) -> Node3D:
	var k: float = snappedf(pull, 0.25)
	return Kit3D.model("bow|%.2f|%.2f|%s" % [size, k, arrow], func(p: Ink3D.Pen) -> void:
		var last: Vector3 = Vector3.ZERO
		for i in 9:
			var a: float = lerpf(-1.0, 1.0, float(i) / 8.0)
			var q: Vector3 = Vector3(0, a * size * (0.5 - 0.05 * k), -absf(a) * absf(a) * size * (0.16 + 0.1 * k))
			if i > 0:
				Kit3D._strut(p, Kit3D.WOOD, last, q, size * 0.02)
			last = q
		var tip: Vector3 = Vector3(0, size * (0.5 - 0.05 * k), -size * (0.16 + 0.1 * k))
		var nock: Vector3 = Vector3(0, 0, -size * (0.16 + 0.42 * k))
		for s in [1.0, -1.0]:
			Kit3D._strut(p, Color(0.95, 0.92, 0.82), Vector3(0, tip.y * s, tip.z), nock, size * 0.007, false)
		if arrow:
			Kit3D._strut(p, Kit3D.WOOD, nock, nock + Vector3(0, 0, size * 0.66), size * 0.011)
			p.loft(Kit3D.STEEL, [[Vector3.ZERO, size * 0.03, size * 0.012], [Vector3(0, size * 0.08, 0), 0.001, 0.001]], 6, 0, false, false, true, Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), nock + Vector3(0, 0, size * 0.66))))


## A high-backed royal chair facing +z. The seat is at `size` * 0.42.
static func throne(size: float) -> Node3D:
	return Kit3D.model("throne|%.2f" % size, func(p: Ink3D.Pen) -> void:
		var wood: Color = Color(0.45, 0.26, 0.16)
		p.box(wood.darkened(0.2), Vector3(0, 0.04, 0.05) * size, Vector3(1.1, 0.08, 1.1) * size)
		p.box(wood, Vector3(0, 0.23, 0) * size, Vector3(0.78, 0.38, 0.7) * size)
		p.box(Color(0.55, 0.16, 0.2), Vector3(0, 0.44, 0.03) * size, Vector3(0.6, 0.06, 0.6) * size)
		p.box(wood, Vector3(0, 0.9, -0.32) * size, Vector3(0.8, 1.2, 0.1) * size)
		p.box(Color(0.55, 0.16, 0.2), Vector3(0, 0.88, -0.26) * size, Vector3(0.56, 0.85, 0.03) * size)
		for x in [-0.38, 0.38]:
			p.box(wood, Vector3(x, 0.6, 0.02) * size, Vector3(0.09, 0.07, 0.68) * size)
			p.ball(GOLD, Vector3(x, 0.65, 0.34) * size, Vector3.ONE * 0.13 * size, 8)
			p.ball(GOLD, Vector3(x, 1.54, -0.32) * size, Vector3.ONE * 0.13 * size, 8))


## A round stone column.
static func column(h: float, c: Color) -> Node3D:
	return Kit3D.model("column|%.2f" % h, func(p: Ink3D.Pen) -> void:
		p.box("deep", Vector3(0, 0.08, 0), Vector3(0.8, 0.16, 0.8))
		p.rod("c", Vector3(0, h * 0.5, 0), h, 0.27, 0.24, Vector3.ZERO, 14)
		p.box("deep", Vector3(0, h, 0), Vector3(0.75, 0.2, 0.75)), {"c": c, "deep": c.darkened(0.15)})


## A table, its top `h` high.
static func table(w: float, h: float, d: float, cloth: Color) -> Node3D:
	return Kit3D.model("table|%.2f|%.2f|%.2f" % [w, h, d], func(p: Ink3D.Pen) -> void:
		p.box("c", Vector3(0, h * 0.62, 0), Vector3(w, h * 0.7, d))
		p.box("top", Vector3(0, h, 0), Vector3(w * 1.05, h * 0.09, d * 1.08))
		for x in [-0.46, 0.46]:
			for z in [-0.42, 0.42]:
				p.box(Kit3D.WOOD, Vector3(x * w, h * 0.15, z * d), Vector3(0.09, h * 0.32, 0.09)), {"c": cloth, "top": Color(0.62, 0.42, 0.22)})


## A camp fire: stones, crossed logs, a flame that `flicker` moves (named Flame) and a lamp.
static func campfire(size: float) -> Node3D:
	var n: Node3D = Kit3D.model("campfire|%.2f" % size, func(p: Ink3D.Pen) -> void:
		for i in 7:
			var a: float = TAU * float(i) / 7.0
			p.ball(Kit3D.STONE_GREY.darkened(0.2), Vector3(cos(a), 0.1, sin(a)) * size * 0.4, Vector3(0.24, 0.2, 0.2) * size, 7)
		for i in 3:
			p.rod(Kit3D.WOOD.darkened(0.3), Vector3(0, 0.14, 0) * size, 0.7 * size, 0.05 * size, 0.05 * size, Vector3(PI * 0.42, float(i) * 1.05, 0)))
	var f: Node3D = Node3D.new()
	f.name = "Flame"
	n.add_child(f)
	for q in [[0.34, 0.5, Color(1.0, 0.45, 0.12)], [0.22, 0.38, Color(1.0, 0.8, 0.3)]]:
		var m: MeshInstance3D = MeshInstance3D.new()
		m.mesh = Kit3D.cone_mesh()
		m.material_override = Kit3D.mat(q[2])
		m.scale = Vector3(q[0], q[1], q[0]) * size
		m.position = Vector3(0, 0.14 + float(q[1]) * 0.5, 0.02 if f.get_child_count() == 0 else 0.09) * size
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(m)
	return n


static func flicker(fire: Node3D, clock: float) -> void:
	(fire.get_node("Flame") as Node3D).scale = Vector3(1.0 + 0.1 * sin(clock * 11.0), 1.0 + 0.18 * sin(clock * 8.0 + 1.0), 1.0)


# ---------------------------------------------------------------- poses

static func arm(p: Node3D, side: String) -> Node3D:
	return p.get_node("Body/Arm" + side) as Node3D


## Turns the arms: `r` and `l` are (forward, out) in radians. (0, 0.12) hangs down, (PI/2, 0) points ahead,
## (PI, 0) straight up.
static func arms(p: Node3D, r: Vector2, l: Vector2) -> void:
	arm(p, "R").rotation = Vector3(-r.x, 0, r.y)
	arm(p, "L").rotation = Vector3(-l.x, 0, -l.y)


## Puts `item` in a hand (it turns with the arm). `h` is the person's height.
static func hold(p: Node3D, side: String, item: Node3D, h: float, rot: Vector3 = Vector3.ZERO, off: Vector3 = Vector3.ZERO) -> Node3D:
	item.position = (HAND + off) * h
	item.rotation = rot
	arm(p, side).add_child(item)
	return item


## Seats a person on something `seat` high: the hips come down and short-tunic legs bend forward.
static func sit(p: Node3D, seat: float, h: float) -> void:
	var body: Node3D = p.get_node("Body") as Node3D
	body.position.y = seat - Kit3D.HIP.y * h + 0.05 * h
	for leg in ["LegL", "LegR"]:
		var l: Node3D = body.get_node_or_null(leg) as Node3D
		if l != null:
			l.rotation.x = -1.15


## Down on the knees, head bowed by `bow` radians.
static func kneel(p: Node3D, h: float, bow: float) -> void:
	var body: Node3D = p.get_node("Body") as Node3D
	body.position.y = -0.22 * h
	body.rotation.x = bow * 0.5
	(body.get_node("Head") as Node3D).rotation.x = bow
	for leg in ["LegL", "LegR"]:
		var l: Node3D = body.get_node_or_null(leg) as Node3D
		if l != null:
			l.rotation.x = 1.5 - bow * 0.5
			l.scale.y = 0.6 # the shins, back from the knees


## Swings the legs (and arms that hold nothing) like walking. `t` in steps, `reach` in radians.
static func walk(p: Node3D, t: float, reach: float = 0.5) -> void:
	var body: Node3D = p.get_node("Body") as Node3D
	body.position.y = absf(cos(t)) * 0.035
	var l: Node3D = body.get_node_or_null("LegL") as Node3D
	var r: Node3D = body.get_node_or_null("LegR") as Node3D
	if l != null and r != null:
		l.rotation.x = sin(t) * reach
		r.rotation.x = -sin(t) * reach


## A beast walks on (LegA* and LegB* swing in turn).
static func trot(beast: Node3D, t: float, reach: float = 0.35) -> void:
	for l in beast.get_node("Body").get_children():
		if l.name.begins_with("Leg"):
			(l as Node3D).rotation.x = sin(t) * reach * (1.0 if l.name.begins_with("LegA") else -1.0)
