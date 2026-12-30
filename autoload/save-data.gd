extends Node
## Keeps every player's SaveModel in user://save.json, on this device only. Atomic write; a corrupt
## file is kept as save.json.bad. While a player is playing, a checkpoint is saved whenever a stage
## or a Blessing pick begins. No gameplay decisions. Never writes to res://.

signal saved
## Another player's model is now in `model`.
signal player_changed

const SAVE_PATH: String = "user://save.json"
## File version. Version 1 was a single SaveModel with no players; it becomes the first player.
const FILE_VERSION: int = 2
const PLAYERS_MAX: int = 6

var save_path: String = SAVE_PATH
var players: Array[SaveModel] = []
## Index of the player who played last (-1 with no players).
var active: int = -1
## True once a player was chosen since the game started. Runs started any other way (tests,
## tools/shot.gd) never touch anyone's progress.
var playing: bool = false
## The active player's progress (defaults with no players).
var model: SaveModel = SaveModel.new():
	set(value):
		model = value
		if active >= 0 and active < players.size():
			players[active] = value


func _ready() -> void:
	load_save()
	var rs: Node = get_node_or_null("/root/RunState")
	if rs != null and rs.has_signal("chapter_completed"):
		rs.connect("chapter_completed", _on_chapter_completed)
		rs.connect("stage_changed", _checkpoint.unbind(1))
		rs.connect("blessing_offered", _checkpoint.unbind(1))


func load_save() -> void:
	players.clear()
	active = -1
	playing = false
	model = SaveModel.new()
	if not FileAccess.file_exists(save_path):
		return
	var f: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var text: String = f.get_as_text()
	f.close()
	var json: JSON = JSON.new()
	var parsed: Variant = json.data if json.parse(text) == OK else null
	if _read(parsed):
		if not players.is_empty():
			active = clampi(active, 0, players.size() - 1)
			model = players[active]
	else:
		players.clear()
		active = -1
		DirAccess.rename_absolute(save_path, save_path + ".bad")


func _read(parsed: Variant) -> bool:
	if not parsed is Dictionary:
		return false
	var d: Dictionary = parsed as Dictionary
	if not d.has("players"):
		if not SaveModel.validate(d):
			return false
		var only: SaveModel = SaveModel.from_dict(d)
		only.player_name = _default_name()
		players.append(only)
		return true
	var version: Variant = d.get("version")
	if not (version is float or version is int) or int(version) > FILE_VERSION or not d["players"] is Array:
		return false
	for p in (d["players"] as Array):
		if not SaveModel.validate(p):
			return false
		players.append(SaveModel.from_dict(p as Dictionary))
	var last: Variant = d.get("active", 0)
	active = int(last) if last is float or last is int else 0
	return true


## Writes save.json.tmp then renames it over save.json. Returns false on failure.
func save() -> bool:
	var list: Array = []
	for p in players:
		list.append(p.to_dict())
	var tmp: String = save_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": FILE_VERSION, "active": active, "players": list}))
	f.close()
	var err: Error = DirAccess.rename_absolute(tmp, save_path)
	if err != OK:
		DirAccess.remove_absolute(save_path)
		err = DirAccess.rename_absolute(tmp, save_path)
	if err == OK:
		saved.emit()
	return err == OK


## Adds a player at the start of the story and saves. Returns their index, or -1 when full.
func add_player(player_name: String) -> int:
	if players.size() >= PLAYERS_MAX:
		return -1
	var m: SaveModel = SaveModel.new()
	m.player_name = player_name.strip_edges().left(SaveModel.NAME_MAX)
	if m.player_name.is_empty():
		m.player_name = _default_name()
	players.append(m)
	save()
	return players.size() - 1


func select_player(index: int) -> void:
	if index < 0 or index >= players.size():
		return
	active = index
	model = players[index]
	playing = true
	save()
	player_changed.emit()


func remove_player(index: int) -> void:
	if index < 0 or index >= players.size():
		return
	var current: SaveModel = model
	players.remove_at(index)
	active = -1
	playing = false
	var i: int = maxi(players.find(current), 0)
	model = SaveModel.new() if players.is_empty() else players[i]
	active = -1 if players.is_empty() else i
	save()
	player_changed.emit()


func has_player_named(player_name: String) -> bool:
	for p in players:
		if p.player_name.nocasecmp_to(player_name.strip_edges()) == 0:
			return true
	return false


## The first free "Player N".
func _default_name() -> String:
	var n: int = 1
	while has_player_named(_numbered_name(n)):
		n += 1
	return _numbered_name(n)


func _numbered_name(n: int) -> String:
	return UiText.text("players", "defaultName").replace("{number}", str(n))


func is_unlocked(chapter: int) -> bool:
	return model.is_unlocked(chapter)


## Unlocks chapter completed+1 (Lamb honors balance.json profile flag) and saves.
func unlock_after(completed: int, mode_key: String = "normal") -> void:
	if model.unlock_after(completed, mode_key, BalanceData.lamb_completion_unlocks()):
		if players.is_empty():
			model.player_name = _default_name()
			players.append(model)
			active = 0
		save()


func set_mode(mode_key: String) -> void:
	if SaveModel.MODES.has(mode_key) and model.mode != mode_key:
		model.mode = mode_key
		save()


## Begins the story again from Chapter 1 for the active player.
func start_over() -> void:
	model.start_over()
	save()


func _checkpoint() -> void:
	if not playing:
		return
	model.run = get_node("/root/RunState").call("snapshot") as Dictionary
	save()


func _on_chapter_completed(chapter: int) -> void:
	if not playing:
		return
	var run: RunModel = get_node("/root/RunState").get("model") as RunModel
	model.run = {}
	model.sword_unlocked = run.sword_unlocked
	model.finished = chapter >= SaveModel.CHAPTER_COUNT
	model.unlock_after(chapter, RunModel.mode_key(run.mode), BalanceData.lamb_completion_unlocks())
	save()
