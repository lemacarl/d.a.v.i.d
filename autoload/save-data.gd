extends Node
## Keeps every player's SaveModel in user://save.json, on this device only. The last good file is
## kept as save.json.bak, a corrupt one as save.json.bad. While a player is playing, a checkpoint is saved whenever a stage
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
		rs.connect("part_changed", _checkpoint.unbind(1))
		rs.connect("blessing_offered", _checkpoint.unbind(1))


func load_save() -> void:
	players.clear()
	active = -1
	playing = false
	model = SaveModel.new()
	# The last good file stands in for a missing or unreadable one.
	if not _load_file(save_path) and not _load_file(save_path + ".bak"):
		return
	if not players.is_empty():
		active = clampi(active, 0, players.size() - 1)
		model = players[active]


## False when the file is missing or unreadable (an unreadable one is kept as .bad).
func _load_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if _read(json.data if json.parse(text) == OK else null):
		return true
	players.clear()
	active = -1
	DirAccess.rename_absolute(path, save_path + ".bad")
	return false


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
		if p is Dictionary:
			players.append(SaveModel.from_dict(_valid_fields(p as Dictionary)))
	var last: Variant = d.get("active", 0)
	active = int(last) if last is float or last is int else 0
	return true


## One damaged field must not cost a player the rest of their progress, or cost the others theirs.
func _valid_fields(p: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key in p:
		if SaveModel.validate({key: p[key]}):
			out[key] = p[key]
	return out


## Writes save.json.tmp, checks it, keeps the old file as save.json.bak and puts the new one in
## place. Returns false on failure (such as full storage) and then leaves the old file alone.
func save() -> bool:
	var list: Array = []
	for p in players:
		list.append(p.to_dict())
	var tmp: String = save_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var text: String = JSON.stringify({"version": FILE_VERSION, "active": active, "players": list})
	f.store_string(text)
	f.close()
	return _replace_with(tmp, text)


## Moves the finished tmp file into place, if it holds exactly `text`.
func _replace_with(tmp: String, text: String) -> bool:
	# A short write reports no error, so read it back.
	if FileAccess.get_file_as_bytes(tmp) != text.to_utf8_buffer():
		DirAccess.remove_absolute(tmp)
		return false
	var bak: String = save_path + ".bak"
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(save_path, bak)
	if DirAccess.rename_absolute(tmp, save_path) != OK:
		return false
	saved.emit()
	return true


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
