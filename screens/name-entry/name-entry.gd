extends Control
## A new player's name, picked letter by letter with the D-pad and OK (no system keyboard).
## An empty name is fine: SaveData then uses "Player N".

signal name_entered(player_name: String)

const LETTERS: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const COLUMNS: int = 9
const KEY_SIZE: Vector2 = Vector2(128, 104)
const WIDE_KEY_SIZE: Vector2 = Vector2(360, 104)
const HEADING_SIZE: int = 56
const NAME_SIZE: int = 72

var _name: String = ""
var _name_label: Label = null
var _hint: Label = null


func _ready() -> void:
	add_child(MenuBackdrop.new(0.55))
	Audio.play_music(Audio.MUSIC_MAIN)
	var safe: SafeArea = SafeArea.new()
	add_child(safe)
	var center: CenterContainer = CenterContainer.new()
	safe.add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	center.add_child(box)
	_label(box, HEADING_SIZE).text = UiText.text("players", "nameHeading")
	_name_label = _label(box, NAME_SIZE)
	_hint = _label(box, 36)
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	box.add_child(grid)
	for letter in LETTERS:
		_key(grid, letter, KEY_SIZE).pressed.connect(_type.bind(letter))
	var row: HBoxContainer = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	_key(row, UiText.text("players", "space"), WIDE_KEY_SIZE).pressed.connect(_type.bind(" "))
	_key(row, UiText.text("players", "delete"), WIDE_KEY_SIZE).pressed.connect(_delete)
	_key(row, UiText.text("players", "done"), WIDE_KEY_SIZE).pressed.connect(_done)
	UiFocus.stop_at_grid_ends(grid)
	UiFocus.stop_at_ends(row.get_children())
	(grid.get_child(0) as Control).grab_focus()
	_refresh()


## First letter of each word large, the rest small. No leading or double spaces.
func _type(letter: String) -> void:
	var word_start: bool = _name.is_empty() or _name.ends_with(" ")
	if _name.length() >= SaveModel.NAME_MAX or (letter == " " and word_start):
		return
	_name += letter if word_start else letter.to_lower()
	_refresh()


func _delete() -> void:
	_name = _name.left(-1)
	_refresh()


func _done() -> void:
	if SaveData.has_player_named(_name):
		_hint.text = UiText.text("players", "nameTaken")
		return
	name_entered.emit(_name.strip_edges())


func _refresh() -> void:
	_name_label.text = _name + ("_" if _name.length() < SaveModel.NAME_MAX else "")
	_hint.text = ""


func _label(parent: Control, font_size: int) -> Label:
	var l: Label = Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	parent.add_child(l)
	return l


func _key(parent: Control, text: String, min_size: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UiFocus.bind(b)
	parent.add_child(b)
	return b
