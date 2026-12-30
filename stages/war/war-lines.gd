class_name WarLines
extends WarFight
## Two lines to save (kind `lines`, 5.4). Two of Israel's men hold each side. `calls`: [{ "side": "right", "after": 0,
## "men": 5, "look": "ammonite", "prompt": "rightLine", "event": "..." }]: `after` seconds after the call before, that
## side is attacked and its horn blows. `meetEvent` is told when the hero first comes to `meetSide`. A side's bar shrinks (`drain` a second) while enemies stand
## there and the hero is away; when it is empty the part is lost.

const X: Dictionary = {"left": 440.0, "right": 1480.0}
## So far from a line he no longer helps it: the middle of the field is far from both.
const HERE: float = 360.0

var bars: Dictionary = {}
var call: int = 0
var _until: float = 0.0
var _side_of: Dictionary = {}
var _coming: Array = []
var _told_end: bool = false


func prepare() -> void:
	super()
	war.allies_wait = true
	for side in X:
		var b: ActorMeter = ActorMeter.new()
		b.width = 260.0
		b.position = Vector2(X[side], war._strip.x - 40.0)
		war.world.add_child(b)
		bars[side] = b


func leave() -> void:
	super()
	war.allies_wait = false
	for side in bars:
		(bars[side] as ActorMeter).queue_free()


func ally_at(i: int) -> Vector2:
	var x: float = 520.0 if i < 2 else 1400.0
	return Vector2(x, 410.0 if i % 2 == 0 else 690.0)


func step(delta: float) -> void:
	var calls: Array = cfg.get("calls", []) as Array
	_until -= delta
	if call < calls.size() and (_until <= 0.0 or foes() == 0 and _coming.is_empty() and call > 0):
		_blow(calls[call] as Dictionary)
		call += 1
		_until = float((calls[call] as Dictionary).get("after", 15.0)) if call < calls.size() else 0.0
	_gap -= delta
	if not _coming.is_empty() and _gap <= 0.0 and war.free_soldier() != null:
		_gap = 0.5
		_arrive(_coming.pop_front())
	for side in bars:
		var n: int = 0
		for s in war.soldiers:
			if s.can_be_hit() and _side_of.get(s, "") == side:
				n += 1
		var b: ActorMeter = bars[side]
		var away: bool = absf(war.david.position.x - float(X[side])) > HERE
		b.calling = n > 0 and away
		if n > 0 and away:
			b.value -= float(cfg.get("drain", 0.05)) * delta
		if call > 0 and side == str(cfg.get("meetSide", "")) and absf(war.david.position.x - float(X[side])) < 220.0:
			war.tell(StringName(str(cfg["meetEvent"])))
		if b.value <= 0.01:
			war.lose_part(&"line-breaks")
			return
	if call >= calls.size() and _coming.is_empty() and foes() == 0:
		tell_all()
		done = true


func _blow(c: Dictionary) -> void:
	war.request_sfx(&"horn")
	war.show_prompt(str(c.get("prompt", "goalLine")))
	if c.has("event"):
		war.tell(StringName(str(c["event"])))
	for i in war.share(int(c.get("men", 5))):
		_coming.append(c)


func _arrive(c: Dictionary) -> void:
	var side: String = str(c.get("side", "left"))
	var from: Vector2 = gate(side, _slot)
	_slot += 1
	var s: ActorSoldier = war.send(&"", StringName(str(c.get("look", "syrian"))), from, _place(side, _slot))
	if s != null:
		_side_of[s] = side


func _place(side: String, i: int) -> Vector2:
	return Vector2(float(X[side]) + (-55.0 if side == "left" else 55.0), 330.0 + 90.0 * float(i % 5))


func post(s: ActorSoldier, index: int) -> Vector2:
	return _place(str(_side_of.get(s, "left")), index)


## The side that needs him most: the arrow stands there while he is away.
func _needy() -> String:
	var best: String = ""
	for side in bars:
		var b: ActorMeter = bars[side]
		if b.calling and (best.is_empty() or b.value < (bars[best] as ActorMeter).value):
			best = side
	return best


func goal() -> Vector2:
	var side: String = _needy()
	return Vector2(X[side], 540.0) if not side.is_empty() else Vector2.INF


func hint(me: Vector2) -> Variant:
	var side: String = _needy()
	for s in war.soldiers:
		if s.can_be_hit() and me.distance_to(s.position) < 420.0:
			return null
	return Vector2(X[side], 540.0) if not side.is_empty() else null
