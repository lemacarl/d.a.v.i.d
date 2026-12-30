class_name WarSneak
extends WarPart
## Behind the camp (kind `sneak`, 4.6). `lookouts` [[[x, y], [x, y]], ...] walk to and fro with a circle of sight (`sightPx`);
## David leads his men from bush to bush (`bushes` [[x, y], ...]) to `goalAt`. Inside a bush nobody sees him. A
## lookout who sees him for `noticeSec` sends him back to the last bush he hid in. Nobody fights.

const HIDE_PX: float = 85.0

var lookouts: Array[ActorSoldier] = []
var bushes: Array[Vector2] = []
var seen: int = 0
var _last: Vector2 = Vector2.ZERO


func prepare() -> void:
	war.allies_wait = true
	_last = war.david.position
	for b in (cfg.get("bushes", []) as Array):
		var p: Vector2 = StageWar.spot(b, Vector2.ZERO)
		bushes.append(p)
		war._rocks.append(StageUtil.make_rect(war.world, Rect2(p - Vector2(80, 40), Vector2(160, 80)), Color(0.2, 0.36, 0.2), &"brush"))
	var ways: Array = cfg.get("lookouts", []) as Array
	for i in war.share(ways.size()):
		var way: Array = ways[i] as Array
		var s: ActorSoldier = war.send(&"", StringName(str(cfg.get("look", "philistine"))), StageWar.spot(way[0], Vector2.ZERO), StageWar.spot(way[1], Vector2.ZERO))
		if s == null:
			continue
		s.start_route(PackedVector2Array([StageWar.spot(way[0], Vector2.ZERO), StageWar.spot(way[1], Vector2.ZERO)]), 0.2 + 0.25 * float(i % 3))
		s.speed = war.get_modifier(&"enemy-speed", float(cfg.get("speed", 95.0))) * (1.0 + 0.13 * float(i % 3))
		s.sight_px = float(cfg.get("sightPx", 185.0))
		lookouts.append(s)


func leave() -> void:
	war.allies_wait = false
	war.david.bent = false
	for s in lookouts:
		s.sight_px = 0.0
		s.speed = war.get_modifier(&"enemy-speed", war.def.param_float("soldierSpeed", 110.0))


func hidden() -> bool:
	for b in bushes:
		if war.david.position.distance_to(b) <= HIDE_PX * minf(1.7, float(war.get_feature(&"gatherRadiusMult", 1.0))):
			_last = b
			return true
	return false


func step(delta: float) -> void:
	var me: Vector2 = war.david.position
	var safe: bool = hidden()
	war.david.bent = safe
	for s in lookouts:
		# A little eye-level fairness: his sight fills his "!" before he calls out.
		var sees: bool = not safe and s.position.distance_to(me) <= s.sight_px
		# The fight step lets every notice fade; what it takes away here is given back.
		s.notice = clampf(s.notice + (delta * 0.7 + delta / (float(cfg.get("noticeSec", 0.7)) * float(war.get_feature(&"patrolNoticeTimeMult", 1.0))) if sees else -delta), 0.0, 1.0)
		if s.notice >= 1.0:
			_caught()
			break
	if me.distance_to(at("goalAt")) <= StageBattle.REACH_PX:
		tell_all()
		done = true


func _caught() -> void:
	seen += 1
	war.show_tip("seenLine")
	war.request_sfx(&"thud")
	war.david.position = _last
	war.david.set_flash(true)
	war._hit_cd = 0.8
	for s in lookouts:
		s.notice = 0.0


## His men wait at the last bush and follow when he has reached the next.
func ally_at(i: int) -> Vector2:
	return _last + Vector2(-70.0 - 55.0 * float(i), 34.0 if i % 2 == 0 else -22.0)


func engages(_s: ActorSoldier) -> bool:
	return false


func leads(_s: ActorSoldier) -> bool:
	return false


func may_strike() -> bool:
	return false


func targets(_s: ActorSoldier) -> bool:
	return false


func takes_hit(_s: ActorSoldier, _from: Vector2) -> bool:
	return false


func goal() -> Vector2:
	return at("goalAt")


## For the test player: from bush to bush, when nobody looks at the way.
func hint(me: Vector2) -> Variant:
	var to: Vector2 = at("goalAt")
	for b in bushes:
		if b.x > me.x + 30.0 and b.x < to.x:
			to = b
			break
	for s in lookouts:
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(s.position, me, to)
		if hidden() and s.position.distance_to(near) < s.sight_px + 30.0:
			return me
	return to
