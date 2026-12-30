extends RefCounted
## Music: every stage plays a track that exists and loops, the host switches tracks with the stage,
## story moments and stage requests change it, and the change is a crossfade.


func run(t: TestRunner) -> void:
	_tracks(t)
	_every_stage(t)
	_host(t)
	_crossfade(t)
	_voice_stops_with_the_stage(t)
	RunState.end_run()


func _data() -> Dictionary:
	return BalanceData.read_json("res://data/audio.json")


func _tracks(t: TestRunner) -> void:
	var d: Dictionary = _data()
	var cues: Dictionary = d["cues"] as Dictionary
	for cue in cues:
		if str((cues[cue] as Dictionary)["bus"]) != "Music":
			continue
		var paths: PackedStringArray = Audio.cue_paths(StringName(str(cue)))
		t.truthy(paths.size() == 1 and ResourceLoader.exists(paths[0]), "%s has its file" % cue)
		var stream: AudioStream = Audio._cue_stream(StringName(str(cue)))
		t.truthy(stream != null and bool(stream.get("loop")) and stream.get_length() > 30.0, "%s loops and is longer than 30 s" % cue)
	for key in ["stageMusic", "stageTypeMusic", "storyMusic"]:
		var map: Dictionary = d[key] as Dictionary
		for id in map:
			t.truthy(cues.has(map[id]), "%s %s names a known cue" % [key, id])


func _every_stage(t: TestRunner) -> void:
	for ch in range(1, 5):
		for s in BalanceData.read_json("res://data/stages/ch%d.json" % ch)["stages"]:
			var id: String = str((s as Dictionary)["id"])
			var cue: StringName = Audio.stage_music(StringName(id), StringName(str((s as Dictionary)["type"])))
			t.truthy(Audio.cue_ids().has(String(cue)), "%s has music (%s)" % [id, cue])
	t.eq(Audio.stage_music(&"9-9-new", &"stealth"), &"music-sneak", "a new stage takes the music of its type")
	t.eq(Audio.stage_music(&"9-9-new", &"no-type"), Audio.MUSIC_MAIN, "an unknown type takes the title theme")


func _host(t: TestRunner) -> void:
	var host: StageHost = StageHost.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	for pair in [["1-2-night-1", &"music-night"], ["2-6-goliath", &"music-giant"], ["2-7-victory", &"music-giant"], ["3-8-camp", &"music-sneak"]]:
		var id: String = pair[0]
		t.truthy(RunState.resume_run({"chapter": int(id[0]), "stage_id": id}, RunModel.Mode.NORMAL), "%s starts" % id)
		host.load_stage(RunState.current_stage)
		t.eq(Audio.current_music, pair[1], "%s plays its own music" % id)
		t.truthy(Audio._music_player.playing, "%s: the music is running" % id)
		if id == "2-7-victory":
			host._stage.emit_signal(&"visual_requested", &"soldiers-faces-eyes-wide")
			t.eq(Audio.current_music, &"music-giant", "2.7: the giant's music holds while the stone flies")
			host._stage.emit_signal(&"visual_requested", &"philistines-run-israel-cheers")
			t.eq(Audio.current_music, &"music-dance", "2.7: Israel cheers and the dance starts")
	host._stage.music_requested.emit(&"music-chase")
	t.eq(Audio.current_music, &"music-chase", "any stage can call for the chase")
	host._stage.music_requested.emit(&"")
	t.eq(Audio.current_music, &"music-sneak", "an empty cue brings the stage's own music back")
	host._on_story_moment(&"c3-1-saul")
	t.eq(Audio.current_music, &"music-spear", "3.1: the music darkens on Saul's line")
	host.clear_stage()
	host.free()


func _crossfade(t: TestRunner) -> void:
	Audio.stop_music()
	Audio.play_music(&"music-night")
	var night: AudioStreamPlayer = Audio._music_player
	t.near(night.volume_linear, 1.0, "from silence a track starts at full volume")
	Audio.play_music(&"music-night")
	t.truthy(Audio._music_player == night, "the same track again carries on")
	Audio.play_music(&"music-road")
	t.truthy(Audio._music_player != night and night.playing and Audio._music_player.playing, "both tracks sound during the change")
	Audio._music_tween.custom_step(0.6)
	t.near(night.volume_linear, 0.5, "halfway the old track is half down")
	Audio._music_tween.custom_step(1.0)
	t.falsy(night.playing, "the old track stops when the change is over")
	t.near(Audio._music_player.volume_linear, 1.0, "the new track is at full volume")
	Audio.stop_music()
	t.falsy(Audio._music_player.playing, "stop_music is silence")


## Quitting to the title in the middle of a line silences it and brings the music back up; with
## narration off nothing is spoken and the music keeps its level.
func _voice_stops_with_the_stage(t: TestRunner) -> void:
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var host: StageHost = StageHost.new()
	root.add_child(host)
	Audio.narrate(&"c1-1-narr-long-ago")
	t.truthy(Audio._voice_player.playing and Audio._ducked, "a line is spoken over quieter music")
	root.remove_child(host)
	host.free()
	t.falsy(Audio._voice_player.playing or Audio._ducked, "leaving the stage stops the voice")
	var volume: float = Settings.narration_volume
	Settings.narration_volume = 0.0
	Audio.narrate(&"c1-1-narr-long-ago")
	t.falsy(Audio._voice_player.playing or Audio._ducked, "narration off: no voice and no quieter music")
	Settings.narration_volume = volume
