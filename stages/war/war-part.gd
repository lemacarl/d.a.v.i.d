class_name WarPart
extends RefCounted
## One part of a long battle (StageWar). The stage owns the actors and the fighting; a part decides who comes when, where
## David has to go, and when it is over (`done`). Subclasses override what they need.

var war: StageWar = null
## The part's own entry in the stage's `parts`.
var cfg: Dictionary = {}
var done: bool = false
## A giant who only stands there (`scene` kind `giant`): in Lamb nobody fights him.
var figure: ActorGiant = null


## The field is laid out and the banner is going up: put props and waiting people in place.
func prepare() -> void:
	pass


## `scene`: [{ "kind", "at", "face" }], people and things (ActorProp) that stand there during this part.
func build_scene(key: String = "scene") -> void:
	for q in (cfg.get(key, []) as Array):
		var where: Vector2 = StageWar.spot(q["at"], Vector2.ZERO)
		if str(q["kind"]) == "giant":
			figure = ActorGiant.new()
			figure.position = where
			war.world.add_child(figure)
			continue
		var p: ActorProp = ActorProp.new(StringName(str(q["kind"])), where, float(q.get("size", 1.0)))
		p.facing = Vector2.RIGHT if str(q.get("face", "left")) == "right" else Vector2.LEFT
		war.world.add_child(p)
		war.props.append(p)


## Before the part starts, while the opening lines are read.
func waiting(_delta: float) -> void:
	pass


## The rest is over: it begins.
func enter() -> void:
	pass


func step(_delta: float) -> void:
	pass


## Just before the men move and strike.
func before_fight(_delta: float) -> void:
	pass


func leave() -> void:
	drop_figure()


func drop_figure() -> void:
	if figure != null:
		figure.queue_free()
		figure = null


## Param key of the ui line that names what to do now.
func prompt() -> String:
	return war.prompt_of(cfg)


## Where the gold arrow stands, or Vector2.INF.
func goal() -> Vector2:
	return Vector2.INF


## OK was pressed: true when the part used it (otherwise David strikes).
func act() -> bool:
	return false


func may_strike() -> bool:
	return true


func holds_david() -> bool:
	return false


## Last word on where David may stand.
func bound(p: Vector2) -> Vector2:
	return p


func pace() -> float:
	return 1.0


## True when the part moves the men who are not fighting (see `post`).
func leads(_s: ActorSoldier) -> bool:
	return true


## Where a man waits for his turn: round David, just out of the fight.
func post(s: ActorSoldier, index: int) -> Vector2:
	if s == war.captain and s.guarded:
		return s.route[0] if not s.route.is_empty() else s.position
	var a: float = s.position.angle_to_point(war.david.position) + PI + 0.35 * sin(float(index) * 2.1)
	return war._keep_in(war.david.position + Vector2.from_angle(a) * (250.0 + 22.0 * float(index % 4)))


func engages(_s: ActorSoldier) -> bool:
	return true


func may_shoot(_s: ActorSoldier) -> bool:
	return true


func on_aim(_s: ActorSoldier) -> void:
	pass


func on_blocked(_s: ActorSoldier, _from: Vector2) -> void:
	pass


## False when a blow does nothing at all to him now.
func takes_hit(_s: ActorSoldier, _from: Vector2) -> bool:
	return true


## False for a man the spear does not even aim at.
func targets(_s: ActorSoldier) -> bool:
	return true


## False for men who only look on: they do not guard the captain.
func counts(_s: ActorSoldier) -> bool:
	return true


func on_hit(_s: ActorSoldier) -> void:
	pass


func may_rally() -> bool:
	return true


## The captain calls `n` men back.
func rally(_n: int) -> void:
	pass


## Men who hold their ground and neither come nearer nor step back (archers on a cliff).
func stands(_s: ActorSoldier) -> bool:
	return false


## Where ally `i` belongs, or Vector2.INF: behind David.
func ally_at(_i: int) -> Vector2:
	return Vector2.INF


## A chariot is about to come down its lane (WarChariots).
func on_warn() -> void:
	pass


## A chariot has just crashed (WarChariots).
func on_crash() -> void:
	pass


func crew_gone() -> bool:
	return war.foes_left() == 0


## A chariot drove one of its own men off.
func on_scattered(_s: ActorSoldier) -> void:
	pass


## Which way a strike pushes David.
func knock(dir: Vector2) -> Vector2:
	return dir


func story() -> Array:
	return cfg.get("story", []) as Array


func tell_all() -> void:
	for e in story():
		war.tell(StringName(str(e)))


func at(key: String, fallback: Vector2 = Vector2.INF) -> Vector2:
	return StageWar.spot(cfg.get(key), fallback)
