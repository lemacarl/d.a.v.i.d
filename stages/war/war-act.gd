class_name WarAct
extends WarPart
## Something to do at a place, with nobody left to fight (kind `act`): burn the idols, take the golden shields, blow the
## horn. `points` [[x, y], ...], each with a `prop` (or the stage's own `props` of that kind); the gold arrow stands at the nearest one that is left, and OK there
## does it (`sfx`). `crowd` {look, men}: beaten enemies stand at the far side and run when it is done, and David's
## men sweep after them. When all are done the `story` is told.

const REACH: float = 130.0

var _props: Array[ActorProp] = []
var _after: float = -1.0
var _crowd: Array[ActorSoldier] = []


func prepare() -> void:
	build_scene()
	for p in war.standing:
		if p.kind == StringName(str(cfg.get("prop", ""))):
			_props.append(p)
	for q in (cfg.get("points", []) as Array):
		var p: ActorProp = ActorProp.new(StringName(str(cfg.get("prop", ""))), StageWar.spot(q, Vector2(960, 540)), float(cfg.get("propSize", 1.0)))
		war.world.add_child(p)
		war.props.append(p)
		_props.append(p)


	if cfg.has("crowd") and war.enemies_enabled():
		var c: Dictionary = cfg["crowd"] as Dictionary
		for i in war.share(int(c.get("men", 5))):
			var p: Vector2 = Vector2(1640.0 + 70.0 * float(i % 2), lerpf(war._strip.x + 60.0, war._strip.y - 60.0, (float(i) + 0.5) / float(war.share(int(c.get("men", 5))))))
			var s: ActorSoldier = war.send(&"", StringName(str(c.get("look", "philistine"))), p, p)
			if s != null:
				_crowd.append(s)


func engages(_s: ActorSoldier) -> bool:
	return false


func targets(_s: ActorSoldier) -> bool:
	return false


func takes_hit(_s: ActorSoldier, _from: Vector2) -> bool:
	return false


func leads(_s: ActorSoldier) -> bool:
	return false


func ally_at(i: int) -> Vector2:
	return Vector2(1500.0, 260.0 + 170.0 * float(i)) if _after >= 0.0 and not _crowd.is_empty() else Vector2.INF


func prompt() -> String:
	return str(cfg.get("prompt", "goalLine"))


func nearest() -> ActorProp:
	var best: ActorProp = null
	for p in _props:
		if p.state <= 0.0 and (best == null or p.position.distance_to(war.david.position) < best.position.distance_to(war.david.position)):
			best = p
	return best


func goal() -> Vector2:
	var p: ActorProp = nearest()
	return p.position + Vector2(0, -60) if p != null else Vector2.INF


func step(delta: float) -> void:
	for p in _props:
		if p.state > 0.0 and p.state < 1.0:
			p.state = minf(1.0, p.state + delta * 0.6)
	var n: ActorProp = nearest()
	war._badge.visible = n != null and n.position.distance_to(war.david.position) <= REACH
	if n != null:
		war._badge.position = n.position + Vector2(0, 70)
		return
	if figure != null:
		# The help has come: the giant is beaten and falls, far off.
		figure.state = ActorGiant.State.FALL
		figure.t = minf(1.0, figure.t + delta * 0.6)
	if _after < 0.0:
		_after = 1.8 if _crowd.is_empty() else 2.6
		for s in _crowd:
			if s.can_be_hit():
				s.run_away(Vector2(900, 540))
	else:
		_after -= delta
		if _after <= 0.0:
			tell_all()
			done = true


## Nobody walks into the people who wait there.
func bound(p: Vector2) -> Vector2:
	for q in _props:
		if [&"abishai", &"kneeling-king"].has(q.kind) and p.distance_to(q.position) < 80.0:
			p = q.position + (q.position.direction_to(p) if p.distance_to(q.position) > 1.0 else Vector2.LEFT) * 80.0
	return p


func act() -> bool:
	var n: ActorProp = nearest()
	if n == null or n.position.distance_to(war.david.position) > REACH:
		return false
	n.state = 0.01
	war.david.set_facing(war.david.position.direction_to(n.position))
	war.request_sfx(StringName(str(cfg.get("sfx", "pickup"))))
	return true
