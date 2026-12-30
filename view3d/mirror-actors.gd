class_name MirrorActors
extends RefCounted
## 3D stand-ins for the field actors (people, animals, stones, spears, props). Each class reads only
## public fields of its 2D actor. Markers that the 2D actor still draws (sight discs, rings, glows,
## "!" alerts) stay 2D on purpose: the screen-exact mapping keeps them in place.


## Shared helper: a dizzy ring of little gold stars that spins over a stunned animal.
static func dizzy(parent: Node3D, height: float) -> Node3D:
	var n: Node3D = Node3D.new()
	n.name = "Dizzy"
	n.position = Vector3(0, height, 0)
	for i in 4:
		var o: MeshInstance3D = Kit3D.orb(0.07, Color(1.0, 0.9, 0.35))
		var a: float = TAU * float(i) / 4.0
		o.position = Vector3(cos(a) * 0.3, 0, sin(a) * 0.3)
		n.add_child(o)
	n.visible = false
	parent.add_child(n)
	return n


## A spear jab: the spear arm swings level and drives the point forward (0 = held upright).
static func thrust_spear(root: Node3D, k: float, height: float) -> void:
	var arm: Node3D = root.get_node_or_null("Body/ArmR") as Node3D
	if arm == null:
		return
	var s: float = clampf(k * 1.6, 0.0, 1.0)
	arm.rotation.x = s * PI * 0.5
	arm.position.z = s * height * 0.08


class David extends Mirror3D:
	## What he wears now: the player becomes someone else inside some battles.
	var _worn: StringName = &""

	func build() -> Node3D:
		_worn = (src as ActorDavid).costume
		var other: Node3D = MirrorWar.hero(_worn, k())
		if other != null:
			return other
		if (src as ActorDavid).costume == &"mighty":
			var m: Node3D = Kit3D.person({"height": 1.05 * k(), "robe": Color(0.3, 0.5, 0.35), "armor": Color(0.62, 0.55, 0.38), "hat": &"helmet", "beard": Color(0.25, 0.16, 0.1), "spear": true})
			Kit3D.blob_shadow(m, 0.3 * k())
			return m
		if (src as ActorDavid).costume == &"fugitive":
			# On the run from Saul: a dark cloak and a spear, no shepherd's staff.
			var fu: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": Color(0.2, 0.34, 0.62), "armor": Color(0.42, 0.3, 0.2), "hair": Color(0.45, 0.22, 0.1), "spear": true, "sash": Color(0.75, 0.6, 0.3)})
			Kit3D.blob_shadow(fu, 0.3 * k())
			return fu
		if (src as ActorDavid).costume == &"king":
			# David the king (Chapter 4), the same as in the story scenes: crown, long blue robe with a gold sash, a grown man's beard.
			var o: Dictionary = StorySets.KING.merged({"height": 1.08 * k() * (src as ActorDavid).tall})
			if (src as ActorDavid).armed:
				o.merge({"spear": true, "armor": Color(0.72, 0.58, 0.3)})
			var ki: Node3D = Kit3D.person(o)
			Kit3D.blob_shadow(ki, 0.3 * k() * (src as ActorDavid).tall)
			return ki
		if (src as ActorDavid).costume == &"court":
			# Saul's captain (3.2): dressed as in the rest of Chapter 3, with nothing in his hands.
			var big: float = k() * (src as ActorDavid).tall
			var co: Node3D = Kit3D.person(StorySets.WARRIOR.merged({"height": big}))
			Kit3D.blob_shadow(co, 0.3 * big)
			return co
		var n: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": Color(0.25, 0.42, 0.78), "hair": Color(0.45, 0.22, 0.1), "staff": true, "sling": true, "sash": Color(0.85, 0.7, 0.35)})
		Kit3D.blob_shadow(n, 0.3 * k())
		return n

	func update(_d: float) -> void:
		if (src as ActorDavid).costume != _worn:
			rebuild()
		var f: Vector2 = (src as ActorDavid).facing
		if speed_px < 5.0 and f.length_squared() > 0.01:
			yaw = lerp_angle(yaw, view.yaw_for(feet(), f), 0.2)
		node.position.y += (src as ActorDavid).lift * k()
		if (src as ActorDavid).bent and _body != null:
			_body.rotation.x = 0.55 + 0.05 * sin(view.clock * 9.0)
		elif _body != null and _worn == &"old-king":
			_body.rotation.x = 0.0
		if (src as ActorDavid).has_spear():
			MirrorActors.thrust_spear(node, (src as ActorDavid).thrust, 1.0 * k())


class Person extends Mirror3D:
	var opts: Dictionary = {}
	var shadow: float = 0.3

	func _init(s: CanvasItem, v: View3D, o: Dictionary = {}) -> void:
		super(s, v)
		opts = o

	func build() -> Node3D:
		var o: Dictionary = opts.duplicate()
		o["height"] = float(o.get("height", 1.0)) * k()
		var n: Node3D = Kit3D.person(o)
		Kit3D.blob_shadow(n, shadow * k())
		return n


class Sheep extends Mirror3D:
	var lamb: bool = false
	var _lost_tint: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D, is_lamb: bool = false) -> void:
		super(s, v)
		lamb = is_lamb
		hide_2d = is_lamb
		walk_anim = true

	func build() -> Node3D:
		var n: Node3D = Kit3D.sheep(lamb, view.look_key != &"cutscene")
		# Side by side with people in a story scene a sheep comes up to David's waist.
		n.scale = Vector3.ONE * k()
		if view.look_key == &"cutscene":
			(n.get_node("Body") as Node3D).scale = Vector3.ONE * 0.8
		else:
			(n.get_node("Body") as Node3D).scale = Vector3.ONE * 1.2
		return n

	func attach() -> void:
		super()
		yaw = randf_range(-PI, PI)

	func update(_d: float) -> void:
		if lamb:
			return
		var sh: ActorSheep = src as ActorSheep
		# A lost sheep looks back over its shoulder (a slow sway) so it reads as "lost".
		if sh.state == ActorSheep.State.LOST and _body != null:
			_body.rotation.z = sin(view.clock * 5.0) * 0.12
		elif _body != null:
			_body.rotation.z = 0.0


class Predator extends Mirror3D:
	var _kind: StringName = &""

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		return Node3D.new()

	func update(_d: float) -> void:
		var p: ActorPredator = src as ActorPredator
		if p.kind != _kind:
			_kind = p.kind
			for c in node.get_children():
				c.queue_free()
			var wolf: bool = _kind == &"wolf"
			var m: Node3D = Kit3D.canine(Color(0.47, 0.49, 0.54) if wolf else Color(0.76, 0.58, 0.32), (1.25 if wolf else 0.95) * k())
			node.add_child(m)
			_body = m.get_node("Body")
			rig()
		node.visible = node.visible and p.state != ActorPredator.State.TELEGRAPH and p.state != ActorPredator.State.INACTIVE
		if p.state == ActorPredator.State.FLEE or p.afraid > 0.0:
			if _body != null:
				_body.rotation.x = -0.15


class Lion extends Mirror3D:
	var _dizzy: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		var n: Node3D = Kit3D.lion()
		n.scale = Vector3.ONE * k()
		_dizzy = MirrorActors.dizzy(n, 1.35)
		return n

	func update(_d: float) -> void:
		var l: ActorLion = src as ActorLion
		_dizzy.visible = l.stunned
		_dizzy.rotation.y = view.clock * 4.0
		if l.stunned:
			yaw += 0.0


class Bear extends Mirror3D:
	var _dizzy: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false

	func build() -> Node3D:
		var n: Node3D = Kit3D.bear()
		n.scale = Vector3.ONE * 0.85 * k()
		_dizzy = MirrorActors.dizzy(n, 1.8)
		return n

	func update(delta: float) -> void:
		var b: ActorBear = src as ActorBear
		var want: float = view.yaw_for(feet(), Vector2(b.facing, 0.15))
		yaw = lerp_angle(yaw, want, minf(1.0, delta * 8.0))
		node.rotation.y = yaw
		_dizzy.visible = b.stunned
		_dizzy.rotation.y = view.clock * 4.0
		if _body == null:
			return
		var lean: float = 0.0
		if b.windup > 0.0:
			lean = -0.35 * b.windup
			_body.position.x = sin(view.clock * 85.0) * 0.03 * b.windup
		elif b.slipped:
			lean = 0.5 + 0.1 * sin(view.clock * 14.0)
			_body.rotation.z = 0.25
		elif b.charging:
			lean = 0.15
		if not b.slipped:
			_body.rotation.z = 0.0
		_body.rotation.x = lean


class Stone extends Mirror3D:
	var _from: Vector2 = Vector2.ZERO
	var _was_active: bool = false

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		return Kit3D.pebble(0.09 * k())

	func update(_d: float) -> void:
		var st: ActorStone = src as ActorStone
		var p: Vector2 = feet()
		if st.active and not _was_active:
			_from = p
		_was_active = st.active
		var lift_px: float = 0.0
		if st.target != null and is_instance_valid(st.target) and st.target.has_meta(&"height_px"):
			var t: Vector2 = view.plane_pos(st.target)
			var total: float = maxf(_from.distance_to(t), 1.0)
			var kk: float = clampf(1.0 - p.distance_to(t) / total, 0.0, 1.0)
			lift_px = float(st.target.get_meta(&"height_px")) * kk
		var g: Vector2 = p + Vector2(0, lift_px)
		node.position = view.ground(g) + Vector3(0, lift_px * view.m_per_px(g) + 0.5 * k(), 0)
		node.rotation = Vector3(view.clock * 9.0, view.clock * 7.0, 0)


class Spear extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var sp: Node3D = Kit3D.spear((src as ActorSpear).length * view.m_ref)
		# Low over its lane, where the hit test is (stage-goliath), with its shadow under it.
		sp.position.y = 0.25 * k()
		n.add_child(sp)
		Kit3D.blob_shadow(n, 0.25)
		return n

	func update(_d: float) -> void:
		# The 2D spear points left along its lane: turn the model to the screen's left at this depth.
		yaw = view.yaw_for(feet(), Vector2.RIGHT) - PI * 0.5
		node.rotation.y = yaw


class Rocks extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		for r in [[Vector3(-0.35, 0, 0.1), 0.8], [Vector3(0.35, 0, 0.15), 0.7], [Vector3(0, 0, -0.3), 0.75]]:
			var b: Node3D = Kit3D.boulder(float(r[1]) * k())
			b.position = (r[0] as Vector3) * k()
			n.add_child(b)
		return n


class Target extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var post: Node3D = Node3D.new()
		post.name = "Post"
		n.add_child(post)
		# Chest high to David, on a post with two struts.
		var face: Node3D = Kit3D.model("practice-target", func(p: Ink3D.Pen) -> void:
			p.rod(Kit3D.WOOD, Vector3(0, 0.36, -0.03), 0.74, 0.028, 0.024)
			for x in [-1.0, 1.0]:
				Kit3D._strut(p, Kit3D.WOOD, Vector3(x * 0.2, 0.0, -0.12), Vector3(0, 0.4, -0.04), 0.018)
			for q in [[0.27, Color(0.42, 0.27, 0.13), 0.0], [0.24, Color(0.93, 0.88, 0.74), 0.022], [0.165, Color(0.78, 0.22, 0.18), 0.036], [0.085, Color(0.93, 0.88, 0.74), 0.05]]:
				p.rod(q[1], Vector3(0, 0.72, float(q[2])), 0.04, float(q[0]), float(q[0]), Vector3(PI * 0.5, 0, 0), 20))
		post.add_child(face)
		face.scale = Vector3.ONE * 0.8
		Kit3D.blob_shadow(n, 0.3)
		n.scale = Vector3.ONE * k()
		return n

	func update(_d: float) -> void:
		node.get_node("Post").rotation.z = -(src as Node2D).rotation


class Goliath extends Mirror3D:
	var _head: Node3D = null
	var _glow: MeshInstance3D = null
	var _mouth: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		auto_scale = false

	func build() -> Node3D:
		var feet_p: Vector2 = feet()
		var h: float = 472.0 / 0.9 * view.m_per_px(feet_p)
		var n: Node3D = Kit3D.person({"height": h, "robe": Color(0.5, 0.36, 0.2), "armor": Color(0.72, 0.52, 0.22), "hat": &"helmet", "beard": Color(0.2, 0.14, 0.1), "hair": Color(0.15, 0.1, 0.08), "spear": true, "sash": Color(0.55, 0.38, 0.18)})
		_head = n.get_node("Body/Head")
		_glow = Kit3D.orb(h * 0.028, Color(1.0, 0.95, 0.45))
		_glow.position = Vector3(0, h * 0.04, h * 0.085)
		_head.add_child(_glow)
		var halo: MeshInstance3D = Kit3D.orb(h * 0.1, Color(1.0, 0.9, 0.4, 0.35))
		halo.material_override = Kit3D.glow_mat(Color(1.0, 0.8, 0.3, 0.4))
		_glow.add_child(halo)
		halo.scale = Vector3.ONE * 2.0
		_mouth = Kit3D.part(_head, Kit3D.sphere_mesh(), Color(0.25, 0.1, 0.1), Vector3(0, -h * 0.05, h * 0.072), Vector3(h * 0.045, h * 0.035, h * 0.02))
		Kit3D.blob_shadow(n, h * 0.2)
		yaw = view.yaw_for(feet_p, Vector2.LEFT) * 0.6
		return n

	func feet() -> Vector2:
		return view.plane_pos(src) + Vector2(0, 190)

	func update(_d: float) -> void:
		var g: ActorGoliath = src as ActorGoliath
		_glow.visible = g.glow
		_mouth.visible = g.laughing
		_head.rotation.x = -0.35 if g.head_back else 0.0
		if g.laughing and _body != null:
			_body.position.y = absf(sin(view.clock * 9.0)) * 0.05


class Shield extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		auto_scale = false

	func build() -> Node3D:
		var h: float = 190.0 / 0.9 * view.m_per_px(feet())
		var n: Node3D = Kit3D.person({"height": h, "robe": Color(0.5, 0.25, 0.2), "hat": &"helmet", "hat_color": Color(0.7, 0.55, 0.2)})
		# A tower shield: a bronze frame, a hide face and a boss.
		Kit3D.part(n, Kit3D.box_mesh(), Color(0.78, 0.62, 0.28), Vector3(0, h * 0.5, h * 0.25), Vector3(h * 0.5, h * 0.85, h * 0.05))
		Kit3D.part(n, Kit3D.box_mesh(), Color(0.6, 0.45, 0.18), Vector3(0, h * 0.5, h * 0.28), Vector3(h * 0.38, h * 0.74, h * 0.02))
		Kit3D.part(n, Kit3D.sphere_mesh(), Color(0.78, 0.62, 0.28), Vector3(0, h * 0.5, h * 0.29), Vector3(h * 0.16, h * 0.16, h * 0.08))
		Kit3D.blob_shadow(n, h * 0.3)
		face_motion = false
		yaw = -PI * 0.35
		return n

	func feet() -> Vector2:
		return view.plane_pos(src) + Vector2(0, 90)


class Family extends Mirror3D:
	var _ring: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var body: Node3D = Node3D.new()
		body.name = "Body"
		n.add_child(body)
		var all: Array[Color] = [Color(0.8, 0.55, 0.3), Color(0.35, 0.6, 0.7), Color(0.75, 0.4, 0.5), Color(0.5, 0.62, 0.36), Color(0.62, 0.45, 0.66)]
		var tone: int = (src as ActorFamily).tone
		var coats: Array[Color] = [all[tone % 5], all[(tone + 2) % 5], all[(tone + 3) % 5]]
		for i in 3:
			var hh: float = (0.95 if i == 1 else 0.65) * k()
			var p: Node3D = Kit3D.person({"height": hh, "robe": coats[i], "hat": &"veil" if i == 1 else &"", "hat_color": Color(0.9, 0.85, 0.75)})
			p.position = Vector3((float(i) - 1.0) * 0.3 * k(), 0, absf(float(i) - 1.0) * -0.1)
			body.add_child(p)
		Kit3D.blob_shadow(n, 0.55 * k())
		return n

	func update(_d: float) -> void:
		var f: ActorFamily = src as ActorFamily
		for c in _body.get_children():
			Kit3D.arms_up(c as Node3D, 0.55 if f.safe and fmod(view.clock, 1.2) < 0.6 else 0.0)


class Rope extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		Kit3D._limb(n, "tied-ropes", _draw_ropes, {"rope": Color(0.86, 0.74, 0.46), "wood": Kit3D.WOOD}, k())
		return n

	## A stake behind them and rope wound round all three, not a cage.
	static func _draw_ropes(p: Ink3D.Pen) -> void:
		p.rod("wood", Vector3(0, 0.55, -0.3), 1.1, 0.06, 0.05)
		for i in 2:
			p.hoop("rope", Vector3(0, 0.36 + 0.07 * float(i), 0.0), Vector2(0.41, 0.17), 0.016, Vector3(0.0, 0.0, 0.03 * (float(i) - 1.0)), 18)


class Scout extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		if (src as ActorScout).lantern:
			# Saul's night watch (3.2b): a guard holding up a lantern.
			var g: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": Color(0.35, 0.33, 0.45), "hat": &"helmet", "hat_color": Color(0.6, 0.55, 0.4), "spear": true})
			var lamp: MeshInstance3D = Kit3D.orb(0.11 * k(), Color(1.0, 0.82, 0.4))
			lamp.position = Vector3(0.3 * k(), 0.95 * k(), 0.15 * k())
			g.add_child(lamp)
			Kit3D.blob_shadow(g, 0.3 * k())
			return g
		var o: Dictionary = {"height": 1.0 * k(), "robe": Color(0.55, 0.22, 0.2), "hat": &"helmet", "hat_color": Color(0.75, 0.65, 0.32), "spear": true}
		var s: ActorSoldier = src as ActorSoldier
		var kind: StringName = s.kind if s != null else &""
		var who: StringName = s.look if s != null else &""
		if MirrorWar.LOOKS.has(who) or who == &"golden":
			o.merge(MirrorWar.LOOKS[&"syrian" if who == &"golden" else who], true)
		match who:
			&"raider":
				o.merge({"robe": Color(0.42, 0.2, 0.22), "hat": &"wrap", "hat_color": Color(0.82, 0.74, 0.55), "beard": Color(0.15, 0.1, 0.08)}, true)
			&"jebusite":
				o.merge({"robe": Color(0.62, 0.42, 0.16), "hat_color": Color(0.5, 0.46, 0.44), "beard": Color(0.12, 0.09, 0.08), "shield": true}, true)
			&"philistine":
				o.merge({"robe": Color(0.6, 0.2, 0.16), "armor": Color(0.68, 0.56, 0.32), "shield": true}, true)
			&"israel":
				o.merge({"robe": Color(0.24, 0.42, 0.66), "hat_color": Color(0.7, 0.7, 0.74), "beard": Color(0.2, 0.14, 0.1), "shield": true}, true)
		if kind == &"shield" or kind == &"archer" or kind == &"captain":
			o["shield"] = false
			o["spear"] = kind != &"archer"
			o["short"] = true
			if kind == &"captain" and who == &"shobach":
				o["height"] = 1.12 * k()
			elif kind == &"captain":
				o.merge({"height": 1.1 * k(), "armor": Color(0.78, 0.62, 0.28), "hat": &"helmet", "hat_color": Color(0.85, 0.7, 0.3)}, true)
		var n: Node3D = Kit3D.person(o)
		MirrorWar.gear(n, kind, who, float(o["height"]))
		Kit3D.blob_shadow(n, 0.3 * k())
		return n


## A soldier who hunts David (3.2b, 3.5): he faces where he looks, thrusts his spear, and sits dizzy.
class Soldier extends Scout:
	var _dizzy: Node3D = null
	## Who he is now: the same actor comes back as another man in long battles.
	var _who: String = ""

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false

	func build() -> Node3D:
		var n: Node3D = super()
		_dizzy = MirrorActors.dizzy(n, 0.95 * k())
		_who = _key()
		return n

	func feet() -> Vector2:
		return super() + (src as ActorSoldier).slide

	func _key() -> String:
		return "%s|%s" % [(src as ActorSoldier).look, (src as ActorSoldier).kind]

	func update(_d: float) -> void:
		var s: ActorSoldier = src as ActorSoldier
		if src.is_visible_in_tree() and _key() != _who:
			rebuild()
		yaw = lerp_angle(yaw, view.yaw_for(feet(), s.away if s.state == ActorSoldier.State.FLEE else s.heading), 0.25)
		node.rotation.y = yaw
		var down: bool = s.state == ActorSoldier.State.DOWN
		_dizzy.visible = down
		_dizzy.rotation.y = view.clock * 4.0
		_body.rotation.x = -0.5 if down else 0.0
		_body.scale.y = 0.72 if down else 1.0
		node.position.y = s.lift * k()
		var wind: float = 0.0
		if s.state == ActorSoldier.State.WINDUP:
			wind = 0.35
		if s.kind != &"archer":
			MirrorActors.thrust_spear(node, maxf(s.thrust, wind), 1.0 * k())
		if s.kind != &"":
			MirrorWar.pose_gear(node, s, 1.0 * k(), view.clock)


class GlowStone extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Kit3D.pebble(0.13 * k())
		n.get_child(0).position.y = 0.08 * k()
		return n


class Saul extends Mirror3D:
	var _stand: Node3D = null
	var _lie: Node3D = null
	var _cut: MeshInstance3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var o: Dictionary = {"height": 1.15 * k(), "robe": Color(0.45, 0.2, 0.55), "hat": &"crown", "beard": Color(0.35, 0.25, 0.18), "hair": Color(0.3, 0.2, 0.12), "sash": Color(0.9, 0.78, 0.25)}
		_stand = Kit3D.person(o)
		n.add_child(_stand)
		_cut = Kit3D.part(_stand, Kit3D.box_mesh(), Color(0.12, 0.08, 0.14), Vector3(0.14 * k(), 0.05 * k(), 0.12 * k()), Vector3(0.14, 0.1, 0.1) * k())
		_lie = Kit3D.person(o)
		_lie.rotation = Vector3(0, 0, PI * 0.5)
		_lie.position = Vector3(0.45 * k(), 0.15 * k(), 0)
		n.add_child(_lie)
		Kit3D.part(n, Kit3D.box_mesh(), Color(0.55, 0.45, 0.35), Vector3(0, 0.05 * k(), 0), Vector3(1.6, 0.1, 0.7) * k())
		Kit3D.blob_shadow(n, 0.45 * k())
		return n

	func update(_d: float) -> void:
		var s: ActorSaul = src as ActorSaul
		_stand.visible = not s.asleep
		_lie.visible = s.asleep
		_cut.visible = s.robe_cut
		if not s.asleep:
			yaw = view.yaw_for(feet(), s.facing)
			node.rotation.y = yaw
		else:
			node.rotation.y = 0.0


class Sleeper extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var tone: int = (src as ActorSleeper).tone
		var robes: Array[Color] = [Color(0.36, 0.46, 0.68), Color(0.6, 0.32, 0.26), Color(0.42, 0.54, 0.34), Color(0.66, 0.54, 0.3)]
		var mats: Array[Color] = [Color(0.62, 0.52, 0.38), Color(0.48, 0.42, 0.5), Color(0.55, 0.36, 0.28)]
		var p: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": robes[tone % 4], "hat": &"helmet" if tone % 3 != 1 else &"wrap", "hat_color": Color(0.8, 0.68, 0.35), "beard": Color(0.2, 0.14, 0.1) if tone % 2 == 0 else Color(0.4, 0.26, 0.15)})
		p.rotation = Vector3(0, 0, PI * 0.5)
		p.position = Vector3(0.45 * k(), 0.15 * k(), 0)
		n.add_child(p)
		Kit3D.part(n, Kit3D.box_mesh(), mats[tone % 3], Vector3(0, 0.03, 0), Vector3(1.25, 0.06, 0.6) * k())
		Kit3D.part(n, Kit3D.sphere_mesh(), mats[(tone + 1) % 3].lightened(0.15), Vector3(-0.48, 0.09, 0) * k(), Vector3(0.24, 0.16, 0.4) * k())
		# His spear lies beside him.
		var sp: Node3D = Kit3D.spear(1.2 * k())
		sp.position = Vector3(-0.6 * k(), 0.05, 0.42 * k())
		n.add_child(sp)
		Kit3D.blob_shadow(n, 0.5 * k())
		# Every man lies his own way (the mirror turns the root, so turn a node inside it).
		var root: Node3D = Node3D.new()
		root.add_child(n)
		n.rotation.y = [0.12, PI - 0.3, -0.38, PI + 0.22, 0.42][tone % 5]
		return root

	func update(_d: float) -> void:
		# Breathing.
		node.get_child(0).get_child(0).scale = Vector3(1.0, 1.0 + 0.03 * sin(view.clock * 1.6 + float((src as ActorSleeper).tone)), 1.0)


class SleeperItem extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		if (src as ActorSleeperItem).kind == &"water-jug":
			return Kit3D.jar(0.45 * k())
		var n: Node3D = Node3D.new()
		var sp: Node3D = Kit3D.spear(1.3 * k())
		sp.position = Vector3(-0.6 * k(), 0.06, 0)
		sp.rotation.y = 0.5
		n.add_child(sp)
		return n


class Thorn extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Kit3D.bush(1.0 * k(), Color(0.2, 0.32, 0.15))
		for i in 8:
			var a: float = TAU * float(i) / 8.0
			Kit3D.part(n, Kit3D.cone_mesh(), Color(0.45, 0.3, 0.15), Vector3(cos(a) * 0.45, 0.35, sin(a) * 0.45) * k(), Vector3(0.05, 0.3, 0.05) * k(), Vector3(sin(a) * 1.2, 0, -cos(a) * 1.2))
		return n


class Follower extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false

	func build() -> Node3D:
		var cloaks: Array[Color] = [Color(0.55, 0.4, 0.28), Color(0.4, 0.45, 0.55), Color(0.5, 0.5, 0.35), Color(0.55, 0.35, 0.35)]
		var f: ActorFollower = src as ActorFollower
		var n: Node3D = Kit3D.person({"height": 0.85 * k(), "robe": cloaks[f.tone % cloaks.size()], "beard": Color(0.2, 0.14, 0.1), "spear": f.tone % 2 == 0})
		Kit3D.blob_shadow(n, 0.25 * k())
		yaw = randf_range(-0.6, 0.6)
		return n


class Newcomers extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var body: Node3D = Node3D.new()
		body.name = "Body"
		n.add_child(body)
		for i in 3:
			var p: Node3D = Kit3D.person({"height": 0.9 * k(), "robe": Color(0.45, 0.4, 0.5).lightened(0.1 * float(i)), "hat": &"wrap", "staff": i == 1})
			p.position = Vector3((float(i) - 1.0) * 0.35 * k(), 0, -absf(float(i) - 1.0) * 0.15 * k())
			body.add_child(p)
		Kit3D.blob_shadow(n, 0.55 * k())
		return n


class Hazard extends Mirror3D:
	const ROCK_MIDDLE: float = 0.31
	const WHEEL: float = 0.3
	var _wheels: Array[Node3D] = []
	var _rock: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false

	func build() -> Node3D:
		var h: ActorHazard = src as ActorHazard
		var n: Node3D = Node3D.new()
		match h.kind:
			&"goat":
				var g: Node3D = Kit3D.goat(Color(0.86, 0.84, 0.78), 1.0 * k())
				g.name = "Goat"
				n.add_child(g)
				face_motion = true
			&"rolling-rock":
				# It turns about its middle, so the stone hangs below a pivot at half its height.
				_rock = Node3D.new()
				_rock.position.y = ROCK_MIDDLE * k()
				var stone: Node3D = Kit3D.boulder(0.9 * k(), Color(0.55, 0.53, 0.55))
				stone.position.y = -ROCK_MIDDLE * k()
				_rock.add_child(stone)
				n.add_child(_rock)
				Kit3D.blob_shadow(n, 0.45 * k())
			_:
				var c: Node3D = Kit3D.cart(1.0 * k())
				n.add_child(c)
				for w in c.get_children():
					if w.name.begins_with("Wheel"):
						_wheels.append(w.get_child(0) as Node3D)
				Kit3D.blob_shadow(n, 0.8 * k())
		return n

	func update(_d: float) -> void:
		var h: ActorHazard = src as ActorHazard
		if h.kind == &"goat":
			return
		# Carts and rocks stand along their line, and roll as far as they travel.
		yaw = view.yaw_for(h.origin, h.axis) + (0.0 if _rock != null else PI * 0.5)
		node.rotation.y = yaw
		var rolled: float = (h.position - h.origin).dot(h.axis) * view.m_ref
		if _rock != null:
			_rock.rotation.x = rolled / (ROCK_MIDDLE * k())
		for w in _wheels:
			w.rotation.y = rolled / (WHEEL * k())


class Villager extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false

	func build() -> Node3D:
		var robes: Array[Color] = [Color(0.7, 0.4, 0.3), Color(0.35, 0.55, 0.5), Color(0.6, 0.5, 0.25), Color(0.5, 0.4, 0.65), Color(0.4, 0.5, 0.7), Color(0.65, 0.35, 0.5)]
		var vi: ActorVillager = src as ActorVillager
		if vi.soldier:
			var sr: Color = ActorVillager.SOLDIER_COLOR if vi.robe_index == ActorVillager.SOLDIER_ROBE else vi.robe_color()
			var sn: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": sr, "armor": Color(0.62, 0.55, 0.38) if vi.robe_index == ActorVillager.SOLDIER_ROBE else sr.lightened(0.15), "hat": &"helmet", "spear": vi.robe_index == ActorVillager.SOLDIER_ROBE})
			Kit3D.blob_shadow(sn, 0.3 * k())
			return sn
		var robe: Color = robes[vi.robe_index % robes.size()]
		var n: Node3D = Kit3D.person({"height": 1.0 * k(), "robe": robe, "hat": &"wrap" if vi.robe_index % 2 == 0 else &"veil", "hat_color": robe.lightened(0.35)})
		if vi.robe_index % 3 == 0:
			n.free()
			n = Kit3D.person({"height": 1.0 * k(), "robe": robe, "hat": &"wrap", "hat_color": robe.lightened(0.35), "beard": Color(0.4, 0.3, 0.2)})
		Kit3D.blob_shadow(n, 0.3 * k())
		return n

	func update(_d: float) -> void:
		var vi: ActorVillager = src as ActorVillager
		Kit3D.arms_up(node, 0.35 if vi.bubble and fmod(view.clock, 0.8) < 0.4 else 0.0)


class Figure extends Mirror3D:
	## Cutscene people keep their 2D height on screen (body_height is in pixels at their feet).
	var _horn: Node3D = null
	var _h: float = 1.0
	var _bow: Node3D = null
	var _bow_at: float = -1.0
	var _aim: float = 0.0
	var _run: float = 0.0
	var _last_feet: Vector2 = Vector2.ZERO

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		auto_scale = false

	func build() -> Node3D:
		var f: ActorFigure = src as ActorFigure
		var h: float = f.body_height / 0.88 * view.m_per_px(feet())
		var o: Dictionary = {"height": h, "robe": f.robe, "trim": f.trim, "hair": f.hair, "staff": f.staff, "harp": f.harp, "short": f.seated}
		if f.crown:
			o["hat"] = &"crown"
		if f.beard:
			o["beard"] = f.beard_color
		if f.soldier:
			o.merge({"hat": &"helmet", "spear": true, "beard": f.hair})
		var n: Node3D = Kit3D.person(o)
		_h = h
		if f.horn:
			_horn = Node3D.new()
			Kit3D.part(_horn, Kit3D.cone_mesh(), Color(0.93, 0.82, 0.55), Vector3(0, h * 0.15, 0), Vector3(h * 0.07, h * 0.3, h * 0.07), Vector3(PI, 0, 0))
			_horn.position = Vector3(h * 0.2, h * 0.55, h * 0.1)
			n.add_child(_horn)
		if f.seated:
			Props3D.sit(n, h * 0.34, h)
			(n.get_node("Body/Head") as Node3D).rotation = Vector3(0.2, 0.15, 0)
			Props3D.arms(n, Vector2(0.9, -0.2), Vector2(0.75, 0.1))
		Kit3D.blob_shadow(n, h * 0.25)
		return n

	func update(d: float) -> void:
		var f: ActorFigure = src as ActorFigure
		if f.seated and f.harp:
			# His right hand walks over the strings.
			Props3D.arm(node, "R").rotation = Vector3(-0.95 - 0.12 * sin(view.clock * 2.6), 0, -0.3 + 0.12 * sin(view.clock * 1.7))
		var sx: float = (src as Node2D).global_scale.x
		yaw = 0.35 * signf(sx) if absf(sx) > 0.01 else 0.0
		node.rotation.y = yaw
		if _horn != null:
			_horn.rotation.z = -f.horn_tilt
		if f.bow:
			_draw_bow(f.bow_pull, d)
		elif not f.seated:
			var moved: float = feet().distance_to(_last_feet)
			_last_feet = feet()
			_run = lerpf(_run, 1.0 if moved > 1.0 else 0.0, 0.3)
			if _run > 0.05:
				Props3D.walk(node, view.clock * 13.0, 0.8 * _run)
				yaw = 1.3 * signf(sx)
				node.rotation.y = yaw

	## Side on to the field: the bow arm stretched toward the target, the other hand drawing the string
	## back past the cheek, then an easy stance again.
	func _draw_bow(pull: float, d: float) -> void:
		_aim = move_toward(_aim, 1.0 if pull > 0.0 else 0.25, d * 4.0)
		node.rotation.y = 1.25
		var step: float = snappedf(pull, 0.25)
		if _bow == null or not is_equal_approx(step, _bow_at):
			if _bow != null:
				_bow.free()
			_bow = Props3D.bow(1.0, step, pull > 0.0)
			_bow.scale = Vector3.ONE * _h * 0.8
			node.get_node("Body").add_child(_bow)
			_bow_at = step
		_bow.position = Vector3(-0.1, lerpf(0.42, 0.62, _aim), lerpf(0.18, 0.36, _aim)) * _h
		_bow.rotation = Vector3(lerpf(0.9, -0.12, _aim), 0, 0)
		Props3D.arms(node, Vector2(1.45 * _aim, -0.35 * _aim + 0.12 + 0.5 * pull), Vector2(lerpf(0.6, 1.5, _aim), 0.02))
		(node.get_node("Body") as Node3D).rotation.x = -0.1 * pull
