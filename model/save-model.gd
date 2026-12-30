class_name SaveModel
extends RefCounted
## One player's saved progress (SaveData keeps one per player in user://save.json).
## `run` is the checkpoint of the chapter in progress (RunState.snapshot), empty between chapters.

const VERSION: int = 1
const CHAPTER_COUNT: int = 5
## Older saves: the story had four chapters, and Mephibosheth and the ending were in the last one.
const CHAPTERS_BEFORE_BATTLES: int = 4
const MOVED_TO_BATTLES: Array[String] = ["4-7-lo-debar", "4-8-ending"]
const MODES: Array[String] = ["normal", "shepherd", "lamb", "hard"]
const SUBTITLE_SCALE_MAX: float = 3.0
const NAME_MAX: int = 10

var version: int = VERSION
var player_name: String = ""
var chapters_unlocked: int = 1
var mode: String = "normal"
var settings: Dictionary = default_settings()
var run: Dictionary = {}
## Goliath's Sword, kept between Chapter 3 and Chapter 4.
var sword_unlocked: bool = false
## True once the last chapter is complete; start_over() begins the story again.
var finished: bool = false


static func default_settings() -> Dictionary:
	return {"music_volume": 1.0, "narration_volume": 1.0, "subtitle_scale": 1.0}


func is_unlocked(chapter: int) -> bool:
	return chapter >= 1 and chapter <= chapters_unlocked


## The one chapter that can be played now: the story goes in order, with no way back or ahead.
func current_chapter() -> int:
	return chapters_unlocked


func start_over() -> void:
	chapters_unlocked = 1
	run = {}
	sword_unlocked = false
	finished = false


## Chapter n+1 unlocks when chapter n completes (never lowers, capped at CHAPTER_COUNT).
## Lamb completions unlock only if lamb_unlocks is true. Returns true if something unlocked.
func unlock_after(completed: int, mode_key: String = "normal", lamb_unlocks: bool = true) -> bool:
	if mode_key == "lamb" and not lamb_unlocks:
		return false
	var target: int = mini(completed + 1, CHAPTER_COUNT)
	if target > chapters_unlocked:
		chapters_unlocked = target
		return true
	return false


func to_dict() -> Dictionary:
	return {
		"version": version,
		"name": player_name,
		"chapters_unlocked": chapters_unlocked,
		"mode": mode,
		"settings": settings.duplicate(),
		"run": run.duplicate(true),
		"sword_unlocked": sword_unlocked,
		"finished": finished,
	}


## True if d has the right shape. Missing fields are fine (defaults); wrong types are not.
static func validate(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	var dd: Dictionary = d as Dictionary
	if dd.has("version"):
		if not _is_num(dd["version"]) or int(dd["version"]) > VERSION or int(dd["version"]) < 1:
			return false
	if dd.has("chapters_unlocked"):
		if not _is_num(dd["chapters_unlocked"]):
			return false
	if dd.has("mode"):
		if not dd["mode"] is String or not MODES.has(dd["mode"]):
			return false
	if dd.has("settings"):
		if not dd["settings"] is Dictionary:
			return false
		for k in (dd["settings"] as Dictionary):
			if not _is_num((dd["settings"] as Dictionary)[k]):
				return false
	if dd.has("name") and not dd["name"] is String:
		return false
	if dd.has("run") and not dd["run"] is Dictionary:
		return false
	for k in ["sword_unlocked", "finished"]:
		if dd.has(k) and not dd[k] is bool:
			return false
	return true


## Builds a sanitized model (clamped values, defaults for anything missing).
static func from_dict(d: Dictionary) -> SaveModel:
	var m: SaveModel = SaveModel.new()
	m.chapters_unlocked = clampi(int(d.get("chapters_unlocked", 1)), 1, CHAPTER_COUNT)
	var md: String = str(d.get("mode", "normal"))
	m.mode = md if MODES.has(md) else "normal"
	var s: Dictionary = BalanceData.as_dict(d.get("settings", {}))
	m.settings["music_volume"] = clampf(float(s.get("music_volume", 1.0)), 0.0, 1.0)
	m.settings["narration_volume"] = clampf(float(s.get("narration_volume", 1.0)), 0.0, 1.0)
	m.settings["subtitle_scale"] = clampf(float(s.get("subtitle_scale", 1.0)), 1.0, SUBTITLE_SCALE_MAX)
	m.player_name = str(d.get("name", "")).left(NAME_MAX)
	m.sword_unlocked = bool(d.get("sword_unlocked", false))
	# Who had finished when the story had four chapters stays finished.
	m.finished = bool(d.get("finished", false)) and m.chapters_unlocked >= CHAPTERS_BEFORE_BATTLES
	if m.finished:
		m.chapters_unlocked = CHAPTER_COUNT
	# A checkpoint only counts for the chapter the player is in.
	var r: Dictionary = BalanceData.as_dict(d.get("run", {}))
	if int(r.get("chapter", 0)) == CHAPTERS_BEFORE_BATTLES and MOVED_TO_BATTLES.has(str(r.get("stage_id", ""))):
		# He was past God's promise, which now ends Chapter 4: the King's Battles come next.
		m.chapters_unlocked = CHAPTER_COUNT
		r = {}
	if not m.finished and int(r.get("chapter", 0)) == m.chapters_unlocked:
		m.run = r.duplicate(true)
	return m


static func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
