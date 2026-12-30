extends Node
## Audio: buses, volume from Settings, and play methods that do nothing when an asset is
## absent. Cues are looked up by id in data/audio.json (path or paths, bus, loop); narration
## is looked up by line id under the narration folder named in the same file. No game rules here.

const BUS_MUSIC: StringName = &"Music"
const BUS_NARRATION: StringName = &"Narration"
const BUS_SFX: StringName = &"Sfx"
## Cue id of the title theme: menus, the ending, and any stage without music of its own.
const MUSIC_MAIN: StringName = &"music-main"
const AUDIO_PATH: String = "res://data/audio.json"
const SFX_VOICES: int = 4

var current_music: StringName = &""
var _ducked: bool = false
var _duck_db: float = -9.0
var _base_db: Dictionary = {}
var _cues: Dictionary = {}
var _narration: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _stage_music: Dictionary = {}
var _type_music: Dictionary = {}
var _story_music: Dictionary = {}
var _fade_sec: float = 1.0
## The track being heard, and the one fading out under it.
var _music_player: AudioStreamPlayer = null
var _music_fading: AudioStreamPlayer = null
var _music_tween: Tween = null
var _voice_player: AudioStreamPlayer = null
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx: int = 0
var _menu_player: AudioStreamPlayer = null


func _ready() -> void:
	_read_data()
	for bus in [BUS_MUSIC, BUS_NARRATION, BUS_SFX]:
		_ensure_bus(bus)
	_music_player = _make_player(BUS_MUSIC)
	_music_fading = _make_player(BUS_MUSIC)
	_voice_player = _make_player(BUS_NARRATION)
	_menu_player = _make_player(BUS_SFX)
	_menu_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_voice_player.finished.connect(_on_voice_finished)
	for i in SFX_VOICES:
		_sfx_players.append(_make_player(BUS_SFX))
	var st: Node = get_node_or_null("/root/Settings")
	if st != null and st.has_signal("changed"):
		st.connect("changed", _apply_volumes)
	_apply_volumes()


func _read_data() -> void:
	var d: Dictionary = BalanceData.read_json(AUDIO_PATH)
	_cues = BalanceData.as_dict(d.get("cues", {}))
	_narration = BalanceData.as_dict(d.get("narration", {}))
	_stage_music = BalanceData.as_dict(d.get("stageMusic", {}))
	_type_music = BalanceData.as_dict(d.get("stageTypeMusic", {}))
	_story_music = BalanceData.as_dict(d.get("storyMusic", {}))
	_fade_sec = float(d.get("musicFadeSec", 1.0))
	_duck_db = float(d.get("duckDb", -9.0))
	var buses: Dictionary = BalanceData.as_dict(d.get("buses", {}))
	for b in buses:
		_base_db[StringName(str(b))] = float(BalanceData.as_dict(buses[b]).get("baseDb", 0.0))


## Resource paths of a cue (several = random variants). [] for an unknown cue.
func cue_paths(cue: StringName) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var entry: Dictionary = BalanceData.as_dict(_cues.get(String(cue), {}))
	var v: Variant = entry.get("paths", [])
	if v is Array:
		for p in (v as Array):
			out.append(str(p))
	return out


func cue_ids() -> Array:
	return _cues.keys()


## Resource path narration for a line id would load from (the file may not exist).
func narration_path(line_id: StringName) -> String:
	var dir: String = str(_narration.get("dir", "res://audio/narration/"))
	return dir + String(line_id) + "." + str(_narration.get("ext", "ogg"))


## Music of a stage: its own entry, else the one of its type (new stages), else the title theme.
func stage_music(stage_id: StringName, stage_type: StringName) -> StringName:
	var fallback: String = str(_type_music.get(String(stage_type), MUSIC_MAIN))
	return StringName(str(_stage_music.get(String(stage_id), fallback)))


## Music that starts when a line or a cutscene picture is shown. &"" for the many that change nothing.
func story_music(id: StringName) -> StringName:
	return StringName(str(_story_music.get(String(id), "")))


## Crossfades to a track. The one already playing carries on, so stages that share music run together.
func play_music(cue: StringName) -> void:
	if _music_player == null or (cue == current_music and _music_player.playing):
		return
	current_music = cue
	var stream: AudioStream = _cue_stream(cue)
	if stream == null and not _cues.has(String(cue)):
		return
	var sec: float = float(BalanceData.as_dict(_cues.get(String(cue), {})).get("fadeSec", _fade_sec))
	if _music_tween != null:
		_music_tween.kill()
	var old: AudioStreamPlayer = _music_player
	_music_player = _music_fading
	_music_fading = old
	# A known music cue with no file fades to silence, never the last scene's music over it.
	_music_player.stop()
	if stream != null:
		_music_player.bus = _cue_bus(cue, BUS_MUSIC)
		_music_player.stream = stream
		_music_player.volume_linear = 0.0 if old.playing else 1.0
		_music_player.play()
	if not old.playing:
		return
	_music_tween = create_tween().set_parallel()
	_music_tween.tween_property(_music_player, "volume_linear", 1.0, sec)
	_music_tween.tween_property(old, "volume_linear", 0.0, sec)
	_music_tween.chain().tween_callback(old.stop)


func stop_music() -> void:
	current_music = &""
	if _music_tween != null:
		_music_tween.kill()
	for p in [_music_player, _music_fading]:
		if p != null:
			p.stop()


## A menu sound. It has its own player, which also plays while the pause menu stops the game.
func play_menu(cue: StringName) -> void:
	if _menu_player == null:
		return
	_menu_player.stream = _cue_stream(cue)
	_menu_player.play()


func play_sfx(cue: StringName) -> void:
	var stream: AudioStream = _cue_stream(cue)
	if stream == null or _sfx_players.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_players[_next_sfx]
	_next_sfx = (_next_sfx + 1) % _sfx_players.size()
	p.bus = _cue_bus(cue, BUS_SFX)
	p.stream = stream
	p.play()


## Narration for a line id (bundled audio). No file means silence; subtitles still show.
func narrate(line_id: StringName) -> void:
	if narration_seconds(line_id) <= 0.0:
		return
	var path: String = narration_path(line_id)
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream != null and _voice_player != null:
		duck(true)
		_voice_player.stream = stream
		_voice_player.play()


## Seconds a line's recording lasts, so the line is not taken away while it is still being spoken.
## 0 when it has no recording or narration is turned off.
func narration_seconds(line_id: StringName) -> float:
	var st: Node = get_node_or_null("/root/Settings")
	if String(line_id).is_empty() or (st != null and float(st.get("narration_volume")) <= 0.0):
		return 0.0
	var path: String = narration_path(line_id)
	if not ResourceLoader.exists(path):
		return 0.0
	var stream: AudioStream = load(path) as AudioStream
	return stream.get_length() if stream != null else 0.0


func stop_narration() -> void:
	if _voice_player != null:
		_voice_player.stop()
	duck(false)


func play_harp() -> void:
	play_sfx(&"harp")


## Lowers music under narration.
func duck(on: bool) -> void:
	_ducked = on
	_apply_volumes()


func _on_voice_finished() -> void:
	duck(false)


func _apply_volumes() -> void:
	var st: Node = get_node_or_null("/root/Settings")
	var music: float = 1.0
	var voice: float = 1.0
	if st != null:
		music = float(st.get("music_volume"))
		voice = float(st.get("narration_volume"))
	_set_bus(BUS_MUSIC, music, float(_base_db.get(BUS_MUSIC, 0.0)) + (_duck_db if _ducked else 0.0))
	_set_bus(BUS_NARRATION, voice, float(_base_db.get(BUS_NARRATION, 0.0)))
	_set_bus(BUS_SFX, 1.0, float(_base_db.get(BUS_SFX, 0.0)))


func _set_bus(bus: StringName, linear: float, offset_db: float) -> void:
	var i: int = AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, linear <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(linear, 0.0001)) + offset_db)


func _ensure_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


func _cue_bus(cue: StringName, default: StringName) -> StringName:
	var entry: Dictionary = BalanceData.as_dict(_cues.get(String(cue), {}))
	var bus: StringName = StringName(str(entry.get("bus", default)))
	return bus if AudioServer.get_bus_index(bus) >= 0 else default


## Loads one of a cue's files (.ogg or .mp3). Null when the cue or file is missing.
func _cue_stream(cue: StringName) -> AudioStream:
	var entry: Dictionary = BalanceData.as_dict(_cues.get(String(cue), {}))
	var paths: PackedStringArray = cue_paths(cue)
	if paths.is_empty():
		return null
	var path: String = paths[_rng.randi_range(0, paths.size() - 1)]
	if not ResourceLoader.exists(path):
		return null
	var stream: AudioStream = load(path) as AudioStream
	if stream != null and bool(entry.get("loop", false)):
		stream.set("loop", true)
	return stream
