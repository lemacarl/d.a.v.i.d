class_name WarFight
extends WarPart
## Groups of enemies, one after another (kind `fight`). `groups`: [{ "men": { "spear": 2, "shield": 1, "archer": 1,
## "captain": 1 }, "from": "right" | "left" | "top" | "bottom", "look": ... }]. The next group comes when no more than `nextAt` men are left. A
## group's captain stands at `captainAt`, takes `captainHits` blows and calls `rally` men back `rallies` times.
## `clockSec`: the part is lost when the time runs out (`clockAlways`: also where nothing else is timed).
## `goalAt`: when the field is clear David walks there (prompt `goalPrompt`).

## `chariots`: see WarChariots (`stuckPrompt` when one has crashed). `breath`: the hero grows tired: every thrust costs
## `breathCost`, standing still brings it back, and out of breath he is bent over for `spentSec`.
## `looms` [[x, y], [x, y]]: the giant walks slowly from the first place to the second while the clock runs (5.6).
## `gateY` [y, y]: men from the right come through a gate between these heights.

const GAP_SEC: float = 0.7
## Seconds between one runner and the next.
const RUN_SEC: float = 1.1
const EDGE: float = 40.0

var groups: Array = []
var next_group: int = 0
var clock: float = 0.0
var walking: bool = false
var _queue: Array = []
var _gap: float = 0.0
var _side: String = "right"
var _look: StringName = &"philistine"
var _slot: int = 0
var _last_sec: int = -1
var chariots: WarChariots = null
var looming: ActorGiant = null
var breath: float = 1.0
var spent: float = 0.0
var _lungs: ActorMeter = null
var _cost: float = 0.0
var _runners: Array[ActorSoldier] = []
var _run_t: float = 0.0
var _group_prompt: String = ""


func prepare() -> void:
	groups = cfg.get("groups", []) as Array
	_look = StringName(str(cfg.get("look", war.def.param_string("look", "philistine"))))
	clock = float(cfg.get("clockSec", 0.0))
	if clock > 0.0 and not bool(cfg.get("clockAlways", false)) and not war.timer_enabled():
		clock = 0.0
	if bool(cfg.get("breath", false)):
		_cost = war.def.param_float("breathCost", 0.2)
		_lungs = ActorMeter.new()
		_lungs.width = 110.0
		_lungs.color = Color(0.45, 0.75, 0.95)
		war.world.add_child(_lungs)
		_place_lungs()
	if cfg.has("looms") and war.enemies_enabled():
		looming = ActorGiant.new()
		looming.state = ActorGiant.State.LOOM
		looming.position = StageWar.spot((cfg["looms"] as Array)[0], Vector2.ZERO)
		looming.heading = looming.position.direction_to(StageWar.spot((cfg["looms"] as Array)[1], Vector2.ZERO))
		war.world.add_child(looming)
	# Some of the army beaten in the field before; they run off one by one (4.6).
	for i in (war.share(int(cfg.get("runners", 0))) if war.enemies_enabled() else 0):
		var p: Vector2 = Vector2(820.0 + 170.0 * float(i), 400.0 + 130.0 * float(i % 3))
		var r: ActorSoldier = war.send(&"", _look, p, p)
		if r != null:
			r.heading = Vector2.RIGHT
			_runners.append(r)
	build_scene()


func waiting(delta: float) -> void:
	_run_t += delta
	if _lungs != null:
		_place_lungs()
	if _run_t >= RUN_SEC and not _runners.is_empty():
		_run_t = 0.0
		_send_runner()


func _send_runner() -> void:
	var r: ActorSoldier = _runners.pop_front()
	r.run_away(r.position - Vector2(200, 0))


func enter() -> void:
	while not _runners.is_empty():
		_send_runner()
	if cfg.has("chariots"):
		chariots = WarChariots.new(war, cfg["chariots"] as Dictionary)
	_call_next()


func leave() -> void:
	super()
	if chariots != null:
		chariots.free_nodes()
		chariots = null
	if looming != null:
		looming.queue_free()
		looming = null
	if _lungs != null:
		_lungs.queue_free()
		_lungs = null
	war.david.bent = false


func _place_lungs() -> void:
	_lungs.position = war.david.position + Vector2(0, -205)


func _breathe(delta: float) -> void:
	if _lungs == null:
		return
	if spent > 0.0:
		spent -= delta
		breath = minf(1.0, breath + delta * 0.3)
	else:
		breath = minf(1.0, breath + delta * (0.4 if war.input_dir.length_squared() < 0.01 else 0.09))
	war.david.bent = spent > 0.0
	_lungs.value = breath
	_lungs.calling = spent > 0.0
	_place_lungs()


## Out of breath: he can only stand and pant.
func may_strike() -> bool:
	if _lungs == null or war._throw_cd > 0.0:
		return true
	if spent > 0.0:
		return false
	breath -= _cost
	if breath <= 0.0:
		breath = 0.0
		spent = float(cfg.get("spentSec", 2.0))
	return true


func pace() -> float:
	return 0.4 if spent > 0.0 else 1.0


func on_warn() -> void:
	if war.foes_left() == 0:
		war.show_prompt(prompt())


func on_crash() -> void:
	if cfg.has("againPrompt") and chariots.crashes < int(chariots.cfg.get("crashes", 1)):
		war.show_prompt(str(cfg["againPrompt"]))
	if cfg.has("stuckPrompt") and chariots.crashes >= int(chariots.cfg.get("crashes", 1)):
		war.show_prompt(str(cfg["stuckPrompt"]))


func hint(me: Vector2) -> Variant:
	if chariots != null and (war.foes_left() == 0 or chariots.threatens(me, 24.0)):
		return chariots.hint(me)
	return null


func _call_next() -> void:
	if next_group >= groups.size():
		return
	var g: Dictionary = groups[next_group] as Dictionary
	next_group += 1
	_side = str(g.get("from", cfg.get("from", "right")))
	_look = StringName(str(g.get("look", cfg.get("look", war.def.param_string("look", "philistine")))))
	if g.has("event"):
		war.tell(StringName(str(g["event"])))
	if g.has("prompt"):
		_group_prompt = str(g["prompt"])
		war.show_prompt(_group_prompt)
	var men: Dictionary = g.get("men", {}) as Dictionary
	for kind in men:
		var n: int = int(men[kind])
		n = n if str(kind) == "captain" else war.share(n)
		for i in n:
			_queue.append(StringName(str(kind) if str(kind) != "spear" else ""))
	_queue.sort_custom(func(a: StringName, b: StringName) -> bool: return a == &"captain" and b != &"captain")


func step(delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	_breathe(delta)
	if chariots != null:
		chariots.step(delta)
	if not _queue.is_empty() and _gap <= 0.0 and war.free_soldier() != null:
		_gap = GAP_SEC
		_come(_queue.pop_front())
	if _queue.is_empty() and next_group < groups.size() and _ready_for_more() and foes() <= int(cfg.get("nextAt", 1)):
		_call_next()
	if not _tick_clock(delta):
		return
	if cfg.has("goalAt") and not walking and foes() > 0 and war.david.position.distance_to(at("goalAt")) <= StageBattle.REACH_PX * 1.3:
		war.show_tip("blockLine")
	if walking:
		if war.david.position.distance_to(at("goalAt")) <= StageBattle.REACH_PX:
			tell_all()
			done = true
	elif cleared():
		_field_clear()


## The men who have to be driven off.
func foes() -> int:
	return war.foes_left()


## A group with `withChariot` waits for that chariot (5.1: the second army comes while the last one charges).
func _ready_for_more() -> bool:
	return chariots == null or chariots.sent >= int((groups[next_group] as Dictionary).get("withChariot", 0))


func cleared() -> bool:
	if not _queue.is_empty() or next_group < groups.size() or foes() > 0:
		return false
	return chariots == null or chariots.over() or bool(chariots.cfg.get("endless", false)) and not chariots.driving()


func _field_clear() -> void:
	clock = 0.0
	war.report_counter(&"time", -1)
	if chariots != null and not chariots.over():
		chariots.free_nodes()
		chariots = null
	if cfg.has("goalAt"):
		walking = true
		war.show_prompt(str(cfg.get("goalPrompt", "goalLine")))
		return
	tell_all()
	done = true


## Counts down. False when the time has just run out.
func _tick_clock(delta: float) -> bool:
	if clock <= 0.0:
		return true
	clock -= delta
	if looming != null:
		var way: Array = cfg["looms"] as Array
		looming.position = StageWar.spot(way[1], Vector2.ZERO).lerp(StageWar.spot(way[0], Vector2.ZERO), clampf(clock / float(cfg["clockSec"]), 0.0, 1.0))
	if ceili(clock) != _last_sec:
		_last_sec = ceili(clock)
		war.report_counter(&"time", _last_sec)
	if clock <= 0.0:
		war.lose_part(&"too-late")
		return false
	return true


func goal() -> Vector2:
	return at("goalAt") if walking else Vector2.INF


func prompt() -> String:
	return str(cfg.get("goalPrompt", "goalLine")) if walking else (_group_prompt if not _group_prompt.is_empty() else super())


## Where men come in on a side, one beside the other.
func gate(side: String, i: int) -> Vector2:
	var row: float = lerpf(war._strip.x + 80.0, war._strip.y - 80.0, fmod(0.5 + 0.38 * float(i), 1.0))
	var door: Vector2 = StageWar.spot(cfg.get("gateY", war.def.params.get("gateY")), Vector2.ZERO)
	if side == "right" and door != Vector2.ZERO:
		row = lerpf(door.x, door.y, fmod(0.5 + 0.38 * float(i), 1.0))
	match side:
		"left":
			return Vector2(StagePlayBase.FIELD.position.x - EDGE, row)
		"top":
			return Vector2(lerpf(400.0, 1500.0, fmod(0.5 + 0.38 * float(i), 1.0)), war._strip.x - 110.0)
		"bottom":
			return Vector2(lerpf(400.0, 1500.0, fmod(0.5 + 0.38 * float(i), 1.0)), war._strip.y)
	return Vector2(StagePlayBase.FIELD.end.x + EDGE, row)


func _come(kind: StringName, side: String = "") -> void:
	var from: Vector2 = gate(side if not side.is_empty() else _side, _slot)
	_slot += 1
	var into: Vector2 = from + from.direction_to(Vector2(960, from.y if absf(from.x - 960.0) > 800.0 else 540.0)) * 260.0
	if kind == &"captain":
		war.send_captain(_look, from, at("captainAt", into), int(cfg.get("captainHits", 5)), int(cfg.get("rallies", 1)), war.share(int(cfg.get("rally", 2))))
		return
	war.send(kind, _look, from, into)


func rally(n: int) -> void:
	for i in n:
		_come(StringName(str(cfg.get("rallyKind", ""))))


func may_rally() -> bool:
	return _queue.is_empty() and next_group >= groups.size()


func on_blocked(s: ActorSoldier, _from: Vector2) -> void:
	if s.kind == &"shield" and cfg.has("shieldPrompt"):
		war.show_tip(str(cfg["shieldPrompt"]))
