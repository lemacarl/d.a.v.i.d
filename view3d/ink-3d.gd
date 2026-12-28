class_name Ink3D
extends RefCounted
## The drawn look of the 3D view: materials, light, and the mesh builder. Every solid model is one mesh
## per moving part with its paint, its creases and its ink outline inside it, so a person costs a few
## draw calls instead of the thirty that loose primitives took.
##
## Outlines are "shells": each shape is stored twice, the second time inside out. The shader pushes the
## shell a few pixels outward, and what shows past the shape is the pen line.

const HATCH: Texture2D = preload("res://view3d/ink-hatch.png")
const MARKS: Texture2D = preload("res://view3d/ink-ground.png")
const INK_SHADER: Shader = preload("res://view3d/ink.gdshader")
const SHADOW_SHADER: Shader = preload("res://view3d/ink-shadow.gdshader")
const GLASS_SHADER: Shader = preload("res://view3d/ink-glass.gdshader")
const GROUND_SHADER: Shader = preload("res://view3d/ink-ground.gdshader")
const MAX_LAMPS: int = 6
## Paper is bright: the washes take more light than solid paint would.
const SUN_GAIN: float = 1.25
const AMBIENT_GAIN: float = 1.7

static var _ink: ShaderMaterial = null
static var _shadow: ShaderMaterial = null
static var _grounds: Dictionary = {}
static var _shapes: Dictionary = {}
static var _meshes: Dictionary = {}


# ---------------------------------------------------------------- materials

## The one material of all solid models.
static func material() -> ShaderMaterial:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = INK_SHADER
		_ink.set_shader_parameter(&"hatch", HATCH)
	return _ink


## The hatched shadow on the ground.
static func shadow_material() -> ShaderMaterial:
	if _shadow == null:
		_shadow = ShaderMaterial.new()
		_shadow.shader = SHADOW_SHADER
		_shadow.set_shader_parameter(&"hatch", HATCH)
	return _shadow


## A ground, floor, wall or water material. `kind`: &"grass", &"earth", &"plain" or &"water"; with none,
## green ground is grass and the rest is earth.
static func ground(c: Color, kind: StringName = &"") -> ShaderMaterial:
	if kind == &"":
		kind = &"grass" if c.g > c.r and c.g > c.b else &"earth"
	var key: String = "%s|%s" % [c.to_html(false), kind]
	if _grounds.has(key):
		return _grounds[key]
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter(&"marks", MARKS)
	m.set_shader_parameter(&"paint", Vector3(c.r, c.g, c.b))
	var pen: Vector4 = Vector4(0, 1, 0, 0)
	match kind:
		&"grass":
			pen = Vector4(1, 0, 0, 0)
		&"plain":
			pen = Vector4(0, 0, 0, 0)
		&"water":
			pen = Vector4(0, 0, 0, 0.8)
			m.set_shader_parameter(&"flow", -0.06)
	m.set_shader_parameter(&"pen", pen)
	_grounds[key] = m
	return m


## Plain bright paint without light or pen. It is multiplied by vertex colours, if the mesh has them.
static func bare(c: Color) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GROUND_SHADER
	m.set_shader_parameter(&"marks", MARKS)
	m.set_shader_parameter(&"paint", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter(&"bare", 1.0)
	return m


## See-through paint. `glow` adds light to what is behind it; `soft` fades out from the middle of a quad.
static func glass(c: Color, glow: bool = false, soft: bool = false) -> ShaderMaterial:
	var m: ShaderMaterial = ShaderMaterial.new()
	m.shader = GLASS_SHADER
	m.set_shader_parameter(&"paint", c)
	m.set_shader_parameter(&"glow", 1.0 if glow else 0.0)
	m.set_shader_parameter(&"soft", 1.0 if soft else 0.0)
	return m


# ---------------------------------------------------------------- light

static func _lin(c: Color, energy: float) -> Vector3:
	# Tinted light on paper is gentle: a third of it stays white.
	var l: Color = c.srgb_to_linear().lerp(Color.WHITE * c.srgb_to_linear().get_luminance(), 0.33)
	return Vector3(l.r, l.g, l.b) * energy


## Sends a sun, an ambient light and the pen colour to every ink material.
static func set_light(sun: DirectionalLight3D, ambient: Color, ambient_energy: float) -> void:
	RenderingServer.global_shader_parameter_set(&"ink_sun_dir", sun.basis.z.normalized())
	RenderingServer.global_shader_parameter_set(&"ink_sun", _lin(sun.light_color, sun.light_energy * SUN_GAIN))
	RenderingServer.global_shader_parameter_set(&"ink_ambient", _lin(ambient, ambient_energy * AMBIENT_GAIN))


static func set_ground_tile(tiles_per_m: float) -> void:
	RenderingServer.global_shader_parameter_set(&"ink_ground_tile", tiles_per_m)


## Sends the lamps (at most MAX_LAMPS) to every ink material.
static func set_lamps(lamps: Array[OmniLight3D]) -> void:
	var n: int = mini(lamps.size(), MAX_LAMPS)
	RenderingServer.global_shader_parameter_set(&"ink_lamp_count", n)
	if n == 0:
		return
	for i in MAX_LAMPS:
		var pos: Vector4 = Vector4(0, 0, 0, 1)
		var col: Vector3 = Vector3.ZERO
		if i < n:
			var l: OmniLight3D = lamps[i]
			var p: Vector3 = l.global_position
			pos = Vector4(p.x, p.y, p.z, 1.0 / l.omni_range)
			col = _lin(l.light_color, l.light_energy) if l.is_visible_in_tree() else Vector3.ZERO
		RenderingServer.global_shader_parameter_set(StringName("ink_lamp_pos%d" % i), pos)
		RenderingServer.global_shader_parameter_set(StringName("ink_lamp_col%d" % i), col)


# ---------------------------------------------------------------- models

## Draw small detail (eyelids, ears, sandal straps)? Off for the field camera, which is too far to see it.
static var fine: bool = true


## The mesh called `key`: `maker` draws its shape into a Pen the first time, and `paint` maps the shape's
## paint names to colours. Shapes and painted meshes are kept, so a crowd shares them.
static func mesh(key: String, maker: Callable, paint: Dictionary = {}) -> ArrayMesh:
	if not _shapes.has(key):
		var pen: Pen = Pen.new()
		maker.call(pen)
		_shapes[key] = pen
	# Only the paints this shape uses tell two meshes apart: people in different robes share their legs.
	var full: String = key
	for k in (_shapes[key] as Pen).paints:
		full += "|" + (paint.get(k, Color.MAGENTA) as Color).to_html(false)
	if _meshes.has(full):
		return _meshes[full]
	var m: ArrayMesh = (_shapes[key] as Pen).painted(paint)
	_meshes[full] = m
	return m


## A node showing `m`. With `shadow` it also throws a hatched shadow on the ground: a child that draws the
## bare shape (no paint, no outline) pressed flat.
static func instance(m: Mesh, shadow: bool = false) -> MeshInstance3D:
	var i: MeshInstance3D = _plain_instance(m, material())
	if shadow and m.has_meta(&"shadow"):
		i.add_child(_plain_instance(m.get_meta(&"shadow") as Mesh, shadow_material()))
	return i


static func _plain_instance(m: Mesh, mat: Material) -> MeshInstance3D:
	var i: MeshInstance3D = MeshInstance3D.new()
	i.mesh = m
	i.material_override = mat
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


## Draws shapes into one mesh. Paints are a Color, or a name that `painted` looks up.
class Pen extends RefCounted:
	var _v: PackedVector3Array = PackedVector3Array()
	var _n: PackedVector3Array = PackedVector3Array()
	var _uv: PackedVector2Array = PackedVector2Array()
	var _uv2: PackedVector2Array = PackedVector2Array()
	var _idx: PackedInt32Array = PackedInt32Array()
	var _runs: Array = []
	var _shadow_mesh: ArrayMesh = null
	## The paint names this shape looks up, in the order first used.
	var paints: Array[StringName] = []
	## A simpler shape that throws the shadow, when the drawn one has more detail than a shadow needs.
	var cast: Pen = null
	## Everything drawn is first placed by this (to put a whole arm or head on a body).
	var at: Transform3D = Transform3D.IDENTITY
	# The outline shells go after all paint, so the painted surface hides most of them early.
	var _sv: PackedVector3Array = PackedVector3Array()
	var _sn: PackedVector3Array = PackedVector3Array()
	var _sidx: PackedInt32Array = PackedInt32Array()

	func painted(paint: Dictionary) -> ArrayMesh:
		var cols: PackedColorArray = PackedColorArray()
		for r in _runs:
			var c: Color = r[0] if r[0] is Color else paint.get(r[0], Color.MAGENTA)
			var part: PackedColorArray = PackedColorArray()
			part.resize(int(r[1]))
			part.fill(c)
			cols.append_array(part)
		var shell: int = _sv.size()
		var base: int = _v.size()
		var v: PackedVector3Array = _v + _sv
		cols.resize(v.size())
		var blank: PackedVector2Array = PackedVector2Array()
		blank.resize(shell)
		var mark: PackedVector2Array = PackedVector2Array()
		mark.resize(shell)
		mark.fill(Vector2(1, 0))
		var idx: PackedInt32Array = _idx.duplicate()
		var first: int = idx.size()
		idx.resize(first + _sidx.size())
		for i in _sidx.size():
			idx[first + i] = _sidx[i] + base
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = _n + _sn
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_TEX_UV] = _uv + blank
		a[Mesh.ARRAY_TEX_UV2] = _uv2 + mark
		a[Mesh.ARRAY_INDEX] = idx
		var m: ArrayMesh = ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		if _shadow_mesh == null:
			var b: Array = []
			b.resize(Mesh.ARRAY_MAX)
			var from: Pen = cast if cast != null else self
			b[Mesh.ARRAY_VERTEX] = from._v
			b[Mesh.ARRAY_INDEX] = from._idx
			_shadow_mesh = ArrayMesh.new()
			_shadow_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		m.set_meta(&"shadow", _shadow_mesh)
		return m

	## A body turned on a bent axis: `rings` are [centre: Vector3, rx, rd, fold, open, crease] (the last
	## three optional). Rings lie across y (`rd` = depth along z), or with `along_z` across z (`rd` =
	## height along y). `folds` pleats run along it, `fold` deep on each ring, with the pen drawn in the
	## valleys (`segs` must be 2 or 4 times `folds`). `open` leaves out that angle to each side of the front (hair, cloaks). `scribble` marks
	## leaves, wool and fur. Ends are closed.
	func loft(paint: Variant, rings: Array, segs: int = 10, folds: int = 0, along_z: bool = false, scribble: bool = false, outline: bool = true, xf: Transform3D = Transform3D.IDENTITY) -> void:
		var rows: int = rings.size()
		var cols: int = segs + 1
		var v: PackedVector3Array = PackedVector3Array()
		var uv: PackedVector2Array = PackedVector2Array()
		var uv2: PackedVector2Array = PackedVector2Array()
		var kind: float = -1.0 if scribble else 0.0
		var run: float = 0.0
		var girth: float = 0.0
		for r in rings:
			girth = maxf(girth, (float(r[1]) + float(r[2])) * PI)
		for i in rows:
			var r: Array = rings[i]
			var c: Vector3 = r[0]
			var fold: float = float(r[3]) if r.size() > 3 else 0.0
			var gap: float = float(r[4]) if r.size() > 4 else 0.0
			var crease: float = float(r[5]) if r.size() > 5 else 0.0
			if i > 0:
				run += c.distance_to(rings[i - 1][0])
			for k in cols:
				var u: float = float(k) / float(segs)
				var a: float = lerpf(gap, TAU - gap, u)
				if gap == 0.0 and folds > 0 and not scribble:
					a += 0.3 * float(i) / float(folds) # cloth twists a little as it falls
				var f: float = 1.0
				var ink: float = crease
				if folds > 0 and fold > 0.0:
					# Scribbled lumps sit staggered like fleece; pleats run straight and get a pen line.
					var w: float = cos(u * TAU * float(folds) + (PI * float(i % 2) if scribble else 0.0))
					f += w * fold
					if not scribble:
						ink = maxf(ink, clampf(-w * (0.45 + fold * 9.0), 0.0, 1.0))
				var x: float = sin(a) * float(r[1]) * f
				var d: float = cos(a) * float(r[2]) * f
				v.append(c + (Vector3(x, d, 0) if along_z else Vector3(x, 0, d)))
				uv.append(Vector2(u * girth, run))
				uv2.append(Vector2(kind, ink))
		var idx: PackedInt32Array = PackedInt32Array()
		var n: PackedVector3Array = PackedVector3Array()
		n.resize(v.size())
		# Rings may run either way along the axis: keep the painted side outward.
		var axis: Vector3 = Vector3(rings[rows - 1][0]) - Vector3(rings[0][0])
		var flip: bool = (axis.z if along_z else axis.y) > 0.0
		idx.resize((rows - 1) * segs * 6)
		var at_idx: int = 0
		for i in rows - 1:
			for k in segs:
				var a: int = i * cols + k
				var b: int = a + cols
				var one: int = b if along_z != flip else a + 1
				var two: int = a + 1 if along_z != flip else b
				idx[at_idx] = a
				idx[at_idx + 1] = one
				idx[at_idx + 2] = two
				idx[at_idx + 3] = a + 1
				idx[at_idx + 4] = b if along_z != flip else b + 1
				idx[at_idx + 5] = b + 1 if along_z != flip else b
				at_idx += 6
				var fn: Vector3 = (v[b + 1] - v[a]).cross(v[b] - v[a + 1])
				if along_z == flip:
					fn = -fn
				n[a] += fn
				n[a + 1] += fn
				n[b] += fn
				n[b + 1] += fn
		for i in rows:
			# The seam (when closed) is one line of points stored twice.
			if (float(rings[i][4]) if rings[i].size() > 4 else 0.0) == 0.0:
				var s: Vector3 = n[i * cols] + n[i * cols + segs]
				n[i * cols] = s
				n[i * cols + segs] = s
		for i in n.size():
			n[i] = n[i].normalized()
		for end in [0, rows - 1]:
			if float(rings[end][1]) < 0.004:
				continue
			var hub: int = v.size()
			var out: Vector3 = (Vector3(rings[end][0]) - Vector3(rings[1 if end == 0 else rows - 2][0])).normalized()
			v.append(rings[end][0])
			n.append(out)
			uv.append(Vector2.ZERO)
			uv2.append(Vector2(kind, 0.0))
			for k in segs:
				var a: int = end * cols + k
				var fwd: bool = (v[a + 1] - v[hub]).cross(v[a] - v[hub]).dot(out) < 0.0
				idx.append_array(PackedInt32Array([hub, a + 1, a] if fwd else [hub, a, a + 1]))
		_add(paint, v, n, uv, uv2, idx, xf)
		if outline:
			_shell(v, n, idx, xf)

	## A round lump: a loft of 6 rings, for heads of leaves, wool, stones and small things.
	func ball(paint: Variant, pos: Vector3, size: Vector3, segs: int = 8, outline: bool = true, bumps: float = 0.0, scribble: bool = false, rot: Vector3 = Vector3.ZERO, folds: int = 4) -> void:
		var rings: Array = []
		var rows: int = 4 if segs <= 6 else (5 if segs <= 12 else 7)
		for i in rows:
			var t: float = PI * float(i) / float(rows - 1)
			var r: float = sin(t) * 0.5
			rings.append([Vector3(0, -cos(t) * size.y * 0.5, 0), size.x * r, size.z * r, bumps])
		rings[0][1] = 0.001
		rings[0][2] = 0.001
		rings[rows - 1][1] = 0.001
		rings[rows - 1][2] = 0.001
		loft(paint, rings, segs, folds if bumps > 0.0 else 0, false, scribble, outline, Transform3D(Basis.from_euler(rot), pos))

	## A straight or tapering rod standing on y, centred at `pos`.
	func rod(paint: Variant, pos: Vector3, height: float, r0: float, r1: float, rot: Vector3 = Vector3.ZERO, segs: int = 6, outline: bool = true) -> void:
		loft(paint, [[Vector3(0, -height * 0.5, 0), r0, r0], [Vector3(0, height * 0.5, 0), maxf(r1, 0.001), maxf(r1, 0.001)]], segs, 0, false, false, outline, Transform3D(Basis.from_euler(rot), pos))

	## A block centred at `pos`. `taper` narrows its top (1 = straight).
	func box(paint: Variant, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO, outline: bool = true, taper: Vector2 = Vector2.ONE, shell: bool = true) -> void:
		var h: Vector3 = size * 0.5
		var c: PackedVector3Array = PackedVector3Array()
		for y in [-1.0, 1.0]:
			var k: Vector2 = taper if y > 0.0 else Vector2.ONE
			for p in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				c.append(Vector3(p.x * h.x * k.x, y * h.y, p.y * h.z * k.y))
		hexa(paint, c, Transform3D(Basis.from_euler(rot), pos), outline, null, shell)

	## A solid with 8 corners: the 4 lower ones, then the 4 above them, each going round
	## (-x -z), (+x -z), (+x +z), (-x +z). Its edges are drawn when it has an `outline`; without a `shell`
	## only the edges that face the viewer are.
	func hexa(paint: Variant, c: PackedVector3Array, xf: Transform3D = Transform3D.IDENTITY, outline: bool = true, top: Variant = null, shell: bool = true) -> void:
		var mid: Vector3 = Vector3.ZERO
		for p in c:
			mid += p * 0.125
		var faces: Array = [[4, 5, 6, 7], [3, 2, 1, 0], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
		for fi in faces.size():
			var f: Array = faces[fi]
			var v: PackedVector3Array = PackedVector3Array([c[f[0]], c[f[1]], c[f[2]], c[f[3]]])
			var nn: Vector3 = (v[2] - v[0]).cross(v[1] - v[3])
			if nn.length_squared() < 0.0000001:
				continue
			nn = nn.normalized()
			if nn.dot((v[0] + v[2]) * 0.5 - mid) < 0.0:
				nn = -nn
			var uv: PackedVector2Array = PackedVector2Array()
			for p in v:
				uv.append(Vector2(p.x, p.z) if absf(nn.y) > 0.7 else (Vector2(p.x, p.y) if absf(nn.z) > 0.7 else Vector2(p.z, p.y)))
			var up: bool = (v[1] - v[0]).cross(v[2] - v[0]).dot(nn) < 0.0
			# A middle point lets the pen run along all four edges.
			v.append((v[0] + v[1] + v[2] + v[3]) * 0.25)
			uv.append((uv[0] + uv[1] + uv[2] + uv[3]) * 0.25)
			var e: Vector2 = Vector2(0, 1.0 if outline else 0.0)
			_add(top if top != null and fi == 0 else paint, v, PackedVector3Array([nn, nn, nn, nn, nn]), uv, PackedVector2Array([e, e, e, e, Vector2.ZERO]), PackedInt32Array([0, 1, 4, 1, 2, 4, 2, 3, 4, 3, 0, 4] if up else [1, 0, 4, 2, 1, 4, 3, 2, 4, 0, 3, 4]), xf)
		if outline and shell:
			var n: PackedVector3Array = PackedVector3Array()
			for p in c:
				n.append((p - mid).normalized())
			var idx: PackedInt32Array = PackedInt32Array()
			for f in faces:
				var fn: Vector3 = (c[f[1]] - c[f[0]]).cross(c[f[2]] - c[f[0]])
				var outward: bool = fn.dot(c[f[0]] - mid) < 0.0
				idx.append_array(PackedInt32Array([f[0], f[1], f[2], f[0], f[2], f[3]] if outward else [f[0], f[2], f[1], f[0], f[3], f[2]]))
			_shell(c, n, idx, xf)

	## A ring (torus) lying flat, or turned by `rot`.
	func hoop(paint: Variant, pos: Vector3, radius: Vector2, thick: float, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> void:
		var v: PackedVector3Array = PackedVector3Array()
		var n: PackedVector3Array = PackedVector3Array()
		var uv: PackedVector2Array = PackedVector2Array()
		var uv2: PackedVector2Array = PackedVector2Array()
		var idx: PackedInt32Array = PackedInt32Array()
		var sides: int = 5
		for i in segs + 1:
			var a: float = TAU * float(i) / float(segs)
			for k in sides + 1:
				var b: float = TAU * float(k) / float(sides)
				var out: Vector3 = Vector3(cos(a), 0, sin(a))
				var nn: Vector3 = out * cos(b) + Vector3.UP * sin(b)
				v.append(Vector3(out.x * radius.x, 0, out.z * radius.y) + nn * thick)
				n.append(nn)
				uv.append(Vector2(float(i) / float(segs) * TAU * radius.x, float(k) * thick))
				uv2.append(Vector2.ZERO)
		for i in segs:
			for k in sides:
				var a: int = i * (sides + 1) + k
				var b: int = a + sides + 1
				idx.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
		var xf: Transform3D = Transform3D(Basis.from_euler(rot), pos)
		_add(paint, v, n, uv, uv2, idx, xf)
		_shell(v, n, idx, xf)

	## A range of far hills `width` wide along x, up to `height` high, with a drawn crest. `seed_at` picks
	## its outline.
	func ridge(paint: Variant, width: float, height: float, depth: float, seed_at: float) -> void:
		var steps: int = 64
		var rows: Array[Vector2] = [Vector2(1.0, 0.0), Vector2(0.72, 0.3), Vector2(0.3, 0.7), Vector2(0.0, 1.0)]
		var v: PackedVector3Array = PackedVector3Array()
		var n: PackedVector3Array = PackedVector3Array()
		var uv: PackedVector2Array = PackedVector2Array()
		var uv2: PackedVector2Array = PackedVector2Array()
		var idx: PackedInt32Array = PackedInt32Array()
		var crest: Callable = func(u: float) -> float:
			var a: float = u * 9.0 + seed_at
			return height * (0.55 + 0.24 * sin(a) + 0.13 * sin(a * 2.3 + 1.0) + 0.06 * sin(a * 5.9 + 2.0) + 0.02 * sin(a * 17.0))
		for i in steps + 1:
			var u: float = float(i) / float(steps)
			var h: float = crest.call(u)
			var slope: float = (float(crest.call(u + 0.01)) - h) / (width * 0.01)
			for r in rows.size():
				var spur: float = sin(u * 60.0 + seed_at + float(r)) * 0.12
				v.append(Vector3((u - 0.5) * width, h * rows[r].x, depth * (rows[r].y + (spur if r == 1 or r == 2 else 0.0))))
				n.append(Vector3(-slope * 2.2 + spur * 4.0, 0.7, 0.6).normalized())
				uv.append(Vector2(u * width, float(r) * height * 0.4))
				uv2.append(Vector2(0, 1.0 if r == 0 else 0.0))
		for i in steps:
			for r in rows.size() - 1:
				var a: int = i * rows.size() + r
				var b: int = a + rows.size()
				idx.append_array(PackedInt32Array([a, b, a + 1, b, b + 1, a + 1]))
		_add(paint, v, n, uv, uv2, idx, Transform3D.IDENTITY)

	func _add(paint: Variant, v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array, idx: PackedInt32Array, xf: Transform3D) -> void:
		var base: int = _v.size()
		var full: Transform3D = at * xf
		_v.append_array(full * v)
		_n.append_array(Transform3D(full.basis, Vector3.ZERO) * n)
		_uv.append_array(uv)
		_uv2.append_array(uv2)
		var first: int = _idx.size()
		_idx.resize(first + idx.size())
		for i in idx.size():
			_idx[first + i] = idx[i] + base
		_runs.append([paint, v.size()])
		if not paint is Color and not paints.has(StringName(paint)):
			paints.append(StringName(paint))

	func _shell(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, xf: Transform3D) -> void:
		var base: int = _sv.size()
		var full: Transform3D = at * xf
		_sv.append_array(full * v)
		_sn.append_array(Transform3D(full.basis, Vector3.ZERO) * n)
		var first: int = _sidx.size()
		_sidx.resize(first + idx.size())
		for i in range(0, idx.size(), 3):
			_sidx[first + i] = idx[i] + base
			_sidx[first + i + 1] = idx[i + 2] + base
			_sidx[first + i + 2] = idx[i + 1] + base
