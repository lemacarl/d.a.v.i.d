class_name WarRun
extends WarFight
## Through the arrows to `goalAt` (kind `run`): 5.2 the ambush, 5.5 the river. Archers stand at `perch` [[x, y], ...] and
## shoot together, rest, and shoot again. With `perched` nobody can reach them (they stand on a cliff) and David only has
## to get through; without it they must be driven off too. `groups` are men in the way.
## `water` [left, right]: a river; it pushes David down the screen with `push` px a second, and at the
## lower edge it washes him back to the near bank.

var archers: Array[ActorSoldier] = []
var _perched: bool = false
var _water: Vector2 = Vector2.ZERO
var _push: float = 0.0
var washed: int = 0


func prepare() -> void:
	super()
	_perched = bool(cfg.get("perched", false))
	_water = StageWar.spot(cfg.get("water"), Vector2.ZERO)
	_push = float(cfg.get("push", 0.0))
	var perch: Array = cfg.get("perch", []) as Array
	for i in war.share(perch.size()):
		var p: Vector2 = StageWar.spot(perch[i], Vector2(1600, 540))
		var s: ActorSoldier = war.send(&"archer", StringName(str(cfg.get("look", "syrian"))), p, p)
		if s != null:
			s.timer = 1.0
			archers.append(s)


func stands(s: ActorSoldier) -> bool:
	return archers.has(s)


func engages(s: ActorSoldier) -> bool:
	return not (_perched and archers.has(s))


func takes_hit(s: ActorSoldier, _from: Vector2) -> bool:
	return engages(s)


func leads(s: ActorSoldier) -> bool:
	return not archers.has(s)


func foes() -> int:
	var n: int = war.foes_left()
	if _perched:
		for s in archers:
			n -= 1 if s.can_be_hit() else 0
	return n


func in_water(p: Vector2) -> bool:
	return _water.y > _water.x and p.x > _water.x and p.x < _water.y


func pace() -> float:
	return (0.72 if in_water(war.david.position) else 1.0) * super()


func step(delta: float) -> void:
	if in_water(war.david.position):
		war.david.position.y += _push * delta
		if war.david.position.y >= war._strip.y - 4.0:
			washed += 1
			war.request_sfx(&"splash")
			war.david.position = Vector2(_water.x - 70.0, war._strip.y - 160.0)
		war.david.position = war._keep_in(war.david.position)
	super(delta)


func goal() -> Vector2:
	return at("goalAt")


## Once David is through, the cliff has nobody left to shoot at.
func leave() -> void:
	super()
	archers.clear()
