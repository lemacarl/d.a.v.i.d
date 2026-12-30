extends Control
## The player's journey: four chapter cards and the mode row. Only the chapter the player has
## reached can be opened; finished and later chapters are shown but cannot be chosen.

signal chapter_chosen(chapter: int)
## After the last chapter: begin the story again.
signal start_over_requested

const CHAPTER_COUNT: int = 5
const CHAPTER_PATH: String = "res://data/chapters/ch%d.json"
const HEADING_SIZE: int = 56
const CARD_SIZE: Vector2 = Vector2(400, 360)

var _cards: Array[Button] = []
var _mode_buttons: Array[Button] = []


func _ready() -> void:
	add_child(MenuBackdrop.new(0.55))
	Audio.play_music(Audio.MUSIC_MAIN)
	var safe: SafeArea = SafeArea.new()
	add_child(safe)
	var center: CenterContainer = CenterContainer.new()
	safe.add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 48)
	center.add_child(box)
	if not SaveData.model.player_name.is_empty():
		var heading: Label = Label.new()
		heading.text = UiText.text("journey", "heading").replace("{name}", SaveData.model.player_name)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_size_override("font_size", HEADING_SIZE)
		box.add_child(heading)
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 24)
	box.add_child(cards)
	var first: Button = null
	for n in range(1, CHAPTER_COUNT + 1):
		var b: Button = _make_card(n)
		cards.add_child(b)
		_cards.append(b)
		if not b.disabled:
			first = b
	if SaveData.model.finished:
		first = _add_start_over(box)
	var modes: HBoxContainer = HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 24)
	box.add_child(modes)
	var group: ButtonGroup = ButtonGroup.new()
	for entry in UiText.modes():
		var key: String = str((entry as Dictionary)["id"])
		var m: Button = Button.new()
		m.text = str((entry as Dictionary)["name"])
		m.toggle_mode = true
		m.button_group = group
		m.button_pressed = (key == SaveData.model.mode)
		m.custom_minimum_size = Vector2(360, 112)
		UiFocus.bind(m)
		m.pressed.connect(SaveData.set_mode.bind(key))
		modes.add_child(m)
		_mode_buttons.append(m)
	UiFocus.stop_at_ends(_mode_buttons)
	# LEFT/RIGHT stay on the one open button; DOWN reaches the mode row and UP comes back.
	if first != null:
		UiFocus.stop_at_ends([first])
		for m in _mode_buttons:
			m.focus_neighbor_top = m.get_path_to(first)
		first.grab_focus()
	elif not _mode_buttons.is_empty():
		_mode_buttons[0].grab_focus()


## "Start again" asks once more: the first press swaps in Not now (focused) and the real button.
func _add_start_over(box: VBoxContainer) -> Button:
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	var buttons: Array[Button] = []
	for key in ["startOver", "startOverNo", "startOverYes"]:
		var b: Button = Button.new()
		b.text = UiText.text("journey", key)
		b.custom_minimum_size = Vector2(480, 112)
		b.visible = key == "startOver"
		UiFocus.bind(b)
		row.add_child(b)
		buttons.append(b)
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
	b.text = "%d\n%s\n%s" % [n, str(data.get("title", "")), UiText.text("journey", _status(n))]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = CARD_SIZE
	UiFocus.bind(b)
	# A chapter without data (not built yet) stays locked even when the player has reached it.
	if n == SaveData.model.current_chapter() and not SaveData.model.finished and not data.is_empty():
		b.pressed.connect(chapter_chosen.emit.bind(n))
	else:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	return b
