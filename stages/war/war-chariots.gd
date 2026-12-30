class_name WarChariots
extends RefCounted
## The chariots of a part (WarFight param `chariots`). One at a time drives across the whole field down a red lane
## (`warnSec` before it moves), turns at the edge and comes back `faster`. Against a rock it crashes: its horses
## run free and `crew` men fight on foot; when they are gone the next one comes (`count`).
## `endless`: it keeps crossing until everybody else is gone, and scatters its own side's shield men in its lane.
## `boss`: the captain's chariot. It swings into another lane halfway, and must crash `crashes` times.

enum Step { GAP, WARN, CHARGE, TURN, STUCK, CREW, OVER }

const LANE_HALF: float = 70.0
const OUT: float = 260.0
## So far aside a rock pulls it.
const NUDGE: float = 45.0
const TURN_SEC: float = 0.75

var war: StageWar = null
var cfg: Dictionary = {}
var phase: Step = Step.GAP
var left: float = 1.0
var car: ActorChariot = null
var lane: ActorChargeLane = null
var sent: int = 0
var crashes: int = 0
var speed: float = 800.0
var hits: int = 0
var _swung: bool = false
var _to_y: float = 0.0
var _stop_x: float = INF
var _rock_y: float = 0.0


func _init(w: StageWar, c: Dictionary) -> void:
	war = w
	cfg = c
	car = ActorChariot.new()
	car.look = StringName(str(cfg.get("look", "syrian")))
	car.boss = bool(cfg.get("boss", false))
	lane = ActorChargeLane.new()
	lane.half_height = LANE_HALF
	lane.strong = float(war.get_feature(&"enemyTelegraphSec", 0.0)) > 0.0
	war.world.add_child(lane)
	lane.show_lane(false)
	war.world.add_child(car)
	left = float(cfg.get("firstSec", 1.0))
	_new_car()


func free_nodes() -> void:
	car.queue_free()
	lane.queue_free()


func _new_car() -> void:
	sent += 1
	crashes = 0
	speed = war.get_modifier(&"enemy-speed", float(cfg.get("speed", 800.0)) * pow(1.08, float(sent - 1)))
	car.state = ActorChariot.State.AWAY
	car.visible = false
	car.free = 0.0
	car.dir = -1.0
	car.modulate.a = 1.0


func over() -> bool:
	return phase == Step.OVER


## It is on the field: it drives out before the part ends.
func driving() -> bool:
	return phase == Step.CHARGE or phase == Step.TURN


func threatens(p: Vector2, margin: float = 0.0) -> bool:
	if phase == Step.TURN or phase == Step.CHARGE and _swung and absf(car.position.y - _to_y) > 4.0:
		return absf(p.y - _to_y) < LANE_HALF + margin and (p.x - car.position.x) * car.dir > -120.0
	return (phase == Step.WARN or phase == Step.CHARGE) and absf(p.y - car.position.y) < LANE_HALF + margin and (p.x - car.position.x) * car.dir > -120.0


func step(delta: float) -> void:
	left -= delta
	match phase:
		Step.GAP:
			if left <= 0.0:
				_warn()
		Step.WARN:
			if left <= 0.0:
				phase = Step.CHARGE
				car.state = ActorChariot.State.CHARGE
				lane.dimmed = true
				war.request_sfx(&"thud")
		Step.TURN:
			car.position.y = move_toward(car.position.y, _to_y, 420.0 * delta)
			if left <= 0.0:
				phase = Step.CHARGE
				car.state = ActorChariot.State.CHARGE
				lane.dimmed = true
		Step.CHARGE:
			_charge(delta)
		Step.STUCK:
			if left <= 0.0:
				# The horses pull it free and turn it: a new lane shows which way it will drive off.
				car.state = ActorChariot.State.WAIT
				car.dir = -car.dir
				_swung = true
				_to_y = car.position.y
				_look_ahead(car.position.y, false)
				war.job.on_warn()
				phase = Step.WARN
				left = 1.1 + float(war.get_feature(&"enemyTelegraphSec", 0.0))
		Step.CREW:
			car.free = minf(1.0, car.free + delta * 0.8)
			if left <= 0.0 and war.job.crew_gone():
				if sent >= int(cfg.get("count", 1)):
					phase = Step.OVER
					return
				car.modulate.a = maxf(0.0, car.modulate.a - delta * 1.5)
				if car.modulate.a <= 0.0:
					_new_car()
					phase = Step.GAP
					left = float(cfg.get("gapSec", 1.0))


func _warn() -> void:
	phase = Step.WARN
	left = float(cfg.get("warnSec", 1.3)) + float(war.get_feature(&"enemyTelegraphSec", 0.0))
	_swung = not car.boss
	var y: float = clampf(war.david.position.y, war._strip.x + LANE_HALF, war._strip.y - LANE_HALF)
	car.position = Vector2(StagePlayBase.FIELD.end.x + OUT if car.dir < 0.0 else StagePlayBase.FIELD.position.x - OUT, y)
	car.state = ActorChariot.State.WAIT
	car.visible = true
	_to_y = y
	_look_ahead(y)
	war.job.on_warn()
	war.request_sfx(&"thud")


## Finds the first rock in the lane at `y` and draws the lane up to it.
func _look_ahead(y: float, rocks: bool = true) -> void:
	_stop_x = INF
	for c in (war.covers if rocks else []):
		if absf(c.y - y) < c.z + LANE_HALF - 25.0 and (c.x - car.position.x) * car.dir > 0.0:
			var x: float = c.x - car.dir * (c.z + ActorChariot.HALF_LEN - 25.0)
			if _stop_x == INF or (_stop_x - x) * car.dir > 0.0:
				_stop_x = x
				_rock_y = clampf(c.y, y - NUDGE, y + NUDGE)
	var end: float = _stop_x + car.dir * ActorChariot.HALF_LEN if _stop_x != INF else (0.0 if car.dir < 0.0 else StageUtil.SCREEN.x)
	var from: float = clampf(car.position.x, 0.0, StageUtil.SCREEN.x)
	lane.position = Vector2(minf(from, end), y)
	lane.length = maxf(40.0, absf(end - from))
	lane.dir = car.dir
	lane.dimmed = false
	lane.show_lane(true)


func _charge(delta: float) -> void:
	var was: float = car.position.x
	car.position.x += car.dir * speed * delta
	if not _swung and (car.position.x - 960.0) * car.dir > -120.0:
		# The captain swings round towards David in the middle of his charge.
		_swung = true
		_to_y = clampf(war.david.position.y, war._strip.x + LANE_HALF, war._strip.y - LANE_HALF)
		phase = Step.TURN
		car.state = ActorChariot.State.TURN
		left = TURN_SEC
		_look_ahead(_to_y)
		return
	if _stop_x != INF and (car.position.x - _stop_x) * car.dir >= 0.0:
		car.position.x = _stop_x
		_crash()
		return
	if _stop_x != INF and absf(_stop_x - car.position.x) < 300.0:
		# The horses shy, and the car swings against the rock.
		car.position.y = move_toward(car.position.y, _rock_y, 160.0 * delta)
	_run_over(was)
	var edge: Rect2 = StagePlayBase.FIELD
	if car.position.x < edge.position.x - OUT or car.position.x > edge.end.x + OUT:
		car.visible = false
		car.state = ActorChariot.State.AWAY
		lane.show_lane(false)
		car.dir = -1.0 if car.position.x > 960.0 else 1.0
		speed *= float(cfg.get("faster", 1.12))
		speed = minf(speed, float(cfg.get("topSpeed", 1350.0)))
		phase = Step.GAP
		left = float(cfg.get("gapSec", 1.0))


func _run_over(_was: float) -> void:
	var d: Vector2 = war.david.position - car.position
	if absf(d.x) < ActorChariot.HALF_LEN + 10.0 and absf(d.y) < ActorChariot.HALF_WIDTH and war._contact_hit(1):
		hits += 1
		war.request_sfx(&"bounce")
		war.david.position = war._keep_in(war.david.position + Vector2(0, (1.0 if d.y >= 0.0 else -1.0) * (LANE_HALF + 60.0)))
	for a in war.allies:
		if a.visible and absf(a.position.x - car.position.x) < ActorChariot.HALF_LEN + 60.0 and absf(a.position.y - car.position.y) < LANE_HALF + 20.0:
			# David's men jump aside.
			a.position = war._keep_in(a.position + Vector2(0, 12.0 if a.position.y >= car.position.y else -12.0))
	for s in war.soldiers:
		if s.can_be_hit() and s.kind != &"captain" and absf(s.position.x - car.position.x) < ActorChariot.HALF_LEN and absf(s.position.y - car.position.y) < LANE_HALF + 15.0:
			# Its own men throw themselves out of the way and run.
			s.run_away(Vector2(s.position.x - car.dir * 60.0, car.position.y))
			war.driven_off += 1
			war.job.on_scattered(s)


func _crash() -> void:
	crashes += 1
	lane.show_lane(false)
	war.request_sfx(&"thud")
	war._hit_feedback(car.position + Vector2(car.dir * ActorChariot.HALF_LEN, -60))
	war.job.on_crash()
	if crashes < int(cfg.get("crashes", 1)):
		phase = Step.STUCK
		car.state = ActorChariot.State.STUCK
		left = 2.4
		return
	car.state = ActorChariot.State.WRECK
	phase = Step.CREW
	left = 1.2
	for i in int(cfg.get("crew", 2)):
		var at: Vector2 = car.position + Vector2(-car.dir * 120.0, 85.0 if i == 0 else -85.0)
		war.send(&"", car.look, at, at)


## For the test player: in front of a rock while it waits, out of the lane when it comes.
func hint(me: Vector2) -> Variant:
	if phase == Step.OVER or phase == Step.CREW or phase == Step.STUCK:
		return null
	if threatens(me, 24.0) and (phase != Step.WARN or left < float(cfg.get("warnSec", 1.3)) - 0.3):
		var y: float = _to_y
		var up: float = y - LANE_HALF - 45.0
		var down: float = y + LANE_HALF + 45.0
		var go: float = up if me.y < y else down
		if go < war._strip.x:
			go = down
		if go > war._strip.y:
			go = up
		return Vector2(me.x, go)
	if phase == Step.WARN or phase == Step.CHARGE or phase == Step.TURN:
		return me
	var best: Vector3 = Vector3.ZERO
	for c in war.covers:
		if best == Vector3.ZERO or Vector2(c.x, c.y).distance_to(me) < Vector2(best.x, best.y).distance_to(me):
			best = c
	return Vector2(best.x - car.dir * (best.z + 90.0), best.y) if best != Vector3.ZERO else me
