extends Control
## Four chapter cards (locked ones visible, not focusable) and the Lamb / Shepherd / Normal row.

signal chapter_chosen(chapter: int)
## Debug builds only (DevTools): the "Jump to a stage" button.
signal stage_select_requested

const CHAPTER_COUNT: int = 4
const CHAPTER_PATH: String = "res://data/chapters/ch%d.json"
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
	box.add_theme_constant_override("separation", 64)
	center.add_child(box)
	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 24)
	box.add_child(cards)
	var first: Button = null
	for n in range(1, CHAPTER_COUNT + 1):
		var b: Button = _make_card(n)
		cards.add_child(b)
		_cards.append(b)
		if first == null and not b.disabled:
			first = b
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
	if DevTools.enabled:
		var jump: Button = Button.new()
		jump.text = "Jump to a stage (debug)"
		jump.custom_minimum_size = Vector2(560, 96)
		jump.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		UiFocus.bind(jump)
		jump.pressed.connect(stage_select_requested.emit)
		box.add_child(jump)
	var open_cards: Array[Button] = []
	for c in _cards:
		if not c.disabled:
			c.focus_entered.connect(_on_card_focused.bind(c))
			open_cards.append(c)
	# LEFT/RIGHT walk only the open cards and stop at the ends; DOWN reaches the mode row.
	for i in open_cards.size():
		var c: Button = open_cards[i]
		c.focus_neighbor_left = c.get_path_to(open_cards[maxi(i - 1, 0)])
		c.focus_neighbor_right = c.get_path_to(open_cards[mini(i + 1, open_cards.size() - 1)])
	if not _mode_buttons.is_empty():
		var first_mode: Button = _mode_buttons[0]
		var last_mode: Button = _mode_buttons[_mode_buttons.size() - 1]
		first_mode.focus_neighbor_left = first_mode.get_path_to(first_mode)
		last_mode.focus_neighbor_right = last_mode.get_path_to(last_mode)
	if first != null:
		_on_card_focused(first)
		first.grab_focus()
	elif modes.get_child_count() > 0:
		(modes.get_child(0) as Control).grab_focus()


## Up from the mode row returns to the card that was focused last.
func _on_card_focused(card: Button) -> void:
	for m in _mode_buttons:
		m.focus_neighbor_top = m.get_path_to(card)


func _make_card(n: int) -> Button:
	var data: Dictionary = BalanceData.read_json(CHAPTER_PATH % n)
	var b: Button = Button.new()
	b.text = "%d\n%s" % [n, str(data.get("title", ""))]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = CARD_SIZE
	UiFocus.bind(b)
	# A chapter without data (not built yet) stays locked even when the save has it unlocked.
	if (SaveData.is_unlocked(n) or DevTools.enabled) and not data.is_empty():
		b.pressed.connect(chapter_chosen.emit.bind(n))
	else:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	return b
