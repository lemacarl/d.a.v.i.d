class_name StageBattle
extends StageFight
## Stage type `battle`: David's spear men against an army, in two places (`place`).
##
## "city" (4.3, taking Jerusalem). The city stands along the top with its walls, towers and gate. The Jebusites
## come out of the gate in waves (`waves`) and drop rocks from the wall onto red circles (`rocks`
## {everySec, warnSec}). When the field is clear the gate shuts: David follows the gold arrow to the
## water shaft (2 Sam 5:8) and climbs it. Then the gate opens from inside, the last guard (`lastWave`) comes out, and
## David walks in through the gate. Events: `gate-shut`, `gate-open`, `rock-warning`, `win`.
##
## "well" (4.4b, water from Bethlehem). One of the mighty men, with two comrades, breaks through the Philistine
## garrison (`garrison` men, `atOnce` on the field) to the well, draws water (`drawSec` beside the well with
## nobody close enough to stop him) and carries it home to David while `pursuers` more come after him.
## Events: `pickups-complete` (the water is drawn), `win`.
##
## Hearts at zero start the stage again (data). Lamb has no soldiers and no rocks: the walk is the stage.

signal line_skipped

enum Phase { FIELD, SHAFT, CLIMB, LAST, ENTER, OUT, HOME }

## Until the opening lines have ended the hero stays near his place; OK goes on to the next line.
const OPENING_MAX_SEC: float = 60.0
const OPENING_PX: float = 170.0
## Seconds of peace after starting again at a banner.
const GRACE_SEC: float = 2.5
const ARCHER_SIGHT: float = 850.0
## With a full jug he walks a little slower.
const CARRY_PACE: float = 0.85
const WALL_Y: float = 430.0
const GATE: Vector2 = Vector2(960, 385)
## Where David stands once he has opened the gate from inside: outside it, so he still walks in.
const OPENED_AT: Vector2 = Vector2(960, 570)
const SHAFT: Vector2 = Vector2(1560, 478)
const GATE_HALF: float = 75.0
const CLIMB_SEC: float = 2.6
const SPAWN_SEC: float = 0.8
const ROCK_MAX: int = 3
const ROCK_ZONE_Y: float = 760.0
const WELL: Vector2 = Vector2(1580, 420)
const CAVE_RECT: Rect2 = Rect2(96, 400, 200, 280)
const HOME: Vector2 = Vector2(330, 590)
const REACH_PX: float = 95.0
const WELL_GUARD_PX: float = 230.0
## Two archers beside the well (4.4): they shoot at whoever comes for the water.
const ARCHER_POSTS: Array[Vector2] = [Vector2(1735, 350), Vector2(1400, 235)]
const POSTS: Array[Vector2] = [Vector2(1420, 520), Vector2(1700, 560), Vector2(1100, 380), Vector2(1000, 700), Vector2(1330, 760), Vector2(1640, 260)]

var place: StringName = &"city"
var phase: Phase = Phase.FIELD
var city: ActorCity = null
var rocks: Array[ActorRockFall] = []
var rocks_dropped: int = 0
var rock_hits: int = 0
var wave: int = 0
var has_water: bool = false
## 0..1 while the water is drawn.
var drawing: float = 0.0
var _waves: Array = []
var _queue: int = 0
var _spawn_left: float = 0.0
var _reserve: int = 0
var _at_once: int = 0
var _climb: float = 0.0
var _rock_every: float = 0.0
var _rock_warn: float = 1.2
var _rock_left: float = 0.0
var _draw_sec: float = 1.5
var _awake: bool = true
var _marker: ActorGoalMarker = null
var _jug: ActorCampLoad = null
var _ring: ActorReachRing = null
var _archer_told: bool = false
var _flag: ActorBanner = null
var _opening: bool = false
var _opening_sec: float = 0.0
var _from: Vector2 = Vector2.ZERO
var _grace: float = 0.0
var _archers: Array[ActorSoldier] = []


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	place = StringName(def.param_string("place", "city"))
	rocks.clear()
	rocks_dropped = 0
	rock_hits = 0
	wave = 0
	has_water = false
	drawing = 0.0
	_queue = 0
	_reserve = 0
	_spawn_left = 0.0
	_climb = 0.0
	_awake = true
	city = null
	_jug = null
	_ring = null
	_flag = null
	_archer_told = false
	_archers.clear()
	_marker = ActorGoalMarker.new()
	if place == &"well":
		_setup_well()
	else:
		_setup_city()
	world.add_child(_marker)
	_build_allies(def.param_int("allies", 0))
	world.move_child(david, -1)
	_start_at(run.stage_part if run != null else 0)
	_update_marker()


## Starts again at the last banner.
func _start_at(part: int) -> void:
	if part <= 0:
		return
	_raise_banner(part)
	if place == &"well":
		has_water = true
		phase = Phase.HOME
		_ring.visible = false
		_reserve = def.param_int("pursuers", 0) if enemies_enabled() else 0
		david.position = WELL + Vector2(-60, 130)
	else:
		wave = _waves.size()
		if part == 1:
			phase = Phase.SHAFT
			city.open = 0.0
			david.position = Vector2(960, 800)
		else:
			phase = Phase.LAST
			city.open = 1.0
			david.position = OPENED_AT
			david.facing = Vector2.DOWN
	for i in allies.size():
		allies[i].position = _keep_in(david.position + _ally_slot(i))


func _on_begin() -> void:
	var again: bool = run != null and run.stage_part > 0
	_opening = wait_for_lines and not again
	_opening_sec = 0.0
	_from = david.position
	_grace = GRACE_SEC if again else 0.0
	_awake = not _opening and not again
	_eat_food()
	spawn_companion_if_blessed()
	if not again:
		_apply_visuals(play_event(&"enter"))
	show_prompt(_goal_prompt())


func on_lines_drained() -> void:
	if _opening:
		_opening = false
		_awake = true
	restore_prompt()


func on_action_tap() -> void:
	if _opening and not _finished:
		line_skipped.emit()
		return
	super()


func walk_speed() -> float:
	return super() * (CARRY_PACE if has_water else 1.0)


func _step(delta: float) -> void:
	_opening_sec += delta
	if _opening and _opening_sec > OPENING_MAX_SEC:
		_opening = false
		_awake = true
	if _grace > 0.0:
		_grace -= delta
		_awake = _grace <= 0.0
	if _flag != null:
		_flag.raise(delta)
	if place == &"well":
		_well_step(delta)
	else:
		_city_step(delta)
	if not _finished:
		_update_marker()


func _update_marker() -> void:
	_marker.visible = not _finished
	var up: Vector2 = Vector2(0, -95)
	match phase:
		Phase.SHAFT:
			_marker.position = SHAFT + up
		Phase.ENTER:
			_marker.position = GATE + up
		Phase.OUT:
			_marker.position = WELL + up
		Phase.HOME:
			_marker.position = HOME + up
		_:
			_marker.visible = false


func _keep_in(p: Vector2) -> Vector2:
	var q: Vector2 = super(p)
	if place == &"city":
		var inside_gate: bool = city.open >= 1.0 and absf(q.x - GATE.x) <= GATE_HALF
		q.y = maxf(q.y, GATE.y - 10.0 if inside_gate else WALL_Y)
	else:
		q = _round_things(q)
	return q


## Nobody walks through the well or up the hill over the cave.
func _round_things(p: Vector2) -> Vector2:
	for c in [[WELL - Vector2(0, 45), Vector2(74, 62)], [Vector2(225, 335), Vector2(290, 205)]]:
		var d: Vector2 = (p - (c[0] as Vector2)) / (c[1] as Vector2)
		if d.length_squared() < 1.0:
			p = (c[0] as Vector2) + (d.normalized() if d.length_squared() > 0.001 else Vector2.DOWN) * (c[1] as Vector2)
	return p


func _move_david(delta: float) -> void:
	if phase == Phase.CLIMB:
		return
	super(delta)
	david.position = _keep_in(david.position)
	if _opening:
		david.position = _from + (david.position - _from).limit_length(OPENING_PX)


## A Jebusite comes out of the gate and into the open before he turns on anyone.
func _can_engage(s: ActorSoldier) -> bool:
	return place != &"city" or s.position.y > WALL_Y + 55.0 or s.is_hunting() or s.notice > 0.0


## Nobody can be struck inside the gate either.
func _spear_enemies() -> Array[Node2D]:
	return super().filter(func(e: Node2D) -> bool: return _can_engage(e as ActorSoldier))


## Beaten Jebusites run off along the wall, not through it.
func _on_driven_off(s: ActorSoldier) -> void:
	if place == &"city":
		s.away = Vector2(-1.0 if s.position.x < GATE.x else 1.0, 0.25).normalized()


func _stands(_s: ActorSoldier) -> bool:
	return true


## They only shoot at a man they can see well.
func _may_shoot(s: ActorSoldier) -> bool:
	return super(s) and _awake and s.position.distance_to(david.position) < ARCHER_SIGHT


func _on_aim(_s: ActorSoldier) -> void:
	if not _archer_told:
		_archer_told = true
		show_prompt("archerLine")
		_alarm_left = ALARM_LINE_SEC


func _goal_prompt() -> String:
	return str({Phase.SHAFT: "shaftLine", Phase.LAST: "lastLine", Phase.ENTER: "enterLine", Phase.HOME: "homeLine"}.get(phase, "goalLine"))


# --- 4.3: the city ---

func _setup_city() -> void:
	phase = Phase.FIELD
	backdrop.color = Color(0.5, 0.45, 0.32)
	city = ActorCity.new()
	city.position = GATE
	world.add_child(city)
	StageUtil.make_rect(world, Rect2(SHAFT - Vector2(75, 70), Vector2(150, 110)), Color(0.3, 0.5, 0.75), &"shaft")
	david.position = Vector2(560, 800)
	david.facing = Vector2.UP
	_waves = def.param_array("waves") if enemies_enabled() else []
	var most: int = def.param_int("lastWave", 0)
	for n in _waves:
		most = maxi(most, int(n))
	if enemies_enabled():
		for i in mini(most, FIGHTER_MAX):
			_new_soldier(&"jebusite")
		var r: Dictionary = def.param_dict("rocks")
		_rock_every = float(r.get("everySec", 0.0))
		_rock_warn = maxf(0.4, float(r.get("warnSec", 1.2))) + _telegraph_sec
		_rock_left = _rock_every
		if _rock_every > 0.0:
			for i in ROCK_MAX:
				var k: ActorRockFall = ActorRockFall.new()
				k.visible = false
				world.add_child(k)
				rocks.append(k)


func _city_step(delta: float) -> void:
	if phase == Phase.CLIMB:
		_climb_step(delta)
		return
	if _awake:
		_waves_step(delta)
	_fight(delta)
	_rocks_step(delta)
	match phase:
		Phase.SHAFT:
			if david.position.distance_to(SHAFT) <= REACH_PX:
				phase = Phase.CLIMB
				_climb = CLIMB_SEC
				david.visible = false
				for a in allies:
					a.visible = false
				request_sfx(&"splash")
		Phase.ENTER:
			if david.position.distance_to(GATE) <= 60.0:
				_take_city()


## Sends the waves one after the other, man by man, out of the gate.
func _waves_step(delta: float) -> void:
	if phase != Phase.FIELD and phase != Phase.LAST:
		return
	if _queue > 0:
		_spawn_left -= delta
		if _spawn_left <= 0.0:
			_spawn_left = SPAWN_SEC
			_come_out()
		return
	if foes_left() > 0:
		return
	if phase == Phase.LAST:
		if wave > _waves.size() or not enemies_enabled():
			phase = Phase.ENTER
			show_prompt("enterLine")
			return
		wave += 1
		_queue = mini(def.param_int("lastWave", 0), soldiers.size())
		return
	if wave >= _waves.size():
		_shut_gate()
		return
	_queue = mini(int(_waves[wave]), soldiers.size())
	wave += 1
	city.open = 1.0
	request_sfx(&"thud")


func _come_out() -> void:
	for s in soldiers:
		if s.state == ActorSoldier.State.GONE:
			_queue -= 1
			var side: float = -1.0 if _queue % 2 == 0 else 1.0
			_send(s, PackedVector2Array([GATE, GATE + Vector2(side * 30.0, 130.0), Vector2(GATE.x + side * (120.0 + 90.0 * float(_queue)), 800.0)]))
			return


## A banner: from here David starts again when he falls.
func _reach(part: int) -> void:
	if run != null and run.stage_part >= part:
		return
	_raise_banner(part)
	part_reached.emit(part)
	if run == null or run.mode != RunModel.Mode.HARD:
		report_heal(1)


func _raise_banner(_part: int) -> void:
	if _flag == null:
		_flag = ActorBanner.new()
		world.add_child(_flag)
	_flag.up = 0.0
	_flag.position = WELL + Vector2(-310, 210) if place == &"well" else Vector2(300, 830)


func _shut_gate() -> void:
	_reach(1)
	phase = Phase.SHAFT
	city.open = 0.0
	if enemies_enabled():
		request_sfx(&"thud")
	_apply_visuals(play_event(&"gate-shut"))
	show_prompt("shaftLine")


func _climb_step(delta: float) -> void:
	_climb -= delta
	for k in rocks:
		k.left = -10.0
		k.visible = false
	city.open = clampf(1.0 - (_climb - 0.4) / 1.0, 0.0, 1.0)
	if _climb > 0.0:
		return
	city.open = 1.0
	david.visible = true
	david.position = OPENED_AT
	david.set_facing(Vector2.DOWN)
	for i in allies.size():
		allies[i].visible = true
		allies[i].position = _keep_in(OPENED_AT + Vector2(-110.0 + 110.0 * float(i), 40.0))
		allies[i].heading = Vector2.DOWN
	_hit_cd = _invuln_sec
	_reach(2)
	phase = Phase.LAST
	request_sfx(&"thud")
	_apply_visuals(play_event(&"gate-open"))
	if enemies_enabled():
		show_prompt("lastLine")


func _take_city() -> void:
	city.banner = 1.0
	_marker.visible = false
	request_sfx(&"harp")
	report_spared()
	_apply_visuals(play_event(&"spare"))
	_apply_visuals(play_event(&"win"))
	win()


## The men on the wall drop rocks where David stands, as long as he is near enough to the wall.
func _rocks_step(delta: float) -> void:
	city.throwing = false
	for k in rocks:
		if k.advance(delta):
			request_sfx(&"thud")
			if david.position.distance_to(k.position) <= ActorRockFall.RADIUS and _contact_hit(1):
				rock_hits += 1
		city.throwing = city.throwing or k.left > k.total * 0.7
	if rocks.is_empty() or not _awake or (phase != Phase.FIELD and phase != Phase.SHAFT) or david.position.y > ROCK_ZONE_Y:
		return
	_rock_left -= delta
	if _rock_left > 0.0:
		return
	_rock_left = _rock_every * (0.75 if phase == Phase.SHAFT else 1.0)
	for k in rocks:
		if k.is_free():
			k.drop(david.position + input_dir.limit_length(1.0) * walk_speed() * 0.35, _rock_warn)
			rocks_dropped += 1
			if rocks_dropped == 1:
				_apply_visuals(play_event(&"rock-warning"))
			return


# --- 4.4b: the well ---

func _setup_well() -> void:
	phase = Phase.OUT
	backdrop.color = Color(0.42, 0.38, 0.3)
	StageUtil.make_rect(world, CAVE_RECT, Color(0.14, 0.11, 0.1), &"cave")
	StageUtil.make_rect(world, Rect2(WELL - Vector2(60, 95), Vector2(120, 80)), Color(0.3, 0.5, 0.8), &"well")
	# David waits at the mouth of the cave, thirsty.
	var king: ActorFigure = ActorFigure.new().setup(170.0, Color(0.22, 0.36, 0.72), Color(0.45, 0.22, 0.1))
	king.name = "King"
	king.trim = Color(0.95, 0.8, 0.35)
	king.beard = true
	king.beard_color = king.hair
	king.crown = true
	king.position = Vector2(225, 640)
	king.seated = true
	world.add_child(king)
	david.position = HOME + Vector2(110, 60)
	david.facing = Vector2.RIGHT
	_draw_sec = maxf(0.2, def.param_float("drawSec", 1.5) / float(get_feature(&"drawSpeedMult", 1.0)))
	_jug = ActorCampLoad.new()
	_jug.kind = &"water"
	_jug.visible = false
	world.add_child(_jug)
	_ring = ActorReachRing.new()
	_ring.solid = true
	_ring.radius = REACH_PX
	_ring.position = WELL
	world.add_child(_ring)
	if not enemies_enabled():
		return
	_at_once = clampi(def.param_int("atOnce", 4), 1, POSTS.size())
	_reserve = maxi(0, def.param_int("garrison", 0) - _at_once)
	for i in _at_once:
		var s: ActorSoldier = _new_soldier(&"philistine")
		_send(s, _round_of(i), 0.4)
	for i in mini(int(def.param_dict("archers").get("count", 0)), ARCHER_POSTS.size()):
		var a: ActorSoldier = _new_soldier(&"philistine")
		a.arm(&"archer", &"philistine")
		_send(a, PackedVector2Array([ARCHER_POSTS[i]]))
		a.timer = 1.5 + 1.7 * float(i)
		_archers.append(a)


func _round_of(i: int) -> PackedVector2Array:
	var p: Vector2 = POSTS[i % POSTS.size()]
	return PackedVector2Array([p + Vector2(-90, 0), p + Vector2(90, 10)])


func _well_step(delta: float) -> void:
	if _awake:
		_reinforce(delta)
		_fight(delta)
	else:
		_allies_step(delta)
	_jug.visible = has_water
	_jug.position = david.position + Vector2(0, -128.0)
	if phase == Phase.OUT:
		var by_well: bool = david.position.distance_to(WELL) <= REACH_PX
		var guarded: bool = _well_guarded()
		if by_well and not guarded:
			drawing = minf(1.0, drawing + delta / _draw_sec)
		else:
			drawing = maxf(0.0, drawing - delta)
		_ring.radius = REACH_PX * (1.0 - 0.75 * drawing)
		_ring.color = Color(1.0, 0.35, 0.25) if guarded else Color(1.0, 0.92, 0.6)
		_ring.queue_redraw()
		if by_well and guarded:
			show_tip("guardLine")
		if drawing >= 1.0:
			_draw_water()
	elif david.position.distance_to(HOME) <= REACH_PX:
		_marker.visible = false
		_apply_visuals(play_event(&"win"))
		win()


## A Philistine on his feet close to the well: no water until he is driven off.
func _well_guarded() -> bool:
	for s in soldiers:
		if s.can_be_hit() and not _archers.has(s) and s.position.distance_to(WELL) <= WELL_GUARD_PX:
			return true
	return false


func _draw_water() -> void:
	_reach(1)
	has_water = true
	phase = Phase.HOME
	_ring.visible = false
	request_sfx(&"pickup")
	if enemies_enabled():
		_reserve = def.param_int("pursuers", 0)
	_apply_visuals(play_event(&"pickups-complete"))
	show_prompt("homeLine")
	# Three of them cut off the way at once.
	for i in 3:
		_spawn_left = 0.0
		_reinforce(0.0)
	# Everyone who is left comes after the water.
	for s in soldiers:
		if _archers.has(s):
			continue
		if s.state == ActorSoldier.State.PATROL or s.state == ActorSoldier.State.BACK:
			s.retarget(PackedVector2Array([HOME + Vector2(300, 0)]))


## New men step in for those who were driven off: at their posts on the way out, across the way home after.
func _reinforce(delta: float) -> void:
	_spawn_left -= delta
	if _reserve <= 0 or _spawn_left > 0.0:
		return
	for i in soldiers.size():
		if soldiers[i].state != ActorSoldier.State.GONE or _archers.has(soldiers[i]):
			continue
		_reserve -= 1
		_spawn_left = 2.2
		var from: Vector2 = Vector2(FIELD.end.x + 50.0, 300.0 + 130.0 * float(i))
		if phase == Phase.HOME and _reserve % 2 == 0:
			from = Vector2(820.0 + 120.0 * float(i), FIELD.position.y - 40.0)
		if phase == Phase.HOME:
			_send(soldiers[i], PackedVector2Array([from, Vector2(700.0, 420.0 + 110.0 * float(i % 4))]))
		else:
			_send(soldiers[i], PackedVector2Array([from, _round_of(i)[0], _round_of(i)[1]]))
		return
