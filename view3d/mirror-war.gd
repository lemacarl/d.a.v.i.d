class_name MirrorWar
extends RefCounted
## 3D stand-ins of the King's battles (StageWar, and the fortress and the well of StageBattle): how each army looks, the
## gear of shield men, archers and captains, arrows, banners, and the things that lie on a battlefield.
## Everything is measured in body heights (`k()` = a man), so it stays to scale.

## Clothes by `look`, laid over the plain soldier of MirrorActors.Scout.
const LOOKS: Dictionary = {
	&"syrian": {"robe": Color(0.28, 0.44, 0.36), "armor": Color(0.55, 0.5, 0.42), "hat_color": Color(0.62, 0.58, 0.5), "beard": Color(0.12, 0.09, 0.08), "shield": true},
	&"shobach": {"robe": Color(0.2, 0.3, 0.26), "armor": Color(0.8, 0.66, 0.3), "hat": &"helmet", "hat_color": Color(0.9, 0.76, 0.35), "beard": Color(0.1, 0.08, 0.07)},
	&"edomite": {"robe": Color(0.6, 0.36, 0.2), "hat": &"wrap", "hat_color": Color(0.75, 0.3, 0.2), "armor": Color(0.4, 0.28, 0.18), "beard": Color(0.35, 0.16, 0.08), "shield": true},
	&"ammonite": {"robe": Color(0.36, 0.3, 0.3), "armor": Color(0.62, 0.5, 0.24), "hat_color": Color(0.8, 0.68, 0.3), "beard": Color(0.12, 0.09, 0.08), "shield": true},
	&"joab": {"robe": Color(0.24, 0.42, 0.66), "armor": Color(0.6, 0.6, 0.62), "hat_color": Color(0.72, 0.72, 0.75), "beard": Color(0.16, 0.12, 0.1), "sash": Color(0.75, 0.2, 0.16)},
	&"abishai": {"robe": Color(0.16, 0.46, 0.45), "armor": Color(0.66, 0.52, 0.26), "hat_color": Color(0.8, 0.62, 0.28), "beard": Color(0.32, 0.18, 0.1), "sash": Color(0.93, 0.88, 0.74)},
}
const GREY: Color = Color(0.62, 0.58, 0.54)


## The hero of a part when he is not David the king: Joab, Abishai, or David with grey in his beard. Null for others.
static func hero(costume: StringName, k: float) -> Node3D:
	var o: Dictionary = {}
	match costume:
		&"joab", &"abishai":
			o = (LOOKS[costume] as Dictionary).merged({"height": 1.05 * k, "hat": &"helmet", "spear": true})
		&"old-king":
			o = StorySets.KING.merged({"height": 1.08 * k, "beard": GREY, "hair": GREY, "spear": true, "armor": Color(0.72, 0.58, 0.3)}, true)
		_:
			return null
	var n: Node3D = Kit3D.person(o)
	Kit3D.blob_shadow(n, 0.3 * k)
	return n


## Gear on top of the plain soldier `n` of height `h`.
static func gear(n: Node3D, kind: StringName, look: StringName, h: float) -> void:
	var body: Node3D = n.get_node("Body") as Node3D
	match kind:
		&"shield":
			var g: Node3D = Node3D.new()
			g.name = "Guard"
			body.add_child(g)
			var face: Color = Color(0.93, 0.76, 0.28) if look == &"golden" else Color(0.62, 0.4, 0.24)
			Kit3D._limb(g, "tower-shield", _draw_shield, {"rim": Color(0.78, 0.62, 0.28), "face": face, "boss": Color(0.86, 0.72, 0.36)}, h)
			var lit: MeshInstance3D = Kit3D.bright_box(g, Color(1.0, 0.88, 0.35), Vector3(0, 0, 0.035) * h, Vector3(0.36, 0.6, 0.012) * h)
			lit.name = "Lit"
			lit.visible = false
		&"archer":
			var b: Node3D = Props3D.bow(1.0, 0.0, false)
			b.name = "Bow"
			b.scale = Vector3.ONE * h * 0.72
			b.position = Vector3(-0.1, 0.56, 0.32) * h
			body.add_child(b)
			Props3D.arms(n, Vector2(1.0, -0.25), Vector2(1.45, 0.05))
			Kit3D.part(body, Kit3D.cyl_mesh(), Kit3D.LEATHER, Vector3(0.07, 0.6, -0.12) * h, Vector3(0.09, 0.32, 0.09) * h, Vector3(0, 0, -0.35))
		&"captain":
			var head: Node3D = body.get_node("Head") as Node3D
			Kit3D.part(head, Kit3D.box_mesh(), Color(0.8, 0.18, 0.14), Vector3(0, 0.145, -0.02) * h, Vector3(0.03, 0.12, 0.22) * h)
			Kit3D._limb(body, "cloak", _draw_cloak, {"c": Color(0.62, 0.14, 0.14)}, h)


static func _draw_shield(p: Ink3D.Pen) -> void:
	p.box("rim", Vector3.ZERO, Vector3(0.42, 0.68, 0.035))
	p.box("face", Vector3(0, 0, 0.014), Vector3(0.35, 0.6, 0.03))
	p.ball("boss", Vector3(0, 0, 0.032), Vector3(0.13, 0.13, 0.07), 10)


static func _draw_cloak(p: Ink3D.Pen) -> void:
	p.loft("c", [[Vector3(0, 0.12, -0.13), 0.17, 0.035, 0.1], [Vector3(0, 0.42, -0.11), 0.15, 0.03, 0.08], [Vector3(0, 0.68, -0.07), 0.11, 0.025]], 16, 8)


## Moves the shield: up before him, ringing when it is struck, dropped to his side while he is open.
static func pose_gear(n: Node3D, s: ActorSoldier, h: float, clock: float) -> void:
	var g: Node3D = n.get_node_or_null("Body/Guard") as Node3D
	if g != null:
		var open: float = clampf(s.open_left * 6.0, 0.0, 1.0)
		var wind: float = 0.12 if s.state == ActorSoldier.State.WINDUP else 0.0
		g.position = Vector3(-0.03, 0.42 + wind, 0.25).lerp(Vector3(-0.33, 0.3, 0.06), open) * h
		g.position.z += 0.03 * h * s.rang * sin(clock * 60.0)
		g.rotation = Vector3(-0.08, -1.1 * open, 0.25 * open)
		(g.get_node("Lit") as Node3D).visible = s.glow and fmod(clock, 0.7) < 0.5
	var b: Node3D = n.get_node_or_null("Body/Bow") as Node3D
	if b != null:
		var pull: float = 1.0 if s.state == ActorSoldier.State.WINDUP else 0.0
		Props3D.arms(n, Vector2(1.45, -0.35) if pull > 0.0 else Vector2(0.4, 0.1), Vector2(1.5, 0.05) if pull > 0.0 else Vector2(0.8, 0.05))
		b.position = Vector3(-0.1, 0.62 if pull > 0.0 else 0.45, 0.34 if pull > 0.0 else 0.24) * h
		b.rotation.x = 0.0 if pull > 0.0 else 0.7


class Arrow extends Mirror3D:
	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		var a: Node3D = Kit3D.model("arrow", func(p: Ink3D.Pen) -> void:
			p.rod(Kit3D.WOOD, Vector3(0, 0, -0.22), 0.44, 0.012, 0.012, Vector3(PI * 0.5, 0, 0))
			p.loft(Kit3D.STEEL, [[Vector3(0, 0, 0), 0.028, 0.012], [Vector3(0, 0, 0.08), 0.001, 0.001]], 6, 0, true)
			p.box(Color(0.9, 0.86, 0.78), Vector3(0, 0, -0.4), Vector3(0.05, 0.012, 0.09))
			p.box(Color(0.9, 0.86, 0.78), Vector3(0, 0, -0.4), Vector3(0.012, 0.05, 0.09)))
		a.scale = Vector3.ONE * k()
		a.position.y = 0.45 * k()
		n.add_child(a)
		Kit3D.blob_shadow(n, 0.12 * k())
		return n

	func update(_d: float) -> void:
		node.rotation.y = view.yaw_for(feet(), (src as ActorArrow).dir)


class Banner extends Mirror3D:
	var _cloth: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var n: Node3D = Node3D.new()
		Kit3D._limb(n, "war-pole", func(p: Ink3D.Pen) -> void:
			p.rod(Kit3D.WOOD, Vector3(0, 0.9, 0), 1.8, 0.03, 0.024)
			p.ball(Kit3D.BRONZE, Vector3(0, 1.82, 0), Vector3.ONE * 0.08, 8)
			for i in 5:
				var a: float = TAU * float(i) / 5.0
				p.ball(Kit3D.STONE_GREY, Vector3(cos(a) * 0.12, 0.05, sin(a) * 0.12), Vector3(0.16, 0.12, 0.14), 7), {}, k())
		_cloth = Node3D.new()
		n.add_child(_cloth)
		Kit3D._limb(_cloth, "war-cloth", func(p: Ink3D.Pen) -> void:
			for i in 5:
				p.box("c", Vector3(0.09 + 0.16 * float(i), 0, 0.03 * sin(float(i) * 1.3)), Vector3(0.17, 0.5, 0.025), Vector3(0, 0.18 * cos(float(i) * 1.3), 0))
			p.ball("sign", Vector3(0.4, 0.0, 0.03), Vector3(0.22, 0.22, 0.05), 10), {"c": (src as ActorBanner).color, "sign": Color(0.96, 0.82, 0.35)}, k())
		return n

	func update(_d: float) -> void:
		var b: ActorBanner = src as ActorBanner
		_cloth.position.y = lerpf(0.4, 1.5, b.up) * k()
		_cloth.scale = Vector3(maxf(0.15, b.up), 1.0, 1.0)
		_cloth.rotation.y = 0.2 * sin(view.clock * 2.4)


## A thing on the battlefield (ActorProp `kind`).
class Prop extends Mirror3D:
	var _live: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var p: ActorProp = src as ActorProp
		var n: Node3D = Node3D.new()
		var u: float = k() * p.size
		match p.kind:
			&"idol":
				_live = Node3D.new()
				n.add_child(_live)
				Kit3D._limb(_live, "idol", _draw_idol, {"wood": Color(0.5, 0.34, 0.2), "deep": Color(0.32, 0.2, 0.12), "paint": Color(0.75, 0.3, 0.2), "stone": Color(0.55, 0.52, 0.48)}, u)
				var fire: Node3D = Props3D.campfire(0.62 * u)
				fire.name = "Fire"
				fire.visible = false
				n.add_child(fire)
			&"golden-shields":
				_live = Node3D.new()
				n.add_child(_live)
				for i in 5:
					var s: Node3D = Node3D.new()
					Kit3D._limb(s, "round-shield", _draw_round, {"c": Color(0.95, 0.78, 0.3), "rim": Color(0.8, 0.6, 0.2)}, u)
					s.position = Vector3((float(i) - 2.0) * 0.3, 0.2, 0.08 * float(i % 2)) * u
					s.rotation = Vector3(-0.35, 0.25 * (float(i) - 2.0), 0)
					_live.add_child(s)
			&"jar":
				_live = Kit3D.jar(0.42 * u)
				n.add_child(_live)
			&"kneeling-king":
				_live = MirrorWar.hero(&"old-king", u)
				Props3D.kneel(_live, 1.08 * u, 0.35)
				n.add_child(_live)
			&"abishai", &"joab", &"israel", &"ammonite":
				var o: Dictionary = (MirrorWar.LOOKS[p.kind] as Dictionary) if MirrorWar.LOOKS.has(p.kind) else {"robe": Color(0.24, 0.42, 0.66), "hat_color": Color(0.7, 0.7, 0.74), "beard": Color(0.2, 0.14, 0.1)}
				_live = Kit3D.person(o.merged({"height": 1.05 * u, "hat": &"helmet", "spear": true}))
				n.add_child(_live)
			&"shobach-falls":
				_live = Kit3D.person((MirrorWar.LOOKS[&"shobach"] as Dictionary).merged({"height": 1.12 * u, "spear": true}))
				MirrorWar.gear(_live, &"captain", &"shobach", 1.12 * u)
				n.add_child(_live)
			&"wreck":
				# The captain's chariot, broken: one wheel off, the pole in the sand.
				_live = Chariot.car(u, true)
				_live.rotation = Vector3(0.3, 0.5, 0.35)
				(_live.get_node("WheelR") as Node3D).position = Vector3(0.75, 0.05, 0.35) * u
				(_live.get_node("WheelR") as Node3D).rotation = Vector3(0.15, 0, 0.1)
				n.add_child(_live)
			&"syrian-flag", &"israel-flag":
				_live = Node3D.new()
				n.add_child(_live)
				var mine: bool = p.kind == &"israel-flag"
				Kit3D._limb(_live, "flag", func(q: Ink3D.Pen) -> void:
					q.rod(Kit3D.WOOD, Vector3(0, 0.85, 0), 1.7, 0.026, 0.02)
					q.box("c", Vector3(0.28, 1.43, 0.0), Vector3(0.52, 0.44, 0.025), Vector3(0, 0.12, 0))
					q.ball("sign", Vector3(0.28, 1.43, 0.02), Vector3(0.18, 0.18, 0.05), 10), {"c": Color(0.22, 0.38, 0.75) if mine else Color(0.24, 0.42, 0.33), "sign": Color(0.96, 0.82, 0.35) if mine else Color(0.75, 0.66, 0.5)}, u)
			&"horn":
				_live = Node3D.new()
				n.add_child(_live)
				for i in 3:
					Kit3D.part(n, Kit3D.sphere_mesh(), Kit3D.STONE_GREY, Vector3((float(i) - 1.0) * 0.17, 0.1, 0) * u, Vector3(0.26, 0.24, 0.24) * u)
				_live.position.y = 0.09 * u
				_live.scale = Vector3.ONE * 0.65
				Kit3D._limb(_live, "ram-horn", func(q: Ink3D.Pen) -> void:
					q.loft(Color(0.93, 0.82, 0.55), [[Vector3(-0.26, 0.3, 0), 0.025, 0.025], [Vector3(-0.1, 0.27, 0), 0.035, 0.035], [Vector3(0.1, 0.32, 0), 0.055, 0.055], [Vector3(0.24, 0.46, 0), 0.085, 0.085]], 9), {}, u)
		Kit3D.blob_shadow(n, 0.35 * u)
		return n

	func update(_d: float) -> void:
		var p: ActorProp = src as ActorProp
		match p.kind:
			&"idol":
				var fire: Node3D = node.get_node("Fire") as Node3D
				fire.visible = p.state > 0.0
				if fire.visible:
					Props3D.flicker(fire, view.clock)
					fire.scale = Vector3.ONE * (0.6 + 0.9 * sin(minf(p.state, 0.8) * PI * 0.6))
				_live.scale = Vector3(1.0, maxf(0.05, 1.0 - p.state), 1.0)
				_live.visible = p.state < 1.0
			&"golden-shields", &"jar", &"horn":
				_live.visible = p.state <= 0.0
			&"kneeling-king":
				node.rotation.y = view.yaw_for(feet(), Vector2.RIGHT)
				_live.get_node("Body").scale.y = 1.0 + 0.02 * sin(view.clock * 5.0)
			&"syrian-flag":
				_live.rotation.z = -1.5 * p.state * p.state
			&"abishai", &"joab", &"israel", &"ammonite":
				node.rotation.y = view.yaw_for(feet(), Vector2.RIGHT if p.facing.x > 0.0 else Vector2.LEFT)
				if p.state <= 0.0 and p.facing.x != 0.0:
					# He holds his ground: spear against spear.
					(_live.get_node("Body") as Node3D).rotation.x = 0.1 * maxf(0.0, sin(view.clock * 3.0 + p.position.y))
				Kit3D.arms_up(_live, 0.5 if p.state > 0.0 else 0.0)
			&"shobach-falls":
				# He sways, then lies back on the ground.
				var t: float = p.state
				node.rotation.y = view.yaw_for(feet(), Vector2.LEFT)
				_live.rotation.x = -1.45 * smoothstep(0.35, 1.0, t)
				_live.rotation.z = 0.15 * sin(t * 14.0) * (1.0 - t)
				_live.position.y = 0.12 * k() * smoothstep(0.35, 1.0, t)

	## A carved post with a staring face, on a flat stone, nearly as high as a man.
	static func _draw_idol(p: Ink3D.Pen) -> void:
		p.box("stone", Vector3(0, 0.05, 0), Vector3(0.42, 0.1, 0.36))
		p.loft("wood", [[Vector3(0, 0.1, 0), 0.12, 0.11], [Vector3(0, 0.5, 0), 0.13, 0.12, 0.0, 0.0, 0.8], [Vector3(0, 0.55, 0), 0.1, 0.09], [Vector3(0, 0.62, 0), 0.14, 0.12, 0.0, 0.0, 0.8], [Vector3(0, 0.86, 0), 0.13, 0.11], [Vector3(0, 0.92, 0), 0.05, 0.05]], 10)
		p.box("paint", Vector3(0, 0.4, 0.0), Vector3(0.28, 0.05, 0.26))
		p.box("deep", Vector3(0, 0.63, 0.115), Vector3(0.12, 0.03, 0.03), Vector3.ZERO, false)
		for x in [-1.0, 1.0]:
			p.ball("paint", Vector3(x * 0.055, 0.76, 0.115), Vector3(0.05, 0.05, 0.03), 7)
			p.box("wood", Vector3(x * 0.17, 0.36, 0.04), Vector3(0.06, 0.26, 0.07), Vector3(-0.3, 0, x * 0.2))

	static func _draw_round(p: Ink3D.Pen) -> void:
		var face: Transform3D = Transform3D(Basis.from_euler(Vector3(PI * 0.5, 0, 0)), Vector3.ZERO)
		p.loft("rim", [[Vector3(0, -0.012, 0), 0.2, 0.2], [Vector3(0, 0.01, 0), 0.2, 0.2, 0.0, 0.0, 0.9]], 18, 0, false, false, true, face)
		p.loft("c", [[Vector3(0, 0.008, 0), 0.16, 0.16], [Vector3(0, 0.03, 0), 0.1, 0.1, 0.0, 0.0, 0.8], [Vector3(0, 0.06, 0), 0.03, 0.03]], 18, 0, false, false, true, face)


## A war chariot (5.1, 5.5): two horses, a light car with two wheels, a driver and a spearman. Lengths in men: a horse's
## back is 0.78 high and he is 1.35 long, a wheel is 0.27 round, the whole team 1.9 long.
class Chariot extends Mirror3D:
	var _team: Node3D = null
	var _car: Node3D = null
	var _crew: Node3D = null
	var _roll: float = 0.0
	var _boss: bool = false

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		face_motion = false
		walk_anim = false

	func build() -> Node3D:
		var c: ActorChariot = src as ActorChariot
		var h: float = k()
		var n: Node3D = Node3D.new()
		_team = Node3D.new()
		n.add_child(_team)
		for x in [-1.0, 1.0]:
			var horse: Node3D = MirrorWar.horse(h, Color(0.42, 0.26, 0.16) if x < 0.0 else Color(0.3, 0.2, 0.15))
			horse.position = Vector3(x * 0.2, 0, 0.42) * h
			_team.add_child(horse)
		_car = Chariot.car(h, c.boss)
		_car.position = Vector3(0, 0, -0.62) * h
		n.add_child(_car)
		_crew = Node3D.new()
		_car.add_child(_crew)
		for i in 2:
			var o: Dictionary = (MirrorWar.LOOKS[&"shobach" if c.boss and i == 0 else (c.look if MirrorWar.LOOKS.has(c.look) else &"syrian")] as Dictionary).merged({"height": (1.12 if c.boss and i == 0 else 1.0) * h, "hat": &"helmet", "spear": i == 0, "shield": false}, true)
			var m: Node3D = Kit3D.person(o)
			m.position = Vector3(-0.14 if i == 0 else 0.15, 0.3, 0.02) * h
			if i == 1:
				Props3D.arms(m, Vector2(1.0, 0.0), Vector2(1.0, 0.0))
			_crew.add_child(m)
		Kit3D.blob_shadow(n, 0.7 * h)
		return n

	func update(delta: float) -> void:
		var c: ActorChariot = src as ActorChariot
		node.rotation.y = view.yaw_for(feet(), Vector2(c.dir, 0))
		var going: bool = c.state == ActorChariot.State.CHARGE or c.state == ActorChariot.State.TURN
		if going:
			_roll += delta
		for i in 2:
			var horse: Node3D = _team.get_child(i) as Node3D
			Props3D.trot(horse, _roll * 15.0 + 0.7 * float(i), 0.7)
			horse.position.y = absf(sin(_roll * 15.0 + float(i))) * 0.06 * k() if going else 0.0
		for w in ["WheelL", "WheelR"]:
			(_car.get_node(w).get_child(0) as Node3D).rotation.y = _roll * 14.0
		var wreck: bool = c.state == ActorChariot.State.WRECK
		_crew.visible = not wreck
		_car.rotation.z = 0.32 if wreck else (0.05 * sin(_roll * 23.0) if going else 0.0)
		_car.rotation.x = -0.12 if wreck else 0.0
		# The horses break free and run off past the rock.
		_team.visible = c.free < 1.0
		_team.position = Vector3(6.0 * c.free * c.free, 0, 7.0 * c.free * c.free) * k()
		_team.rotation.y = 0.75 * minf(1.0, c.free * 4.0)
		if c.free > 0.0 and c.free < 1.0:
			for i in 2:
				Props3D.trot(_team.get_child(i) as Node3D, view.clock * 15.0, 0.7)

	## The car alone, on its two wheels.
	static func car(h: float, boss: bool) -> Node3D:
		var n: Node3D = Node3D.new()
		Kit3D._limb(n, "chariot-car", _draw_car, {"wood": Color(0.55, 0.36, 0.2), "rim": Color(0.8, 0.62, 0.28), "face": Color(0.85, 0.68, 0.3) if boss else Color(0.3, 0.45, 0.36)}, h)
		for x in [-1.0, 1.0]:
			var w: Node3D = Kit3D._pivot(n, "Wheel" + ("L" if x < 0.0 else "R"), Vector3(x * 0.36, 0.27, 0) * h)
			w.rotation.z = PI * 0.5
			Kit3D._limb(w, "wheel", Kit3D._draw_wheel, {}, h, false)
		return n

	static func _draw_car(p: Ink3D.Pen) -> void:
		p.box("wood", Vector3(0, 0.28, 0), Vector3(0.62, 0.05, 0.42))
		p.loft("face", [[Vector3(0, 0.3, 0.2), 0.32, 0.04, 0.0, 0.0, 0.9], [Vector3(0, 0.68, 0.23), 0.29, 0.04, 0.0, 0.0, 0.9]], 14)
		for x in [-1.0, 1.0]:
			p.box("face", Vector3(x * 0.3, 0.45, 0.03), Vector3(0.035, 0.32, 0.36), Vector3(0.12, 0, 0))
			p.box("rim", Vector3(x * 0.3, 0.62, 0.03), Vector3(0.05, 0.04, 0.38), Vector3(0.12, 0, 0))
		p.box("rim", Vector3(0, 0.69, 0.23), Vector3(0.6, 0.045, 0.07))
		p.rod("wood", Vector3(0, 0.27, 0), 0.8, 0.028, 0.028, Vector3(0, 0, PI * 0.5))
		p.rod("wood", Vector3(0, 0.45, 0.75), 1.15, 0.025, 0.02, Vector3(PI * 0.5 - 0.3, 0, 0))
		p.rod("wood", Vector3(0, 0.74, 1.22), 0.62, 0.028, 0.028, Vector3(0, 0, PI * 0.5))


const HORSE_LEGS: Array = [[-0.1, 0.52, 0.3, false], [0.1, 0.52, 0.3, false], [-0.1, 0.52, -0.3, true], [0.1, 0.52, -0.3, true]]


## A horse beside a man `h` high: his back is at 0.78 of it, his ears a little above the man's head. Faces +z.
static func horse(h: float, c: Color) -> Node3D:
	return Kit3D._beast("horse", _draw_horse, Kit3D._draw_beast_leg.bind(0.52, 0.055, Vector3(0.075, 0.07, 0.09), "fur", Kit3D.DARK),
		HORSE_LEGS, {"fur": c, "mane": c.darkened(0.55), "band": Color(0.75, 0.25, 0.18)}, h)


static func _draw_horse(p: Ink3D.Pen) -> void:
	p.loft("fur", [
		[Vector3(0, 0.66, -0.44), 0.04, 0.06], [Vector3(0, 0.65, -0.36), 0.13, 0.14], [Vector3(0, 0.62, -0.08), 0.135, 0.15],
		[Vector3(0, 0.63, 0.22), 0.13, 0.16], [Vector3(0, 0.75, 0.38), 0.08, 0.14], [Vector3(0, 0.92, 0.5), 0.055, 0.095], [Vector3(0, 1.02, 0.55), 0.03, 0.05]], 14, 0, true)
	p.loft("fur", [[Vector3(0, 1.04, 0.47), 0.04, 0.05], [Vector3(0, 1.02, 0.56), 0.06, 0.075], [Vector3(0, 0.93, 0.7), 0.042, 0.055], [Vector3(0, 0.89, 0.76), 0.035, 0.04]], 10, 0, true)
	p.box("mane", Vector3(0, 0.95, 0.38), Vector3(0.03, 0.34, 0.08), Vector3(0.65, 0, 0))
	for x in [-1.0, 1.0]:
		p.ball("fur", Vector3(x * 0.035, 1.13, 0.5), Vector3(0.035, 0.1, 0.035), 6)
	p.loft("mane", [[Vector3(0, 0.7, -0.44), 0.035, 0.035], [Vector3(0, 0.55, -0.52), 0.05, 0.05], [Vector3(0, 0.3, -0.5), 0.015, 0.015]], 8)
	p.loft("band", [[Vector3(0, 0.63, 0.17), 0.137, 0.167, 0.0, 0.0, 0.9], [Vector3(0, 0.63, 0.22), 0.135, 0.166, 0.0, 0.0, 0.9]], 14, 0, true)
	Kit3D._draw_eyes(p, 0.055, 1.02, 0.6, 0.022, Kit3D.DARK)


## Ishbi-benob (5.6): 1.8 times as high as a man, in new bronze.
class Giant extends Mirror3D:
	const HIGH: float = 1.8
	var _spear: Node3D = null
	var _blob: Node3D = null

	func _init(s: CanvasItem, v: View3D) -> void:
		super(s, v)
		hide_2d = false
		face_motion = false

	func build() -> Node3D:
		var h: float = HIGH * k()
		var n: Node3D = Kit3D.person({"height": h, "robe": Color(0.45, 0.18, 0.15), "armor": Color(0.85, 0.62, 0.26), "hat": &"helmet", "hat_color": Color(0.88, 0.66, 0.28), "beard": Color(0.28, 0.12, 0.07), "hair": Color(0.2, 0.09, 0.06), "sash": Color(0.35, 0.2, 0.12)})
		_spear = Kit3D.model("giant-spear", func(p: Ink3D.Pen) -> void:
			p.rod(Kit3D.WOOD, Vector3(0, 0, 0), 1.25, 0.024, 0.024)
			p.loft(Color(0.85, 0.62, 0.26), [[Vector3(0, -0.6, 0), 0.03, 0.03], [Vector3(0, -0.66, 0), 0.06, 0.018], [Vector3(0, -0.84, 0), 0.001, 0.001]], 6))
		_spear.scale = Vector3.ONE * h
		n.add_child(_spear)
		_blob = Kit3D.blob_shadow(n, 0.3 * h)
		return n

	func update(_d: float) -> void:
		var g: ActorGiant = src as ActorGiant
		var h: float = HIGH * k()
		var face: Vector2 = g.heading
		yaw = lerp_angle(yaw, view.yaw_for(feet(), face), 0.2)
		node.rotation = Vector3(0, yaw, 0)
		_blob.visible = g.state != ActorGiant.State.FALL
		var up: float = 0.0
		var down: float = 0.0
		match g.state:
			ActorGiant.State.AIM:
				up = clampf(g.t * 1.6, 0.0, 1.0)
			ActorGiant.State.STUCK:
				down = 1.0
			ActorGiant.State.LOOM:
				up = 1.0
		_body.rotation.x = 0.3 * down - 0.12 * up
		if g.rang > 0.0:
			_body.rotation.z = 0.05 * sin(view.clock * 60.0) * g.rang
		else:
			_body.rotation.z = 0.0
		var r: float = lerpf(0.5, 2.5, up)
		r = lerpf(r, 1.1, down)
		Props3D.arms(node, Vector2(r, -0.1), Vector2(r * 0.9, -0.15))
		# The spear: upright at his side, lifted over his head, or driven into the ground before him.
		# It always passes through his right hand.
		var hand: Vector3 = _body.transform * ((_body.get_node("ArmR") as Node3D).transform * (Props3D.HAND * h))
		var lean: float = lerpf(lerpf(0.0, -0.75, up), -0.55, down)
		var turn: Basis = Basis.from_euler(Vector3(lean, 0, 0))
		var slide: float = lerpf(lerpf(0.41, 0.1, up), 0.09, down)
		_spear.transform = Transform3D(turn.scaled(Vector3.ONE * h), hand + turn.y * slide * h)
		if g.state == ActorGiant.State.HURT:
			_body.rotation.x = -0.35 * sin(g.t * PI)
		if g.state == ActorGiant.State.FALL:
			var f: float = smoothstep(0.3, 1.0, g.t)
			node.rotation = Vector3(0, yaw, 0)
			node.rotate_object_local(Vector3.RIGHT, -1.45 * f)
			node.position.y += 0.12 * h * f
