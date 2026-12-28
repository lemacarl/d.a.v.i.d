class_name Sets3D
extends RefCounted
## Camera, light and scenery for each stage of the 3D view, plus the small dioramas shown behind
## cutscene lines (the valley of Elah, Saul's tent, Jonathan's field...). Scenery never stands on the
## play field itself: it frames the field or sits behind the line where play happens. Nothing here
## reads or changes a rule.

## The standard field camera (top-down three-quarter view of the 1920 x 1080 play plane).
const FIELD_FOV: float = 34.0
const FIELD_PITCH: float = 40.0
const FIELD_DIST: float = 19.0


static func build(view: View3D, stage: Node) -> void:
	var def: StageDef = stage.get("def") as StageDef
	var key: String = StageHost._scene_key(def) if def != null else "cutscene"
	var id: String = str(def.id) if def != null else ""
	view.look_key = StringName(key)
	match key:
		"cutscene":
			view.set_camera_horizon(45.0, 430.0, 1.7)
			look(view, &"day")
			sky(view, view.scenery, Color(0.5, 0.66, 0.88), Color(0.95, 0.86, 0.68))
			ground_plane(view.scenery, Color(0.4, 0.58, 0.3))
			# Lines often come before the first visual cue: open on the cutscene's own diorama.
			var first: StringName = opening_kind(def)
			if first != &"":
				show_diorama(view, first)
		"protect-flock", "boss":
			field_camera(view)
			look(view, &"night")
			pasture(view, Color(0.2, 0.3, 0.2), id.contains("bear"))
		"goliath":
			view.set_camera(40.0, 26.0, 18.0)
			look(view, &"day")
			ground_plane(view.scenery, Color(0.5, 0.45, 0.3))
			elah(view, view.scenery)
		"ziklag":
			field_camera(view)
			look(view, &"smoke")
			ground_plane(view.scenery, Color(0.4, 0.34, 0.28))
			ziklag(view)
		"rhythm":
			if def != null and def.param_string("inputs") == "arrows":
				view.set_camera_horizon(45.0, 600.0, 2.0)
				look(view, &"day")
			else:
				view.set_camera_horizon(45.0, 380.0, 1.7)
				look(view, &"interior")
		"stealth":
			field_camera(view)
			if id.contains("en-gedi"):
				look(view, &"cave")
				ground_plane(view.scenery, Color(0.16, 0.13, 0.13))
				cave_walls(view)
			elif def != null and def.param_string("layout", "") == "streets":
				look(view, &"night")
				ground_plane(view.scenery, Color(0.2, 0.19, 0.2))
				border(view, &"night-town")
			elif id.contains("camp") or id.contains("well"):
				look(view, &"night")
				ground_plane(view.scenery, Color(0.17, 0.2, 0.17))
				border(view, &"night-camp")
			else:
				look(view, &"day")
				ground_plane(view.scenery, Color(0.3, 0.46, 0.27))
				border(view, &"brook")
		"survival-camp":
			field_camera(view)
			look(view, &"dusk" if def != null and def.param_int("day", 1) == 3 else &"day")
			ground_plane(view.scenery, Color(0.5, 0.45, 0.33))
			border(view, &"wilderness")
		"maze":
			view.set_camera(40.0, 74.0, 14.5)
			look(view, &"underground")
			ground_plane(view.scenery, Color(0.16, 0.14, 0.16))
		"patience":
			view.set_camera_horizon(45.0, 470.0, 2.2)
			look(view, &"dawn")
			sky(view, view.scenery, Color(0.5, 0.62, 0.82), Color(0.98, 0.85, 0.62))
			far_hills(view, view.scenery, Color(0.55, 0.6, 0.5), Color(0.42, 0.52, 0.36))
			ground_plane(view.scenery, Color(0.36, 0.5, 0.28))
		"search":
			view.set_camera(42.0, 42.0, 16.0)
			look(view, &"day")
			if def != null and def.param_bool("soldiers", false):
				# Israel's camp in the valley of Elah (2.2 camp): tents and armies on the hills.
				ground_plane(view.scenery, Color(0.55, 0.5, 0.36))
				sky(view, view.scenery, Color(0.55, 0.7, 0.9), Color(0.96, 0.88, 0.7))
				elah(view, view.scenery)
			else:
				ground_plane(view.scenery, Color(0.6, 0.53, 0.38))
				village(view)
		"delivery":
			field_camera(view)
			look(view, &"day")
			ground_plane(view.scenery, Color(0.32, 0.5, 0.28))
			border(view, &"road")
		_:
			field_camera(view)
			look(view, &"day")
			ground_plane(view.scenery, Color(0.35, 0.5, 0.3))


static func field_camera(view: View3D) -> void:
	view.set_camera(FIELD_FOV, FIELD_PITCH, FIELD_DIST)


## A visual cue of the stage (from its backdrop). Cutscene cues pick a diorama and a light.
static func on_cue(view: View3D, cue: String) -> void:
	if view.look_key != &"cutscene":
		return
	var scene_cue: bool = not StageUtil.scene_kind(cue).is_empty() or cue == "bethlehem-night-star"
	var kind: StringName = _diorama_kind(cue)
	if scene_cue:
		kind = &"none"
	if kind == &"":
		return
	show_diorama(view, kind)


## The diorama a cutscene opens on: a fixed kind for cutscenes that never cue one (or cue it late),
## else the kind of its first visual cue.
static func opening_kind(def: StageDef) -> StringName:
	if def == null:
		return &""
	match str(def.param_string("cutsceneId")):
		"2-4-saul":
			return &"tent"
		"3-4-nob":
			return &"nob"
		"4-2-hebron":
			return &"hebron"
		"4-8-ending":
			return &"palace-night"
	for b in def.cutscene_beats():
		if b is Dictionary and str((b as Dictionary).get("type", "")) == "visual":
			var cue: String = str((b as Dictionary).get("cue", ""))
			if not StageUtil.scene_kind(cue).is_empty() or cue == "bethlehem-night-star":
				return &""
			return _diorama_kind(cue)
	return &""


static func show_diorama(view: View3D, kind: StringName) -> void:
	var old: Node = view.scenery.get_node_or_null("Diorama")
	if old != null and StringName(old.get_meta(&"kind", &"")) == kind:
		return
	if old != null:
		old.free()
	var d: Node3D = Node3D.new()
	d.name = "Diorama"
	d.set_meta(&"kind", kind)
	view.scenery.add_child(d)
	# Night dioramas bring a night sky in place of the cutscene's day sky.
	var night: bool = kind == &"palace-night" or kind == &"end"
	var base: Node3D = view.scenery.get_node_or_null("Sky") as Node3D
	if base != null:
		base.visible = not night
	if night:
		sky(view, d, Color(0.03, 0.04, 0.14), Color(0.16, 0.18, 0.4))
	match kind:
		&"valley", &"valley-cheer":
			look(view, &"day")
			far_hills(view, d, Color(0.62, 0.62, 0.45), Color(0.5, 0.55, 0.36))
			army(view, d, Vector2(380, 600), Color(0.3, 0.4, 0.7), 14, kind == &"valley-cheer")
			army(view, d, Vector2(1540, 600), Color(0.6, 0.25, 0.2), 14, false)
		&"tent":
			look(view, &"interior")
			var t: Node3D = Kit3D.tent(9.0, Color(0.55, 0.42, 0.3))
			t.position = view.ground(Vector2(960, 560))
			t.rotation.y = 0.12
			d.add_child(t)
			var stand: Node3D = Kit3D.person({"height": 1.4, "robe": Color(0.55, 0.55, 0.6), "armor": Color(0.72, 0.62, 0.35), "hat": &"helmet", "shield": true})
			stand.position = view.ground(Vector2(1500, 720))
			d.add_child(stand)
			var saul: Node3D = Kit3D.person({"height": 1.45, "robe": Color(0.45, 0.2, 0.45), "trim": Color(0.85, 0.7, 0.3), "hat": &"crown", "beard": Color(0.82, 0.8, 0.76)})
			saul.position = view.ground(Vector2(760, 780))
			saul.rotation.y = 0.6
			d.add_child(saul)
			_add_david(view, d, Vector2(1140, 800), -0.6)
		&"nob":
			look(view, &"day")
			far_hills(view, d, Color(0.62, 0.6, 0.48), Color(0.5, 0.52, 0.38))
			var shrine: Node3D = Kit3D.house(6.0, 3.2, 4.0, Color(0.85, 0.8, 0.7))
			shrine.position = view.ground(Vector2(960, 520))
			d.add_child(shrine)
			var priest: Node3D = Kit3D.person({"height": 1.15, "robe": Color(0.95, 0.94, 0.9), "trim": Color(0.35, 0.4, 0.75), "hat": &"cap", "beard": Color(0.82, 0.8, 0.76)})
			priest.position = view.ground(Vector2(760, 780))
			priest.rotation.y = 0.6
			d.add_child(priest)
			_add_david(view, d, Vector2(1160, 800), -0.6, true)
		&"hebron":
			look(view, &"day")
			city(view, d, 560.0)
			var king: Node3D = Kit3D.person({"height": 1.2, "robe": Color(0.25, 0.4, 0.75), "trim": Color(0.85, 0.7, 0.3), "hat": &"crown"})
			king.position = view.ground(Vector2(960, 760))
			d.add_child(king)
			for i in 5:
				var elder: Node3D = Kit3D.person({"height": 1.1, "robe": Color(0.55, 0.45, 0.35).lightened(0.08 * i), "beard": Color(0.82, 0.8, 0.76), "hat": &"wrap", "staff": i % 2 == 0})
				var ex: float = 420.0 + 270.0 * i + (360.0 if i >= 2 else 0.0)
				elder.position = view.ground(Vector2(ex, 860))
				elder.rotation.y = PI + (0.5 if ex < 960.0 else -0.5)
				d.add_child(elder)
		&"field":
			look(view, &"day")
			far_hills(view, d, Color(0.55, 0.68, 0.55), Color(0.42, 0.6, 0.38))
			var stone: Node3D = Kit3D.boulder(2.4, Color(0.6, 0.58, 0.55))
			stone.position = view.ground(Vector2(560, 600))
			d.add_child(stone)
			for x in [150.0, 1780.0]:
				var tr: Node3D = Kit3D.tree(4.5)
				tr.position = view.ground(Vector2(x, 560))
				d.add_child(tr)
		&"march":
			look(view, &"day")
			far_hills(view, d, Color(0.65, 0.6, 0.48), Color(0.55, 0.5, 0.38))
			army(view, d, Vector2(760, 640), Color(0.5, 0.45, 0.3), 16, false)
			var donkey: Node3D = Kit3D.donkey(2.2)
			donkey.position = view.ground(Vector2(1350, 660))
			donkey.rotation.y = -PI * 0.5
			d.add_child(donkey)
			var abigail: Node3D = Kit3D.person({"height": 1.0, "robe": Color(0.55, 0.3, 0.5), "hat": &"veil", "hat_color": Color(0.9, 0.85, 0.75)})
			abigail.position = view.ground(Vector2(1350, 660)) + Vector3(0, 0.7, 0)
			d.add_child(abigail)
		&"town":
			look(view, &"day")
			city(view, d, 560.0)
			army(view, d, Vector2(960, 700), Color(0.75, 0.45, 0.55), 10, true)
		&"grey":
			look(view, &"overcast")
			far_hills(view, d, Color(0.45, 0.47, 0.5), Color(0.38, 0.4, 0.42))
			var runner: Node3D = Kit3D.person({"height": 1.1, "robe": Color(0.45, 0.38, 0.32)})
			runner.position = view.ground(Vector2(1300, 640))
			runner.rotation.y = -1.2
			d.add_child(runner)
		&"palace-night":
			look(view, &"night")
			city(view, d, 600.0, Color(0.4, 0.36, 0.34))
			for x in [500.0, 1420.0]:
				var lamp: Node3D = Node3D.new()
				lamp.position = view.ground(Vector2(x, 720))
				d.add_child(lamp)
				Kit3D.part(lamp, Kit3D.cyl_mesh(), Color(0.35, 0.28, 0.22), Vector3(0, 0.7, 0), Vector3(0.12, 1.4, 0.12))
				var fl: MeshInstance3D = Kit3D.orb(0.15, Color(1.0, 0.8, 0.4))
				fl.position = Vector3(0, 1.5, 0)
				lamp.add_child(fl)
				var ol: OmniLight3D = Sets3D.lamp()
				ol.light_color = Color(1.0, 0.75, 0.4)
				ol.light_energy = 1.5
				ol.omni_range = 6.0
				ol.position = Vector3(0, 1.6, 0.4)
				lamp.add_child(ol)
		&"end":
			look(view, &"night")
		_:
			look(view, &"day")


static func _add_david(view: View3D, d: Node3D, at: Vector2, turn: float, fugitive: bool = false) -> void:
	var david: Node3D = Kit3D.person({"height": 1.0, "robe": Color(0.25, 0.4, 0.75), "staff": true, "sling": true} if not fugitive else {"height": 1.0, "robe": Color(0.2, 0.34, 0.62), "armor": Color(0.42, 0.3, 0.2), "spear": true})
	david.position = view.ground(at)
	david.rotation.y = turn
	d.add_child(david)


static func _diorama_kind(cue: String) -> StringName:
	match cue:
		"elah-valley-armies", "two-armies-two-hills", "soldiers-step-back-afraid":
			return &"valley"
		"philistines-run-israel-cheers":
			return &"valley-cheer"
		"saul-armor-david-falls":
			return &"tent"
		"field-big-stone-jonathan", "arrow-lands-past-boy", "david-comes-out-hug":
			return &"field"
		"men-march-abigail-donkey":
			return &"march"
		"women-dance-tambourines":
			return &"town"
		"grey-sky-messenger":
			return &"grey"
		"night-palace-nathan":
			return &"palace-night"
		"end-card":
			return &"end"
	return &""


## Cheap per-frame life in the dioramas (cheering arms, running Philistines).
static func tick(view: View3D, _delta: float) -> void:
	var d: Node = view.scenery.get_node_or_null("Diorama")
	if d == null:
		return
	for c in d.get_children():
		if c.has_meta(&"cheer"):
			var i: int = int(c.get_meta(&"cheer"))
			Kit3D.arms_up(c as Node3D, 0.6 + 0.4 * sin(view.clock * 6.0 + float(i)))
			(c as Node3D).get_node("Body").position.y = absf(sin(view.clock * 6.0 + float(i))) * 0.1


# ---------------------------------------------------------------- light

## Sky colour, sun and ambient light for a mood.
static func look(view: View3D, mood: StringName) -> void:
	var e: Environment = view.env
	var sun: DirectionalLight3D = view.sun
	e.fog_enabled = false
	sun.rotation = Vector3(deg_to_rad(-50.0), deg_to_rad(-35.0), 0)
	match mood:
		&"night":
			e.background_color = Color(0.04, 0.05, 0.12)
			e.ambient_light_color = Color(0.45, 0.5, 0.75)
			e.ambient_light_energy = 1.6
			sun.light_color = Color(0.75, 0.82, 1.0)
			sun.light_energy = 1.7
		&"dusk":
			e.background_color = Color(0.45, 0.3, 0.35)
			e.ambient_light_color = Color(0.7, 0.55, 0.6)
			e.ambient_light_energy = 0.95
			sun.light_color = Color(1.0, 0.7, 0.45)
			sun.light_energy = 1.3
			sun.rotation = Vector3(deg_to_rad(-25.0), deg_to_rad(-60.0), 0)
		&"dawn":
			e.background_color = Color(0.85, 0.7, 0.6)
			e.ambient_light_color = Color(0.85, 0.75, 0.75)
			e.ambient_light_energy = 0.6
			sun.light_color = Color(1.0, 0.85, 0.65)
			sun.light_energy = 1.0
			sun.rotation = Vector3(deg_to_rad(-30.0), deg_to_rad(40.0), 0)
		&"cave":
			e.background_color = Color(0.06, 0.05, 0.06)
			e.ambient_light_color = Color(0.55, 0.45, 0.4)
			e.ambient_light_energy = 1.1
			sun.light_color = Color(1.0, 0.75, 0.5)
			sun.light_energy = 1.2
		&"underground":
			e.background_color = Color(0.05, 0.04, 0.05)
			e.ambient_light_color = Color(0.75, 0.6, 0.45)
			e.ambient_light_energy = 1.0
			sun.light_color = Color(1.0, 0.8, 0.55)
			sun.light_energy = 1.2
		&"interior":
			e.background_color = Color(0.1, 0.07, 0.08)
			e.ambient_light_color = Color(0.8, 0.65, 0.55)
			e.ambient_light_energy = 0.75
			sun.light_color = Color(1.0, 0.85, 0.65)
			sun.light_energy = 0.75
		&"smoke":
			e.background_color = Color(0.45, 0.35, 0.3)
			e.ambient_light_color = Color(0.85, 0.72, 0.65)
			e.ambient_light_energy = 0.75
			sun.light_color = Color(1.0, 0.78, 0.58)
			sun.light_energy = 1.1
		&"overcast":
			e.background_color = Color(0.55, 0.57, 0.6)
			e.ambient_light_color = Color(0.75, 0.77, 0.8)
			e.ambient_light_energy = 0.7
			sun.light_color = Color(0.85, 0.87, 0.9)
			sun.light_energy = 0.55
		_:
			e.background_color = Color(0.55, 0.72, 0.92)
			e.ambient_light_color = Color(0.75, 0.8, 0.9)
			e.ambient_light_energy = 0.55
			sun.light_color = Color(1.0, 0.95, 0.85)
			sun.light_energy = 1.05


# ---------------------------------------------------------------- scenery helpers

## A lamp that lights the ink materials (at most Ink3D.MAX_LAMPS show at once).
static func lamp() -> OmniLight3D:
	var l: OmniLight3D = OmniLight3D.new()
	l.light_cull_mask = 0 # the engine would only compile extra shaders for it: the ink ones read the lamps from Ink3D
	l.add_to_group(View3D.LAMPS)
	return l


## A wide flat ground under everything.
static func ground_plane(parent: Node3D, c: Color, kind: StringName = &"") -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	m.name = "Ground"
	m.mesh = Kit3D.quad_mesh()
	m.material_override = Ink3D.ground(c, kind)
	m.scale = Vector3(500, 1, 500)
	m.position = Vector3(0, -0.01, -150)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


## A sky gradient behind a side-on scene: `top` at the screen top, `low` at the horizon.
static func sky(view: View3D, parent: Node3D, top: Color, low: Color) -> void:
	var d: float = 180.0
	var a: Vector3 = view.on_ray(Vector2(-200, -60), d)
	var b: Vector3 = view.on_ray(Vector2(2120, -60), d)
	var c: Vector3 = view.on_ray(Vector2(2120, 1200), d)
	var e: Vector3 = view.on_ray(Vector2(-200, 1200), d)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [[a, top], [b, top], [c, low], [a, top], [c, low], [e, low]]:
		st.set_color(v[1])
		st.add_vertex(v[0])
	var m: MeshInstance3D = MeshInstance3D.new()
	m.name = "Sky"
	m.mesh = st.commit()
	m.material_override = Ink3D.bare(Color.WHITE)
	parent.add_child(m)
	if top.get_luminance() > 0.4:
		clouds(view, m, low.lightened(0.55))


## A few drawn clouds, high and small.
static func clouds(view: View3D, parent: Node3D, c: Color) -> void:
	for at in [[Vector2(640, 120), 1.0, 0], [Vector2(1080, 60), 0.7, 1], [Vector2(1560, 160), 1.15, 0]]:
		var kind: int = at[2]
		var n: Node3D = Kit3D.model("cloud|%d" % kind, func(p: Ink3D.Pen) -> void:
			var puffs: Array = [[-1.0, 0.0, 0.8], [-0.4, 0.2, 1.1], [0.35, 0.28, 1.2], [1.0, 0.02, 0.8]] if kind == 0 else [[-0.7, 0.0, 0.8], [0.0, 0.16, 1.0], [0.8, 0.0, 0.7]]
			for q in puffs:
				p.ball("c", Vector3(float(q[0]) * 9.0, float(q[1]) * 7.0, 0), Vector3(13.0, 7.0, 3.0) * float(q[2]), 20, true, 0.04, false, Vector3.ZERO, 5), {"c": c}, false)
		n.position = view.on_ray(at[0], 128.0)
		n.scale = Vector3.ONE * 0.75 * float(at[1])
		parent.add_child(n)


## Two ranges of hills on the horizon, with a drawn crest.
static func far_hills(view: View3D, parent: Node3D, back: Color, front: Color) -> void:
	var o: Vector3 = view.ray_origin()
	for r in [["HillBack", back, 120.0, 14.0, 1.0], ["HillFront", front, 85.0, 7.5, 4.2]]:
		var seed_at: float = r[4]
		var high: float = r[3]
		var h: Node3D = Kit3D.model("ridge|%s" % r[0], func(p: Ink3D.Pen) -> void: p.ridge("c", 420.0, high, 14.0, seed_at), {"c": r[1]}, false)
		h.name = r[0]
		h.position = Vector3(o.x, -0.5, o.z - float(r[2]))
		parent.add_child(h)


## A vertical back wall whose front face stands at `z`.
static func wall(view: View3D, parent: Node3D, z: float, c: Color) -> Node3D:
	var w: Node3D = Node3D.new()
	w.name = "Wall"
	parent.add_child(w)
	var m: MeshInstance3D = MeshInstance3D.new()
	m.mesh = Kit3D.box_mesh()
	m.material_override = Ink3D.ground(c, &"plain")
	m.position = Vector3(view.ray_origin().x, 10.0, z - 0.5)
	m.scale = Vector3(120.0, 20.0, 1.0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(m)
	return w


## Where the camera ray through `p` meets the wall plane at `z`.
static func wall_point(view: View3D, p: Vector2, z: float) -> Vector3:
	var o: Vector3 = view.ray_origin()
	var d: Vector3 = view.ray_dir(p)
	var t: float = (z - o.z) / d.z if absf(d.z) > 0.0001 else 0.0
	return o + d * t


## A panel on the wall covering the canvas rectangle `r` (beams, windows, doorways).
static func on_wall(view: View3D, parent: Node3D, z: float, r: Rect2, c: Color, depth: float, bright: bool = false) -> MeshInstance3D:
	var a: Vector3 = wall_point(view, r.position, z)
	var b: Vector3 = wall_point(view, r.end, z)
	var at: Vector3 = (a + b) * 0.5 + Vector3(0, 0, depth * 0.5)
	var size: Vector3 = Vector3(absf(b.x - a.x), absf(b.y - a.y), depth)
	return Kit3D.bright_box(parent, c, at, size) if bright else Kit3D.part(parent, Kit3D.box_mesh(), c, at, size)


## Low grass tufts scattered over a canvas rectangle (cosmetic, a few centimetres high).
static func scatter_grass(view: View3D, parent: Node3D, r: Rect2, count: int, c: Color) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	# One MultiMesh draws every tuft at once.
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit3D.tuft_mesh(c)
	mm.instance_count = count
	for i in count:
		var p: Vector2 = Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.4)), view.ground(p)))
	var m: MultiMeshInstance3D = MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = Ink3D.material()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)


## Pasture for the night stages: a frame of trees, rocks and bushes outside the field.
static func pasture(view: View3D, ground_color: Color, forest: bool) -> void:
	ground_plane(view.scenery, ground_color)
	scatter_grass(view, view.scenery, StagePlayBase.FIELD.grow(-30.0), 70, Color(0.2, 0.34, 0.2))
	border(view, &"forest" if forest else &"pasture")
	var moon: MeshInstance3D = Kit3D.orb(0.0, Color(0.9, 0.92, 1.0))
	moon.visible = false
	view.scenery.add_child(moon)


## Scenery around the edge of a field stage. Items stand just outside the play field.
static func border(view: View3D, kind: StringName) -> void:
	var f: Rect2 = StagePlayBase.FIELD
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3
	var spots: Array[Vector2] = []
	var david: Node2D = view.stage.get("david") as Node2D
	var start: Vector2 = david.position if david != null else Vector2.INF
	var x: float = -40.0
	while x < 1980.0:
		spots.append(Vector2(x + rng.randf_range(-30, 30), f.position.y - rng.randf_range(10, 60)))
		x += rng.randf_range(110.0, 190.0)
	var y: float = 140.0
	while y < 1000.0:
		spots.append(Vector2(f.position.x - rng.randf_range(30, 80), y))
		spots.append(Vector2(f.end.x + rng.randf_range(30, 80), y + 50.0))
		y += rng.randf_range(150.0, 240.0)
	for i in spots.size():
		var p: Vector2 = spots[i]
		var item: Node3D = null
		var roll: float = rng.randf()
		match kind:
			&"forest":
				item = Kit3D.cypress(rng.randf_range(3.5, 5.5)) if roll < 0.5 else Kit3D.tree(rng.randf_range(3.0, 4.5), Color(0.16, 0.32, 0.18))
			&"pasture", &"brook":
				if roll < 0.35:
					item = Kit3D.tree(rng.randf_range(2.6, 3.6), Color(0.2, 0.42, 0.2) if kind == &"brook" else Color(0.16, 0.3, 0.18))
				elif roll < 0.7:
					item = Kit3D.boulder(rng.randf_range(0.6, 1.2))
				else:
					item = Kit3D.bush(rng.randf_range(0.6, 1.0))
			&"night-town":
				item = Kit3D.house(rng.randf_range(1.6, 2.4), rng.randf_range(1.4, 2.2), 1.8, Color(0.42, 0.38, 0.34)) if roll < 0.7 else Kit3D.tree(rng.randf_range(2.2, 3.0), Color(0.12, 0.2, 0.14))
			&"night-camp":
				item = Kit3D.tent(rng.randf_range(1.5, 2.2), Color(0.25, 0.22, 0.2)) if roll < 0.4 else Kit3D.bush(rng.randf_range(0.5, 0.9), Color(0.12, 0.2, 0.14))
			&"wilderness":
				item = Kit3D.boulder(rng.randf_range(0.8, 1.6), Color(0.62, 0.56, 0.46)) if roll < 0.6 else Kit3D.bush(rng.randf_range(0.5, 0.9), Color(0.35, 0.42, 0.25))
			&"road":
				item = Kit3D.tree(rng.randf_range(2.2, 3.2), Color(0.3, 0.45, 0.22)) if roll < 0.5 else Kit3D.bush(rng.randf_range(0.5, 0.9), Color(0.35, 0.5, 0.25))
		if item == null:
			continue
		item.position = view.ground(p)
		item.rotation.y = rng.randf() * TAU
		if start.distance_to(p) < 300.0 and p.y > start.y - 60.0:
			item.free() # it would stand in front of David where he starts
			continue
		view.scenery.add_child(item)


## Rocky walls round the En-gedi cave field.
static func cave_walls(view: View3D) -> void:
	var f: Rect2 = StagePlayBase.FIELD
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var x: float = -60.0
	while x < 1990.0:
		var b: Node3D = Kit3D.boulder(rng.randf_range(2.0, 3.2), Color(0.3, 0.26, 0.25))
		b.position = view.ground(Vector2(x, f.position.y - 40.0))
		view.scenery.add_child(b)
		x += rng.randf_range(120.0, 200.0)
	for side in [f.position.x - 70.0, f.end.x + 70.0]:
		var y: float = 60.0
		while y < 1080.0:
			var b2: Node3D = Kit3D.boulder(rng.randf_range(1.4, 2.2), Color(0.28, 0.24, 0.23))
			b2.position = view.ground(Vector2(side, y))
			view.scenery.add_child(b2)
			y += rng.randf_range(140.0, 220.0)
	var torch: OmniLight3D = Sets3D.lamp()
	torch.light_color = Color(1.0, 0.7, 0.4)
	torch.light_energy = 1.2
	torch.omni_range = 12.0
	torch.position = view.ground(Vector2(300, 540)) + Vector3(0, 3.0, 0)
	view.scenery.add_child(torch)


## The valley of Elah around the Goliath fight: hills with the two armies' tents.
static func elah(view: View3D, parent: Node3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	var x: float = -80.0
	while x < 2000.0:
		var t: Node3D = Kit3D.tent(rng.randf_range(1.6, 2.4), Color(0.6, 0.3, 0.22) if x > 960.0 else Color(0.32, 0.38, 0.55))
		t.position = view.ground(Vector2(x, StagePlayBase.FIELD.position.y - rng.randf_range(10, 60)))
		t.rotation.y = rng.randf() * 0.6
		parent.add_child(t)
		x += rng.randf_range(160.0, 260.0)
	army(view, parent, Vector2(260, 40), Color(0.3, 0.4, 0.7), 8, false)
	army(view, parent, Vector2(1700, 40), Color(0.6, 0.25, 0.2), 8, false)


## Burned houses and smoke round Ziklag.
static func ziklag(view: View3D) -> void:
	border(view, &"wilderness")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 33
	for i in 7:
		var p: Vector2 = Vector2(80.0 + float(i) * 300.0, StagePlayBase.FIELD.position.y - 30.0)
		var h: Node3D = Kit3D.house(rng.randf_range(1.8, 2.6), rng.randf_range(1.2, 1.8), 1.8, Color(0.42, 0.36, 0.32))
		h.position = view.ground(p)
		view.scenery.add_child(h)
		for k in 3:
			var s: MeshInstance3D = Kit3D.orb(0.6 + 0.3 * float(k), Color(0.3, 0.28, 0.28, 0.5))
			s.material_override = Kit3D.mat(Color(0.35, 0.32, 0.32, 0.55))
			s.position = h.position + Vector3(rng.randf_range(-0.3, 0.3), 2.2 + float(k) * 1.1, 0)
			s.name = "Smoke%d" % k
			view.scenery.add_child(s)


## Lo-debar: houses behind the village street.
static func village(view: View3D) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var x: float = -100.0
	while x < 2020.0:
		var h: Node3D = Kit3D.house(rng.randf_range(2.0, 3.0), rng.randf_range(1.6, 2.4), 2.0)
		h.position = view.ground(Vector2(x, 300.0))
		view.scenery.add_child(h)
		x += rng.randf_range(260.0, 360.0)
	sky(view, view.scenery, Color(0.55, 0.72, 0.92), Color(0.95, 0.88, 0.72))
	for p in [Vector2(60, 700), Vector2(1860, 760)]:
		var t: Node3D = Kit3D.tree(3.0, Color(0.32, 0.48, 0.25))
		t.position = view.ground(p)
		view.scenery.add_child(t)


## Flat-roofed houses and a wall along the canvas row `y` (a far city).
static func city(view: View3D, parent: Node3D, y: float, wall_color: Color = Color(0.85, 0.76, 0.58)) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 17
	var x: float = -200.0
	while x < 2120.0:
		var h: Node3D = Kit3D.house(rng.randf_range(2.5, 4.0), rng.randf_range(2.0, 4.0), 3.0, wall_color)
		h.position = view.ground(Vector2(x, y))
		parent.add_child(h)
		x += rng.randf_range(160.0, 260.0)


## A group of people standing on a hill (an army, a crowd). `cheer` makes them cheer (tick animates it).
static func army(view: View3D, parent: Node3D, at: Vector2, robe: Color, count: int, cheer: bool) -> void:
	for i in count:
		var row: int = i % 3
		var col: int = i / 3
		var p: Vector2 = at + Vector2((float(col) - float(count / 3) * 0.5) * 60.0 + float(row) * 20.0, -float(row) * 25.0)
		var s: Node3D = Kit3D.person({"height": 1.0, "robe": robe.lightened(0.05 * float(i % 4)), "hat": &"helmet", "hat_color": Color(0.7, 0.62, 0.35), "spear": i % 2 == 0, "short": true, "still": not cheer})
		s.position = view.ground(p)
		if cheer:
			s.set_meta(&"cheer", i)
		parent.add_child(s)
