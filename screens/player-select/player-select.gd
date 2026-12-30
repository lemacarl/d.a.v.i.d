extends Control
## "Who is playing?": one card per player (David as he is in their chapter, their name and how far they are),
## Add and Remove.
## Removing asks who, then asks again. Players live on this device only (SaveData).

signal player_chosen(index: int)
signal add_requested

enum Step { CHOOSE, REMOVE, CONFIRM }

const COLUMNS: int = 3
const PLAYER_SIZE: Vector2 = Vector2(560, 168)
const ACTION_SIZE: Vector2 = Vector2(480, 100)
## Fits the longest name on one line.
const CONFIRM_SIZE: int = 54
const PICTURE_WIDTH: float = 176.0
const PROGRESS_SIZE: int = 32

var _step: Step = Step.CHOOSE
var _removing: int = -1
var _box: VBoxContainer = null


func _ready() -> void:
	Audio.play_music(Audio.MUSIC_MAIN)
	_box = MenuScreen.build(self, 32)
	_show_step(Step.CHOOSE)


## Back: leaves the remove steps first. Returns false when there is nothing to step back from.
func go_back() -> bool:
	if _step == Step.CHOOSE:
		return false
	_show_step(Step.CHOOSE)
	return true


func _show_step(step: Step) -> void:
	_step = step
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	if step == Step.CONFIRM:
		_build_confirm()
	else:
		_build_players()


func _build_players() -> void:
	var removing: bool = _step == Step.REMOVE
	MenuScreen.heading(_box, UiText.text("players", "removeHeading" if removing else "heading"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = clampi(SaveData.players.size(), 1, COLUMNS)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	_box.add_child(grid)
	var focus: Button = null
	for i in SaveData.players.size():
		var p: SaveModel = SaveData.players[i]
		var b: Button = _player_card(grid, p)
		b.pressed.connect(_on_player.bind(i))
		if focus == null or i == SaveData.active:
			focus = b
	var row: HBoxContainer = MenuScreen.row(_box)
	if removing:
		MenuScreen.button(row, UiText.text("players", "cancel"), ACTION_SIZE).pressed.connect(_show_step.bind(Step.CHOOSE))
	else:
		if SaveData.players.size() < SaveData.PLAYERS_MAX:
			MenuScreen.button(row, UiText.text("players", "add"), ACTION_SIZE).pressed.connect(add_requested.emit)
		MenuScreen.button(row, UiText.text("players", "remove"), ACTION_SIZE).pressed.connect(_show_step.bind(Step.REMOVE))
	UiFocus.stop_at_grid_ends(grid)
	UiFocus.stop_at_ends(row.get_children())
	if focus != null:
		focus.grab_focus()


func _build_confirm() -> void:
	MenuScreen.heading(_box, UiText.text("players", "removeConfirm").replace("{name}", SaveData.players[_removing].player_name), CONFIRM_SIZE)
	var row: HBoxContainer = MenuScreen.row(_box)
	var keep: Button = MenuScreen.button(row, UiText.text("players", "removeNo"), ACTION_SIZE)
	keep.pressed.connect(_show_step.bind(Step.CHOOSE))
	MenuScreen.button(row, UiText.text("players", "removeYes"), ACTION_SIZE).pressed.connect(_remove)
	UiFocus.stop_at_ends(row.get_children())
	keep.grab_focus()


func _on_player(index: int) -> void:
	if _step == Step.REMOVE:
		_removing = index
		_show_step(Step.CONFIRM)
	else:
		player_chosen.emit(index)


func _remove() -> void:
	SaveData.remove_player(_removing)
	if SaveData.players.is_empty():
		add_requested.emit()
	else:
		_show_step(Step.CHOOSE)


func _progress(p: SaveModel) -> String:
	if p.finished:
		return UiText.text("players", "finished")
	var n: int = p.current_chapter()
	var title: String = str(BalanceData.read_json(RunState.CHAPTER_PATH % n).get("title", ""))
	return UiText.text("players", "chapter").replace("{number}", str(n)).replace("{title}", title)


func _player_card(parent: Control, p: SaveModel) -> Button:
	var b: Button = MenuScreen.button(parent, "", PLAYER_SIZE)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	MenuScreen.fill_card(b, row, 16)
	row.add_child(MenuScreen.chapter_picture(p.current_chapter(), PICTURE_WIDTH))
	var words: VBoxContainer = VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	var player: Label = MenuScreen.label(words, p.player_name, &"CardTitle")
	player.clip_text = true
	player.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var progress: Label = MenuScreen.label(words, _progress(p), &"CardText")
	progress.add_theme_font_size_override("font_size", PROGRESS_SIZE)
	progress.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for l in words.get_children():
		(l as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b
