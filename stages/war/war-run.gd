class_name WarRun
extends WarFight
## Through the arrows to `goalAt` (kind `run`): 5.2 the ambush, 5.5 the river. Archers stand at `perch` [[x, y], ...] and
## shoot together, rest, and shoot again. With `perched` nobody can reach them (they stand on a cliff) and David only has
## to get through; without it they must be driven off too. `groups` are men in the way.
## `water` [left, right]: a river; it pushes David down the screen with `push` px a second and slows him to `wade` of his pace, and at the
## lower edge it washes him back to the near bank.

## How high the ledge of the cliff is, in men.
const LEDGE: float = 1.0
## So deep men wade in the river, in men.
const DEEP: float = -0.24

var archers: Array[ActorSoldier] = []
var _perched: bool = false
var _water: Vector2 = Vector2.ZERO
var _push: float = 0.0
var washed: int = 0
var _over: bool = false


func prepare() -> void:
	super()
	_perched = bool(cfg.get("perched", false))
	_water = StageWar.spot(cfg.get("water"), Vector2.ZERO)
	_push = float(cfg.get("push", 0.0))
	var perch: Array = cfg.get("perch", []) as Array
	for i in war.share(perch.size()):
		var p: Vector2 = StageWar.spot(perch[i], Vector2(1600, 540))
		var s: ActorSoldier = war.send(&"archer", _look, p, p)
		if s != null:
			s.timer = 1.0
			s.lift = LEDGE if _perched else 0.0
			archers.append(s)


func stands(s: ActorSoldier) -> bool:
	return archers.has(s)


func engages(s: ActorSoldier) -> bool:
	return not (_perched and archers.has(s))


func targets(s: ActorSoldier) -> bool:
	return engages(s)


## From the cliff only the two nearest shoot, so a rock can hide him from both.
func may_shoot(s: ActorSoldier) -> bool:
	if not _perched or not archers.has(s):
		return true
	var nearer: int = 0
	for a in archers:
		nearer += 1 if a != s and a.position.distance_to(war.david.position) < s.position.distance_to(war.david.position) else 0
	return nearer < 2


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


## The current he has to lean against here (0 on the banks).
func current(p: Vector2) -> float:
	return _push if in_water(p) else 0.0


func in_water(p: Vector2) -> bool:
	return _water.y > _water.x and p.x > _water.x and p.x < _water.y


func pace() -> float:
	return (float(cfg.get("wade", 0.72)) if in_water(war.david.position) else 1.0) * super()


func step(delta: float) -> void:
	if not war._quiet and _water.y > _water.x:
		# Nobody wades in before the king has spoken.
		war.david.position.x = minf(war.david.position.x, _water.x - 40.0)
	war.david.lift = DEEP if in_water(war.david.position) else 0.0
	for a in war.allies:
		a.lift = DEEP if in_water(a.position) else 0.0
	if _water.y > _water.x and not _over and war.david.position.x > _water.y:
		_over = true
		if foes() > 0:
			_group_prompt = "blockLine"
			war.show_prompt(_group_prompt)
	if in_water(war.david.position):
		war.david.position.y += _push * delta
		if war.david.position.y >= war._strip.y - 4.0:
			washed += 1
			war.request_sfx(&"splash")
			war.david.position = Vector2(_water.x - 70.0, war._strip.y - 160.0)
		war.david.position = war._keep_in(war.david.position)
	super(delta)


func goal() -> Vector2:
	# Men in the way have to go first.
	return Vector2.INF if (_perched or _over) and not walking and foes() > 0 else at("goalAt")


## Once David is through, the cliff has nobody left to shoot at.
func leave() -> void:
	super()
	for s in archers:
		s.lift = 0.0
	for a in war.allies:
		a.lift = 0.0
	war.david.lift = 0.0
	archers.clear()
