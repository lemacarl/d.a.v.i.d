class_name Kit3D
extends RefCounted
## Low-poly 3D building blocks for the 3D view: shared meshes and materials (built once, reused by
## every model), plus whole models of the game's people, animals and props. Pure presentation: nothing
## here reads or changes game state. Sizes are in metres; a grown person is about 1.1 m tall so that
## characters read clearly on a TV at 3 m.

const SKIN: Color = Color(0.87, 0.68, 0.5)
const SKIN_DARK: Color = Color(0.8, 0.6, 0.44)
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


## A mesh part under `parent`: `mesh` scaled by `size`, at `pos`, in colour `c`.
static func part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat(c)
	m.position = pos
	m.rotation = rot
	m.scale = size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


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

## Options for `person` (all optional): height, robe, trim, skin, hair, beard (Color), hat (&"helmet",
## &"crown", &"wrap", &"veil", &"cap"), hat_color, staff, sling, harp, spear, shield, armor (Color),
## sash (Color), arms_up.
## Returns the root; named children: Body, Head, ArmL, ArmR (arm pivots at the shoulders).
static func person(opts: Dictionary = {}) -> Node3D:
	var h: float = float(opts.get("height", 1.1))
	var robe: Color = opts.get("robe", Color(0.4, 0.5, 0.8))
	var skin: Color = opts.get("skin", SKIN)
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# Robe, belt and shoulders.
	part(body, robe_mesh(), robe, Vector3(0, h * 0.3, 0), Vector3(h * 0.34, h * 0.6, h * 0.28))
	if opts.has("armor"):
		part(body, robe_mesh(), opts["armor"], Vector3(0, h * 0.47, 0), Vector3(h * 0.3, h * 0.3, h * 0.26))
	var trim: Color = opts.get("trim", robe.darkened(0.35))
	part(body, cyl_mesh(), opts.get("sash", trim), Vector3(0, h * 0.45, 0), Vector3(h * 0.2, h * 0.04, h * 0.17))
	part(body, sphere_mesh(), robe, Vector3(0, h * 0.6, 0), Vector3(h * 0.22, h * 0.1, h * 0.17))
	# Head, nose, eyes.
	var head: Node3D = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, h * 0.74, 0)
	body.add_child(head)
	part(head, sphere_mesh(), skin, Vector3.ZERO, Vector3.ONE * h * 0.22)
	part(head, sphere_mesh(), skin.darkened(0.08), Vector3(0, -h * 0.01, h * 0.11), Vector3.ONE * h * 0.04)
	part(head, sphere_mesh(), DARK, Vector3(-h * 0.04, h * 0.02, h * 0.095), Vector3.ONE * h * 0.03)
	part(head, sphere_mesh(), DARK, Vector3(h * 0.04, h * 0.02, h * 0.095), Vector3.ONE * h * 0.03)
	var hair: Color = opts.get("hair", Color(0.25, 0.16, 0.1))
	part(head, hemi_mesh(), hair, Vector3(0, h * 0.01, -h * 0.01), Vector3(h * 0.235, h * 0.25, h * 0.235))
	if opts.has("beard"):
		part(head, sphere_mesh(), opts["beard"], Vector3(0, -h * 0.07, h * 0.06), Vector3(h * 0.15, h * 0.13, h * 0.1))
	match opts.get("hat", &""):
		&"helmet":
			var hc: Color = opts.get("hat_color", BRONZE)
			part(head, hemi_mesh(), hc, Vector3(0, h * 0.03, 0), Vector3(h * 0.26, h * 0.24, h * 0.26))
			part(head, cone_mesh(), hc, Vector3(0, h * 0.15, 0), Vector3(h * 0.05, h * 0.08, h * 0.05))
		&"crown":
			var cc: Color = opts.get("hat_color", Color(0.95, 0.8, 0.25))
			part(head, cyl_mesh(), cc, Vector3(0, h * 0.1, 0), Vector3(h * 0.2, h * 0.06, h * 0.2))
			for i in 5:
				var a: float = TAU * float(i) / 5.0
				part(head, cone_mesh(), cc, Vector3(cos(a) * h * 0.085, h * 0.15, sin(a) * h * 0.085), Vector3(h * 0.04, h * 0.06, h * 0.04))
		&"wrap":
			part(head, cyl_mesh(), opts.get("hat_color", Color(0.85, 0.8, 0.65)), Vector3(0, h * 0.06, 0), Vector3(h * 0.24, h * 0.08, h * 0.24))
		&"veil":
			part(head, hemi_mesh(), opts.get("hat_color", robe.lightened(0.25)), Vector3(0, h * 0.0, -h * 0.02), Vector3(h * 0.27, h * 0.34, h * 0.27))
		&"cap":
			part(head, hemi_mesh(), opts.get("hat_color", Color(0.95, 0.95, 0.92)), Vector3(0, h * 0.04, 0), Vector3(h * 0.25, h * 0.2, h * 0.25))
	# Arms: a pivot at each shoulder; the arm hangs down the -y of its pivot.
	for side in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.name = "ArmL" if side < 0.0 else "ArmR"
		pivot.position = Vector3(side * h * 0.13, h * 0.6, 0)
		body.add_child(pivot)
		part(pivot, capsule_mesh(), robe, Vector3(0, -h * 0.13, 0), Vector3(h * 0.22, h * 0.3, h * 0.22))
		part(pivot, sphere_mesh(), skin, Vector3(0, -h * 0.29, 0), Vector3.ONE * h * 0.07)
		pivot.rotation.z = side * 0.12
	var arm_r: Node3D = body.get_node("ArmR")
	var arm_l: Node3D = body.get_node("ArmL")
	if opts.get("staff", false):
		part(arm_r, cyl_mesh(), WOOD, Vector3(0, -h * 0.25, h * 0.03), Vector3(h * 0.035, h * 1.0, h * 0.035))
		part(arm_r, torus_mesh(), WOOD, Vector3(0, h * 0.24, h * 0.07), Vector3(h * 0.12, h * 0.3, h * 0.12), Vector3(PI * 0.5, 0, 0))
	if opts.get("spear", false):
		part(arm_r, cyl_mesh(), WOOD, Vector3(0, -h * 0.2, 0.0), Vector3(h * 0.03, h * 1.3, h * 0.03))
		part(arm_r, cone_mesh(), Color(0.78, 0.78, 0.82), Vector3(0, h * 0.5, 0.0), Vector3(h * 0.06, h * 0.14, h * 0.06))
	if opts.get("harp", false):
		var harp: Node3D = harp_model(h * 0.4)
		harp.position = Vector3(0, -h * 0.26, h * 0.12)
		arm_l.add_child(harp)
	if opts.get("shield", false):
		part(arm_l, cyl_mesh(), BRONZE, Vector3(-h * 0.04, -h * 0.2, h * 0.04), Vector3(h * 0.34, h * 0.03, h * 0.34), Vector3(0, 0, PI * 0.5))
	if opts.get("sling", false):
		part(arm_r, sphere_mesh(), Color(0.45, 0.32, 0.2), Vector3(0, -h * 0.36, 0), Vector3.ONE * h * 0.06)
	if opts.get("arms_up", false):
		arms_up(root, 1.0)
	return root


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


## A small lyre: a wooden U frame with gold strings.
static func harp_model(size: float) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, cyl_mesh(), WOOD, Vector3(-size * 0.25, size * 0.5, 0), Vector3(size * 0.08, size, size * 0.08), Vector3(0, 0, 0.15))
	part(n, cyl_mesh(), WOOD, Vector3(size * 0.25, size * 0.5, 0), Vector3(size * 0.08, size, size * 0.08), Vector3(0, 0, -0.15))
	part(n, cyl_mesh(), WOOD, Vector3(0, size * 0.97, 0), Vector3(size * 0.08, size * 0.72, size * 0.08), Vector3(0, 0, PI * 0.5))
	part(n, box_mesh(), WOOD.darkened(0.2), Vector3(0, size * 0.05, 0), Vector3(size * 0.55, size * 0.12, size * 0.15))
	for i in 4:
		part(n, cyl_mesh(), Color(1.0, 0.9, 0.5), Vector3(-size * 0.14 + size * 0.093 * float(i), size * 0.5, 0), Vector3(size * 0.015, size * 0.85, size * 0.015))
	return n


# ---------------------------------------------------------------- animals

## A sheep (or a lamb with `lamb`): fleece body, dark face, four legs. Faces +z.
static func sheep(lamb: bool = false) -> Node3D:
	var s: float = 0.7 if lamb else 1.0
	var wool: Color = Color(1.0, 0.97, 0.86) if lamb else WOOL
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	part(body, sphere_mesh(), wool, Vector3(0, 0.32 * s, 0), Vector3(0.42, 0.34, 0.58) * s)
	part(body, sphere_mesh(), wool.darkened(0.05), Vector3(0, 0.44 * s, 0.05 * s), Vector3(0.3, 0.2, 0.4) * s)
	part(body, sphere_mesh(), DARK, Vector3(0, 0.4 * s, 0.33 * s), Vector3(0.17, 0.2, 0.22) * s)
	part(body, sphere_mesh(), wool, Vector3(0, 0.5 * s, 0.3 * s), Vector3(0.15, 0.08, 0.12) * s)
	part(body, sphere_mesh(), DARK, Vector3(-0.1 * s, 0.45 * s, 0.3 * s), Vector3(0.1, 0.04, 0.06) * s)
	part(body, sphere_mesh(), DARK, Vector3(0.1 * s, 0.45 * s, 0.3 * s), Vector3(0.1, 0.04, 0.06) * s)
	for p in [Vector3(-0.12, 0, 0.17), Vector3(0.12, 0, 0.17), Vector3(-0.12, 0, -0.17), Vector3(0.12, 0, -0.17)]:
		part(body, cyl_mesh(), DARK, Vector3(p.x * s, 0.09 * s, p.z * s), Vector3(0.05, 0.18, 0.05) * s)
	blob_shadow(root, 0.32 * s)
	return root


## A four-legged predator (jackal, wolf). Faces +z.
static func canine(c: Color, size: float) -> Node3D:
	var s: float = size
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	part(body, capsule_mesh(), c, Vector3(0, 0.32 * s, 0), Vector3(0.9, 0.62, 0.9) * s, Vector3(PI * 0.5, 0, 0))
	part(body, sphere_mesh(), c, Vector3(0, 0.46 * s, 0.33 * s), Vector3(0.24, 0.22, 0.24) * s)
	part(body, prism_mesh(), c.darkened(0.1), Vector3(0, 0.43 * s, 0.47 * s), Vector3(0.1, 0.1, 0.16) * s, Vector3(PI * 0.5, 0, 0))
	part(body, sphere_mesh(), DARK, Vector3(0, 0.44 * s, 0.55 * s), Vector3.ONE * 0.05 * s)
	part(body, cone_mesh(), c.darkened(0.15), Vector3(-0.07 * s, 0.6 * s, 0.3 * s), Vector3(0.07, 0.12, 0.05) * s)
	part(body, cone_mesh(), c.darkened(0.15), Vector3(0.07 * s, 0.6 * s, 0.3 * s), Vector3(0.07, 0.12, 0.05) * s)
	part(body, sphere_mesh(), Color(1.0, 0.85, 0.2), Vector3(-0.06 * s, 0.5 * s, 0.43 * s), Vector3.ONE * 0.035 * s)
	part(body, sphere_mesh(), Color(1.0, 0.85, 0.2), Vector3(0.06 * s, 0.5 * s, 0.43 * s), Vector3.ONE * 0.035 * s)
	part(body, capsule_mesh(), c.darkened(0.1), Vector3(0, 0.36 * s, -0.36 * s), Vector3(0.25, 0.35, 0.25) * s, Vector3(-0.9, 0, 0))
	for p in [Vector3(-0.09, 0, 0.18), Vector3(0.09, 0, 0.18), Vector3(-0.09, 0, -0.16), Vector3(0.09, 0, -0.16)]:
		part(body, cyl_mesh(), c.darkened(0.2), Vector3(p.x * s, 0.1 * s, p.z * s), Vector3(0.06, 0.22, 0.06) * s)
	blob_shadow(root, 0.32 * s)
	return root


## A lion: golden body, dark mane round the head, tufted tail. Faces +z.
static func lion() -> Node3D:
	var gold: Color = Color(0.95, 0.72, 0.3)
	var mane: Color = Color(0.6, 0.3, 0.1)
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	part(body, capsule_mesh(), gold, Vector3(0, 0.55, -0.05), Vector3(1.6, 1.4, 1.6), Vector3(PI * 0.5, 0, 0))
	part(body, sphere_mesh(), mane, Vector3(0, 0.82, 0.5), Vector3(0.78, 0.78, 0.55))
	part(body, sphere_mesh(), mane.lightened(0.15), Vector3(0, 0.95, 0.44), Vector3(0.6, 0.45, 0.4))
	part(body, sphere_mesh(), gold, Vector3(0, 0.8, 0.72), Vector3(0.44, 0.42, 0.4))
	part(body, sphere_mesh(), Color(0.98, 0.85, 0.6), Vector3(0, 0.72, 0.9), Vector3(0.24, 0.18, 0.18))
	part(body, sphere_mesh(), DARK, Vector3(0, 0.77, 0.99), Vector3(0.08, 0.06, 0.05))
	part(body, sphere_mesh(), DARK, Vector3(-0.1, 0.88, 0.9), Vector3.ONE * 0.06)
	part(body, sphere_mesh(), DARK, Vector3(0.1, 0.88, 0.9), Vector3.ONE * 0.06)
	for p in [Vector3(-0.2, 0, 0.35), Vector3(0.2, 0, 0.35), Vector3(-0.2, 0, -0.4), Vector3(0.2, 0, -0.4)]:
		part(body, cyl_mesh(), gold.darkened(0.08), Vector3(p.x, 0.2, p.z), Vector3(0.14, 0.42, 0.14))
	part(body, cyl_mesh(), gold, Vector3(0, 0.6, -0.75), Vector3(0.05, 0.6, 0.05), Vector3(-1.0, 0, 0))
	part(body, sphere_mesh(), mane, Vector3(0, 0.82, -1.0), Vector3.ONE * 0.14)
	blob_shadow(root, 0.7)
	return root


## A bear: big, dark and shaggy with a lighter snout. Faces +z.
static func bear() -> Node3D:
	var fur: Color = Color(0.36, 0.2, 0.1)
	var root: Node3D = Node3D.new()
	var body: Node3D = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	part(body, sphere_mesh(), fur, Vector3(0, 0.75, 0), Vector3(1.2, 1.05, 1.75))
	part(body, sphere_mesh(), fur.lightened(0.08), Vector3(0, 1.0, -0.1), Vector3(0.9, 0.6, 1.1))
	part(body, sphere_mesh(), fur, Vector3(0, 1.0, 0.95), Vector3(0.62, 0.58, 0.6))
	part(body, sphere_mesh(), Color(0.8, 0.64, 0.45), Vector3(0, 0.92, 1.25), Vector3(0.3, 0.24, 0.3))
	part(body, sphere_mesh(), DARK, Vector3(0, 0.97, 1.4), Vector3(0.12, 0.09, 0.08))
	part(body, sphere_mesh(), fur, Vector3(-0.22, 1.3, 0.9), Vector3.ONE * 0.2)
	part(body, sphere_mesh(), fur, Vector3(0.22, 1.3, 0.9), Vector3.ONE * 0.2)
	part(body, sphere_mesh(), DARK, Vector3(-0.13, 1.08, 1.2), Vector3.ONE * 0.07)
	part(body, sphere_mesh(), DARK, Vector3(0.13, 1.08, 1.2), Vector3.ONE * 0.07)
	for p in [Vector3(-0.35, 0, 0.5), Vector3(0.35, 0, 0.5), Vector3(-0.35, 0, -0.55), Vector3(0.35, 0, -0.55)]:
		part(body, cyl_mesh(), fur.darkened(0.15), Vector3(p.x, 0.25, p.z), Vector3(0.28, 0.55, 0.28))
	blob_shadow(root, 0.95)
	return root


# ---------------------------------------------------------------- props

## A sling stone (a small grey pebble).
static func pebble(radius: float = 0.09) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, sphere_mesh(), Color(0.72, 0.72, 0.75), Vector3.ZERO, Vector3(1.0, 0.85, 0.95) * radius * 2.0)
	return n


## A boulder: a few squashed grey spheres.
static func boulder(size: float, c: Color = STONE_GREY) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, sphere_mesh(), c, Vector3(0, size * 0.35, 0), Vector3(1.0, 0.75, 0.85) * size)
	part(n, sphere_mesh(), c.lightened(0.1), Vector3(size * 0.25, size * 0.25, size * 0.2), Vector3(0.6, 0.5, 0.55) * size)
	part(n, sphere_mesh(), c.darkened(0.12), Vector3(-size * 0.3, size * 0.2, -size * 0.1), Vector3(0.55, 0.45, 0.5) * size)
	return n


## A round tree: trunk and three leafy balls. `h` is the full height.
static func tree(h: float, leaves: Color = Color(0.22, 0.47, 0.22)) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, cyl_mesh(), Color(0.4, 0.27, 0.15), Vector3(0, h * 0.28, 0), Vector3(h * 0.08, h * 0.56, h * 0.08))
	var crown: Node3D = Node3D.new()
	crown.name = "Crown"
	n.add_child(crown)
	part(crown, sphere_mesh(), leaves, Vector3(0, h * 0.7, 0), Vector3.ONE * h * 0.55)
	part(crown, sphere_mesh(), leaves.darkened(0.08), Vector3(-h * 0.17, h * 0.6, h * 0.05), Vector3.ONE * h * 0.38)
	part(crown, sphere_mesh(), leaves.lightened(0.08), Vector3(h * 0.17, h * 0.62, -h * 0.03), Vector3.ONE * h * 0.38)
	return n


## A cypress-like tall tree (for variety in the scenery).
static func cypress(h: float) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, cyl_mesh(), Color(0.38, 0.26, 0.15), Vector3(0, h * 0.1, 0), Vector3(h * 0.06, h * 0.2, h * 0.06))
	part(n, sphere_mesh(), Color(0.17, 0.35, 0.2), Vector3(0, h * 0.55, 0), Vector3(h * 0.26, h * 0.9, h * 0.26))
	return n


## A thorn bush: dark green ball with spiky brown thorns.
static func bush(size: float, c: Color = Color(0.2, 0.4, 0.2)) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, sphere_mesh(), c, Vector3(0, size * 0.35, 0), Vector3(1.0, 0.7, 1.0) * size)
	part(n, sphere_mesh(), c.lightened(0.1), Vector3(size * 0.2, size * 0.45, size * 0.1), Vector3(0.6, 0.5, 0.6) * size)
	return n


## A flat-roofed mud-brick house with a dark door on +z.
static func house(w: float, h: float, d: float, wall: Color = Color(0.78, 0.68, 0.5)) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, box_mesh(), wall, Vector3(0, h * 0.5, 0), Vector3(w, h, d))
	part(n, box_mesh(), wall.darkened(0.15), Vector3(0, h + 0.04, 0), Vector3(w * 1.06, 0.08, d * 1.06))
	part(n, box_mesh(), Color(0.3, 0.2, 0.14), Vector3(0, h * 0.3, d * 0.5 + 0.01), Vector3(w * 0.22, h * 0.6, 0.04))
	part(n, box_mesh(), Color(0.22, 0.17, 0.15), Vector3(w * 0.3, h * 0.65, d * 0.5 + 0.01), Vector3(w * 0.12, h * 0.14, 0.04))
	return n


## A goat-hair tent: a dark ridge roof on posts.
static func tent(size: float, c: Color = Color(0.35, 0.27, 0.22)) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, prism_mesh(), c, Vector3(0, size * 0.35, 0), Vector3(size * 1.3, size * 0.7, size), Vector3(0, PI * 0.5, 0))
	part(n, box_mesh(), c.darkened(0.4), Vector3(0, size * 0.18, size * 0.5), Vector3(size * 0.25, size * 0.36, 0.02))
	return n


## A clay jar.
static func jar(size: float, c: Color = Color(0.62, 0.4, 0.25)) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, sphere_mesh(), c, Vector3(0, size * 0.4, 0), Vector3(0.8, 0.8, 0.8) * size)
	part(n, cyl_mesh(), c.darkened(0.1), Vector3(0, size * 0.85, 0), Vector3(0.3, 0.25, 0.3) * size)
	return n


## A thrown spear lying along +x with its point at -x (the 2D spears point left).
static func spear(length: float) -> Node3D:
	var n: Node3D = Node3D.new()
	part(n, cyl_mesh(), WOOD, Vector3(length * 0.5, 0, 0), Vector3(0.04, length, 0.04), Vector3(0, 0, PI * 0.5))
	part(n, cone_mesh(), Color(0.8, 0.8, 0.85), Vector3(-0.08, 0, 0), Vector3(0.1, 0.25, 0.1), Vector3(0, 0, PI * 0.5))
	return n


## A glowing orb (harp notes, stars, gold light, lamps).
static func orb(radius: float, c: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = sphere_mesh()
	m.material_override = mat(c, true)
	m.scale = Vector3.ONE * radius * 2.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


## A flat mesh lying on the ground through `points` (already in 3D, y ignored), triangulated.
static func ground_poly(points: PackedVector3Array, c: Color, lift: float = 0.01) -> MeshInstance3D:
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
	var material: StandardMaterial3D = mat(c).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m
