extends Control
## "Who is playing?": one button per player (name and how far they are), Add and Remove.
## Removing asks who, then asks again. Players live on this device only (SaveData).

signal player_chosen(index: int)
signal add_requested

enum Step { CHOOSE, REMOVE, CONFIRM }

const COLUMNS: int = 3
const HEADING_SIZE: int = 56
const PLAYER_SIZE: Vector2 = Vector2(560, 176)
const ACTION_SIZE: Vector2 = Vector2(480, 112)

var _step: Step = Step.CHOOSE
var _removing: int = -1
var _box: VBoxContainer = null


func _ready() -> void:
	add_child(MenuBackdrop.new(0.55))
	Audio.play_music(Audio.MUSIC_MAIN)
	var safe: SafeArea = SafeArea.new()
	add_child(safe)
	var center: CenterContainer = CenterContainer.new()
	safe.add_child(center)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 48)
	center.add_child(_box)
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
	_heading(UiText.text("players", "removeHeading" if removing else "heading"))
	var grid: GridContainer = GridContainer.new()
	grid.columns = clampi(SaveData.players.size(), 1, COLUMNS)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	_box.add_child(grid)
	var focus: Button = null
	for i in SaveData.players.size():
		var p: SaveModel = SaveData.players[i]
		var b: Button = _button(grid, "%s\n%s" % [p.player_name, _progress(p)], PLAYER_SIZE)
		b.pressed.connect(_on_player.bind(i))
		if focus == null or i == SaveData.active:
			focus = b
	var row: HBoxContainer = _row()
	if removing:
		_button(row, UiText.text("players", "cancel"), ACTION_SIZE).pressed.connect(_show_step.bind(Step.CHOOSE))
	else:
		if SaveData.players.size() < SaveData.PLAYERS_MAX:
			_button(row, UiText.text("players", "add"), ACTION_SIZE).pressed.connect(add_requested.emit)
		_button(row, UiText.text("players", "remove"), ACTION_SIZE).pressed.connect(_show_step.bind(Step.REMOVE))
	UiFocus.stop_at_grid_ends(grid)
	UiFocus.stop_at_ends(row.get_children())
	if focus != null:
		focus.grab_focus()


func _build_confirm() -> void:
	_heading(UiText.text("players", "removeConfirm").replace("{name}", SaveData.players[_removing].player_name))
	var row: HBoxContainer = _row()
	var keep: Button = _button(row, UiText.text("players", "removeNo"), ACTION_SIZE)
	keep.pressed.connect(_show_step.bind(Step.CHOOSE))
	_button(row, UiText.text("players", "removeYes"), ACTION_SIZE).pressed.connect(_remove)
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


func _heading(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", HEADING_SIZE)
	_box.add_child(l)


func _row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	_box.add_child(row)
	return row


func _button(parent: Control, text: String, min_size: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UiFocus.bind(b)
	parent.add_child(b)
	return b
