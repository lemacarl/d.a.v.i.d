class_name Kit3D
extends RefCounted
## The 3D view's people, animals and props, drawn in pen and wash (see Ink3D for how). Pure presentation:
## nothing here reads or changes game state. Sizes are in metres; a grown person is about 1.1 m tall so
## that characters read clearly on a TV at 3 m. People have natural proportions, a little over six heads
## tall, which keeps faces readable at that distance.

const SKIN: Color = Color(0.8, 0.6, 0.44)
const WOOL: Color = Color(0.95, 0.95, 0.91)
const DARK: Color = Color(0.16, 0.14, 0.14)
const WOOD: Color = Color(0.5, 0.33, 0.15)
const BRONZE: Color = Color(0.72, 0.52, 0.22)
const STONE_GREY: Color = Color(0.58, 0.57, 0.6)

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
static var _shadow_mat: StandardMaterial3D = null


## A matte material of one colour, cached by colour (and by flags).
static func mat(c: Color, unshaded: bool = false, emission: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s|%s|%s" % [c.to_html(true), unshaded, emission]
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 0.999:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = emission
	_mats[key] = m
	return m


## A glowing see-through material that is drawn over everything (for gold light and markers).
static func glow_mat(c: Color) -> StandardMaterial3D:
	var key: String = "glow|%s" % c.to_html(true)
	if _mats.has(key):
		return _mats[key]
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	_mats[key] = m
	return m


static func _mesh(key: String, maker: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = maker.call()
	return _meshes[key]


static func sphere_mesh() -> Mesh:
	return _mesh("sphere", func() -> Mesh:
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.5
		s.height = 1.0
		s.radial_segments = 12
		s.rings = 6
		return s)


static func hemi_mesh() -> Mesh:
	return _mesh("hemi", func() -> Mesh:
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.5
		s.height = 0.5
		s.is_hemisphere = true
		s.radial_segments = 12
		s.rings = 4
		return s)


static func box_mesh() -> Mesh:
	return _mesh("box", func() -> Mesh:
		var b: BoxMesh = BoxMesh.new()
		b.size = Vector3.ONE
		return b)


static func cyl_mesh() -> Mesh:
	return _mesh("cyl", func() -> Mesh:
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = 0.5
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = 10
		c.rings = 1
		return c)


## A cone narrowing to the top (robes, roofs, spear heads).
static func cone_mesh() -> Mesh:
	return _mesh("cone", func() -> Mesh:
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = 0.0
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = 10
		c.rings = 1
		return c)


## A robe: wide at the hem, narrow at the shoulders.
static func robe_mesh() -> Mesh:
	return _mesh("robe", func() -> Mesh:
		var c: CylinderMesh = CylinderMesh.new()
		c.top_radius = 0.28
		c.bottom_radius = 0.5
		c.height = 1.0
		c.radial_segments = 10
		c.rings = 1
		return c)


static func capsule_mesh() -> Mesh:
	return _mesh("capsule", func() -> Mesh:
		var c: CapsuleMesh = CapsuleMesh.new()
		c.radius = 0.25
		c.height = 1.0
		c.radial_segments = 8
		c.rings = 2
		return c)


static func torus_mesh() -> Mesh:
	return _mesh("torus", func() -> Mesh:
		var t: TorusMesh = TorusMesh.new()
		t.inner_radius = 0.4
		t.outer_radius = 0.5
		t.rings = 16
		t.ring_segments = 6
		return t)


static func prism_mesh() -> Mesh:
	return _mesh("prism", func() -> Mesh:
		var p: PrismMesh = PrismMesh.new()
		p.size = Vector3.ONE
		return p)


static func quad_mesh() -> Mesh:
	return _mesh("quad", func() -> Mesh:
		var q: PlaneMesh = PlaneMesh.new()
		q.size = Vector2.ONE
		return q)


## A solid part under `parent`: a primitive `mesh` of this kit drawn in ink at `size`, at `pos`, in
## colour `c`. A see-through colour gives a plain see-through part without an outline.
static func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: MeshInstance3D = null
	var kind: String = str(_meshes.find_key(mesh))
	if c.a < 0.999 or kind == "quad" or not _meshes.values().has(mesh):
		m = MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat(c)
		m.scale = size
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var s: Vector3 = size.snappedf(0.002)
		m = Ink3D.instance(Ink3D.mesh("part|%s|%s" % [kind, s], _draw_part.bind(kind, s), {"c": c}))
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


static func _draw_part(p: Ink3D.Pen, kind: String, s: Vector3) -> void:
	match kind:
		"sphere":
			p.ball("c", Vector3.ZERO, s, 12)
		"hemi":
			p.loft("c", [[Vector3.ZERO, s.x * 0.5, s.z * 0.5], [Vector3(0, s.y * 0.2, 0), s.x * 0.46, s.z * 0.46], [Vector3(0, s.y * 0.38, 0), s.x * 0.32, s.z * 0.32], [Vector3(0, s.y * 0.5, 0), 0.001, 0.001]], 12)
		"box":
			p.box("c", Vector3.ZERO, s)
		"prism":
			p.box("c", Vector3.ZERO, s, Vector3.ZERO, true, Vector2(0.02, 1.0))
		"cone":
			p.loft("c", [[Vector3(0, -s.y * 0.5, 0), s.x * 0.5, s.z * 0.5], [Vector3(0, s.y * 0.5, 0), 0.001, 0.001]], 10)
		"robe":
			p.loft("c", [[Vector3(0, -s.y * 0.5, 0), s.x * 0.5, s.z * 0.5, 0.06], [Vector3(0, s.y * 0.5, 0), s.x * 0.28, s.z * 0.28]], 20, 5)
		"capsule":
			p.loft("c", [[Vector3(0, -s.y * 0.5, 0), 0.001, 0.001], [Vector3(0, -s.y * 0.4, 0), s.x * 0.2, s.z * 0.2], [Vector3(0, s.y * 0.4, 0), s.x * 0.2, s.z * 0.2], [Vector3(0, s.y * 0.5, 0), 0.001, 0.001]], 8)
		"torus":
			p.hoop("c", Vector3.ZERO, Vector2(s.x, s.z) * 0.45, maxf(s.x * 0.05, 0.01))
		_:
			p.loft("c", [[Vector3(0, -s.y * 0.5, 0), s.x * 0.5, s.z * 0.5], [Vector3(0, s.y * 0.5, 0), s.x * 0.5, s.z * 0.5]], 12)


## One drawn model in a fresh node: `maker` draws it once per `key` (see Ink3D.mesh).
static func model(key: String, maker: Callable, paint: Dictionary = {}, shadow: bool = true) -> Node3D:
	var n: Node3D = Node3D.new()
	n.add_child(Ink3D.instance(Ink3D.mesh(key, maker, paint), shadow))
	return n


## A soft round shadow on the ground under a character (cheaper than real shadows on a TV box).
static func blob_shadow(parent: Node3D, radius: float) -> MeshInstance3D:
	if _shadow_mat == null:
		var g: Gradient = Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.45))
		g.set_color(1, Color(0, 0, 0, 0.0))
		var tex: GradientTexture2D = GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_shadow_mat = StandardMaterial3D.new()
		_shadow_mat.albedo_texture = tex
		_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_mat.render_priority = -1
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = quad_mesh()
	m.material_override = _shadow_mat
	m.position = Vector3(0, 0.02, 0)
	m.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## A flat glowing ring lying on the ground (selection, freed, talked, harp notes).
static func ground_ring(parent: Node3D, radius: float, c: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = torus_mesh()
	m.material_override = mat(c, true)
	m.scale = Vector3(radius * 2.0, 0.15, radius * 2.0)
	m.position = Vector3(0, 0.04, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


# ---------------------------------------------------------------- people

const EYE_WHITE: Color = Color(0.93, 0.9, 0.84)
const LEATHER: Color = Color(0.36, 0.23, 0.13)
const STEEL: Color = Color(0.72, 0.72, 0.74)
## Where the moving parts join the body, in body heights.
const HEAD_Y: float = 0.79
const SHOULDER: Vector3 = Vector3(0.118, 0.655, 0.0)
const HIP: Vector3 = Vector3(0.052, 0.42, 0.0)


## Options for `person` (all optional): height, robe, trim, skin, hair, beard (Color), hat (&"helmet",
## &"crown", &"wrap", &"veil", &"cap"), hat_color, staff, sling, harp, spear, shield, armor (Color),
## sash (Color), arms_up, short (a knee-length tunic with bare legs; the default for anyone armed),
## still (one mesh that cannot move its arms, for far crowds).
## Returns the root; named children: Body, Head, ArmL, ArmR (arm pivots at the shoulders), and LegL,
## LegR (at the hips) with a short tunic.
static func person(opts: Dictionary = {}) -> Node3D:
	var h: float = float(opts.get("height", 1.1))
	var robe: Color = opts.get("robe", Color(0.4, 0.5, 0.8))
	var trim: Color = opts.get("trim", robe.darkened(0.35))
	var skin: Color = opts.get("skin", SKIN)
	var hat: StringName = opts.get("hat", &"")
	var hat_color: Color = BRONZE
	match hat:
		&"crown":
			hat_color = Color(0.95, 0.8, 0.25)
		&"wrap":
			hat_color = Color(0.85, 0.8, 0.65)
		&"veil":
			hat_color = robe.lightened(0.25)
		&"cap":
			hat_color = Color(0.95, 0.95, 0.92)
	var paint: Dictionary = {
		"robe": robe, "trim": trim, "sash": opts.get("sash", trim), "skin": skin, "lips": skin.darkened(0.35),
		"hair": opts.get("hair", Color(0.2, 0.13, 0.09)), "beard": opts.get("beard", Color.BLACK),
		"hat": opts.get("hat_color", hat_color), "armor": opts.get("armor", Color.BLACK),
	}
	var beard: bool = opts.has("beard")
	var armor: bool = opts.has("armor")
	var spear_held: bool = opts.get("spear", false)
	var short: bool = opts.get("short", armor or spear_held or opts.get("sling", false))
	var in_r: StringName = &"spear" if spear_held else (&"staff" if opts.get("staff", false) else &"")
	var in_l: StringName = &"harp" if opts.get("harp", false) else (&"shield" if opts.get("shield", false) else &"")
	var sling: bool = opts.get("sling", false)
	var fine: bool = Ink3D.fine
	var body_key: String = "body|%s|%s|%s|%s" % [short, armor, sling, in_r]
	var head_key: String = "head|%s|%s|%s" % [hat, beard, fine]
	var arm_r_key: String = "arm|1|%s|%s" % [in_r, short]
	var arm_l_key: String = "arm|-1|%s|%s" % [in_l, short]
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	if opts.get("still", false):
		var all: Callable = func(p: Ink3D.Pen) -> void:
			_draw_body(p, short, armor, sling, in_r)
			p.at = Transform3D(Basis.IDENTITY, Vector3(0, HEAD_Y, 0))
			_draw_head(p, hat, beard, false)
			for side in [-1.0, 1.0]:
				p.at = Transform3D(Basis.from_euler(Vector3(0, 0, side * 0.1)), Vector3(SHOULDER.x * side, SHOULDER.y, 0))
				_draw_arm(p, side, in_l if side < 0.0 else in_r, short)
				if short:
					p.at = Transform3D(Basis.from_euler(Vector3(side * 0.12, 0, 0)), Vector3(HIP.x * side, HIP.y, 0))
					_draw_leg(p)
		_limb(body, "still|" + body_key + head_key + arm_r_key + arm_l_key, all, paint, h)
		return root
	_limb(body, body_key, _draw_body.bind(short, armor, sling, in_r), paint, h)
	var head: Node3D = _pivot(body, "Head", Vector3(0, HEAD_Y, 0) * h)
	_limb(head, head_key, _draw_head.bind(hat, beard, fine), paint, h, false)
	for side in [-1.0, 1.0]:
		var arm: Node3D = _pivot(body, "ArmL" if side < 0.0 else "ArmR", Vector3(SHOULDER.x * side, SHOULDER.y, 0) * h)
		_limb(arm, arm_l_key if side < 0.0 else arm_r_key, _draw_arm.bind(side, in_l if side < 0.0 else in_r, short), paint, h, false)
		arm.rotation.z = side * 0.12
		if short:
			var leg: Node3D = _pivot(body, "LegL" if side < 0.0 else "LegR", Vector3(HIP.x * side, HIP.y, 0) * h)
			_limb(leg, "leg", _draw_leg, paint, h, false)
	if opts.get("arms_up", false):
		arms_up(root, 1.0)
	return root


static func _pivot(parent: Node3D, label: String, pos: Vector3) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = label
	n.position = pos
	parent.add_child(n)
	return n


## Adds the drawn mesh `key` (made one body height tall, only with the paints it uses) scaled to `h`.
static func _limb(parent: Node3D, key: String, maker: Callable, paint: Dictionary, h: float, shadow: bool = true) -> MeshInstance3D:
	var m: MeshInstance3D = Ink3D.instance(Ink3D.mesh(key, maker, paint), shadow)
	m.scale = Vector3.ONE * h
	parent.add_child(m)
	return m


static func _draw_body(p: Ink3D.Pen, short: bool, armor: bool, strap: bool, in_r: StringName) -> void:
	_cast_person(p, short, in_r)
	if short:
		p.loft("robe", [
			[Vector3(0, 0.235, 0), 0.118, 0.1, 0.09], [Vector3(0, 0.32, 0), 0.11, 0.092, 0.07],
			[Vector3(0, 0.43, 0), 0.094, 0.074, 0.03], [Vector3(0, 0.52, 0), 0.102, 0.076, 0.012],
			[Vector3(0, 0.61, 0), 0.118, 0.078, 0.008], [Vector3(0, 0.665, -0.004), 0.108, 0.066],
			[Vector3(0, 0.7, -0.006), 0.055, 0.045]], 14, 7)
	else:
		# An ankle-length robe with a mantle open at the front, and sandalled feet.
		p.loft("robe", [
			[Vector3(0, 0.025, 0), 0.14, 0.12, 0.09], [Vector3(0, 0.14, 0), 0.127, 0.107, 0.08],
			[Vector3(0, 0.3, 0), 0.11, 0.09, 0.055], [Vector3(0, 0.43, 0), 0.096, 0.076, 0.025],
			[Vector3(0, 0.52, 0), 0.102, 0.076, 0.012], [Vector3(0, 0.61, 0), 0.117, 0.078, 0.008],
			[Vector3(0, 0.665, -0.004), 0.108, 0.066], [Vector3(0, 0.7, -0.006), 0.055, 0.045]], 14, 7)
		p.loft("trim", [
			[Vector3(0, 0.1, -0.02), 0.145, 0.12, 0.05, 1.15], [Vector3(0, 0.3, -0.016), 0.13, 0.105, 0.04, 1.0],
			[Vector3(0, 0.5, -0.01), 0.122, 0.09, 0.02, 0.8], [Vector3(0, 0.63, -0.006), 0.128, 0.086, 0.01, 0.62],
			[Vector3(0, 0.69, -0.008), 0.075, 0.058, 0.0, 0.7]], 12, 6)
		for x in [-0.045, 0.045]:
			p.ball("skin", Vector3(x, 0.018, 0.115), Vector3(0.05, 0.036, 0.09), 6)
	p.rod("skin", Vector3(0, 0.715, 0.002), 0.08, 0.036, 0.03, Vector3.ZERO, 8, false)
	if armor:
		# A coat of scales: drawn rows, with a skirt of straps under it.
		var rows: Array = []
		for i in 9:
			var y: float = 0.37 + 0.036 * float(i)
			var w: float = 0.104 + 0.024 * absf(float(i) - 2.0) / 6.0
			rows.append([Vector3(0, y, 0), w, w * 0.8, 0.0, 0.0, 0.95 if i % 2 == 1 else 0.0])
		rows.append([Vector3(0, 0.692, -0.004), 0.07, 0.055])
		p.loft("armor", rows, 14)
		p.loft("armor", [[Vector3(0, 0.27, 0), 0.128, 0.108, 0.05], [Vector3(0, 0.38, 0), 0.108, 0.088, 0.03]], 20, 10)
	p.loft("sash", [[Vector3(0, 0.43, 0), 0.108, 0.088], [Vector3(0, 0.45, 0), 0.11, 0.09], [Vector3(0, 0.468, 0), 0.107, 0.087]], 14)
	p.box("sash", Vector3(0.04, 0.385, 0.088), Vector3(0.028, 0.11, 0.012), Vector3(-0.12, 0, 0.08))
	if strap:
		# The shepherd's bag for his stones, on a strap across the chest.
		p.box(LEATHER, Vector3(0.0, 0.56, 0.076), Vector3(0.018, 0.25, 0.01), Vector3(-0.1, 0, 0.72))
		p.box(LEATHER, Vector3(-0.115, 0.4, 0.02), Vector3(0.05, 0.09, 0.085), Vector3(0, 0, 0.08))


## The shape that throws a person's shadow: cloth, legs, head, arms and what the right hand holds.
static func _cast_person(p: Ink3D.Pen, short: bool, in_r: StringName) -> void:
	var c: Ink3D.Pen = Ink3D.Pen.new()
	p.cast = c
	var hem: float = 0.235 if short else 0.02
	c.loft(DARK, [[Vector3(0, hem, 0), 0.13, 0.11], [Vector3(0, 0.45, 0), 0.1, 0.08], [Vector3(0, 0.66, 0), 0.13, 0.075], [Vector3(0, 0.71, 0), 0.04, 0.04]], 6)
	c.ball(DARK, Vector3(0, HEAD_Y, 0), Vector3(0.14, 0.2, 0.16), 6)
	for x in [-1.0, 1.0]:
		c.rod(DARK, Vector3(x * 0.14, 0.5, 0), 0.33, 0.03, 0.045, Vector3.ZERO, 4)
		if short:
			c.rod(DARK, Vector3(x * 0.052, 0.13, 0), 0.26, 0.025, 0.035, Vector3.ZERO, 4)
	if in_r != &"":
		c.rod(DARK, Vector3(SHOULDER.x, 0.6, 0.145), 1.2, 0.012, 0.012, Vector3.ZERO, 3)


static func _draw_leg(p: Ink3D.Pen) -> void:
	p.loft("skin", [
		[Vector3(0, -0.385, -0.004), 0.017, 0.02], [Vector3(0, -0.34, -0.006), 0.018, 0.021],
		[Vector3(0, -0.26, -0.01), 0.031, 0.034], [Vector3(0, -0.19, 0.002), 0.029, 0.031],
		[Vector3(0, -0.06, 0), 0.04, 0.042]], 6)
	p.loft(LEATHER, [[Vector3(0, -0.4, -0.032), 0.02, 0.016], [Vector3(0, -0.394, 0.02), 0.025, 0.02],
		[Vector3(0, -0.404, 0.072), 0.022, 0.012]], 6, 0, true)
	p.rod(LEATHER, Vector3(0, -0.33, -0.006), 0.012, 0.024, 0.024, Vector3.ZERO, 6, false)


## An arm hanging down the -y of its shoulder; a hand that holds something is bent forward.
static func _draw_arm(p: Ink3D.Pen, side: float, item: StringName, bare: bool) -> void:
	var elbow: Vector3 = Vector3(side * 0.012, -0.155, -0.008)
	var hand: Vector3 = Vector3(0, -0.215, 0.12) if item != &"" else Vector3(side * 0.004, -0.31, 0.03)
	var along: Vector3 = hand - elbow
	p.loft("robe", [
		[Vector3(0, 0.028, 0), 0.02, 0.022], [Vector3(0, 0.0, 0), 0.042, 0.043],
		[Vector3(side * 0.006, -0.08, -0.004), 0.041, 0.041, 0.03],
		[Vector3(side * 0.01, -0.13 if bare else -0.17, -0.006), 0.045 if bare else 0.056, 0.044 if bare else 0.055, 0.07]], 8, 4)
	var out: Basis = Basis(Quaternion(Vector3.DOWN, along.normalized()))
	if not bare:
		p.loft("robe", [[Vector3(0, 0.02, 0), 0.036, 0.036], [Vector3(0, -along.length() * 0.62, 0), 0.05, 0.05, 0.07]], 8, 4, false, false, true, Transform3D(out, elbow))
	p.loft("skin", [
		[Vector3(0, 0.012, 0), 0.026, 0.027], [Vector3(0, -along.length() * 0.35, 0), 0.026, 0.026],
		[Vector3(0, -along.length(), 0), 0.016, 0.017]], 8, 0, false, false, true, Transform3D(out, elbow))
	p.ball("skin", hand + along.normalized() * 0.022, Vector3(0.034, 0.05, 0.04), 6)
	match item:
		&"staff":
			p.rod(WOOD, Vector3(0, -0.1, 0.145), 1.06, 0.013, 0.012)
			var crook: Array = []
			for i in 8:
				var a: float = PI * 1.25 * float(i) / 7.0
				crook.append(Vector3(0, 0.425 + sin(a) * 0.055, 0.145 - 0.05 + cos(a) * 0.05))
			for i in 7:
				_strut(p, WOOD, crook[i], crook[i + 1], 0.012)
		&"spear":
			p.rod(WOOD, Vector3(0, 0.0, 0.145), 1.28, 0.012, 0.01)
			p.loft(STEEL, [[Vector3(0, 0.62, 0.145), 0.01, 0.01], [Vector3(0, 0.665, 0.145), 0.03, 0.009], [Vector3(0, 0.79, 0.145), 0.001, 0.001]], 6)
			p.rod(LEATHER, Vector3(0, 0.61, 0.145), 0.04, 0.016, 0.016)
		&"shield":
			var face: Transform3D = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, side * -0.35)), hand + Vector3(side * 0.03, 0.0, 0.03))
			p.loft(BRONZE, [[Vector3(0, -0.012, 0), 0.165, 0.165], [Vector3(0, 0.006, 0), 0.165, 0.165, 0.0, 0.0, 0.9], [Vector3(0, 0.02, 0), 0.125, 0.125], [Vector3(0, 0.026, 0), 0.115, 0.115, 0.0, 0.0, 0.9], [Vector3(0, 0.034, 0), 0.06, 0.06], [Vector3(0, 0.056, 0), 0.03, 0.03]], 18, 0, false, false, true, face)
		&"harp":
			p.at = p.at * Transform3D(Basis.from_euler(Vector3(0, -side * 0.5, 0)), hand + Vector3(-side * 0.02, -0.06, 0.03))
			_draw_harp(p, 0.36)


## A short stick from `a` to `b`.
static func _strut(p: Ink3D.Pen, c: Variant, a: Vector3, b: Vector3, r: float, outline: bool = true) -> void:
	var d: Vector3 = b - a
	var turn: Basis = Basis.IDENTITY
	var up: Vector3 = d.normalized()
	if up.dot(Vector3.UP) < -0.999:
		turn = Basis(Vector3.RIGHT, PI)
	else:
		turn = Basis(Quaternion(Vector3.UP, up))
	p.loft(c, [[Vector3(0, 0, 0), r, r], [Vector3(0, d.length(), 0), r, r]], 6, 0, false, false, outline, Transform3D(turn, a))


## A head about its own centre, facing +z.
static func _draw_head(p: Ink3D.Pen, hat: StringName, beard: bool, fine: bool = true) -> void:
	p.loft("skin", [
		[Vector3(0, -0.092, 0.03), 0.014, 0.014], [Vector3(0, -0.08, 0.026), 0.034, 0.034],
		[Vector3(0, -0.045, 0.012), 0.054, 0.06], [Vector3(0, -0.005, 0.004), 0.062, 0.074],
		[Vector3(0, 0.04, 0.0), 0.063, 0.076], [Vector3(0, 0.075, -0.002), 0.046, 0.056],
		[Vector3(0, 0.094, -0.004), 0.001, 0.001]], 14 if fine else 9)
	# Nose, eyes, brows, mouth and ears.
	p.loft("skin", [[Vector3(0, -0.026, 0.074), 0.015, 0.014], [Vector3(0, -0.018, 0.078), 0.013, 0.02], [Vector3(0, 0.02, 0.074), 0.007, 0.008]], 6)
	for x in [-0.026, 0.026]:
		if not fine:
			p.box(DARK, Vector3(x, 0.014, 0.07), Vector3(0.026, 0.016, 0.014), Vector3.ZERO, false)
			continue
		p.ball(EYE_WHITE, Vector3(x, 0.012, 0.066), Vector3(0.026, 0.016, 0.02), 6, false)
		p.ball(DARK, Vector3(x, 0.012, 0.0735), Vector3(0.013, 0.015, 0.01), 6, false)
		p.box(DARK, Vector3(x, 0.022, 0.071), Vector3(0.03, 0.005, 0.012), Vector3(0, x * 9.0, 0), false)
		p.box("hair", Vector3(x, 0.036, 0.071), Vector3(0.034, 0.008, 0.012), Vector3(0, x * 9.0, -x * 5.0), false)
	p.box("lips", Vector3(0, -0.047, 0.068), Vector3(0.036, 0.007, 0.012), Vector3.ZERO, false)
	for x in ([-0.063, 0.063] if fine else []):
		p.ball("skin", Vector3(x, 0.0, -0.002), Vector3(0.018, 0.038, 0.026), 6)
	if beard:
		p.loft("beard", [
			[Vector3(0, -0.15, 0.052), 0.008, 0.008], [Vector3(0, -0.115, 0.046), 0.038, 0.03, 0.09],
			[Vector3(0, -0.07, 0.032), 0.057, 0.048, 0.07], [Vector3(0, -0.044, 0.022), 0.062, 0.05, 0.05]], 18 if fine else 10, 9 if fine else 5)
		p.box("beard", Vector3(0, -0.037, 0.077), Vector3(0.056, 0.012, 0.016), Vector3.ZERO, false)
	if hat != &"helmet" and hat != &"wrap" and hat != &"veil":
		p.loft("hair", [
			[Vector3(0, -0.062, -0.026), 0.054, 0.052, 0.07, 1.95], [Vector3(0, -0.02, -0.012), 0.069, 0.074, 0.05, 1.62],
			[Vector3(0, 0.03, -0.004), 0.07, 0.083, 0.04, 1.2], [Vector3(0, 0.055, -0.003), 0.069, 0.084, 0.04, 0.5],
			[Vector3(0, 0.082, -0.004), 0.052, 0.064, 0.05], [Vector3(0, 0.106, -0.006), 0.001, 0.001]], 22 if fine else 12, 11 if fine else 6)
	match hat:
		&"helmet":
			p.loft("hat", [
				[Vector3(0, -0.055, -0.016), 0.072, 0.068, 0.0, 1.75], [Vector3(0, 0.03, -0.004), 0.075, 0.088, 0.0, 1.25],
				[Vector3(0, 0.04, 0.0), 0.076, 0.089, 0.0, 0.0, 0.9], [Vector3(0, 0.055, 0.0), 0.075, 0.088],
				[Vector3(0, 0.1, -0.002), 0.055, 0.064], [Vector3(0, 0.135, -0.004), 0.02, 0.022], [Vector3(0, 0.17, -0.004), 0.003, 0.003]], 16 if fine else 10)
		&"crown":
			p.loft("hat", [[Vector3(0, 0.05, 0), 0.077, 0.09], [Vector3(0, 0.066, 0), 0.078, 0.091, 0.0, 0.0, 0.9], [Vector3(0, 0.092, 0), 0.08, 0.093]], 16)
			for i in 8:
				var a: float = TAU * float(i) / 8.0
				p.rod("hat", Vector3(sin(a) * 0.076, 0.112, cos(a) * 0.088), 0.045, 0.02, 0.001)
			p.ball(Color(0.7, 0.12, 0.14), Vector3(0, 0.074, 0.092), Vector3(0.022, 0.022, 0.012), 6)
		&"wrap":
			# A head cloth to the shoulders, held by a cord.
			p.loft("hat", [
				[Vector3(0, -0.14, -0.03), 0.105, 0.06, 0.08, 1.35], [Vector3(0, -0.06, -0.014), 0.083, 0.08, 0.06, 1.2],
				[Vector3(0, 0.02, -0.002), 0.076, 0.088, 0.03, 0.98], [Vector3(0, 0.046, 0.0), 0.074, 0.089],
				[Vector3(0, 0.085, -0.002), 0.055, 0.066], [Vector3(0, 0.11, -0.004), 0.001, 0.001]], 12, 6)
			p.hoop(LEATHER, Vector3(0, 0.052, 0), Vector2(0.073, 0.087), 0.009)
		&"veil":
			p.loft("hat", [
				[Vector3(0, -0.25, -0.035), 0.135, 0.075, 0.08, 1.2], [Vector3(0, -0.13, -0.02), 0.115, 0.08, 0.06, 0.95],
				[Vector3(0, -0.05, -0.008), 0.082, 0.082, 0.04, 0.95], [Vector3(0, 0.03, 0.0), 0.075, 0.088, 0.02, 0.8],
				[Vector3(0, 0.06, 0.0), 0.069, 0.084], [Vector3(0, 0.09, -0.002), 0.048, 0.058], [Vector3(0, 0.11, -0.004), 0.001, 0.001]], 12, 6)
		&"cap":
			p.loft("hat", [
				[Vector3(0, 0.03, 0.0), 0.075, 0.088], [Vector3(0, 0.045, 0.0), 0.077, 0.09, 0.0, 0.0, 0.9],
				[Vector3(0, 0.1, -0.004), 0.07, 0.08], [Vector3(0, 0.125, -0.006), 0.045, 0.05], [Vector3(0, 0.132, -0.006), 0.001, 0.001]], 16)


## The 2.7 cut-away: a soldier's head with wide eyes and an open mouth.
static func draw_frightened(p: Ink3D.Pen) -> void:
	_draw_head(p, &"helmet", true, true)
	for x in [-0.026, 0.026]:
		p.ball(EYE_WHITE, Vector3(x, 0.012, 0.071), Vector3(0.036, 0.034, 0.018), 10)
		p.ball(DARK, Vector3(x, 0.012, 0.08), Vector3(0.012, 0.013, 0.006), 8, false)
	p.ball("lips", Vector3(0, -0.055, 0.078), Vector3(0.036, 0.034, 0.02), 10)


## Raises both arms: 0 = down, 1 = straight up (cheering, throwing, dancing).
static func arms_up(root: Node3D, k: float) -> void:
	var body: Node3D = root.get_node_or_null("Body")
	if body == null:
		return
	var l: Node3D = body.get_node_or_null("ArmL")
	var r: Node3D = body.get_node_or_null("ArmR")
	if l != null:
		l.rotation.z = lerpf(-0.12, -2.7, k)
	if r != null:
		r.rotation.z = lerpf(0.12, 2.7, k)


## A small lyre: a curved wooden frame with gut strings.
static func harp_model(size: float) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "harp", _draw_harp.bind(1.0), {}, size, false)
	return n


static func _draw_harp(p: Ink3D.Pen, s: float) -> void:
	p.ball(WOOD.darkened(0.15), Vector3(0, 0.12, 0) * s, Vector3(0.62, 0.3, 0.16) * s, 10)
	for side in [-1.0, 1.0]:
		var last: Vector3 = Vector3(side * 0.2, 0.16, 0) * s
		for q in [Vector3(side * 0.34, 0.42, 0), Vector3(side * 0.33, 0.7, 0), Vector3(side * 0.42, 1.0, 0)]:
			_strut(p, WOOD, last, q * s, 0.035 * s)
			last = q * s
	p.rod(WOOD, Vector3(0, 0.88, 0) * s, 0.86 * s, 0.032 * s, 0.032 * s, Vector3(0, 0, PI * 0.5))
	for i in 6:
		var x: float = -0.2 + 0.08 * float(i)
		p.rod(Color(0.96, 0.88, 0.6), Vector3(x, 0.55, 0.05) * s, 0.66 * s, 0.008 * s, 0.008 * s, Vector3.ZERO, 4, false)


# ---------------------------------------------------------------- animals

## A beast's root with its Body mesh and four legs (LegA and LegB swing in turn). `legs` lists
## [x, hip height, z, back leg]. Faces +z.
static func _beast(key: String, maker: Callable, leg_maker: Callable, legs: Array, paint: Dictionary, s: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var with_legs: Callable = func(p: Ink3D.Pen) -> void:
		maker.call(p)
		_cast_beast(p, legs)
	_limb(body, key, with_legs, paint, s)
	for i in legs.size():
		var l: Array = legs[i]
		var leg: Node3D = _pivot(body, ("LegA%d" if (i % 2 == 0) == (i < 2) else "LegB%d") % i, Vector3(l[0], l[1], l[2]) * s)
		_limb(leg, "%s-leg|%s" % [key, l[3]], leg_maker.bind(l[3]), paint, s, false)
	return root


## A beast's shadow: a barrel, a head and four sticks, fitted to where its legs stand.
static func _cast_beast(p: Ink3D.Pen, legs: Array) -> void:
	var c: Ink3D.Pen = Ink3D.Pen.new()
	p.cast = c
	var x: float = absf(float(legs[0][0]))
	var hip: float = legs[0][1]
	var front: float = legs[0][2]
	var back: float = legs[2][2]
	var y: float = hip * 1.25
	c.loft(DARK, [
		[Vector3(0, y, back * 1.45), x * 0.5, x * 0.5], [Vector3(0, y, back), x * 1.6, x * 1.5], [Vector3(0, y, front), x * 1.6, x * 1.7],
		[Vector3(0, y * 1.3, front * 1.75), x * 0.9, x * 1.0], [Vector3(0, y * 1.25, front * 2.5), x * 0.4, x * 0.45]], 6, 0, true)
	for l in legs:
		c.rod(DARK, Vector3(l[0], hip * 0.5, l[2]), hip, x * 0.24, x * 0.4, Vector3.ZERO, 4)


## A leg from the hip down `len`, `r` thick, with a bent hock when `back`.
static func _draw_beast_leg(p: Ink3D.Pen, back: bool, length: float, r: float, foot: Vector3, paint: Variant, hoof: Variant) -> void:
	var bend: float = -0.16 * length if back else 0.03 * length
	p.loft(paint, [
		[Vector3(0, -length + foot.y * 0.6, 0), r * 0.42, r * 0.45], [Vector3(0, -length * 0.62, bend), r * 0.45, r * 0.52],
		[Vector3(0, -length * 0.45, bend * 0.5), r * 0.6, r * 0.75], [Vector3(0, -length * 0.1, 0), r, r * 1.35], [Vector3(0, length * 0.16, 0), r * 0.7, r]], 6)
	p.ball(hoof, Vector3(0, -length + foot.y * 0.5, foot.z * 0.16), foot, 6)


static func _draw_eyes(p: Ink3D.Pen, x: float, y: float, z: float, r: float, c: Color) -> void:
	for side in [-1.0, 1.0]:
		p.ball(c, Vector3(x * side, y, z), Vector3.ONE * r, 6, false)
		p.ball(DARK, Vector3(x * side * 1.06, y, z + r * 0.36), Vector3.ONE * r * 0.55, 5, false)


## A sheep (or a lamb with `lamb`): curly fleece, dark face, four legs. Faces +z.
static func sheep(lamb: bool = false) -> Node3D:
	var s: float = 0.7 if lamb else 1.0
	var paint: Dictionary = {"wool": Color(1.0, 0.97, 0.86) if lamb else WOOL, "face": Color(0.62, 0.52, 0.42) if lamb else Color(0.27, 0.22, 0.2)}
	var root: Node3D = _beast("sheep", _draw_sheep, _draw_beast_leg.bind(0.21, 0.034, Vector3(0.045, 0.035, 0.055), "face", DARK),
		[[-0.085, 0.21, 0.15, false], [0.085, 0.21, 0.15, false], [-0.085, 0.21, -0.17, true], [0.085, 0.21, -0.17, true]], paint, s)
	blob_shadow(root, 0.32 * s)
	return root


static func _draw_sheep(p: Ink3D.Pen) -> void:
	p.loft("wool", [
		[Vector3(0, 0.34, -0.3), 0.02, 0.03], [Vector3(0, 0.345, -0.26), 0.115, 0.115, 0.1], [Vector3(0, 0.34, -0.17), 0.155, 0.15, 0.09],
		[Vector3(0, 0.335, -0.06), 0.165, 0.155, 0.09], [Vector3(0, 0.335, 0.05), 0.165, 0.155, 0.09], [Vector3(0, 0.355, 0.15), 0.148, 0.148, 0.1],
		[Vector3(0, 0.4, 0.23), 0.11, 0.125, 0.1], [Vector3(0, 0.45, 0.28), 0.078, 0.085, 0.09], [Vector3(0, 0.47, 0.31), 0.02, 0.02]], 14, 7, true, true)
	p.ball("wool", Vector3(0, 0.29, -0.31), Vector3(0.12, 0.2, 0.09), 8, true, 0.08, true)
	p.loft("face", [
		[Vector3(0, 0.475, 0.26), 0.045, 0.05], [Vector3(0, 0.47, 0.33), 0.052, 0.058], [Vector3(0, 0.435, 0.4), 0.036, 0.042],
		[Vector3(0, 0.405, 0.45), 0.026, 0.028], [Vector3(0, 0.395, 0.465), 0.012, 0.014]], 9, 0, true)
	p.ball("wool", Vector3(0, 0.525, 0.3), Vector3(0.1, 0.055, 0.1), 8, true, 0.1, true)
	for x in [-1.0, 1.0]:
		p.ball("face", Vector3(x * 0.082, 0.475, 0.3), Vector3(0.085, 0.026, 0.045), 6, true, 0.0, false, Vector3(0, 0, -x * 0.35))
	_draw_eyes(p, 0.043, 0.485, 0.362, 0.018, Color(0.85, 0.72, 0.4))


const HOUND_LEGS: Array = [[-0.062, 0.34, 0.17, false], [0.062, 0.34, 0.17, false], [-0.06, 0.34, -0.2, true], [0.06, 0.34, -0.2, true]]


## A four-legged predator (jackal, wolf). Faces +z.
static func canine(c: Color, size: float) -> Node3D:
	var root: Node3D = _beast("canine", _draw_canine, _draw_beast_leg.bind(0.34, 0.038, Vector3(0.05, 0.035, 0.08), "fur", "back"),
		HOUND_LEGS, {"fur": c, "back": c.darkened(0.3), "pale": c.lightened(0.3)}, size)
	blob_shadow(root, 0.32 * size)
	return root


static func _draw_canine(p: Ink3D.Pen) -> void:
	p.loft("fur", [
		[Vector3(0, 0.4, -0.29), 0.02, 0.03], [Vector3(0, 0.395, -0.25), 0.07, 0.085, 0.03], [Vector3(0, 0.395, -0.12), 0.07, 0.078, 0.04],
		[Vector3(0, 0.38, 0.03), 0.082, 0.1, 0.05], [Vector3(0, 0.385, 0.15), 0.088, 0.122, 0.06], [Vector3(0, 0.43, 0.23), 0.076, 0.108, 0.07],
		[Vector3(0, 0.49, 0.29), 0.062, 0.078, 0.06], [Vector3(0, 0.53, 0.33), 0.03, 0.04]], 18, 9, true, true)
	# Head and muzzle.
	p.loft("fur", [
		[Vector3(0, 0.55, 0.27), 0.03, 0.035], [Vector3(0, 0.55, 0.32), 0.062, 0.06], [Vector3(0, 0.54, 0.38), 0.056, 0.052],
		[Vector3(0, 0.52, 0.43), 0.033, 0.036], [Vector3(0, 0.508, 0.51), 0.025, 0.026], [Vector3(0, 0.505, 0.53), 0.012, 0.014]], 10, 0, true)
	p.ball("pale", Vector3(0, 0.495, 0.45), Vector3(0.05, 0.036, 0.13), 6)
	p.ball(DARK, Vector3(0, 0.518, 0.535), Vector3(0.026, 0.02, 0.02), 6, false)
	for x in [-1.0, 1.0]:
		p.rod("back", Vector3(x * 0.04, 0.63, 0.31), 0.1, 0.026, 0.002, Vector3(-0.12, 0, -x * 0.15))
	_draw_eyes(p, 0.036, 0.556, 0.405, 0.02, Color(0.98, 0.8, 0.25))
	# The brush of a tail.
	p.loft("back", [
		[Vector3(0, 0.41, -0.26), 0.02, 0.02], [Vector3(0, 0.36, -0.35), 0.035, 0.036, 0.1], [Vector3(0, 0.27, -0.45), 0.044, 0.045, 0.12],
		[Vector3(0, 0.2, -0.53), 0.026, 0.026, 0.1], [Vector3(0, 0.17, -0.57), 0.002, 0.002]], 10, 5, true, true)


## A goat with swept horns and a beard. Faces +z.
static func goat(c: Color, size: float) -> Node3D:
	var root: Node3D = _beast("goat", _draw_goat, _draw_beast_leg.bind(0.34, 0.036, Vector3(0.045, 0.04, 0.055), "fur", DARK),
		HOUND_LEGS, {"fur": c, "back": c.darkened(0.25)}, size)
	blob_shadow(root, 0.32 * size)
	return root


static func _draw_goat(p: Ink3D.Pen) -> void:
	p.loft("fur", [
		[Vector3(0, 0.42, -0.29), 0.02, 0.03], [Vector3(0, 0.4, -0.25), 0.08, 0.095, 0.04], [Vector3(0, 0.375, -0.08), 0.1, 0.12, 0.05],
		[Vector3(0, 0.38, 0.1), 0.092, 0.12, 0.05], [Vector3(0, 0.44, 0.2), 0.066, 0.1, 0.05], [Vector3(0, 0.54, 0.27), 0.046, 0.06, 0.04], [Vector3(0, 0.6, 0.3), 0.02, 0.03]], 16, 8, true, true)
	p.loft("fur", [
		[Vector3(0, 0.61, 0.24), 0.028, 0.03], [Vector3(0, 0.6, 0.3), 0.046, 0.05], [Vector3(0, 0.555, 0.39), 0.032, 0.036], [Vector3(0, 0.525, 0.45), 0.024, 0.024]], 9, 0, true)
	p.rod("back", Vector3(0, 0.475, 0.41), 0.09, 0.002, 0.018, Vector3(0.1, 0, 0))
	p.rod("back", Vector3(0, 0.46, -0.31), 0.1, 0.022, 0.006, Vector3(-0.7, 0, 0))
	for x in [-1.0, 1.0]:
		_strut(p, Color(0.33, 0.27, 0.2), Vector3(x * 0.022, 0.63, 0.29), Vector3(x * 0.035, 0.74, 0.25), 0.014)
		_strut(p, Color(0.33, 0.27, 0.2), Vector3(x * 0.035, 0.735, 0.252), Vector3(x * 0.05, 0.77, 0.16), 0.009)
		p.ball("fur", Vector3(x * 0.075, 0.595, 0.28), Vector3(0.09, 0.028, 0.04), 6, true, 0.0, false, Vector3(0, 0, -x * 0.5))
	_draw_eyes(p, 0.038, 0.605, 0.345, 0.018, Color(0.9, 0.75, 0.35))


## A saddled donkey (Abigail's ride). Faces +z; its back is 0.5 of `size` high.
static func donkey(size: float) -> Node3D:
	var c: Color = Color(0.5, 0.45, 0.42)
	var root: Node3D = _beast("donkey", _draw_donkey, _draw_beast_leg.bind(0.32, 0.036, Vector3(0.045, 0.045, 0.06), "fur", DARK),
		HOUND_LEGS, {"fur": c, "pale": c.lightened(0.45), "back": c.darkened(0.45)}, size)
	blob_shadow(root, 0.34 * size)
	return root


static func _draw_donkey(p: Ink3D.Pen) -> void:
	p.loft("fur", [
		[Vector3(0, 0.4, -0.3), 0.03, 0.04], [Vector3(0, 0.39, -0.25), 0.092, 0.1], [Vector3(0, 0.37, -0.06), 0.105, 0.125],
		[Vector3(0, 0.38, 0.12), 0.096, 0.12], [Vector3(0, 0.45, 0.22), 0.062, 0.1], [Vector3(0, 0.56, 0.3), 0.042, 0.062], [Vector3(0, 0.63, 0.33), 0.02, 0.03]], 14, 0, true)
	p.loft("fur", [
		[Vector3(0, 0.64, 0.27), 0.03, 0.035], [Vector3(0, 0.63, 0.33), 0.046, 0.058], [Vector3(0, 0.57, 0.43), 0.034, 0.042]], 9, 0, true)
	p.ball("pale", Vector3(0, 0.545, 0.455), Vector3(0.075, 0.075, 0.1), 8)
	p.box("back", Vector3(0, 0.6, 0.235), Vector3(0.018, 0.2, 0.04), Vector3(0.65, 0, 0))
	for x in [-1.0, 1.0]:
		p.ball("fur", Vector3(x * 0.036, 0.74, 0.29), Vector3(0.036, 0.17, 0.03), 6, true, 0.0, false, Vector3(-0.15, 0, -x * 0.22))
	_strut(p, "fur", Vector3(0, 0.44, -0.29), Vector3(0, 0.24, -0.34), 0.012)
	p.ball("back", Vector3(0, 0.2, -0.345), Vector3(0.04, 0.1, 0.04), 6)
	p.loft(Color(0.62, 0.26, 0.2), [[Vector3(0, 0.38, -0.13), 0.112, 0.13, 0.0, 0.0, 0.9], [Vector3(0, 0.38, -0.1), 0.113, 0.131], [Vector3(0, 0.38, 0.05), 0.112, 0.131], [Vector3(0, 0.38, 0.08), 0.11, 0.13, 0.0, 0.0, 0.9]], 14, 0, true)
	_draw_eyes(p, 0.042, 0.645, 0.365, 0.02, DARK)


## A lion: golden body, dark mane round the head, tufted tail. Faces +z.
static func lion() -> Node3D:
	var gold: Color = Color(0.8, 0.6, 0.32)
	var root: Node3D = _beast("lion", _draw_lion, _draw_beast_leg.bind(0.5, 0.095, Vector3(0.17, 0.1, 0.24), "gold", "gold"),
		[[-0.17, 0.5, 0.3, false], [0.17, 0.5, 0.3, false], [-0.15, 0.5, -0.52, true], [0.15, 0.5, -0.52, true]],
		{"gold": gold, "pale": gold.lightened(0.4), "mane": Color(0.42, 0.23, 0.11)}, 1.0)
	blob_shadow(root, 0.7)
	return root


static func _draw_lion(p: Ink3D.Pen) -> void:
	p.loft("gold", [
		[Vector3(0, 0.62, -0.76), 0.05, 0.06], [Vector3(0, 0.62, -0.66), 0.17, 0.2], [Vector3(0, 0.62, -0.42), 0.19, 0.22],
		[Vector3(0, 0.6, -0.1), 0.2, 0.22], [Vector3(0, 0.62, 0.2), 0.225, 0.28], [Vector3(0, 0.7, 0.42), 0.2, 0.26], [Vector3(0, 0.8, 0.55), 0.1, 0.12]], 16, 0, true)
	# The mane: long drawn locks round the face and down the chest.
	p.loft("mane", [
		[Vector3(0, 0.74, 0.12), 0.12, 0.16, 0.12], [Vector3(0, 0.76, 0.26), 0.3, 0.35, 0.12], [Vector3(0, 0.79, 0.42), 0.36, 0.4, 0.14],
		[Vector3(0, 0.84, 0.58), 0.33, 0.34, 0.14], [Vector3(0, 0.88, 0.68), 0.21, 0.21, 0.1]], 22, 11, true)
	p.loft("gold", [
		[Vector3(0, 0.9, 0.56), 0.15, 0.15], [Vector3(0, 0.9, 0.7), 0.165, 0.16], [Vector3(0, 0.88, 0.8), 0.14, 0.135],
		[Vector3(0, 0.84, 0.88), 0.095, 0.095], [Vector3(0, 0.825, 0.97), 0.08, 0.075], [Vector3(0, 0.82, 1.0), 0.03, 0.03]], 12, 0, true)
	p.ball("pale", Vector3(0, 0.775, 0.93), Vector3(0.15, 0.09, 0.15), 8)
	p.box(DARK, Vector3(0, 0.812, 0.985), Vector3(0.09, 0.012, 0.05), Vector3.ZERO, false)
	p.ball(DARK, Vector3(0, 0.872, 0.985), Vector3(0.08, 0.05, 0.05), 6, false)
	for x in [-1.0, 1.0]:
		p.ball("gold", Vector3(x * 0.16, 1.05, 0.66), Vector3(0.11, 0.12, 0.06), 7)
		p.box(DARK, Vector3(x * 0.075, 0.955, 0.83), Vector3(0.08, 0.016, 0.05), Vector3(0, x * 0.5, x * 0.3), false)
	_draw_eyes(p, 0.075, 0.925, 0.835, 0.05, Color(0.95, 0.75, 0.2))
	_strut(p, "gold", Vector3(0, 0.66, -0.74), Vector3(0, 0.42, -0.98), 0.026)
	_strut(p, "gold", Vector3(0, 0.42, -0.98), Vector3(0, 0.46, -1.2), 0.022)
	p.ball("mane", Vector3(0, 0.49, -1.27), Vector3(0.11, 0.11, 0.22), 8, true, 0.12)


## A bear: big, dark and shaggy with a lighter snout. Faces +z.
static func bear() -> Node3D:
	var fur: Color = Color(0.4, 0.27, 0.17)
	var root: Node3D = _beast("bear", _draw_bear, _draw_beast_leg.bind(0.5, 0.17, Vector3(0.3, 0.14, 0.4), "fur", "deep"),
		[[-0.3, 0.5, 0.5, false], [0.3, 0.5, 0.5, false], [-0.3, 0.5, -0.55, true], [0.3, 0.5, -0.55, true]],
		{"fur": fur, "deep": fur.darkened(0.3), "snout": Color(0.68, 0.52, 0.36)}, 1.0)
	blob_shadow(root, 0.95)
	return root


static func _draw_bear(p: Ink3D.Pen) -> void:
	p.loft("fur", [
		[Vector3(0, 0.75, -0.95), 0.1, 0.12], [Vector3(0, 0.77, -0.82), 0.36, 0.4, 0.06], [Vector3(0, 0.8, -0.45), 0.47, 0.47, 0.05],
		[Vector3(0, 0.78, 0.0), 0.48, 0.45, 0.05], [Vector3(0, 0.87, 0.4), 0.45, 0.5, 0.06], [Vector3(0, 0.95, 0.68), 0.35, 0.4, 0.07],
		[Vector3(0, 1.0, 0.88), 0.26, 0.28, 0.06], [Vector3(0, 1.02, 0.98), 0.1, 0.1]], 20, 10, true, true)
	p.loft("fur", [
		[Vector3(0, 1.04, 0.8), 0.18, 0.18], [Vector3(0, 1.05, 0.98), 0.27, 0.25], [Vector3(0, 1.03, 1.14), 0.22, 0.21], [Vector3(0, 0.97, 1.24), 0.13, 0.13]], 14, 0, true)
	p.loft("snout", [
		[Vector3(0, 0.96, 1.16), 0.13, 0.12], [Vector3(0, 0.95, 1.3), 0.115, 0.1], [Vector3(0, 0.94, 1.42), 0.09, 0.08], [Vector3(0, 0.94, 1.45), 0.04, 0.04]], 10, 0, true)
	p.box(DARK, Vector3(0, 0.895, 1.41), Vector3(0.11, 0.014, 0.08), Vector3.ZERO, false)
	p.ball(DARK, Vector3(0, 1.0, 1.44), Vector3(0.11, 0.075, 0.07), 6, false)
	for x in [-1.0, 1.0]:
		p.ball("deep", Vector3(x * 0.2, 1.29, 0.98), Vector3(0.17, 0.17, 0.09), 8)
	_draw_eyes(p, 0.1, 1.09, 1.18, 0.055, Color(0.75, 0.5, 0.2))
	p.ball("fur", Vector3(0, 0.85, -0.97), Vector3(0.16, 0.16, 0.14), 6)


# ---------------------------------------------------------------- props

## A sling stone (a small grey pebble).
static func pebble(radius: float = 0.09) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "pebble", func(p: Ink3D.Pen) -> void: p.ball("c", Vector3.ZERO, Vector3(2.0, 1.7, 1.9), 8), {"c": Color(0.72, 0.72, 0.75)}, radius)
	return n


## A boulder: cracked, faceted rocks leaning together.
static func boulder(size: float, c: Color = STONE_GREY) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "boulder", _draw_boulder, {"c": c, "lit": c.lightened(0.1), "deep": c.darkened(0.12)}, size)
	return n


static func _draw_boulder(p: Ink3D.Pen) -> void:
	p.loft("c", [
		[Vector3(0, -0.03, 0), 0.46, 0.4, 0.05], [Vector3(0.02, 0.18, 0), 0.5, 0.43, 0.06], [Vector3(-0.02, 0.42, -0.01), 0.42, 0.35, 0.05],
		[Vector3(-0.05, 0.62, -0.02), 0.24, 0.2, 0.04], [Vector3(-0.06, 0.7, -0.02), 0.05, 0.05]], 12, 3)
	p.loft("lit", [
		[Vector3(0.28, -0.03, 0.22), 0.26, 0.22, 0.05], [Vector3(0.28, 0.18, 0.22), 0.28, 0.24, 0.06], [Vector3(0.25, 0.38, 0.2), 0.15, 0.13, 0.05], [Vector3(0.24, 0.43, 0.19), 0.03, 0.03]], 12, 3)
	p.loft("deep", [
		[Vector3(-0.36, -0.03, 0.05), 0.22, 0.24, 0.05], [Vector3(-0.35, 0.16, 0.06), 0.23, 0.24, 0.06], [Vector3(-0.32, 0.32, 0.05), 0.12, 0.13, 0.05], [Vector3(-0.31, 0.36, 0.05), 0.02, 0.02]], 12, 3)


## A spreading tree (oak, olive): a forked trunk under clumps of scribbled leaves. `h` is the full height.
static func tree(h: float, leaves: Color = Color(0.22, 0.47, 0.22)) -> Node3D:
	var n: Node3D = Node3D.new()
	var kind: int = absi(int(h * 37.0)) % 3
	_limb(n, "tree|%d" % kind, _draw_tree.bind(kind), {"bark": Color(0.42, 0.31, 0.21), "c": leaves, "lit": leaves.lightened(0.12), "deep": leaves.darkened(0.15)}, h)
	return n


static func _draw_tree(p: Ink3D.Pen, kind: int) -> void:
	var lean: float = [0.03, -0.04, 0.0][kind]
	p.cast = Ink3D.Pen.new()
	p.cast.rod(DARK, Vector3(0, 0.25, 0), 0.5, 0.045, 0.03, Vector3.ZERO, 4)
	for q in [Vector3(-0.19, 0.58, 0.02), Vector3(0.2, 0.59, 0.0), Vector3(0.0, 0.62, 0.12), Vector3(0.0, 0.8, 0.0)]:
		p.cast.ball(DARK, q, Vector3(0.38, 0.28, 0.34), 8)
	p.loft("bark", [
		[Vector3(0, -0.01, 0), 0.068, 0.062, 0.16], [Vector3(lean * 0.3, 0.07, 0), 0.042, 0.04, 0.1], [Vector3(lean, 0.25, 0.01), 0.034, 0.033, 0.08],
		[Vector3(lean * 0.6, 0.42, 0), 0.03, 0.03, 0.06], [Vector3(0, 0.6, 0), 0.016, 0.016]], 10, 5)
	_strut(p, "bark", Vector3(lean, 0.33, 0), Vector3(-0.17, 0.52, 0.03), 0.017)
	_strut(p, "bark", Vector3(lean, 0.36, 0), Vector3(0.18, 0.55, -0.02), 0.016)
	var clumps: Array = [
		[Vector3(-0.2, 0.57, 0.05), 0.32, "deep"], [Vector3(0.21, 0.58, 0.02), 0.32, "c"], [Vector3(0.02, 0.6, 0.16), 0.32, "c"], [Vector3(0.0, 0.62, -0.17), 0.32, "deep"],
		[Vector3(-0.12, 0.74, 0.02), 0.32, "c"], [Vector3(0.13, 0.76, -0.01), 0.3, "lit"], [Vector3(0.0, 0.85, 0.03), 0.28, "lit"]]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 40 + kind
	for c in clumps:
		var s: float = float(c[1]) * rng.randf_range(0.88, 1.12)
		p.ball(c[2], Vector3(c[0]) + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.02, 0.02), 0), Vector3(s * 1.12, s * 0.8, s), 12, true, 0.06, true, Vector3(0, rng.randf() * TAU, 0), 6)


## A cypress-like tall tree (for variety in the scenery).
static func cypress(h: float) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "cypress", _draw_cypress, {"c": Color(0.2, 0.36, 0.22)}, h)
	return n


static func _draw_cypress(p: Ink3D.Pen) -> void:
	p.rod(Color(0.38, 0.28, 0.18), Vector3(0, 0.07, 0), 0.16, 0.03, 0.022)
	p.loft("c", [
		[Vector3(0, 0.1, 0), 0.03, 0.03, 0.1], [Vector3(0, 0.17, 0), 0.1, 0.1, 0.12], [Vector3(0, 0.35, 0), 0.13, 0.13, 0.12], [Vector3(0, 0.55, 0), 0.115, 0.115, 0.12],
		[Vector3(0, 0.75, 0), 0.075, 0.075, 0.12], [Vector3(0.005, 0.9, 0), 0.03, 0.03, 0.1], [Vector3(0.012, 1.0, 0), 0.002, 0.002]], 12, 6, false, true)


## A thorn bush: a low tangle of scribbled leaves.
static func bush(size: float, c: Color = Color(0.2, 0.4, 0.2)) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "bush", _draw_bush, {"c": c, "lit": c.lightened(0.1), "deep": c.darkened(0.12)}, size)
	return n


static func _draw_bush(p: Ink3D.Pen) -> void:
	p.ball("c", Vector3(0, 0.3, 0), Vector3(0.78, 0.66, 0.74), 12, true, 0.07, true, Vector3.ZERO, 6)
	p.ball("lit", Vector3(0.25, 0.27, 0.14), Vector3(0.52, 0.5, 0.52), 12, true, 0.07, true, Vector3(0, 1.0, 0), 6)
	p.ball("deep", Vector3(-0.28, 0.23, 0.08), Vector3(0.5, 0.46, 0.5), 12, true, 0.07, true, Vector3(0, 2.0, 0), 6)


## A flat-roofed mud-brick house with a dark door on +z.
static func house(w: float, h: float, d: float, wall: Color = Color(0.78, 0.68, 0.5)) -> Node3D:
	var s: Vector3 = Vector3(w, h, d).snappedf(0.05)
	return model("house|%s" % s, _draw_house.bind(s), {"wall": wall, "roof": wall.darkened(0.12), "door": Color(0.3, 0.2, 0.14), "wood": Color(0.45, 0.32, 0.2)})


static func _draw_house(p: Ink3D.Pen, s: Vector3) -> void:
	var u: float = s.y
	p.cast = Ink3D.Pen.new()
	p.cast.box(DARK, Vector3(0, s.y * 0.54, 0), Vector3(s.x, s.y * 1.08, s.z))
	p.box("wall", Vector3(0, s.y * 0.5, 0), s, Vector3.ZERO, true, Vector2(0.96, 0.96))
	# Parapet round the roof, and the ends of the roof beams.
	for side in [-1.0, 1.0]:
		p.box("roof", Vector3(0, s.y + 0.03 * u, side * s.z * 0.47), Vector3(s.x * 1.02, 0.11 * u, 0.06 * u))
		p.box("roof", Vector3(side * s.x * 0.48, s.y + 0.03 * u, 0), Vector3(0.06 * u, 0.11 * u, s.z * 0.97))
	var beams: int = maxi(3, int(s.x / u * 4.0))
	for i in beams:
		p.rod("wood", Vector3(lerpf(-0.42, 0.42, float(i) / float(beams - 1)) * s.x, s.y * 0.9, s.z * 0.49), 0.12 * u, 0.022 * u, 0.022 * u, Vector3(PI * 0.5, 0, 0))
	var front: float = s.z * 0.5
	# Door with a lintel and planks, a small shuttered window.
	p.box("door", Vector3(0, s.y * 0.29, front - 0.01), Vector3(s.x * 0.2, s.y * 0.58, 0.05))
	p.box("wood", Vector3(0, s.y * 0.6, front), Vector3(s.x * 0.28, s.y * 0.05, 0.08))
	for x in [-0.035, 0.035]:
		p.box(DARK, Vector3(s.x * x, s.y * 0.29, front + 0.02), Vector3(0.012 * u, s.y * 0.56, 0.01), Vector3.ZERO, false)
	p.box(Color(0.2, 0.15, 0.13), Vector3(s.x * 0.29, s.y * 0.65, front - 0.015), Vector3(s.x * 0.12, s.y * 0.15, 0.05))
	p.box("wood", Vector3(s.x * 0.29, s.y * 0.56, front), Vector3(s.x * 0.15, s.y * 0.025, 0.07))
	# A few drawn courses of brick where the plaster has worn.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(s.x * 100.0 + s.y * 10.0)
	for i in 9:
		var at: Vector2 = Vector2(rng.randf_range(-0.42, 0.42), rng.randf_range(0.12, 0.85))
		if absf(at.x) < 0.16 and at.y < 0.66 or at.x > 0.2 and at.y > 0.5:
			continue
		var bw: float = 0.13 * u
		for k in 2:
			p.box("roof", Vector3(at.x * s.x + (float(k) - 0.5) * bw * 1.1, at.y * s.y + float(k) * 0.055 * u, front - 0.02 * at.y * s.z), Vector3(bw, 0.05 * u, 0.02), Vector3.ZERO, true, Vector2.ONE, false)
	for side in [-1.0, 1.0]:
		for i in 4:
			p.box("roof", Vector3(side * s.x * 0.488, rng.randf_range(0.15, 0.8) * s.y, rng.randf_range(-0.35, 0.35) * s.z), Vector3(0.03, 0.05 * u, 0.13 * u), Vector3.ZERO, true, Vector2.ONE, false)


## A goat-hair tent: woven roof cloth sagging from its poles, open at the front (+z), pegged with ropes.
static func tent(size: float, c: Color = Color(0.35, 0.27, 0.22)) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "tent", _draw_tent, {"c": c, "band": c.lightened(0.18), "deep": c.darkened(0.6)}, size)
	return n


static func _draw_tent(p: Ink3D.Pen) -> void:
	var bays: int = 4
	for i in bays:
		var z0: float = 0.5 - float(i) / float(bays)
		var z1: float = 0.5 - float(i + 1) / float(bays)
		var y0: float = 0.72 - 0.05 * sin(PI * (0.5 - z0))
		var y1: float = 0.72 - 0.05 * sin(PI * (0.5 - z1))
		var c: PackedVector3Array = PackedVector3Array([
			Vector3(-0.62, 0.0, z1), Vector3(0.62, 0.0, z1), Vector3(0.62, 0.0, z0), Vector3(-0.62, 0.0, z0),
			Vector3(-0.02, y1, z1), Vector3(0.02, y1, z1), Vector3(0.02, y0, z0), Vector3(-0.02, y0, z0)])
		p.hexa("c" if i % 2 == 0 else "band", c, Transform3D.IDENTITY, true)
	# The dark opening, a turned-back flap, poles and ropes.
	p.hexa("deep", PackedVector3Array([
		Vector3(-0.2, 0, 0.49), Vector3(0.2, 0, 0.49), Vector3(0.2, 0, 0.512), Vector3(-0.2, 0, 0.512),
		Vector3(-0.01, 0.56, 0.49), Vector3(0.01, 0.56, 0.49), Vector3(0.01, 0.56, 0.512), Vector3(-0.01, 0.56, 0.512)]))
	p.hexa("band", PackedVector3Array([
		Vector3(0.18, 0, 0.5), Vector3(0.36, 0, 0.5), Vector3(0.34, 0, 0.56), Vector3(0.18, 0, 0.53),
		Vector3(0.0, 0.56, 0.5), Vector3(0.03, 0.56, 0.5), Vector3(0.03, 0.56, 0.52), Vector3(0.0, 0.56, 0.52)]))
	for z in [0.52, -0.52]:
		_strut(p, WOOD, Vector3(-0.06, 0.62, z), Vector3(0.06, 0.84, z), 0.014)
		_strut(p, WOOD, Vector3(0.06, 0.62, z), Vector3(-0.06, 0.84, z), 0.014)
	for x in [-1.0, 1.0]:
		for z in [0.4, -0.4]:
			_strut(p, WOOD, Vector3(x * 0.4, 0.27, z), Vector3(x * 0.82, 0.0, z * 1.25), 0.006, false)


## A clay jar.
static func jar(size: float, c: Color = Color(0.62, 0.4, 0.25)) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "jar", _draw_jar, {"c": c, "band": c.darkened(0.25)}, size)
	return n


static func _draw_jar(p: Ink3D.Pen) -> void:
	p.loft("c", [
		[Vector3(0, 0, 0), 0.14, 0.14], [Vector3(0, 0.18, 0), 0.32, 0.32], [Vector3(0, 0.42, 0), 0.4, 0.4], [Vector3(0, 0.52, 0), 0.385, 0.385, 0.0, 0.0, 0.9], [Vector3(0, 0.6, 0), 0.34, 0.34],
		[Vector3(0, 0.76, 0), 0.15, 0.15], [Vector3(0, 0.88, 0), 0.13, 0.13], [Vector3(0, 0.95, 0), 0.19, 0.19], [Vector3(0, 0.97, 0), 0.19, 0.19]], 14)
	for x in [-1.0, 1.0]:
		_strut(p, "band", Vector3(x * 0.13, 0.88, 0), Vector3(x * 0.3, 0.84, 0), 0.03)
		_strut(p, "band", Vector3(x * 0.3, 0.86, 0), Vector3(x * 0.32, 0.6, 0), 0.03)


## An ox cart loaded with straw, 1.4 long: returns its root; children named Wheel* turn about y.
static func cart(size: float) -> Node3D:
	var n: Node3D = Node3D.new()
	_limb(n, "cart", _draw_cart, {}, size)
	for x in [-0.45, 0.45]:
		for z in [-0.5, 0.5]:
			var w: Node3D = _pivot(n, "Wheel%d" % n.get_child_count(), Vector3(x, 0.3, z) * size)
			w.rotation.x = PI * 0.5
			_limb(w, "wheel", _draw_wheel, {}, size, false)
	return n


static func _draw_cart(p: Ink3D.Pen) -> void:
	var plank: Color = Color(0.52, 0.37, 0.22)
	p.box(plank.darkened(0.2), Vector3(0, 0.42, 0), Vector3(1.44, 0.06, 0.88))
	for side in [-1.0, 1.0]:
		for k in 2:
			p.box(plank, Vector3(0, 0.53 + 0.13 * float(k), side * 0.43), Vector3(1.42, 0.11, 0.04))
			p.box(plank, Vector3(side * 0.69, 0.53 + 0.13 * float(k), 0), Vector3(0.04, 0.11, 0.86))
		for x in [-0.6, 0.0, 0.6]:
			p.box(plank.darkened(0.25), Vector3(x, 0.6, side * 0.46), Vector3(0.05, 0.36, 0.03))
	p.loft(Color(0.8, 0.67, 0.38), [
		[Vector3(0, 0.55, 0), 0.66, 0.4, 0.03], [Vector3(0, 0.76, 0), 0.66, 0.41, 0.05], [Vector3(0, 0.92, 0), 0.5, 0.3, 0.06], [Vector3(0, 0.98, 0), 0.12, 0.08]], 22, 11)
	p.rod(plank.darkened(0.3), Vector3(-0.95, 0.4, 0), 0.7, 0.03, 0.025, Vector3(0, 0, PI * 0.5))


static func _draw_wheel(p: Ink3D.Pen) -> void:
	var wood: Color = Color(0.36, 0.25, 0.16)
	p.hoop(wood, Vector3.ZERO, Vector2(0.27, 0.27), 0.035, Vector3.ZERO, 12)
	p.rod(wood, Vector3.ZERO, 0.12, 0.06, 0.06, Vector3.ZERO, 8)
	for i in 3:
		p.rod(wood, Vector3.ZERO, 0.52, 0.02, 0.02, Vector3(0, PI * float(i) / 3.0, PI * 0.5), 5)


## A tuft of grass blades about 0.2 high.
static func tuft_mesh(c: Color) -> Mesh:
	return Ink3D.mesh("tuft", func(p: Ink3D.Pen) -> void:
		for i in 6:
			var k: float = (float(i) - 2.5) / 2.5
			p.rod("c" if i % 2 == 0 else "lit", Vector3(k * 0.075, 0.09, 0.03 * sin(float(i) * 2.0)), 0.2 - 0.05 * absf(k), 0.013, 0.001, Vector3(0, 0, -k * 0.5), 3, false), {"c": c, "lit": c.lightened(0.15)})


## A thrown spear lying along +x with its point at -x (the 2D spears point left).
static func spear(length: float) -> Node3D:
	return model("spear|%.2f" % length, func(p: Ink3D.Pen) -> void:
		p.rod(WOOD, Vector3(length * 0.5, 0, 0), length, 0.026, 0.026, Vector3(0, 0, PI * 0.5))
		p.rod(LEATHER, Vector3(0.06, 0, 0), 0.12, 0.036, 0.036, Vector3(0, 0, PI * 0.5))
		p.loft(STEEL, [[Vector3(0, 0, 0), 0.03, 0.03], [Vector3(0, 0.08, 0), 0.075, 0.02], [Vector3(0, 0.34, 0), 0.001, 0.001]], 6, 0, false, false, true, Transform3D(Basis.from_euler(Vector3(0, 0, PI * 0.5)), Vector3.ZERO)))


## A glowing orb (harp notes, stars, gold light, lamps).
static func orb(radius: float, c: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = sphere_mesh()
	m.material_override = mat(c, true)
	m.scale = Vector3.ONE * radius * 2.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A flat mesh lying on the ground through `points` (already in 3D, y ignored), triangulated.
## `kind` picks its pen marks (see Ink3D.ground).
static func ground_poly(points: PackedVector3Array, c: Color, lift: float = 0.01, kind: StringName = &"") -> MeshInstance3D:
	var flat: PackedVector2Array = PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.x, p.z))
	var idx: PackedInt32Array = Geometry2D.triangulate_polygon(flat)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for i in range(0, idx.size(), 3):
		# Face the triangle up whichever way the outline ran (Godot's front faces wind clockwise).
		var a: Vector3 = points[idx[i]]
		var b: Vector3 = points[idx[i + 1]]
		var d: Vector3 = points[idx[i + 2]]
		var up: bool = (b - a).cross(d - a).y < 0.0
		for p in ([a, b, d] if up else [a, d, b]):
			st.add_vertex(Vector3(p.x, lift, p.z))
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = st.commit()
	if c.a < 0.999:
		# See-through markers keep their own material, so a caller can fade them.
		m.material_override = mat(c).duplicate()
	else:
		m.material_override = Ink3D.ground(c, kind)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
