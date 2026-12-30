class_name WarFight
extends WarPart
## Groups of enemies, one after another (kind `fight`). `groups`: [{ "men": { "spear": 2, "shield": 1, "archer": 1,
## "captain": 1 }, "from": "right" | "left" | "top" | "bottom", "look": ... }]. The next group comes when no more than `nextAt` men are left. A
## group's captain stands at `captainAt`, takes `captainHits` blows and calls `rally` men back `rallies` times.
## `clockSec`: the part is lost when the time runs out (`clockAlways`: also where nothing else is timed).
## `goalAt`: when the field is clear David walks there (prompt `goalPrompt`).

const GAP_SEC: float = 0.7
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


func prepare() -> void:
	groups = cfg.get("groups", []) as Array
	clock = float(cfg.get("clockSec", 0.0))
	if clock > 0.0 and not bool(cfg.get("clockAlways", false)) and not war.timer_enabled():
		clock = 0.0


func enter() -> void:
	_call_next()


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
		war.show_prompt(str(g["prompt"]))
	var men: Dictionary = g.get("men", {}) as Dictionary
	for kind in men:
		var n: int = int(men[kind])
		n = n if str(kind) == "captain" else war.share(n)
		for i in n:
			_queue.append(StringName(str(kind) if str(kind) != "spear" else ""))
	_queue.sort_custom(func(a: StringName, b: StringName) -> bool: return a == &"captain" and b != &"captain")


func step(delta: float) -> void:
	_gap = maxf(0.0, _gap - delta)
	if not _queue.is_empty() and _gap <= 0.0 and war.free_soldier() != null:
		_gap = GAP_SEC
		_come(_queue.pop_front())
	if _queue.is_empty() and next_group < groups.size() and war.foes_left() <= int(cfg.get("nextAt", 1)):
		_call_next()
	if not _tick_clock(delta):
		return
	if walking:
		if war.david.position.distance_to(at("goalAt")) <= StageBattle.REACH_PX:
			tell_all()
			done = true
	elif cleared():
		_field_clear()


func cleared() -> bool:
	return _queue.is_empty() and next_group >= groups.size() and war.foes_left() == 0


func _field_clear() -> void:
	clock = 0.0
	war.report_counter(&"time", -1)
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
	return str(cfg.get("goalPrompt", "goalLine")) if walking else super()


## Where men come in on a side, one beside the other.
func gate(side: String, i: int) -> Vector2:
	var row: float = lerpf(war._strip.x + 80.0, war._strip.y - 80.0, fmod(0.5 + 0.38 * float(i), 1.0))
	match side:
		"left":
			return Vector2(StagePlayBase.FIELD.position.x - EDGE, row)
		"top":
			return Vector2(lerpf(400.0, 1500.0, fmod(0.5 + 0.38 * float(i), 1.0)), war._strip.x)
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
		_come(&"")


func may_rally() -> bool:
	return _queue.is_empty() and next_group >= groups.size()


func on_blocked(s: ActorSoldier, _from: Vector2) -> void:
	if s.kind == &"shield" and cfg.has("shieldPrompt"):
		war.show_prompt(str(cfg["shieldPrompt"]))
