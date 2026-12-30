class_name MirrorWar
extends RefCounted
## 3D stand-ins of the King's battles (StageWar, and the fortress and the well of StageBattle): how each army looks, the
## gear of shield men, archers and captains, arrows, banners, and the things that lie on a battlefield.
## Everything is measured in body heights (`k()` = a man), so it stays to scale.

## Clothes by `look`, laid over the plain soldier of MirrorActors.Scout.
const LOOKS: Dictionary = {
	&"syrian": {"robe": Color(0.28, 0.44, 0.36), "armor": Color(0.55, 0.5, 0.42), "hat_color": Color(0.62, 0.58, 0.5), "beard": Color(0.12, 0.09, 0.08), "shield": true},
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
			Kit3D.part(head, Kit3D.box_mesh(), Color(0.8, 0.18, 0.14), Vector3(0, 0.17, -0.02) * h, Vector3(0.03, 0.1, 0.24) * h)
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
			&"golden-shields", &"jar":
				_live.visible = p.state <= 0.0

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
