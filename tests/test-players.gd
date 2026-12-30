extends RefCounted
## Players: saved per player on this device, resume from the last stage, and the story in order only.

const TMP: String = "user://test-players-save.json"

var _old_path: String


func run(t: TestRunner) -> void:
	_old_path = SaveData.save_path
	SaveData.save_path = TMP
	_clean()
	SaveData.load_save()
	_migration(t)
	_file_safety(t)
	_players(t)
	_resume_every_stage(t)
	_resume_blessing_pick(t)
	_carried_over(t)
	_sequential(t)
	_screens(t)
	_name_entry(t)
	RunState.end_run()
	_clean()
	SaveData.save_path = _old_path
	SaveData.load_save()


func _clean() -> void:
	for suffix in ["", ".bad", ".tmp", ".bak"]:
		if FileAccess.file_exists(TMP + suffix):
			DirAccess.remove_absolute(TMP + suffix)


func _fresh(names: Array) -> void:
	_clean()
	SaveData.load_save()
	for n in names:
		SaveData.add_player(str(n))


func _write(text: String) -> void:
	_write_to(TMP, text)


func _write_to(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _migration(t: TestRunner) -> void:
	_write('{"version":1,"chapters_unlocked":3,"mode":"shepherd","settings":{"music_volume":0.5}}')
	SaveData.load_save()
	t.eq(SaveData.players.size(), 1, "an old save becomes one player")
	t.eq(SaveData.model.player_name, "Player 1", "...with a default name")
	t.eq(SaveData.model.current_chapter(), 3, "...who keeps their chapter")
	t.eq(SaveData.model.mode, "shepherd", "...and mode")
	for bad in ['{"players":[]}', '{"version":9,"players":[]}', '[]']:
		_clean()
		_write(bad)
		SaveData.load_save()
		t.eq(SaveData.players.size(), 0, "bad file gives no players: %s" % bad)
		t.truthy(FileAccess.file_exists(TMP + ".bad"), "...and is kept as .bad")


## A cut-off write, a kill between the two renames and a damaged field cost nobody their progress.
func _file_safety(t: TestRunner) -> void:
	_fresh(["Ann", "Ben"])
	SaveData.select_player(1)
	SaveData.unlock_after(1)
	_write_to(TMP + ".tmp", '{"version":2,"pla')
	t.falsy(SaveData._replace_with(TMP + ".tmp", '{"version":2,"players":[]}'), "a cut-off write is refused")
	t.falsy(FileAccess.file_exists(TMP + ".tmp"), "...and thrown away")
	SaveData.load_save()
	t.eq(SaveData.model.current_chapter(), 2, "...and the good file is untouched")
	SaveData.save()
	_write("{ not json")
	SaveData.load_save()
	t.eq(SaveData.players.size(), 2, "a corrupt file falls back to the last good one")
	t.eq(SaveData.model.current_chapter(), 2, "...with the progress")
	t.truthy(FileAccess.file_exists(TMP + ".bad"), "...and is kept as .bad")
	t.truthy(SaveData.save() and SaveData.save(), "saving works again")
	DirAccess.remove_absolute(TMP)
	SaveData.load_save()
	t.eq(SaveData.players.size(), 2, "a missing file falls back too")
	_clean()
	_write('{"version":2,"active":0,"players":[{"name":"Ann","chapters_unlocked":3,"mode":"future","run":"x"},{"name":"Ben","chapters_unlocked":2}]}')
	SaveData.load_save()
	t.eq(SaveData.players.size(), 2, "a damaged field does not drop players")
	t.eq(SaveData.model.current_chapter(), 3, "...nor the rest of that player's progress")
	t.eq(SaveData.model.mode, "normal", "...only the field itself")


func _players(t: TestRunner) -> void:
	_fresh(["Ann", "Ben", ""])
	t.eq(SaveData.players[2].player_name, "Player 1", "an empty name gets a default")
	t.truthy(SaveData.has_player_named(" ann "), "names are compared without case")
	SaveData.select_player(0)
	SaveData.set_mode("lamb")
	Settings.set_subtitle_scale(2.0)
	RunState.start_chapter(1, RunModel.Mode.LAMB)
	RunState.chapter_completed.emit(1)
	SaveData.select_player(1)
	t.eq(Settings.subtitle_scale, 1.0, "settings follow the player")
	t.eq(SaveData.model.current_chapter(), 1, "Ben has his own progress")
	t.eq(SaveData.model.mode, "normal", "...and his own mode")
	SaveData.load_save()
	t.eq(SaveData.active, 1, "the last player is remembered")
	t.eq(SaveData.players[0].current_chapter(), 2, "Ann's progress survives a restart")
	t.falsy(SaveData.playing, "nobody is playing until a player is chosen")
	RunState.start_chapter(1)
	t.eq(SaveData.model.run, {}, "a run without a chosen player saves nothing")
	SaveData.remove_player(0)
	t.eq(SaveData.players.size(), 2, "a player can be removed")
	t.eq(SaveData.model.player_name, "Ben", "...and the active player stays the same one")
	while SaveData.players.size() < SaveData.PLAYERS_MAX:
		SaveData.add_player("")
	t.eq(SaveData.add_player("Zed"), -1, "no more players than the limit")


## Quit at the start of every stage of every chapter, reload the file, resume: same stage, same state.
func _resume_every_stage(t: TestRunner) -> void:
	for n in range(1, 6):
		_fresh(["Ann"])
		SaveData.select_player(0)
		SaveData.model.chapters_unlocked = n
		RunState.start_chapter(n)
		var guard: int = 0
		while guard < 40:
			guard += 1
			RunState.model.stats["sheep_saved"] = guard
			RunState.model.followers = guard * 3
			RunState.model.next_stage_food = guard
			RunState.model.hearts = 1
			var done: Array = []
			var on_done: Callable = func(c: int) -> void: done.append(c)
			RunState.chapter_completed.connect(on_done)
			RunState.advance()
			if RunState.awaiting_blessing:
				RunState.add_blessing(StringName(RunState._offer[0]))
			RunState.chapter_completed.disconnect(on_done)
			if not done.is_empty():
				break
			var before: Dictionary = RunState.snapshot()
			var active_blessings: int = RunState.mods.blessing_modifiers.size()
			RunState.end_run()
			SaveData.load_save()
			SaveData.select_player(0)
			t.truthy(RunState.resume_run(SaveData.model.run, RunModel.Mode.NORMAL), "chapter %d resumes" % n)
			t.eq(JSON.stringify(RunState.snapshot()), JSON.stringify(before), "ch%d %s: the same state after resuming" % [n, before["stage_id"]])
			t.eq(RunState.mods.blessing_modifiers.size(), active_blessings, "...with the Blessings in effect")
		t.eq(RunState.model.cleared_stages.size(), RunState.stage_defs.size(), "chapter %d played through every stage" % n)
		t.eq(SaveData.model.run, {}, "chapter %d complete: no checkpoint left" % n)
		t.eq(SaveData.model.sword_unlocked, n >= 3, "the Sword is saved after chapter %d only from Nob on" % n)
	t.truthy(SaveData.model.finished, "finishing chapter 5 finishes the story")
	t.falsy(RunState.resume_run({"chapter": 2, "stage_id": "gone"}, RunModel.Mode.NORMAL), "an unknown stage cannot be resumed")


func _resume_blessing_pick(t: TestRunner) -> void:
	_fresh(["Ann"])
	SaveData.select_player(0)
	RunState.start_chapter(1)
	while not RunState.awaiting_blessing:
		RunState.advance()
	var stage: StringName = RunState.current_stage.id
	var offer: Array = RunState._offer.duplicate()
	RunState.end_run()
	SaveData.load_save()
	SaveData.select_player(0)
	var main: Node = _main(t)
	main.call("_on_chapter_chosen", 1)
	t.eq(main.get("_screen"), 4, "quitting on a Blessing pick resumes on the pick")
	t.eq(RunState._offer, offer, "...with the same cards")
	RunState.add_blessing(StringName(str(offer[0])))
	t.eq(main.get("_screen"), 3, "...and the pick leads on to a stage")
	t.truthy(RunState.current_stage.id != stage, "...the next one")
	t.truthy(RunState.mods.blessing_modifiers.size() > 0, "...with the Blessing in effect")
	# A changed mode applies to the resumed run.
	SaveData.set_mode("hard")
	main.call("_on_chapter_chosen", 1)
	t.eq(RunState.model.mode, RunModel.Mode.HARD, "resuming uses the mode chosen on the journey screen")
	t.truthy(RunState.model.blessings.has(StringName(str(offer[0]))), "...and keeps the Blessings")
	main.free()


## What a stage was entered with survives a resume: hearts, carried stones, the Sword.
func _carried_over(t: TestRunner) -> void:
	_fresh(["Ann"])
	SaveData.select_player(0)
	SaveData.model.chapters_unlocked = 2
	RunState.start_chapter(2)
	while RunState.current_stage.id != &"2-6-goliath":
		RunState.model.hearts = 1
		if RunState.current_stage.next_id == &"2-6-goliath" or RunState.stage_defs[RunState.model.stage_index + 1].id == &"2-6-goliath":
			RunState.set_stones(5)
		RunState.advance()
		if RunState.awaiting_blessing:
			RunState.skip_blessing()
	t.eq(RunState.model.hearts, 1, "2.6 is entered with one heart")
	RunState.end_run()
	SaveData.load_save()
	SaveData.select_player(0)
	var main: Node = _main(t)
	main.call("_on_chapter_chosen", 2)
	t.eq(RunState.model.hearts, 1, "resuming does not refill hearts")
	t.eq(RunState.model.stones, 5, "the five stones are still carried")
	RunState.restart_stage()
	t.eq(RunState.model.stones, 5, "...and after a pause-menu restart too")
	RunState.start_chapter(1, RunModel.Mode.HARD)
	var full: Dictionary = RunState.snapshot()
	RunState.resume_run(full, RunModel.Mode.NORMAL)
	t.eq(RunState.model.hearts, RunState.model.hearts_max, "full hearts stay full in a mode with more")
	SaveData.model.chapters_unlocked = 3
	RunState.start_chapter(3)
	RunState.unlock_sword()
	RunState.chapter_completed.emit(3)
	RunState.end_run()
	SaveData.load_save()
	SaveData.select_player(0)
	main.call("_on_chapter_chosen", 4)
	t.truthy(RunState.model.sword_unlocked, "the Sword goes into chapter 4 after quitting in between")
	main.free()


func _sequential(t: TestRunner) -> void:
	_fresh(["Ann"])
	SaveData.select_player(0)
	for n in range(1, 5):
		SaveData.model.chapters_unlocked = n
		var cs: Control = _journey(t)
		for i in 4:
			t.eq(((cs.get("_cards") as Array)[i] as Button).disabled, i + 1 != n, "at chapter %d, card %d" % [n, i + 1])
		cs.free()
	SaveData.model.finished = true
	var end: Control = _journey(t)
	for c in (end.get("_cards") as Array):
		t.truthy((c as Button).disabled, "no chapter can be replayed after the end")
	end.free()
	var main: Node = _main(t)
	main.call("_show_chapter_select")
	var again: Button = main.get_viewport().gui_get_focus_owner() as Button
	t.eq(again.text, UiText.text("journey", "startOver"), "after the end, Start again has focus")
	again.pressed.emit()
	var no: Button = main.get_viewport().gui_get_focus_owner() as Button
	t.eq(no.text, UiText.text("journey", "startOverNo"), "...but it asks again, with Not now in focus")
	no.pressed.emit()
	t.eq(main.get_viewport().gui_get_focus_owner(), again, "Not now goes back")
	t.truthy(SaveData.model.finished, "...and keeps the finished story")
	again.pressed.emit()
	(again.get_parent().get_child(2) as Button).pressed.emit()
	t.eq(SaveData.model.current_chapter(), 1, "Yes goes back to the first chapter")
	t.falsy(SaveData.model.finished, "...as a new story")
	main.free()


func _screens(t: TestRunner) -> void:
	_fresh([])
	var main: Node = _main(t)
	main.call("_show_title")
	((main.get("_current") as Node).get_viewport().gui_get_focus_owner() as Button).pressed.emit()
	t.eq(main.get("_screen"), 7, "the first start asks for a name")
	(main.get("_current") as Control).emit_signal("name_entered", "Ann")
	t.eq(main.get("_screen"), 2, "a new player goes to their journey")
	_back(main)
	t.eq(main.get("_screen"), 6, "Back from the journey asks who is playing")
	(main.get("_current") as Control).emit_signal("add_requested")
	_back(main)
	t.eq(main.get("_screen"), 6, "Back from the name returns to the players")
	SaveData.add_player("Ben")
	var ps: Control = main.get("_current") as Control
	ps.call("_show_step", 1)
	ps.call("_on_player", 1)
	t.eq((ps.get_viewport().gui_get_focus_owner() as Button).text, "Keep", "removing asks first, with Keep in focus")
	_back(main)
	t.eq(main.get("_screen"), 6, "Back cancels the removal")
	t.eq(SaveData.players.size(), 2, "...and nobody is removed")
	ps.call("_show_step", 1)
	ps.call("_on_player", 1)
	ps.call("_remove")
	t.eq(SaveData.players.size(), 1, "confirming removes the player")
	ps.call("_on_player", 0)
	t.eq(main.get("_screen"), 2, "choosing a player opens their journey")
	_back(main)
	_back(main)
	t.eq(main.get("_screen"), 1, "Back from the players returns to the title")
	main.free()


func _name_entry(t: TestRunner) -> void:
	_fresh(["Ann"])
	var e: Control = (load("res://screens/name-entry/name-entry.tscn") as PackedScene).instantiate() as Control
	t.root.add_child(e)
	var got: Array = []
	e.connect("name_entered", func(n: String) -> void: got.append(n))
	for c in " ANN":
		e.call("_type", c)
	e.call("_done")
	t.eq(got, [], "a taken name is refused")
	e.call("_type", " ")
	e.call("_type", "L")
	for i in 20:
		e.call("_type", "E")
	e.call("_done")
	t.eq(got, ["Ann Leeeee"], "words start with a capital and the length is capped")
	e.free()


func _back(main: Node) -> void:
	main.set("_last_back_msec", -1000)
	main.call("_handle_back")


func _main(t: TestRunner) -> Node:
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	t.root.add_child(main)
	return main


func _journey(t: TestRunner) -> Control:
	var cs: Control = (load("res://screens/chapter-select/chapter-select.tscn") as PackedScene).instantiate() as Control
	t.root.add_child(cs)
	return cs
