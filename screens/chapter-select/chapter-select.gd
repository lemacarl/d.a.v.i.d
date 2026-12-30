extends Control
## The player's journey: five chapter cards and the mode row. Only the chapter the player has
## reached can be opened; finished and later chapters are shown but cannot be chosen.

signal chapter_chosen(chapter: int)
## After the last chapter: begin the story again.
signal start_over_requested

const CHAPTER_COUNT: int = 5
const CHAPTER_PATH: String = "res://data/chapters/ch%d.json"
const CARD_SIZE: Vector2 = Vector2(326, 384)
## After the end: no status line, which leaves room for the Start again row.
const CARD_SIZE_FINISHED: Vector2 = Vector2(326, 332)
const PICTURE_WIDTH: float = 298.0
## Portraits of the chapters that cannot be opened yet.
const LOCKED_SHADE: Color = Color(0.45, 0.42, 0.5)

var _cards: Array[Button] = []
var _mode_buttons: Array[Button] = []
## The buttons above the mode row. DOWN from them goes to the mode in use.
var _above: Array[Button] = []


func _ready() -> void:
	Audio.play_music(Audio.MUSIC_MAIN)
	# After the end there is one more row (Start again), so the rows sit closer.
	var box: VBoxContainer = MenuScreen.build(self, 14 if SaveData.model.finished else 28)
	if not SaveData.model.player_name.is_empty():
		MenuScreen.heading(box, UiText.text("journey", "heading").replace("{name}", SaveData.model.player_name))
	var cards: HBoxContainer = MenuScreen.row(box)
	var first: Button = null
	for n in range(1, CHAPTER_COUNT + 1):
		var b: Button = _make_card(n)
		cards.add_child(b)
		_cards.append(b)
		if not b.disabled:
			first = b
	if SaveData.model.finished:
		first = _add_start_over(box)
	var modes: HBoxContainer = MenuScreen.row(box)
	var group: ButtonGroup = ButtonGroup.new()
	for entry in UiText.modes():
		var key: String = str((entry as Dictionary)["id"])
		var m: Button = MenuScreen.button(modes, str((entry as Dictionary)["name"]), Vector2(340, 96))
		m.toggle_mode = true
		m.button_group = group
		m.button_pressed = (key == SaveData.model.mode)
		MenuScreen.mark_chosen(m)
		m.pressed.connect(SaveData.set_mode.bind(key))
		_mode_buttons.append(m)
		m.toggled.connect(_route_down.unbind(1))
	UiFocus.stop_at_ends(_mode_buttons)
	# LEFT/RIGHT stay on the one open button; DOWN reaches the mode row and UP comes back.
	if first != null:
		UiFocus.stop_at_ends([first])
		if _above.is_empty():
			_above.append(first)
		_route_down()
		for m in _mode_buttons:
			m.focus_neighbor_top = m.get_path_to(first)
		first.grab_focus()
	elif not _mode_buttons.is_empty():
		_mode_buttons[0].grab_focus()


func _route_down() -> void:
	for m in _mode_buttons:
		if m.button_pressed:
			for b in _above:
				b.focus_neighbor_bottom = b.get_path_to(m)


## "Start again" asks once more: the first press swaps in Not now (focused) and the real button.
func _add_start_over(box: VBoxContainer) -> Button:
	var row: HBoxContainer = MenuScreen.row(box)
	var buttons: Array[Button] = []
	for key in ["startOver", "startOverNo", "startOverYes"]:
		var b: Button = MenuScreen.button(row, UiText.text("journey", key), Vector2(480, 96))
		b.visible = key == "startOver"
		buttons.append(b)
	_above = buttons
	buttons[0].pressed.connect(_ask_start_over.bind(buttons, true))
	buttons[1].pressed.connect(_ask_start_over.bind(buttons, false))
	buttons[2].pressed.connect(start_over_requested.emit)
	return buttons[0]


func _ask_start_over(buttons: Array[Button], asking: bool) -> void:
	buttons[0].visible = not asking
	buttons[1].visible = asking
	buttons[2].visible = asking
	var focus: Button = buttons[1] if asking else buttons[0]
	UiFocus.stop_at_ends([buttons[1], buttons[2]] if asking else [buttons[0]])
	for m in _mode_buttons:
		m.focus_neighbor_top = m.get_path_to(focus)
	focus.grab_focus()


## Key of the card's status text (screens.journey).
func _status(n: int) -> String:
	var m: SaveModel = SaveData.model
	if m.finished or n < m.current_chapter():
		return "done"
	if n > m.current_chapter():
		return "locked"
	return "start" if m.run.is_empty() else "continue"


func _make_card(n: int) -> Button:
	var data: Dictionary = BalanceData.read_json(CHAPTER_PATH % n)
	var b: Button = Button.new()
	b.custom_minimum_size = CARD_SIZE_FINISHED if SaveData.model.finished else CARD_SIZE
	UiFocus.bind(b)
	var status: String = _status(n)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	MenuScreen.fill_card(b, box, 14)
	var picture: TextureRect = MenuScreen.chapter_picture(n, PICTURE_WIDTH)
	box.add_child(picture)
	var title: Label = MenuScreen.label(box, str(data.get("title", "")), &"CardTitle")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not SaveData.model.finished:
		MenuScreen.label(box, UiText.text("journey", status), &"CardText")
	if status == "locked":
		picture.modulate = LOCKED_SHADE
	# A chapter without data (not built yet) stays locked even when the player has reached it.
	if n == SaveData.model.current_chapter() and not SaveData.model.finished and not data.is_empty():
		b.pressed.connect(chapter_chosen.emit.bind(n))
	else:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	return b
