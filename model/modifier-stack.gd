class_name ModifierStack
extends RefCounted
## Applies base value -> mode modifier -> Blessing modifiers in pick order.
## Only TUNABLE_KEYS are tunable. Story outcomes are never routed through the stack.

const TUNABLE_KEYS: Array[StringName] = [
	&"walk-speed", &"stone-speed", &"enemy-speed", &"sheep-wander", &"follow-distance",
	&"heart-regen", &"stun-time", &"notice-time", &"enemy-spawn-enabled", &"rest-time",
	&"timer-enabled", &"stones-refill", &"food-start",
]
## Read-only story set. A modifier cannot be asked about these.
const STORY_KEYS: Array[StringName] = [
	&"boss-defeat", &"goliath-falls", &"saul-spared", &"chapter-complete", &"line-played",
]
## Non-story events a modifier may veto.
const EVENTS: Array[StringName] = [&"stage-fail", &"timeout-fail", &"david-fall", &"enemy-spawn"]

## How far a chapter's worth of the same Blessing may push a tuned value, as a share of the mode's own value.
const LIMITS: Dictionary = {
	&"walk-speed": Vector2(0.0, 1.73),
	&"follow-distance": Vector2(0.49, 1.0),
	&"notice-time": Vector2(0.0, 2.25),
}
## The most a summed Blessing number may reach.
const FEATURE_CAPS: Dictionary = {&"enemyTelegraphSec": 2.0, &"gatherRadiusMult": 2.5}

var mode_modifier: Modifier = null
var blessing_modifiers: Array[Modifier] = []
## Keys that were asked of the stack but are not tunable (a test failure if non-empty).
var rejected_keys: Array[StringName] = []


func _init(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> void:
	set_mode(mode)


static func is_tunable(key: StringName) -> bool:
	return TUNABLE_KEYS.has(key)


static func is_story(key: StringName) -> bool:
	return STORY_KEYS.has(key)


func set_mode(mode: RunModel.Mode) -> void:
	match mode:
		RunModel.Mode.SHEPHERD:
			mode_modifier = ModeShepherd.new()
		RunModel.Mode.LAMB:
			mode_modifier = ModeLamb.new()
		RunModel.Mode.HARD:
			mode_modifier = ModeHard.new()
		_:
			mode_modifier = ModeNormal.new()


func clear_blessings() -> void:
	blessing_modifiers.clear()


## Adds a Blessing from its card dictionary. Cards with unregistered keys are refused.
func add_blessing(card: Dictionary) -> bool:
	var m: BlessingModifier = BlessingModifier.new(card)
	if not m.invalid_keys.is_empty():
		for k in m.invalid_keys:
			_reject(k)
		return false
	blessing_modifiers.append(m)
	return true


## Replaces all Blessings with the given ids, in pick order.
func set_blessings(ids: Array[StringName]) -> void:
	blessing_modifiers.clear()
	for bid in ids:
		var card: Dictionary = BalanceData.blessing_card(bid)
		if not card.is_empty():
			add_blessing(card)


## Replaces all Blessings with prebuilt modifiers (pick order).
func set_blessing_modifiers(mods: Array[Modifier]) -> void:
	blessing_modifiers = mods.duplicate()


func apply(key: StringName, base: float, ctx: Variant = null) -> float:
	if not TUNABLE_KEYS.has(key):
		_reject(key)
		return base
	var v: float = mode_modifier.apply(key, base, ctx)
	var own: float = v
	for m in blessing_modifiers:
		v = m.apply(key, v, ctx)
	if LIMITS.has(key) and own > 0.0:
		var lim: Vector2 = LIMITS[key]
		v = clampf(v, own * lim.x, own * lim.y)
	return v


func apply_bool(key: StringName, base: bool, ctx: Variant = null) -> bool:
	return apply(key, 1.0 if base else 0.0, ctx) > 0.5


## True unless the mode or a Blessing vetoes a non-story event. Story events are always allowed.
func allows(event: StringName, ctx: Variant = null) -> bool:
	if STORY_KEYS.has(event):
		return true
	if not mode_modifier.allows(event, ctx):
		return false
	for m in blessing_modifiers:
		if not m.allows(event, ctx):
			return false
	return true


## Non-numeric Blessing data (data-schema registry key, e.g. &"companionCount"). Picks add up: numbers are summed
## (`Mult` keys multiplied, `Px` keys take the largest), lists joined, and a flag is on when any pick sets it.
func feature(key: StringName, default: Variant = null) -> Variant:
	var out: Variant = null
	for m in blessing_modifiers:
		var v: Variant = m.feature(key, null)
		if v == null:
			continue
		out = v if out == null else _join(key, out, v)
	if out == null:
		return default
	return minf(float(out), float(FEATURE_CAPS[key])) if FEATURE_CAPS.has(key) else out


static func _join(key: StringName, a: Variant, b: Variant) -> Variant:
	if a is bool:
		return bool(a) or bool(b)
	if a is Array:
		var all: Array = (a as Array).duplicate()
		for x in (b as Array):
			if not all.has(x):
				all.append(x)
		return all
	if String(key).ends_with("Mult"):
		return float(a) * float(b)
	if String(key).ends_with("Px"):
		return maxf(float(a), float(b))
	return a + b


func _reject(key: StringName) -> void:
	if not rejected_keys.has(key):
		rejected_keys.append(key)
