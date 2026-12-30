class_name WarAct
extends WarPart
## Something to do at a place, with nobody left to fight (kind `act`): burn the idols, take the golden shields, blow the
## horn. `points` [[x, y], ...], each with a `prop` (or the stage's own `props` of that kind); the gold arrow stands at the nearest one that is left, and OK there
## does it (`sfx`). When all are done the `story` is told.

const REACH: float = 130.0

var _props: Array[ActorProp] = []
var _after: float = -1.0


func prepare() -> void:
	for p in war.standing:
		if p.kind == StringName(str(cfg.get("prop", ""))):
			_props.append(p)
	for q in (cfg.get("points", []) as Array):
		var p: ActorProp = ActorProp.new(StringName(str(cfg.get("prop", ""))), StageWar.spot(q, Vector2(960, 540)), float(cfg.get("propSize", 1.0)))
		war.world.add_child(p)
		war.props.append(p)
		_props.append(p)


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
	elif _after < 0.0:
		_after = 1.8
	else:
		_after -= delta
		if _after <= 0.0:
			tell_all()
			done = true


func act() -> bool:
	var n: ActorProp = nearest()
	if n == null or n.position.distance_to(war.david.position) > REACH:
		return false
	n.state = 0.01
	war.david.set_facing(war.david.position.direction_to(n.position))
	war.request_sfx(StringName(str(cfg.get("sfx", "pickup"))))
	return true
