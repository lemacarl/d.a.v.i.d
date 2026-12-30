class_name StageFight
extends StagePlayBase
## Shared fighting for the battle stages (3.9 Ziklag, 4.3 Jerusalem, 4.4b the well): soldiers who come at David
## and strike with their spears, David's own spear (OK) and the men who fight beside him.
##
## A soldier (ActorSoldier) follows his route. When David comes within `turnOnDavidPx` he turns on him, but only
## `attackersMax` at a time. Each hit of David's spear takes one `courage`; at zero he runs off (nobody is badly
## hurt). A strike costs David a heart unless he steps out of reach while the spear is raised.
## An ally (`allies`) walks behind David, goes for the nearest soldier and hits him every `allyHitSec`. A soldier
## with an ally beside him stands and trades blows.
## Watchful Eyes lengthens the time a soldier needs to turn on David (the "!" over his head fills slowly).

##
## The King's battles add three kinds of enemy (ActorSoldier `kind`): shield men, archers and captains. Archers shoot
## along red lanes; `covers` (rocks) stop arrows, and nobody walks through them.

const FIGHTER_MAX: int = 8
const ALLY_MAX: int = 4
const ALLY_REACH: float = 105.0
const ALLY_SPEED: float = 250.0
const PUSH_PX: float = 90.0
## How long the "how to fight" prompt stays before the goal is named again.
const ALARM_LINE_SEC: float = 8.0

var soldiers: Array[ActorSoldier] = []
var allies: Array[ActorSoldier] = []
var driven_off: int = 0
var alarms: int = 0
var _attackers_max: int = 2
var _turn_px: float = 320.0
var _ally_hit_sec: float = 2.4
var _telegraph_sec: float = 0.0
var _alarm_left: float = 0.0
var _courage: int = 1
## Rocks: centre and radius (x, y, r) on the play plane.
var covers: Array[Vector3] = []
var arrows: Array[ActorArrow] = []
var arrow_hits: int = 0
## Blows that rang off a shield.
var blocked: int = 0
## Id of a passing tip on the screen: the goal comes back after it.
var _tip_id: String = "-"
var _archer_near: float = 330.0
var _archer_far: float = 760.0
var _aim_sec: float = 1.1
var _archer_rest: float = 2.4
var _arrow_speed: float = 950.0


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	soldiers.clear()
	allies.clear()
	driven_off = 0
	alarms = 0
	_alarm_left = 0.0
	covers.clear()
	arrows.clear()
	arrow_hits = 0
	blocked = 0
	var bow: Dictionary = def.param_dict("archers")
	_archer_near = float(bow.get("near", 330.0))
	_archer_far = float(bow.get("far", 760.0))
	_aim_sec = float(bow.get("aimSec", 1.1)) + maxf(float(get_feature(&"enemyTelegraphSec", 0.0)), 0.0) * 0.5
	_archer_rest = float(bow.get("restSec", 2.4))
	_arrow_speed = get_modifier(&"enemy-speed", float(bow.get("arrowSpeed", 950.0)))
	_attackers_max = maxi(1, def.param_int("attackersMax", 2))
	_turn_px = def.param_float("turnOnDavidPx", 320.0)
	_ally_hit_sec = maxf(0.4, def.param_float("allyHitSec", 2.4))
	_courage = maxi(1, def.param_int("courage", 1))
	_telegraph_sec = maxf(float(get_feature(&"enemyTelegraphSec", 0.0)), 0.0)


func _new_soldier(look: StringName) -> ActorSoldier:
	var s: ActorSoldier = ActorSoldier.new()
	s.look = look
	s.speed = get_modifier(&"enemy-speed", def.param_float("soldierSpeed", 110.0))
	s.chase_speed = get_modifier(&"enemy-speed", def.param_float("chaseSpeed", 215.0))
	s.state = ActorSoldier.State.GONE
	s.visible = false
	world.add_child(s)
	soldiers.append(s)
	return s


## Puts a soldier on the field at the start of `route`, with his courage back.
func _send(s: ActorSoldier, route: PackedVector2Array, at: float = 0.0) -> void:
	s.courage = _courage
	s.notice = 0.0
	s.visible = true
	s.state = ActorSoldier.State.PATROL
	s.start_route(route, at)


func _build_allies(count: int) -> void:
	for i in mini(count, ALLY_MAX):
		var a: ActorSoldier = ActorSoldier.new()
		a.look = &"israel"
		a.heading = Vector2.RIGHT
		a.position = (david.position + _ally_slot(i)).clamp(FIELD.position, FIELD.end)
		a.timer = _ally_hit_sec * (0.4 + 0.3 * float(i))
		world.add_child(a)
		allies.append(a)


static func _ally_slot(i: int) -> Vector2:
	return Vector2(-100.0 - 60.0 * float(i >> 1), 95.0 if i % 2 == 0 else -95.0)


# --- One frame of fighting ---

func _fight(delta: float) -> void:
	var busy: int = 0
	for s in soldiers:
		busy += 1 if s.kind != &"archer" and (s.is_hunting() or s.notice > 0.0) else 0
	for s in soldiers:
		if s.state == ActorSoldier.State.GONE:
			continue
		if s.kind == &"archer":
			_archer_step(s, delta)
			continue
		var walking: bool = s.state == ActorSoldier.State.PATROL or s.state == ActorSoldier.State.BACK
		var near: bool = s.position.distance_to(david.position) <= _turn_px * (1.6 if s.is_hunting() else 1.0)
		var engaged: bool = s.is_hunting() or s.notice > 0.0
		var sees: bool = near and (s.is_hunting() or _can_engage(s) and (engaged or busy < _attackers_max))
		if sees and not engaged:
			busy += 1
		if walking and not sees and _can_engage(s):
			var ally: ActorSoldier = _ally_beside(s)
			if ally != null:
				_trade_blows(s, ally, delta)
				continue
		match s.hunt(delta, david.position, sees, 0.15 + _telegraph_sec, FIELD):
			&"alarm":
				alarms += 1
				request_sfx(&"thud")
				if alarms == 1:
					show_prompt("alarmLine")
					_alarm_left = ALARM_LINE_SEC
			&"strike":
				_soldier_strikes(s)
		if not covers.is_empty() and s.state != ActorSoldier.State.FLEE:
			s.position = _round_rocks(s.position)
		if s.state == ActorSoldier.State.GONE:
			_on_gone(s)
	_arrows_step(delta)
	_alarm_line_step(delta)
	_allies_step(delta)


# --- Archers, arrows and rocks ---

func _archer_step(s: ActorSoldier, delta: float) -> void:
	var stands: bool = _stands(s)
	match s.archery(delta, david.position, _may_shoot(s), 0.0 if stands else _archer_near, 0.0 if stands else _archer_far, _aim_sec, _archer_rest, FIELD):
		&"aim":
			_on_aim(s)
		&"shoot":
			_shoot(s)
	if s.state == ActorSoldier.State.WINDUP:
		s.lane_px = _lane_length(s.position, s.aim_dir)
	elif s.state == ActorSoldier.State.PATROL and not covers.is_empty() and not stands:
		s.position = _round_rocks(s.position)
	if s.state == ActorSoldier.State.GONE:
		_on_gone(s)


## Override: this archer never leaves his place.
func _stands(_s: ActorSoldier) -> bool:
	return false


## Override: false while this archer holds his bow down.
func _may_shoot(s: ActorSoldier) -> bool:
	return _can_engage(s) and FIELD.has_point(s.position)


## Override: a red lane has just appeared.
func _on_aim(_s: ActorSoldier) -> void:
	pass


## How far an arrow flies from `from` before a rock or the edge of the field stops it.
func _lane_length(from: Vector2, dir: Vector2) -> float:
	var best: float = 2200.0
	for c in covers:
		var to: Vector2 = Vector2(c.x, c.y) - from
		var along: float = to.dot(dir)
		var off: float = absf(to.cross(dir))
		if along > 0.0 and off < c.z:
			best = minf(best, maxf(0.0, along - sqrt(c.z * c.z - off * off)))
	return best


func _shoot(s: ActorSoldier) -> void:
	request_sfx(&"stone-throw")
	var a: ActorArrow = null
	for q in arrows:
		if not q.visible:
			a = q
			break
	if a == null:
		a = ActorArrow.new()
		world.add_child(a)
		arrows.append(a)
	a.fly(s.position, s.aim_dir, _lane_length(s.position, s.aim_dir), _arrow_speed)


func _arrows_step(delta: float) -> void:
	for a in arrows:
		if not a.visible:
			continue
		var from: Vector2 = a.position
		a.advance(delta)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(david.position, from, a.position)
		if near.distance_to(david.position) <= ActorSoldier.LANE_HALF and david.visible and _contact_hit(1):
			a.visible = false
			arrow_hits += 1


## The nearest place outside every rock. The small turn lets a man who walks straight at one slide round it.
func _round_rocks(p: Vector2) -> Vector2:
	for c in covers:
		var mid: Vector2 = Vector2(c.x, c.y)
		var gap: float = c.z + 24.0
		if p.distance_squared_to(mid) < gap * gap:
			var out: Vector2 = mid.direction_to(p) if p.distance_squared_to(mid) > 1.0 else Vector2.DOWN
			p = mid + out.rotated(0.05) * gap
	return p


## A rock at `at`, `r` px round: it stops arrows and chariots.
func add_rock(at: Vector2, r: float, parent: Node = null) -> ColorRect:
	covers.append(Vector3(at.x, at.y, r))
	return StageUtil.make_rect(parent if parent != null else world, Rect2(at - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), Color(0.56, 0.52, 0.47), &"rock")


## After a while the goal takes the place of the fighting instruction, unless another prompt already has.
func _alarm_line_step(delta: float) -> void:
	if _alarm_left <= 0.0:
		return
	_alarm_left -= delta
	if _alarm_left <= 0.0 and [def.param_string("alarmLine", "-"), def.param_string("archerLine", "-"), _tip_id].has(str(_prompt_line.get("id", ""))):
		show_prompt(_goal_prompt())


## Shows a tip for a while (`key`: param key of a ui line). Nothing where the stage has no such line.
func show_tip(key: String) -> void:
	if def.param_string(key).is_empty() or _alarm_left > 0.0 and _tip_id == def.param_string(key):
		return
	_tip_id = def.param_string(key)
	_alarm_left = ALARM_LINE_SEC
	show_prompt(key)


## Override: the param key of the prompt that names what to do now.
func _goal_prompt() -> String:
	return "goalLine"


## Override: false while a soldier is not yet in the fight.
func _can_engage(_s: ActorSoldier) -> bool:
	return true


## Override: a soldier who was driven off has left the field.
func _on_gone(_s: ActorSoldier) -> void:
	pass


func _ally_beside(s: ActorSoldier) -> ActorSoldier:
	for a in allies:
		if a.visible and a.position.distance_to(s.position) <= ALLY_REACH + 15.0:
			return a
	return null


## Spear against spear: he stands and jabs at the ally. Allies are never lost.
func _trade_blows(s: ActorSoldier, ally: ActorSoldier, delta: float) -> void:
	s.heading = s.position.direction_to(ally.position)
	s.thrust = maxf(0.0, s.thrust - delta * 4.0)
	s.timer -= delta
	if s.timer <= 0.0:
		s.thrust = 1.0
		s.timer = 1.7
	s.queue_redraw()


func _allies_step(delta: float) -> void:
	for i in allies.size():
		var a: ActorSoldier = allies[i]
		if not a.visible:
			continue
		a.thrust = maxf(0.0, a.thrust - delta * 4.0)
		a.timer = maxf(0.0, a.timer - delta)
		var foe: ActorSoldier = _foe_for(a, i)
		var to: Vector2 = _ally_post(i)
		if foe != null:
			# Each has his own side, so two who share a man do not stand inside each other.
			to = foe.position + foe.position.direction_to(a.position if a.position.distance_to(foe.position) > 160.0 else david.position.lerp(a.position, 0.5)).rotated(0.45 * (float(i) - 1.5)) * (ALLY_REACH - 20.0)
			if a.timer <= 0.0 and a.position.distance_to(foe.position) <= ALLY_REACH:
				a.timer = _ally_hit_sec
				a.thrust = 1.0
				_hit_feedback(foe.position + Vector2(0, -40))
				_strike_soldier(foe, a.position)
		to = _keep_in(to)
		if a.position.distance_to(to) > 14.0:
			a.heading = a.position.direction_to(to)
			a.position = a.position.move_toward(to, ALLY_SPEED * delta)
		elif foe != null:
			a.heading = a.position.direction_to(foe.position)
		a.queue_redraw()


## Override: where an ally stands while he has nobody to fight.
func _ally_post(i: int) -> Vector2:
	return david.position + _ally_slot(i)


## The nearest soldier within the ally's call of David. Two allies share one only when there are too few.
func _foe_for(a: ActorSoldier, index: int) -> ActorSoldier:
	var near: Array[ActorSoldier] = []
	for s in soldiers:
		if s.can_be_hit() and _can_engage(s) and s.position.distance_to(david.position) <= 560.0:
			near.append(s)
	if near.is_empty():
		return null
	near.sort_custom(func(x: ActorSoldier, y: ActorSoldier) -> bool: return x.position.distance_squared_to(a.position) < y.position.distance_squared_to(a.position))
	return near[index % mini(near.size(), 2)]


## Override: where people can stand (a wall, the field's edge).
func _keep_in(p: Vector2) -> Vector2:
	return p.clamp(FIELD.position + Vector2(20, 40), FIELD.end - Vector2(20, 20))


# --- Hits ---

func _spear_enemies() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for s in soldiers:
		if s.can_be_hit():
			out.append(s)
	return out


func _on_spear_hit(target: Node2D) -> void:
	_strike_soldier(target as ActorSoldier, david.position)


## A companion's stone counts like a jab (Mighty Men).
func _on_stone_hit(target: Node2D) -> void:
	var s: ActorSoldier = target as ActorSoldier
	if s != null and s.can_be_hit():
		request_sfx(&"stone-hit")
		_strike_soldier(s, david.position)


func _strike_soldier(s: ActorSoldier, from: Vector2) -> void:
	if s.blocks(from):
		s.rang = 1.0
		blocked += 1
		request_sfx(&"bounce")
		_on_blocked(s, from)
		return
	s.open_left = 0.0
	s.courage -= 1
	if s.courage <= 0:
		s.run_away(from)
		driven_off += 1
		_on_driven_off(s)
		return
	# Pushed back a step, he needs a moment before he strikes again.
	s.position = _keep_in(s.position + from.direction_to(s.position) * PUSH_PX)
	s.state = ActorSoldier.State.REST
	s.notice = 1.0
	s.timer = ActorSoldier.REST_SEC + float(get_feature(&"soldierRestSec", 0.0))


## Override: a blow from `from` rang off his shield.
func _on_blocked(_s: ActorSoldier, _from: Vector2) -> void:
	pass


## Override: a soldier has lost his courage and runs.
func _on_driven_off(_s: ActorSoldier) -> void:
	pass


## Soldiers still on the field and on their feet.
func foes_left() -> int:
	var n: int = 0
	for s in soldiers:
		n += 1 if s.can_be_hit() or s.state == ActorSoldier.State.DOWN else 0
	return n


## Song of Courage: soldiers near David lose their nerve and sit down for a while.
func _frighten(radius: float, sec: float) -> void:
	for s in soldiers:
		if s.can_be_hit() and s.position.distance_to(david.position) <= radius:
			s.knock_down(sec)


## Food for this stage (a scripted grant, Gift of Abigail) heals the hearts David is missing.
func _eat_food() -> int:
	var food: int = take_food_bonus()
	if food <= 0:
		return 0
	var eaten: int = mini(food, maxi(0, run.hearts_max - run.hearts)) if run != null else 0
	if eaten > 0:
		report_heal(eaten)
	report_counter(&"food", food)
	return food
