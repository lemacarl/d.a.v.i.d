class_name StorySets
extends RefCounted
## The acted scenes behind cutscene lines: who stands where, what they hold and what they do, one per
## visual cue (`CUES`). `build` places the people of a scene in a fresh node; `tick` moves them from the
## scene's own clock. Positions are canvas points, so a scene reads the same as its place on the screen.
## Everyone is drawn to one scale: a grown person is `MAN` metres tall, David as a boy a little less,
## Goliath almost twice that. Nothing here reads or changes a rule.

const MAN: float = 1.15
const BOY: float = 0.98
const CHILD: float = 0.74
const GOLIATH: float = 2.15
## The scene of each cue: [set, step]. Steps of one set share their scenery and cast.
const CUES: Dictionary = {
	"jesse-gives-david-bread": [&"errand", 0],
	"david-takes-the-bread": [&"errand", 1],
	"two-armies-two-hills": [&"challenge", 0],
	"soldiers-step-back-afraid": [&"challenge", 1],
	"eliab-scolds-david": [&"challenge", 2],
	"saul-and-david-in-tent": [&"armor", 0],
	"saul-armor-on-david": [&"armor", 1],
	"saul-armor-david-falls": [&"armor", 2],
	"slow-motion-stone-flies": [&"duel", 0],
	"goliath-falls-on-his-face": [&"duel", 1],
	"david-takes-goliaths-sword": [&"duel", 2],
	"philistines-run-israel-cheers": [&"duel", 3],
	"women-dance-tambourines": [&"dance", 0],
	"saul-watches-jealous": [&"dance", 1],
	"field-big-stone-jonathan": [&"field", 0],
	"field-hide": [&"field", 1],
	"arrow-lands-past-boy": [&"field", 3],
	"david-comes-out-hug": [&"field", 2],
	"nob-david-asks-bread": [&"nob", 0],
	"nob-ahimelech-gives-bread": [&"nob", 1],
	"nob-ahimelech-brings-sword": [&"nob", 2],
	"nob-david-takes-sword": [&"nob", 3],
	"men-march-abigail-donkey": [&"abigail", 0],
	"abigail-bows-with-gifts": [&"abigail", 1],
	"david-accepts-the-gift": [&"abigail", 2],
	"grey-sky-messenger": [&"news", 0],
	"david-mourns-jonathan": [&"news", 1],
	"david-plays-slow-song": [&"news", 2],
	"night-palace-nathan": [&"palace", 0],
	"david-kneels-before-the-lord": [&"palace", 1],
	"long-table-palace": [&"table", 0],
	"abishai-saved-the-king": [&"lamp", 0],
	"old-david-lamp-harp": [&"lamp", 1],
	"king-david-over-israel": [&"zion", 0],
	"david-with-young-solomon": [&"zion", 1],
}

const JESSE: Dictionary = {"robe": Color(0.55, 0.42, 0.28), "trim": Color(0.75, 0.62, 0.4), "beard": Color(0.78, 0.76, 0.72), "hat": &"wrap"}
const SHEPHERD: Dictionary = {"robe": Color(0.25, 0.42, 0.78), "hair": Color(0.45, 0.22, 0.1), "sash": Color(0.85, 0.7, 0.35), "sling": true}
const WARRIOR: Dictionary = {"robe": Color(0.2, 0.34, 0.62), "armor": Color(0.42, 0.3, 0.2), "hair": Color(0.45, 0.22, 0.1), "sash": Color(0.75, 0.6, 0.3)}
## David in Chapter 4, before the crown: the same man, grown (he is thirty, 2 Sam 5:4).
const GROWN: Dictionary = {"robe": Color(0.2, 0.34, 0.62), "armor": Color(0.42, 0.3, 0.2), "hair": Color(0.45, 0.22, 0.1), "beard": Color(0.45, 0.22, 0.1), "sash": Color(0.75, 0.6, 0.3)}
const KING: Dictionary = {"robe": Color(0.22, 0.36, 0.72), "trim": Color(0.88, 0.72, 0.3), "sash": Color(0.88, 0.72, 0.3), "hair": Color(0.45, 0.22, 0.1), "beard": Color(0.45, 0.22, 0.1), "hat": &"crown"}
## The same king after many battles, his hair and beard gone grey (5.6).
const OLD_KING: Dictionary = {"robe": Color(0.22, 0.36, 0.72), "trim": Color(0.88, 0.72, 0.3), "sash": Color(0.88, 0.72, 0.3), "hair": Color(0.66, 0.62, 0.58), "beard": Color(0.7, 0.67, 0.63), "hat": &"crown"}
const SAUL: Dictionary = {"robe": Color(0.45, 0.2, 0.55), "trim": Color(0.85, 0.7, 0.3), "sash": Color(0.9, 0.78, 0.25), "beard": Color(0.35, 0.25, 0.18), "hair": Color(0.3, 0.2, 0.12), "hat": &"crown"}
const JONATHAN: Dictionary = {"robe": Color(0.5, 0.2, 0.3), "trim": Color(0.85, 0.7, 0.35), "hair": Color(0.32, 0.18, 0.1), "sash": Color(0.85, 0.7, 0.35), "short": true}
const PRIEST: Dictionary = {"robe": Color(0.95, 0.94, 0.9), "trim": Color(0.35, 0.4, 0.75), "sash": Color(0.35, 0.4, 0.75), "hat": &"cap", "beard": Color(0.82, 0.8, 0.76)}
const ISRAEL: Color = Color(0.3, 0.4, 0.7)
const PHILISTIA: Color = Color(0.6, 0.25, 0.2)


## The set and step of a cue, or [] when the cue has no acted scene.
static func scene_of(cue: String) -> Array:
	return CUES.get(cue, []) as Array


## A scene node: its cast by name, its step and its clock.
class Story extends Node3D:
	var kind: StringName = &""
	var step: int = 0
	var t: float = 0.0
	var cast: Dictionary = {}
	var home: Dictionary = {}
	var view: View3D = null

	func who(n: String) -> Node3D:
		return cast.get(n) as Node3D

	## Everyone whose name starts with `prefix`, in the order they were placed.
	func all(prefix: String) -> Array[Node3D]:
		var out: Array[Node3D] = []
		for k in cast:
			if str(k).begins_with(prefix):
				out.append(cast[k])
		return out

	## Places a model at canvas point `p`, turned `yaw` (0 faces the screen, PI/2 faces right).
	func put(n: String, node: Node3D, p: Vector2, yaw: float = 0.0, shadow: float = 0.3) -> Node3D:
		node.position = view.ground(p)
		node.rotation.y = yaw
		add_child(node)
		if shadow > 0.0:
			Kit3D.blob_shadow(node, shadow)
		if n != "":
			cast[n] = node
			home[n] = p
		return node

	func person(n: String, look: Dictionary, h: float, p: Vector2, yaw: float = 0.0) -> Node3D:
		var o: Dictionary = look.duplicate()
		o["height"] = h
		return put(n, Kit3D.person(o), p, yaw, h * 0.28)

	## Moves a model along the ground: `k` 0..1 from `a` to `b`.
	func slide(n: String, a: Vector2, b: Vector2, k: float) -> void:
		who(n).position = view.ground(a.lerp(b, clampf(k, 0.0, 1.0)))


static func build(view: View3D, kind: StringName, step: int) -> Story:
	var s: Story = Story.new()
	s.view = view
	s.kind = kind
	s.step = step
	match kind:
		&"errand":
			_errand(s)
		&"challenge":
			_challenge(s)
		&"armor":
			_armor(s)
		&"duel":
			_duel(s)
		&"dance":
			_dance(s)
		&"field":
			_field(s)
		&"nob":
			_nob(s)
		&"abigail":
			_abigail(s)
		&"news":
			_news(s)
		&"palace":
			_palace(s)
		&"table":
			_table(s)
		&"lamp":
			_lamp(s)
		&"zion":
			_zion(s)
	tick(s, 0.0)
	return s


static func tick(s: Story, delta: float) -> void:
	s.t += delta
	match s.kind:
		&"errand":
			_tick_errand(s)
		&"challenge":
			_tick_challenge(s)
		&"armor":
			_tick_armor(s)
		&"duel":
			_tick_duel(s)
		&"dance":
			_tick_dance(s)
		&"field":
			_tick_field(s)
		&"nob":
			_tick_nob(s)
		&"abigail":
			_tick_abigail(s)
		&"news":
			_tick_news(s)
		&"palace":
			_tick_palace(s)
		&"table":
			_tick_table(s)
		&"lamp":
			_tick_lamp(s)
		&"zion":
			_tick_zion(s)


## 0..1 as the scene clock runs from `a` to `b`, eased.
static func _k(s: Story, a: float, b: float) -> float:
	return smoothstep(a, b, s.t)


static func _soldier(robe: Color, i: int, spear: bool = true) -> Dictionary:
	return {"robe": robe.lightened(0.05 * float(i % 4)), "hat": &"helmet", "hat_color": Color(0.7, 0.62, 0.35), "beard": Color(0.2 + 0.05 * float(i % 3), 0.14, 0.1), "spear": spear, "short": true}


# ---------------------------------------------------------------- 2.1 Jesse sends David

static func _errand(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.far_hills(s.view, s, Color(0.62, 0.66, 0.48), Color(0.46, 0.6, 0.36))
	var home: Node3D = Kit3D.house(4.6, 2.5, 3.0)
	s.put("", home, Vector2(470, 640), 0.25, 0.0)
	s.put("", Kit3D.tree(4.2, Color(0.24, 0.46, 0.22)), Vector2(1560, 610), 0.0, 0.0)
	for q in [[Vector2(1420, 690), 1.2], [Vector2(1640, 730), -1.0], [Vector2(1280, 640), 0.6]]:
		s.put("sheep%d" % s.cast.size(), Kit3D.sheep(), q[0], q[1], 0.0)
	var jesse: Node3D = s.person("jesse", JESSE, MAN, Vector2(800, 850), 1.0)
	var david: Node3D = s.person("david", SHEPHERD, BOY, Vector2(1090, 860), -1.0)
	var given: bool = s.step > 0
	var basket: Node3D = Props3D.basket(0.4)
	basket.name = "Basket"
	if given:
		basket.position = Vector3(0, 0.40, 0.26) * BOY
		(david.get_node("Body") as Node3D).add_child(basket)
		Props3D.arms(david, Vector2(0.95, -0.12), Vector2(0.95, -0.12))
	else:
		basket.position = Vector3(0, 0.40, 0.27) * MAN
		(jesse.get_node("Body") as Node3D).add_child(basket)
		Props3D.arms(jesse, Vector2(0.95, -0.12), Vector2(0.95, -0.12))


static func _tick_errand(s: Story) -> void:
	for sh in s.all("sheep"):
		(sh.get_node("Body") as Node3D).rotation.x = 0.05 * sin(s.t * 1.5 + sh.position.x)
	if s.step == 0:
		Props3D.arms(s.who("david"), Vector2(0.9 * _k(s, 1.0, 2.0), 0.05), Vector2(0.9 * _k(s, 1.0, 2.0), 0.05))
		return
	# Off he runs, with a wave from his father.
	var k: float = _k(s, 1.6, 4.2)
	s.slide("david", Vector2(1090, 860), Vector2(1700, 800), k)
	s.who("david").rotation.y = lerpf(-1.0, 1.4, _k(s, 1.0, 1.7))
	if s.t > 1.6:
		Props3D.walk(s.who("david"), s.t * 11.0, 0.7)
	var wave: float = _k(s, 1.8, 2.4)
	Props3D.arms(s.who("jesse"), Vector2(2.4 * wave, 0.12 + (0.35 + 0.25 * sin(s.t * 7.0)) * wave), Vector2(0.0, 0.12))


# ---------------------------------------------------------------- 2.3 the giant's challenge

static func _valley(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.far_hills(s.view, s, Color(0.62, 0.62, 0.45), Color(0.5, 0.55, 0.36))


static func _goliath() -> Node3D:
	return Kit3D.person({"height": GOLIATH, "robe": Color(0.5, 0.36, 0.2), "armor": Color(0.72, 0.52, 0.22), "hat": &"helmet", "beard": Color(0.2, 0.14, 0.1), "hair": Color(0.15, 0.1, 0.08), "sash": Color(0.55, 0.38, 0.18), "short": true})


static func _challenge(s: Story) -> void:
	_valley(s)
	Sets3D.army(s.view, s, Vector2(330, 575), ISRAEL, 15)
	Sets3D.army(s.view, s, Vector2(1610, 575), PHILISTIA, 15)
	var g: Node3D = _goliath()
	var spear: Node3D = Node3D.new()
	Kit3D._limb(spear, "giant-spear", _giant_spear, {}, GOLIATH, false)
	Props3D.hold(g, "R", spear, GOLIATH, Vector3(0.9, 0, 0))
	s.put("goliath", g, Vector2(1500, 740), -0.8, 0.6)
	if s.step == 0:
		for i in 4:
			s.person("guard%d" % i, _soldier(ISRAEL, i), MAN, Vector2(150 + 150 * i, 850 - 25 * (i % 2)), 1.0)
		return
	for i in 4:
		s.person("guard%d" % i, _soldier(ISRAEL, i), MAN, Vector2(230 + 125 * i, 800 + 45 * (i % 2)), 1.0)
	var david: Node3D = s.person("david", SHEPHERD, BOY, Vector2(1010, 860), 1.2 if s.step == 1 else -1.0)
	Props3D.arms(david, Vector2(0, 0.12), Vector2(0, 0.12))
	if s.step == 2:
		s.person("eliab", {"robe": Color(0.72, 0.2, 0.18), "armor": Color(0.55, 0.46, 0.3), "beard": Color(0.3, 0.16, 0.08), "hair": Color(0.3, 0.16, 0.08), "short": true}, MAN * 1.08, Vector2(740, 865), 1.05)


static func _giant_spear(p: Ink3D.Pen) -> void:
	p.rod(Kit3D.WOOD, Vector3(0, 0.12, 0), 1.25, 0.018, 0.016)
	p.loft(Kit3D.STEEL, [[Vector3(0, 0.74, 0), 0.014, 0.014], [Vector3(0, 0.8, 0), 0.045, 0.012], [Vector3(0, 0.96, 0), 0.001, 0.001]], 6)


static func _tick_challenge(s: Story) -> void:
	var g: Node3D = s.who("goliath")
	if s.step == 0:
		# He walks out between the armies and roars.
		s.slide("goliath", Vector2(1500, 690), Vector2(1080, 800), s.t / 3.0)
		if s.t < 3.0:
			Props3D.walk(g, s.t * 5.0, 0.4)
		else:
			Props3D.walk(g, 0.0, 0.0)
	var roar: float = (_k(s, 3.0, 3.4) if s.step == 0 else 0.3) * (0.75 + 0.25 * sin(s.t * 5.0))
	Props3D.arms(g, Vector2(0.9, 0.2), Vector2(2.2 * roar, 0.15 + 0.6 * roar))
	if s.step == 0:
		return
	var back: float = _k(s, 0.3, 1.8) if s.step == 1 else 1.0
	for i in 4:
		var n: String = "guard%d" % i
		var from: Vector2 = s.home[n]
		s.slide(n, from + Vector2(90, 0), from - Vector2(60, 0), back)
		var shake: float = 0.03 * sin(s.t * 22.0 + float(i))
		(s.who(n).get_node("Body") as Node3D).rotation.x = -0.16 * back + shake
		if s.step == 1 and s.t < 1.8:
			Props3D.walk(s.who(n), -s.t * 6.0, 0.3)
	var david: Node3D = s.who("david")
	if s.step == 1:
		# David points at the giant: who is he?
		Props3D.arms(david, Vector2(1.45 * _k(s, 0.8, 1.3), 0.05), Vector2(0, 0.12))
	else:
		Props3D.arms(s.who("eliab"), Vector2(1.3 + 0.12 * sin(s.t * 7.0), 0.05), Vector2(0.3, 0.45))
		var shrug: float = _k(s, 3.6, 4.2)
		Props3D.arms(david, Vector2(0.7 * shrug, 0.12 + 0.55 * shrug), Vector2(0.7 * shrug, 0.12 + 0.55 * shrug))


# ---------------------------------------------------------------- 2.4 Saul's armor

static func _armor(s: Story) -> void:
	Sets3D.look(s.view, &"interior")
	s.put("", Kit3D.tent(9.0, Color(0.55, 0.42, 0.3)), Vector2(960, 560), 0.12, 0.0)
	var saul: Node3D = s.person("saul", SAUL, MAN * 1.1, Vector2(700, 850), 0.95)
	Props3D.arms(saul, Vector2(0, 0.12), Vector2(0, 0.12))
	if s.step == 0:
		var stand: Node3D = Kit3D.person({"height": MAN, "robe": Color(0.5, 0.4, 0.3), "armor": Color(0.72, 0.62, 0.35), "hat": &"helmet", "shield": true})
		s.put("stand", stand, Vector2(1520, 760), -0.3)
		s.person("david", SHEPHERD, BOY, Vector2(1130, 860), -0.95)
		return
	# Saul's own coat of bronze, far too big, and his helmet over David's eyes.
	var o: Dictionary = {"height": BOY, "robe": Color(0.25, 0.42, 0.78), "armor": Color(0.8, 0.66, 0.34), "hat": &"helmet", "hat_color": Color(0.85, 0.7, 0.36), "hair": Color(0.45, 0.22, 0.1), "shield": true, "short": true}
	var d: Node3D = s.put("david", Kit3D.person(o), Vector2(1130, 860), -0.35, 0.35)
	var mail: Node3D = Kit3D.model("big-mail", func(p: Ink3D.Pen) -> void:
		var rows: Array = []
		for i in 11:
			var y: float = 0.2 + 0.046 * float(i)
			rows.append([Vector3(0, y, 0), 0.165 - 0.004 * absf(float(i) - 3.0), 0.135 - 0.003 * float(i), 0.0, 0.0, 0.95 if i % 2 == 1 else 0.0])
		p.loft(Color(0.8, 0.66, 0.34), rows, 16))
	mail.scale = Vector3.ONE * BOY
	mail.position.y = 0.0 if s.step == 1 else 0.13 * BOY # it rides up to his chin when he sits
	(d.get_node("Body") as Node3D).add_child(mail)
	var head: Node3D = d.get_node("Body/Head") as Node3D
	for c in head.get_children():
		(c as Node3D).scale *= Vector3(1.12, 1.05, 1.12)
	head.position.y += 0.02
	var sw: Node3D = Props3D.sword(0.95)
	Props3D.hold(d, "R", sw, BOY, Vector3(2.7, 0, 0))


static func _tick_armor(s: Story) -> void:
	if s.step == 0:
		var talk: float = 0.5 + 0.5 * sin(s.t * 2.2)
		Props3D.arms(s.who("saul"), Vector2(0.9 + 0.25 * talk, 0.15), Vector2(0.1, 0.15))
		return
	var d: Node3D = s.who("david")
	var body: Node3D = d.get_node("Body") as Node3D
	if s.step == 1:
		# Wobble, wobble...
		var w: float = minf(s.t * 0.28, 0.42)
		d.rotation.z = sin(s.t * 6.5) * w * 0.55
		d.rotation.x = sin(s.t * 4.1) * w * 0.3
		s.slide("david", Vector2(1130, 860), Vector2(1190, 860), 0.5 + 0.5 * sin(s.t * 3.0))
		Props3D.walk(d, s.t * 7.0, 0.35)
		Props3D.arms(d, Vector2(0.3, 0.7 + 0.4 * sin(s.t * 6.5)), Vector2(0.3, 0.7 - 0.4 * sin(s.t * 6.5)))
		return
	# ...clank: he sits on the ground with his legs out and the helmet over his eyes.
	var k: float = clampf(s.t / 0.35, 0.0, 1.0)
	d.rotation = Vector3(-0.3 * k, -0.35, 0.0)
	Props3D.sit(d, lerpf(0.45, 0.15, k), BOY)
	for leg in ["LegL", "LegR"]:
		(body.get_node(leg) as Node3D).rotation = Vector3(-1.45 * k, 0, 0.3 if leg == "LegR" else -0.3)
	(body.get_node("Head") as Node3D).rotation.x = 0.35 * k
	Props3D.arms(d, Vector2(-0.35, 0.8), Vector2(-0.35, 0.8))
	Props3D.arms(s.who("saul"), Vector2(1.0 * k, 0.5), Vector2(1.0 * k, 0.5))


# ---------------------------------------------------------------- 2.7 Goliath falls

## The stone's flight (the stage holds this beat for `cutawaySec`).
const STONE_SEC: float = 0.48
const FALL_FROM: Vector2 = Vector2(1330, 790)

static func _duel(s: Story) -> void:
	_valley(s)
	if s.step < 3:
		Sets3D.army(s.view, s, Vector2(330, 575), ISRAEL, 15)
		Sets3D.army(s.view, s, Vector2(1610, 575), PHILISTIA, 15)
	else:
		for i in 10:
			var a: Node3D = Kit3D.person(_soldier(ISRAEL, i).merged({"height": MAN}))
			s.put("israel%d" % i, a, Vector2(70 + 88 * i, 720 + 34 * (i % 3)), 1.0, 0.25)
		for i in 9:
			var f: Node3D = Kit3D.person(_soldier(PHILISTIA, i, false).merged({"height": MAN}))
			s.put("foe%d" % i, f, Vector2(1240 + 75 * i, 640 + 32 * (i % 3)), 1.9, 0.25)
	var g: Node3D = _goliath()
	s.put("goliath", g, FALL_FROM, -PI * 0.5 + 0.15, 0.0)
	var glow: MeshInstance3D = Kit3D.orb(0.05, Color(1.0, 0.95, 0.45))
	glow.name = "Hit"
	glow.position = Vector3(0, 0.05, 0.085) * GOLIATH
	glow.visible = false
	(g.get_node("Body/Head") as Node3D).add_child(glow)
	var look: Dictionary = SHEPHERD.duplicate()
	var d: Node3D = s.person("david", look, BOY, Vector2(420, 850), 1.25)
	if s.step >= 2:
		var sw: Node3D = Props3D.sword(1.25)
		sw.name = "Sword"
		Props3D.hold(d, "R", sw, BOY, Vector3(2.45, 0, 0))
	else:
		# His sling, swung round and let go.
		var sling: Node3D = Kit3D.model("sling", func(p: Ink3D.Pen) -> void:
			Kit3D._strut(p, Kit3D.LEATHER, Vector3.ZERO, Vector3(0, -0.34, 0.03), 0.008)
			Kit3D._strut(p, Kit3D.LEATHER, Vector3(0.01, 0, 0), Vector3(0, -0.34, -0.03), 0.008)
			p.ball(Kit3D.LEATHER, Vector3(0, -0.35, 0), Vector3(0.05, 0.03, 0.09), 6))
		Props3D.hold(d, "R", sling, BOY)
		if s.step == 0:
			var stone: Node3D = Kit3D.pebble(0.07)
			s.add_child(stone)
			s.cast["stone"] = stone


## The giant lies along the ground, face down, his head toward David.
static func _lay_goliath(g: Node3D, k: float) -> void:
	g.rotation.x = k * PI * 0.5
	g.position.y = 0.16 * k
	Props3D.arms(g, Vector2(1.1 * minf(k * 2.0, 1.0) + 1.2 * k, 0.3), Vector2(1.1 * minf(k * 2.0, 1.0) + 1.3 * k, 0.4))
	(g.get_node("Body") as Node3D).rotation.x = 0.0


static func _tick_duel(s: Story) -> void:
	var g: Node3D = s.who("goliath")
	var d: Node3D = s.who("david")
	match s.step:
		0:
			Props3D.arms(d, Vector2(1.9 - 0.8 * _k(s, 0.0, 0.25), 0.1), Vector2(0.4, 0.4))
			(d.get_node("Body") as Node3D).rotation.x = 0.12
			Props3D.arms(g, Vector2(0.4, 0.45), Vector2(0.4, 0.45))
			(g.get_node("Body/Head") as Node3D).rotation.x = -0.25
			# The stone leaves the sling and flies to his forehead.
			var from: Vector3 = d.position + Vector3(0.35, 0.95, 0.1)
			var to: Vector3 = g.position + Vector3(-0.2, GOLIATH * 0.86, 0.05)
			var fly: float = clampf(s.t / STONE_SEC, 0.0, 1.0)
			(s.who("stone") as Node3D).position = from.lerp(to, fly) + Vector3(0, sin(fly * PI) * 0.35, 0)
			(s.who("stone") as Node3D).rotation = Vector3(s.t * 30.0, s.t * 17.0, 0)
		1:
			# Struck in the forehead: he sways, then crashes forward on his face.
			(g.get_node("Body/Head/Hit") as Node3D).visible = s.t < 0.5
			var sway: float = sin(minf(s.t, 0.5) * TAU) * 0.08
			var k: float = clampf((s.t - 0.45) / 0.85, 0.0, 1.0)
			_lay_goliath(g, k * k)
			if s.t < 0.45:
				g.rotation.x = -sway
			Props3D.arms(d, Vector2(1.0, 0.1), Vector2(0.3, 0.4))
		2:
			_lay_goliath(g, 1.0)
			_sword_blow(s, g, d)
		3:
			_lay_goliath(g, 1.0)
			_take_head(g, 1.0)
			d.position = s.view.ground(Vector2(930, 850))
			d.rotation.y = 0.3
			Props3D.arms(d, Vector2(2.9, 0.15 + 0.08 * sin(s.t * 5.0)), Vector2(2.4, 0.5))
			for i in 10:
				var a: Node3D = s.who("israel%d" % i)
				# The spear hand stays by the spear, the other fist goes up.
				Props3D.arms(a, Vector2(0, 0.12), Vector2(2.7 + 0.3 * sin(s.t * 6.0 + float(i)), 0.15))
				(a.get_node("Body") as Node3D).position.y = absf(sin(s.t * 6.0 + float(i))) * 0.1
			for i in 9:
				var n: String = "foe%d" % i
				var from: Vector2 = s.home[n]
				s.who(n).position = s.view.ground(from + Vector2(s.t * (170.0 + 12.0 * float(i % 4)), -s.t * 6.0))
				Props3D.walk(s.who(n), s.t * 13.0 + float(i), 0.8)
				Kit3D.arms_up(s.who(n), 0.7 + 0.2 * sin(s.t * 9.0 + float(i)))


## David runs to the giant, draws the giant's own sword, lifts it with both hands and brings it down once.
## The helmeted head rolls clear, its face away from the screen: no blood, no wound is drawn.
static func _sword_blow(s: Story, g: Node3D, d: Node3D) -> void:
	var run: float = clampf(s.t / 1.1, 0.0, 1.0)
	s.slide("david", Vector2(420, 850), Vector2(925, 850), run)
	d.rotation.y = 1.25
	var body: Node3D = d.get_node("Body") as Node3D
	var sword: Node3D = d.get_node("Body/ArmR/Sword") as Node3D
	sword.visible = run >= 1.0
	if run < 1.0:
		Props3D.walk(d, s.t * 13.0, 0.7)
		return
	Props3D.walk(d, 0.0, 0.0)
	var lift: float = _k(s, 1.2, 2.0)
	var chop: float = clampf((s.t - 2.25) / 0.14, 0.0, 1.0)
	var rest: float = _k(s, 3.3, 4.0)
	var swing: float = lerpf(lerpf(0.6, 2.8, lift), 0.75, chop)
	swing = lerpf(swing, 2.9, rest)
	Props3D.arms(d, Vector2(swing, -0.1 * (1.0 - rest)), Vector2(swing * (1.0 - 0.6 * rest), -0.1 + 0.5 * rest))
	body.rotation.x = lerpf(-0.12 * lift, 0.3, chop) * (1.0 - rest)
	_take_head(g, clampf((s.t - 2.36) / 0.7, 0.0, 1.0))


static func _take_head(g: Node3D, k: float) -> void:
	var head: Node3D = g.get_node("Body/Head") as Node3D
	var e: float = 1.0 - pow(1.0 - k, 2.0)
	head.position = Vector3(0.3 * e, Kit3D.HEAD_Y + 0.13 * e, 0.02) * GOLIATH
	head.rotation = Vector3(0.25 * e, -1.5 * e, 0.0)


# ---------------------------------------------------------------- 3.1 the song

const DANCE_AT: Array[Vector2] = [Vector2(620, 800), Vector2(820, 850), Vector2(1050, 855), Vector2(1270, 805), Vector2(1150, 740), Vector2(940, 720), Vector2(740, 740)]
const ROBES: Array[Color] = [Color(0.8, 0.35, 0.25), Color(0.2, 0.52, 0.55), Color(0.88, 0.66, 0.24), Color(0.45, 0.32, 0.62), Color(0.36, 0.56, 0.3), Color(0.24, 0.4, 0.7), Color(0.72, 0.42, 0.52)]


static func _woman(i: int) -> Dictionary:
	var c: Color = ROBES[i % ROBES.size()]
	return {"robe": c, "trim": c.lightened(0.3), "sash": Color(0.92, 0.8, 0.45), "hat": &"veil", "hat_color": c.lightened(0.55), "hair": Color(0.2, 0.12, 0.08)}


static func _dance(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.city(s.view, s, 545.0)
	var far: bool = s.step == 1
	for i in DANCE_AT.size():
		var p: Vector2 = DANCE_AT[i] if not far else Vector2(lerpf(1000.0, 1620.0, float(i) / 6.0), 690.0 + 40.0 * float(i % 2))
		var w: Node3D = s.person("woman%d" % i, _woman(i), MAN * 0.96, p, 0.0)
		Props3D.hold(w, "R", Props3D.tambourine(0.3), MAN, Vector3(PI, 0, 0))
		if i % 2 == 0:
			Props3D.hold(w, "L", Kit3D.model("scarf|%d" % i, func(p2: Ink3D.Pen) -> void:
				p2.loft("c", [[Vector3(0, 0.02, 0), 0.02, 0.02], [Vector3(0, -0.12, 0.02), 0.05, 0.02, 0.2], [Vector3(0, -0.34, -0.02), 0.08, 0.02, 0.2]], 8, 4), {"c": ROBES[(i + 2) % 7].lightened(0.3)}), MAN)
	if far:
		var saul: Node3D = s.person("saul", SAUL, MAN * 1.1, Vector2(560, 885), 1.15)
		Props3D.arms(saul, Vector2(0.75, -0.35), Vector2(0.75, -0.35))
	else:
		s.person("saul", SAUL, MAN * 1.1, Vector2(290, 790), 1.0)
		s.person("david", WARRIOR, MAN, Vector2(1590, 800), -0.9)
		for i in 2:
			s.person("man%d" % i, _soldier(ISRAEL, i), MAN, Vector2(1700 + 95 * i, 760 + 30 * i), -0.9)


static func _tick_dance(s: Story) -> void:
	for i in DANCE_AT.size():
		var w: Node3D = s.who("woman%d" % i)
		var beat: float = s.t * 5.0 + float(i) * 0.9
		(w.get_node("Body") as Node3D).position.y = absf(sin(beat)) * 0.12
		w.rotation.y = sin(s.t * 1.7 + float(i)) * 1.0 + (0.0 if s.step == 0 else 0.4)
		# The tambourine is shaken over the head; the other arm sweeps the scarf.
		Props3D.arms(w, Vector2(2.75, 0.18 + 0.12 * sin(beat * 2.0)), Vector2(1.5 + 0.9 * sin(beat * 0.5), 0.7))
		if s.step == 0:
			var c: Vector2 = s.home["woman%d" % i]
			w.position = s.view.ground(c + Vector2(cos(s.t * 1.3 + float(i)) * 26.0, sin(s.t * 1.3 + float(i)) * 10.0))
	var saul: Node3D = s.who("saul")
	(saul.get_node("Body/Head") as Node3D).rotation = Vector3(0.18, 0.12 * sin(s.t * 0.9), 0)
	if s.step == 0:
		Props3D.arms(s.who("david"), Vector2(2.3, 0.3 + 0.2 * sin(s.t * 5.0)), Vector2(0, 0.12))


# ---------------------------------------------------------------- 3.3 Jonathan's arrows

static func _field(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.far_hills(s.view, s, Color(0.55, 0.68, 0.55), Color(0.42, 0.6, 0.38))
	var stone: Node3D = Kit3D.boulder(2.5, Color(0.6, 0.58, 0.55))
	stone.name = "Stone"
	s.put("", stone, Vector2(760, 640), 0.0, 0.0)
	for x in [90.0, 1840.0]:
		s.put("", Kit3D.tree(4.5), Vector2(x, 560), 0.0, 0.0)
	if s.step == 1:
		return # the hiding game: its people are the stage's own
	if s.step == 0:
		# Two friends make their plan by the big stone; the boy waits out in the field.
		var j: Node3D = s.person("jonathan", JONATHAN, MAN, Vector2(1010, 860), -0.85)
		Props3D.hold(j, "L", Props3D.bow(0.95, 0.0, false), MAN, Vector3(0.2, 0, 0))
		s.person("david", WARRIOR, MAN, Vector2(790, 855), 0.85)
		s.person("boy", {"robe": Color(0.4, 0.55, 0.32), "hair": Color(0.3, 0.2, 0.1), "short": true}, CHILD, Vector2(1580, 700), -0.6)
		return
	if s.step == 3:
		# "Hurry!" he calls, and means David, who peeps out from behind the stone.
		var c: Node3D = s.person("jonathan", JONATHAN, MAN, Vector2(300, 840), 1.2)
		Props3D.hold(c, "L", Props3D.bow(0.95, 0.0, false), MAN, Vector3(0.2, 0, 0))
		s.person("boy", {"robe": Color(0.4, 0.55, 0.32), "hair": Color(0.3, 0.2, 0.1), "short": true}, CHILD, Vector2(1060, 800), 1.4)
		s.person("david", WARRIOR, MAN, Vector2(560, 690), -0.6)
		return
	var jo: Node3D = s.person("jonathan", JONATHAN, MAN, Vector2(1003, 850), -1.35)
	var da: Node3D = s.person("david", WARRIOR, MAN, Vector2(917, 850), 1.35)
	for q in [jo, da]:
		Props3D.arms(q, Vector2(1.35, -0.45), Vector2(1.35, -0.45))
		(q.get_node("Body") as Node3D).rotation.x = 0.1


static func _tick_field(s: Story) -> void:
	if s.step == 0:
		# "If I shoot past the boy": Jonathan points out over the field.
		var k: float = _k(s, 0.6, 1.2)
		Props3D.arms(s.who("jonathan"), Vector2(0.4, 0.12 + 1.25 * k), Vector2(0.15, 0.2))
	elif s.step == 3:
		Props3D.arms(s.who("jonathan"), Vector2(1.6 + 0.2 * sin(s.t * 7.0), 0.1), Vector2(0.15, 0.2))
		s.slide("boy", Vector2(1060, 800), Vector2(1640, 795), s.t / 1.8)
		Props3D.walk(s.who("boy"), s.t * 13.0, 0.8 if s.t < 1.8 else 0.0)
	elif s.step == 2:
		var k2: float = _k(s, 0.0, 0.7)
		s.slide("jonathan", Vector2(1160, 850), Vector2(1003, 850), k2)
		s.slide("david", Vector2(790, 850), Vector2(917, 850), k2)


# ---------------------------------------------------------------- 3.4 bread and a sword

static func _nob(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.far_hills(s.view, s, Color(0.62, 0.6, 0.48), Color(0.5, 0.52, 0.38))
	s.put("", Kit3D.tent(7.5, Color(0.55, 0.3, 0.32)), Vector2(960, 560), 0.0, 0.0)
	# The table of the holy bread: two rows of loaves.
	var table: Node3D = Props3D.table(1.5, 0.58, 0.55, Color(0.93, 0.9, 0.8))
	s.put("", table, Vector2(960, 735), 0.0, 0.0)
	for i in 10:
		if s.step >= 1 and i == 7:
			continue
		var l: Node3D = Props3D.loaf(0.24)
		l.position = Vector3(-0.56 + 0.28 * float(i % 5), 0.6, -0.12 if i < 5 else 0.13)
		table.add_child(l)
	var priest: Node3D = s.person("priest", PRIEST, MAN, Vector2(800, 855), 1.0)
	var david: Node3D = s.person("david", WARRIOR, MAN, Vector2(1120, 860), -1.0)
	if s.step < 3:
		Props3D.arms(david, Vector2(0, 0.12), Vector2(0, 0.12))
	match s.step:
		1:
			var bread: Node3D = Props3D.loaf(0.36)
			bread.name = "Gift"
			s.add_child(bread)
			s.cast["gift"] = bread
		2:
			var sw: Node3D = Props3D.sword(1.2, true)
			sw.position = Vector3(-0.42, 0.44, 0.34) * MAN
			sw.rotation = Vector3(0, 0, -PI * 0.5)
			(priest.get_node("Body") as Node3D).add_child(sw)
			Props3D.arms(priest, Vector2(1.0, 0.1), Vector2(1.0, 0.1))
			s.cast["gift"] = sw
		3:
			Props3D.hold(david, "R", Props3D.sword(1.25), MAN, Vector3(PI, 0, 0))
			var cloth: Node3D = Kit3D.model("cloth", func(p: Ink3D.Pen) -> void:
				p.loft(Props3D.CLOTH, [[Vector3(0, 0.02, 0), 0.02, 0.02], [Vector3(0, -0.1, 0.03), 0.07, 0.03, 0.2], [Vector3(0, -0.42, 0), 0.12, 0.03, 0.2]], 10, 5))
			Props3D.hold(priest, "L", cloth, MAN)


static func _tick_nob(s: Story) -> void:
	var priest: Node3D = s.who("priest")
	var david: Node3D = s.who("david")
	match s.step:
		0:
			var ask: float = _k(s, 0.3, 0.9)
			Props3D.arms(david, Vector2(1.0 * ask, 0.05), Vector2(1.0 * ask, 0.05))
			Props3D.arms(priest, Vector2(0.4, -0.25), Vector2(0.4, -0.25))
		1:
			# The loaf goes from the priest's hands into David's.
			var give: float = _k(s, 0.8, 2.0)
			var take: float = _k(s, 2.6, 3.2)
			Props3D.arms(priest, Vector2(lerpf(1.0, 1.35, give) * (1.0 - take), 0.0), Vector2(lerpf(1.0, 1.35, give) * (1.0 - take), 0.0))
			Props3D.arms(david, Vector2(lerpf(1.35 * give, 0.95, take), -0.05), Vector2(lerpf(1.35 * give, 0.95, take), -0.05))
			var a: Vector3 = priest.transform * (Vector3(0, 0.47, 0.32) * MAN)
			var b: Vector3 = david.transform * (Vector3(0, 0.47, 0.3) * MAN)
			(s.cast["gift"] as Node3D).position = a.lerp(b, give)
		2:
			s.slide("priest", Vector2(700, 800), Vector2(860, 855), _k(s, 0.0, 1.4))
			var reach: float = _k(s, 1.8, 2.6)
			Props3D.arms(david, Vector2(1.2 * reach, 0.0), Vector2(1.2 * reach, 0.0))
		3:
			# "There is none like it": he lifts the bare blade.
			var up: float = _k(s, 0.4, 1.3)
			Props3D.arms(david, Vector2(lerpf(1.0, 2.75, up), 0.18), Vector2(0.2, 0.2))
			(david.get_node("Body/Head") as Node3D).rotation.x = -0.2 * up
			david.rotation.y = lerpf(-1.0, -0.35, up)


# ---------------------------------------------------------------- 3.7 Abigail

const DONKEY: float = 1.42

static func _abigail(s: Story) -> void:
	Sets3D.look(s.view, &"day")
	Sets3D.far_hills(s.view, s, Color(0.65, 0.6, 0.48), Color(0.55, 0.5, 0.38))
	for q in [[Vector2(330, 585), 1.1], [Vector2(1690, 600), 1.5], [Vector2(1180, 570), 0.9]]:
		s.put("", Kit3D.boulder(q[1], Color(0.64, 0.57, 0.46)), q[0], 0.0, 0.0)
	s.person("david", WARRIOR.merged({"spear": s.step == 0}), MAN, Vector2(720, 860), 1.1)
	for i in 5:
		var look: Dictionary = {"robe": [Color(0.5, 0.42, 0.28), Color(0.4, 0.45, 0.35), Color(0.52, 0.33, 0.26)][i % 3], "armor": Color(0.4, 0.3, 0.2), "beard": Color(0.2, 0.14, 0.1), "spear": true}
		s.person("man%d" % i, look, MAN, Vector2(560 - 120 * i, 830 - 34 * (i % 2)), 1.1)
	var veil: Dictionary = {"robe": Color(0.5, 0.28, 0.5), "trim": Color(0.8, 0.62, 0.35), "sash": Color(0.88, 0.75, 0.45), "hat": &"veil", "hat_color": Color(0.93, 0.88, 0.78), "hair": Color(0.18, 0.1, 0.08)}
	if s.step == 0:
		var ride: Node3D = Kit3D.donkey(DONKEY)
		s.put("ride", ride, Vector2(1240, 850), -PI * 0.5 + 0.35, 0.0)
		var a: Node3D = Kit3D.person(veil.merged({"height": MAN * 0.95, "short": true}))
		Props3D.sit(a, 0.5 * DONKEY, MAN * 0.95)
		Props3D.arms(a, Vector2(0.8, 0.0), Vector2(0.8, 0.0))
		(ride.get_node("Body") as Node3D).add_child(a)
	else:
		s.put("ride", Kit3D.donkey(DONKEY), Vector2(1330, 800), -PI * 0.5 + 0.5, 0.0)
		s.person("abigail", veil, MAN * 0.95, Vector2(980, 865), -1.1)
		var foods: Array[StringName] = [&"bread", &"raisins", &"figs"]
		for i in 3:
			s.put("", Props3D.basket(0.46, foods[i]), Vector2(1120 + 105 * i, 880 - 12 * (i % 2)), 0.0, 0.22)
	# A servant leads a second donkey, loaded with the food.
	var pack: Node3D = Kit3D.donkey(DONKEY)
	s.put("pack", pack, Vector2(1600, 800), -PI * 0.5 + 0.35, 0.0)
	for x in [-1.0, 1.0]:
		var b: Node3D = Props3D.basket(0.42, &"bread" if x > 0.0 else &"figs")
		b.position = Vector3(x * 0.2, 0.33 * DONKEY, -0.02)
		(pack.get_node("Body") as Node3D).add_child(b)
	s.person("servant", {"robe": Color(0.62, 0.52, 0.38), "short": true, "hat": &"wrap"}, MAN, Vector2(1475, 810), -1.1)


static func _tick_abigail(s: Story) -> void:
	if s.step == 0:
		# The angry men come from the left, Abigail from the right, and they meet.
		var k: float = clampf(s.t / 3.2, 0.0, 1.0)
		for n in ["david", "man0", "man1", "man2", "man3", "man4"]:
			var at: Vector2 = s.home[n]
			s.slide(n, at - Vector2(230, 0), at, k)
			Props3D.walk(s.who(n), s.t * 8.0 + at.x, 0.5 if k < 1.0 else 0.0)
		for n in ["ride", "pack", "servant"]:
			var at2: Vector2 = s.home[n]
			s.slide(n, at2 + Vector2(330, 0), at2, k)
		for b in ["ride", "pack"]:
			Props3D.trot(s.who(b), s.t * 7.0, 0.35 if k < 1.0 else 0.0)
		Props3D.walk(s.who("servant"), s.t * 8.0, 0.5 if k < 1.0 else 0.0)
		return
	var a: Node3D = s.who("abigail")
	var body: Node3D = a.get_node("Body") as Node3D
	if s.step == 1:
		# She bows low, her hands held out toward the gifts.
		var bow: float = _k(s, 0.2, 1.0)
		body.rotation.x = 0.55 * bow
		body.position.y = -0.1 * bow
		Props3D.arms(a, Vector2(0.9 * bow, 0.2), Vector2(0.9 * bow, 0.2))
	else:
		body.rotation.x = 0.12
		Props3D.arms(a, Vector2(0.45, -0.3), Vector2(0.45, -0.3))
		var k2: float = _k(s, 0.2, 0.9)
		Props3D.arms(s.who("david"), Vector2(1.1 * k2, 0.4 * k2), Vector2(1.1 * k2, 0.4 * k2))


# ---------------------------------------------------------------- 4.1 sad news

static func _news(s: Story) -> void:
	Sets3D.look(s.view, &"overcast")
	Sets3D.sky(s.view, s, Color(0.36, 0.39, 0.44), Color(0.6, 0.62, 0.65))
	s.set_meta(&"own_sky", true)
	Sets3D.far_hills(s.view, s, Color(0.45, 0.47, 0.5), Color(0.38, 0.4, 0.42))
	for q in [[Vector2(180, 620), 3.0], [Vector2(420, 590), 2.4]]:
		s.put("", Kit3D.tent(q[1], Color(0.42, 0.37, 0.33)), q[0], 0.3, 0.0)
	if s.step == 2:
		# Alone with his harp on a stone, his men a little way off.
		s.put("", Kit3D.boulder(0.78, Color(0.5, 0.49, 0.48)), Vector2(955, 850), 0.0, 0.0)
		var d: Node3D = s.person("david", GROWN, MAN, Vector2(960, 868), 0.35)
		Props3D.sit(d, 0.46, MAN)
		var harp: Node3D = Kit3D.harp_model(0.62)
		harp.name = "Harp"
		harp.position = Vector3(0.1, 0.36, 0.3) * MAN
		harp.rotation = Vector3(-0.1, 0.45, 0.0)
		(d.get_node("Body") as Node3D).add_child(harp)
	else:
		s.person("david", GROWN, MAN, Vector2(800, 860), 1.0)
	for i in 4:
		var at: Vector2 = Vector2(600 - 130 * i, 800 + 30 * (i % 2)) if s.step < 2 else Vector2(330 + 130 * i + (620 if i > 1 else 0), 720 + 20 * (i % 2))
		var look: Dictionary = {"robe": [Color(0.42, 0.38, 0.32), Color(0.36, 0.4, 0.38)][i % 2], "armor": Color(0.36, 0.28, 0.2), "beard": Color(0.2, 0.14, 0.1)}
		s.person("man%d" % i, look, MAN, at, 1.0 if s.step < 2 else (0.5 if i < 2 else -0.5))
	if s.step < 2:
		s.person("runner", {"robe": Color(0.5, 0.42, 0.34), "trim": Color(0.36, 0.3, 0.26), "beard": Color(0.25, 0.18, 0.12), "short": true}, MAN, Vector2(1120, 865), -1.1)


static func _tick_news(s: Story) -> void:
	var d: Node3D = s.who("david")
	match s.step:
		0:
			# He runs up out of breath and falls to his knees with the news.
			var k: float = clampf(s.t / 2.2, 0.0, 1.0)
			var r: Node3D = s.who("runner")
			s.slide("runner", Vector2(1850, 800), Vector2(1080, 865), k)
			if k < 1.0:
				Props3D.walk(r, s.t * 12.0, 0.8)
				Props3D.arms(r, Vector2(0.8 * sin(s.t * 12.0), 0.15), Vector2(-0.8 * sin(s.t * 12.0), 0.15))
			else:
				Props3D.kneel(r, MAN, 0.35 * _k(s, 2.2, 2.7))
				Props3D.arms(r, Vector2(1.0, 0.25), Vector2(1.0, 0.25))
			Props3D.arms(d, Vector2(0.7 * _k(s, 2.4, 3.0), 0.12), Vector2(0, 0.12))
		1:
			# David goes down on his knees and covers his face; his men bow their heads.
			Props3D.kneel(s.who("runner"), MAN, 0.5)
			Props3D.kneel(d, MAN, 0.55 * _k(s, 0.0, 0.8))
			Props3D.arms(d, Vector2(1.75 * _k(s, 0.4, 1.2), -0.5), Vector2(1.75 * _k(s, 0.4, 1.2), -0.5))
			for m in s.all("man"):
				(m.get_node("Body/Head") as Node3D).rotation.x = 0.5 * _k(s, 0.3, 1.2)
		2:
			# The right hand walks over the strings.
			(d.get_node("Body/Head") as Node3D).rotation = Vector3(0.35, -0.12, 0.05 * sin(s.t * 0.9))
			Props3D.arms(d, Vector2(1.05 + 0.14 * sin(s.t * 2.6), -0.35 + 0.12 * sin(s.t * 1.7)), Vector2(1.0, 0.1))
			(d.get_node("Body") as Node3D).rotation.z = 0.03 * sin(s.t * 0.9)
			for m in s.all("man"):
				(m.get_node("Body/Head") as Node3D).rotation.x = 0.45


# ---------------------------------------------------------------- 4.6 God's promise

## The hall of David's house: cedar beams, columns, lamps, and windows onto the night.
static func _hall(s: Story) -> void:
	Sets3D.look(s.view, &"interior")
	var wall_z: float = s.view.ground(Vector2(960, 640)).z
	Sets3D.ground_plane(s, Color(0.4, 0.27, 0.17), &"plain").position.y = 0.0
	var wall: Node3D = Sets3D.wall(s.view, s, wall_z, Color(0.5, 0.35, 0.24))
	# Cedar beams, and windows onto the night.
	for x in [40.0, 620.0, 1260.0, 1840.0]:
		Sets3D.on_wall(s.view, wall, wall_z, Rect2(x, 0, 40, 650), Color(0.36, 0.22, 0.14), 0.1)
	Sets3D.on_wall(s.view, wall, wall_z, Rect2(0, 60, 1920, 60), Color(0.36, 0.22, 0.14), 0.16)
	for x in [250.0, 1450.0]:
		Sets3D.on_wall(s.view, wall, wall_z, Rect2(x - 10, 190, 240, 290), Color(0.3, 0.19, 0.12), 0.06)
		Sets3D.on_wall(s.view, wall, wall_z, Rect2(x, 200, 220, 270), Color(0.07, 0.09, 0.25), 0.09, true)
		for q in [Vector2(40, 60), Vector2(150, 40), Vector2(100, 130), Vector2(185, 170), Vector2(60, 200)]:
			var st: MeshInstance3D = Kit3D.orb(0.03, Color(1.0, 0.98, 0.85))
			st.position = Sets3D.wall_point(s.view, Vector2(x, 200) + q, wall_z + 0.12)
			wall.add_child(st)
	for x in [500.0, 1330.0]:
		s.put("", Props3D.column(4.2, Color(0.72, 0.58, 0.42)), Vector2(x, 700), 0.0, 0.4)
	for x in [380.0, 1560.0]:
		var stand: Node3D = Kit3D.model("lampstand", func(p: Ink3D.Pen) -> void:
			p.rod(Kit3D.BRONZE, Vector3(0, 0.6, 0), 1.2, 0.045, 0.03)
			p.loft(Kit3D.BRONZE, [[Vector3(0, 1.18, 0), 0.03, 0.03], [Vector3(0, 1.28, 0), 0.16, 0.16]], 10))
		s.put("lamp%d" % s.cast.size(), stand, Vector2(x, 790), 0.0, 0.2)
		var fl: MeshInstance3D = Kit3D.orb(0.11, Color(1.0, 0.82, 0.4))
		fl.position = Vector3(0, 1.38, 0)
		stand.add_child(fl)
		var l: OmniLight3D = Sets3D.lamp()
		l.light_color = Color(1.0, 0.75, 0.42)
		l.light_energy = 1.6
		l.omni_range = 6.0
		l.position = Vector3(0, 1.6, 0.5)
		stand.add_child(l)


static func _palace(s: Story) -> void:
	_hall(s)
	s.put("", Props3D.throne(1.0), Vector2(780, 760), 0.35, 0.0)
	s.add_child(Kit3D.ground_poly(PackedVector3Array([s.view.ground(Vector2(600, 800)), s.view.ground(Vector2(1320, 800)), s.view.ground(Vector2(1420, 910)), s.view.ground(Vector2(500, 910))]), Color(0.55, 0.18, 0.2), 0.012))
	s.person("david", KING, MAN, Vector2(830, 860), 0.95)
	s.person("nathan", {"robe": Color(0.6, 0.52, 0.4), "trim": Color(0.42, 0.34, 0.26), "beard": Color(0.88, 0.87, 0.84), "hair": Color(0.8, 0.79, 0.76), "staff": true, "hat": &"wrap"}, MAN, Vector2(1130, 860), -0.95)


static func _tick_palace(s: Story) -> void:
	var d: Node3D = s.who("david")
	if s.step == 1:
		Props3D.kneel(d, MAN, -0.25)
		Props3D.arms(d, Vector2(1.9, 0.25), Vector2(1.9, 0.25))
		d.rotation.y = 0.5
		return
	Props3D.arms(d, Vector2(0.7 + 0.15 * sin(s.t * 2.0), 0.3), Vector2(0.1, 0.15))
	Props3D.arms(s.who("nathan"), Vector2(0.0, 0.12), Vector2(1.2 * _k(s, 4.0, 5.0), 0.3))


# ---------------------------------------------------------------- 5.3 Mephibosheth at the king's table

## Everyone sits behind the long table and faces the screen: the king in the middle, Mephibosheth at his
## right hand with his crutch beside him, David's men on both sides.
static func _table(s: Story) -> void:
	_hall(s)
	var row: float = 805.0
	s.put("", Props3D.throne(1.0), Vector2(960, row - 25.0), 0.0, 0.0)
	s.person("david", KING, MAN, Vector2(960, row), 0.0)
	s.person("meph", {"robe": Color(0.36, 0.52, 0.36), "trim": Color(0.75, 0.68, 0.45), "sash": Color(0.75, 0.68, 0.45), "hair": Color(0.3, 0.18, 0.1), "beard": Color(0.3, 0.18, 0.1)}, MAN * 0.96, Vector2(800, row), 0.35)
	var robes: Array[Color] = [Color(0.3, 0.45, 0.7), Color(0.6, 0.35, 0.25), Color(0.5, 0.45, 0.3), Color(0.25, 0.42, 0.45), Color(0.55, 0.3, 0.4)]
	var at: Array[float] = [480.0, 640.0, 1120.0, 1280.0, 1440.0]
	for i in at.size():
		var c: Color = Color(0.22 + 0.06 * float(i % 3), 0.15, 0.1)
		s.person("man%d" % i, {"robe": robes[i], "trim": robes[i].lightened(0.3), "hair": c, "beard": c}, MAN, Vector2(at[i], row), 0.25 if at[i] < 960.0 else -0.25)
	for n in s.cast:
		if not str(n).begins_with("lamp"):
			Props3D.sit(s.who(n), 0.4, MAN)
	var front: Vector2 = Vector2(960, 870)
	var m: float = s.view.m_per_px(front)
	var board: Node3D = Props3D.table(1130.0 * m, 0.56, 0.6, Color(0.93, 0.9, 0.8))
	s.put("", board, front, 0.0, 0.0)
	for i in 9:
		var dish: Node3D = Kit3D.model("feast|%d" % (i % 3), _draw_dish.bind(i % 3))
		dish.position = Vector3((float(i) - 4.0) * 122.0 * m, 0.59, 0.08 if i % 2 == 0 else -0.06)
		board.add_child(dish)
	var crutch: Node3D = Kit3D.model("crutch", func(p: Ink3D.Pen) -> void:
		p.rod(Kit3D.WOOD, Vector3(0, 0.42, 0), 0.84, 0.022, 0.018)
		p.rod(Kit3D.WOOD, Vector3(0, 0.84, 0), 0.2, 0.024, 0.024, Vector3(0, 0, PI * 0.5)))
	s.put("", crutch, Vector2(722, 905), 0.0, 0.0).rotation.x = -0.14


## What stands on the table: bread, a bowl of fruit, or a jug and a cup.
static func _draw_dish(p: Ink3D.Pen, kind: int) -> void:
	match kind:
		0:
			for q in [Vector3(-0.08, 0.04, 0), Vector3(0.08, 0.04, 0.02), Vector3(0, 0.1, 0)]:
				p.ball(Color(0.8, 0.56, 0.28), q, Vector3(0.18, 0.09, 0.13), 9)
		1:
			p.loft(Kit3D.BRONZE, [[Vector3(0, 0, 0), 0.06, 0.06], [Vector3(0, 0.07, 0), 0.14, 0.14]], 12)
			for q in [Vector3(-0.06, 0.1, 0), Vector3(0.06, 0.1, 0.01), Vector3(0, 0.11, 0.05), Vector3(0, 0.15, 0)]:
				p.ball(Color(0.5, 0.2, 0.38), q, Vector3.ONE * 0.08, 7)
		_:
			var clay: Color = Color(0.68, 0.38, 0.24)
			p.loft(clay, [[Vector3(0, 0, 0), 0.05, 0.05], [Vector3(0, 0.1, 0), 0.085, 0.085], [Vector3(0, 0.2, 0), 0.035, 0.035], [Vector3(0, 0.24, 0), 0.05, 0.05]], 12)
			p.rod(Kit3D.BRONZE, Vector3(0.15, 0.045, 0.03), 0.09, 0.03, 0.038)


## David turns to Mephibosheth and holds out a hand to him; the men lift their hands to eat.
static func _tick_table(s: Story) -> void:
	var d: Node3D = s.who("david")
	(d.get_node("Body/Head") as Node3D).rotation.y = -0.6 * _k(s, 0.3, 1.0)
	Props3D.arms(d, Vector2(0.9, 0.0), Vector2(1.1 * _k(s, 0.5, 1.4), 0.75))
	(s.who("meph").get_node("Body/Head") as Node3D).rotation = Vector3(0.25 * (1.0 - _k(s, 3.0, 4.5)), 0.45, 0)
	Props3D.arms(s.who("meph"), Vector2(0.9, -0.2), Vector2(0.9, -0.2))
	var men: Array[Node3D] = s.all("man")
	for i in men.size():
		var up: float = maxf(0.0, sin(s.t * 1.3 + float(i) * 1.9))
		Props3D.arms(men[i], Vector2(0.95 + 0.9 * up, -0.2), Vector2(0.9, -0.1))


# ---------------------------------------------------------------- 5.6 the lamp of Israel

## Step 0: evening on the field at Gob. The old king is down on one knee, Abishai gives him his hand, and the
## men kneel round them. Step 1: at home that night, David on his seat with his harp and a lamp beside him.
static func _lamp(s: Story) -> void:
	if s.step == 1:
		_hall(s)
		s.put("", Props3D.throne(1.0), Vector2(960, 800), 0.1, 0.0)
		var old: Node3D = s.person("david", OLD_KING, MAN, Vector2(960, 838), 0.25)
		Props3D.sit(old, 0.4, MAN)
		var harp: Node3D = Kit3D.harp_model(0.56)
		harp.name = "Harp"
		harp.position = Vector3(0.17, 0.27, 0.27) * MAN
		harp.rotation = Vector3(-0.1, 0.45, 0.0)
		(old.get_node("Body") as Node3D).add_child(harp)
		var stand: Node3D = s.put("", Props3D.table(0.5, 0.42, 0.4, Color(0.42, 0.27, 0.16)), Vector2(1165, 850), 0.0, 0.0)
		var clay: Node3D = Kit3D.model("clay-lamp", func(p: Ink3D.Pen) -> void:
			p.loft(Color(0.72, 0.44, 0.28), [[Vector3(0, 0, 0), 0.06, 0.06], [Vector3(0, 0.05, 0), 0.11, 0.09], [Vector3(0, 0.08, 0), 0.05, 0.05]], 12)
			p.ball(Color(0.72, 0.44, 0.28), Vector3(-0.11, 0.05, 0), Vector3(0.1, 0.05, 0.07), 7))
		clay.position.y = 0.44
		stand.add_child(clay)
		var flame: MeshInstance3D = Kit3D.orb(0.045, Color(1.0, 0.86, 0.45))
		flame.name = "Flame"
		flame.position = Vector3(-0.15, 0.55, 0)
		stand.add_child(flame)
		var light: OmniLight3D = Sets3D.lamp()
		light.name = "Light"
		light.light_color = Color(1.0, 0.75, 0.42)
		light.omni_range = 5.0
		light.position = Vector3(-0.15, 0.8, 0.5)
		stand.add_child(light)
		s.cast["lampstand"] = stand
		return
	Sets3D.look(s.view, &"dawn")
	Sets3D.ground_plane(s, Color(0.68, 0.57, 0.38)).position.y = 0.003
	Sets3D.sky(s.view, s, Color(0.4, 0.36, 0.55), Color(1.0, 0.66, 0.4))
	Sets3D.far_hills(s.view, s, Color(0.5, 0.42, 0.42), Color(0.5, 0.42, 0.3))
	s.person("david", OLD_KING, MAN, Vector2(910, 860), 1.0)
	s.person("abishai", MirrorWar.LOOKS[&"abishai"].merged({"hat": &"helmet", "short": true}), MAN, Vector2(1040, 860), -1.0)
	for i in 8:
		var left: bool = i % 2 == 0
		var col: int = i / 2
		var p: Vector2 = Vector2(690 - 150 * col if left else 1240 + 150 * col, 850 - 50 * (col % 2))
		s.person("man%d" % i, _soldier(ISRAEL, i, false), MAN, p, 0.9 if left else -0.9)


static func _tick_lamp(s: Story) -> void:
	var d: Node3D = s.who("david")
	if s.step == 1:
		(d.get_node("Body/Head") as Node3D).rotation = Vector3(0.22, -0.1, 0.05 * sin(s.t * 0.9))
		Props3D.arms(d, Vector2(1.05 + 0.14 * sin(s.t * 2.6), -0.35 + 0.12 * sin(s.t * 1.7)), Vector2(1.0, 0.1))
		# The lamp is lit as the scene opens, and never goes out.
		var lit: float = _k(s, 0.4, 1.4)
		var stand: Node3D = s.who("lampstand")
		(stand.get_node("Flame") as Node3D).scale = Vector3(0.063, 0.135 + 0.011 * sin(s.t * 9.0), 0.063) * maxf(0.01, lit)
		(stand.get_node("Light") as OmniLight3D).light_energy = lit * (1.7 + 0.08 * sin(s.t * 11.0))
		return
	# Abishai pulls the king to his feet; one after another the men go down on their knees.
	var up: float = _k(s, 1.2, 2.6)
	if up < 1.0:
		Props3D.kneel(d, MAN, 0.3 * (1.0 - up))
		(d.get_node("Body") as Node3D).position.y = -0.22 * MAN * (1.0 - up)
	for leg in ["LegL", "LegR"]:
		var l: Node3D = d.get_node_or_null("Body/" + leg) as Node3D
		if l != null:
			l.rotation.x = 1.4 * (1.0 - up)
			l.scale.y = lerpf(0.6, 1.0, up)
	Props3D.arms(d, Vector2(1.1, -0.1), Vector2(0.0, 0.15))
	Props3D.arms(s.who("abishai"), Vector2(1.0, 0.1), Vector2(1.1, -0.1))
	var men: Array[Node3D] = s.all("man")
	for i in men.size():
		var k: float = _k(s, 2.6 + 0.2 * float(i), 3.2 + 0.2 * float(i))
		if k > 0.0:
			# On one knee: the other foot stands before him.
			Props3D.kneel(men[i], MAN, 0.3 * k)
			(men[i].get_node("Body") as Node3D).position.y = -0.16 * MAN * k
			(men[i].get_node("Body/LegL") as Node3D).rotation.x = 1.2 * k
			(men[i].get_node("Body/LegL") as Node3D).scale.y = lerpf(1.0, 0.75, k)
			(men[i].get_node("Body/LegR") as Node3D).rotation.x = -0.55 * k
			(men[i].get_node("Body/LegR") as Node3D).scale.y = lerpf(1.0, 0.68, k)


# ---------------------------------------------------------------- 5.7 the ending

static func _zion(s: Story) -> void:
	Sets3D.look(s.view, &"dawn")
	Sets3D.sky(s.view, s, Color(0.45, 0.5, 0.78), Color(1.0, 0.78, 0.5))
	Sets3D.far_hills(s.view, s, Color(0.62, 0.56, 0.5), Color(0.52, 0.5, 0.4))
	Sets3D.city(s.view, s, 555.0, Color(0.9, 0.76, 0.56))
	# The king on his steps, his old shepherd's staff in his hand, and all Israel round him.
	for i in 2:
		var step: Node3D = Kit3D.model("step|%d" % i, func(p: Ink3D.Pen) -> void: p.box(Color(0.78, 0.7, 0.56), Vector3(0, 0.08, 0), Vector3(3.0 - 0.9 * float(i), 0.16, 1.5 - 0.4 * float(i))))
		s.put("", step, Vector2(960, 800), 0.0, 0.0)
		step.position.y = 0.16 * float(i)
	var king: Node3D = s.person("david", KING.merged({"staff": true}), MAN, Vector2(960 if s.step == 0 else 900, 805), 0.0 if s.step == 0 else 0.4)
	king.position.y = 0.32
	if s.step == 1:
		var son: Node3D = s.person("solomon", {"robe": Color(0.75, 0.6, 0.25), "trim": Color(0.9, 0.85, 0.7), "sash": Color(0.5, 0.2, 0.45), "hair": Color(0.35, 0.18, 0.08)}, CHILD, Vector2(1030, 808), -0.35)
		son.position.y = 0.32
	var looks: Array[Dictionary] = [_woman(1), JESSE, _woman(3), _soldier(ISRAEL, 1), _woman(4), {"robe": Color(0.5, 0.45, 0.3), "beard": Color(0.3, 0.2, 0.12), "hat": &"wrap"}]
	for i in 12:
		var left: bool = i % 2 == 0
		var col: int = i / 2
		var p: Vector2 = Vector2(640 - 105 * col if left else 1280 + 105 * col, 835 - 38 * (col % 2))
		var h: float = CHILD if i in [4, 7] else MAN * (0.94 + 0.03 * float(i % 3))
		s.person("folk%d" % i, looks[i % looks.size()], h, p, (1.0 if left else -1.0) + 0.0)
	for q in [Vector2(770, 875), Vector2(1190, 878)]:
		s.put("sheep%d" % s.cast.size(), Kit3D.sheep(q.x > 1000.0), q, 1.0 if q.x < 1000.0 else -1.0, 0.0)


static func _tick_zion(s: Story) -> void:
	var folk: Array[Node3D] = s.all("folk")
	for i in folk.size():
		var up: float = maxf(0.0, sin(s.t * 1.8 + float(i) * 1.7))
		if i % 6 != 3:
			Props3D.arms(folk[i], Vector2(2.2 * up, 0.15 + 0.2 * up), Vector2(0.0, 0.12))
	if s.step == 1:
		Props3D.arms(s.who("david"), Vector2(0, 0.12), Vector2(0.45, 0.65))
	else:
		Props3D.arms(s.who("david"), Vector2(0, 0.12), Vector2(1.2 * _k(s, 0.5, 1.4), 0.5))
