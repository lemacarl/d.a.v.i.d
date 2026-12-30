extends Control
## A new player's name, picked letter by letter with the D-pad and OK (no system keyboard).
## An empty name is fine: SaveData then uses "Player N".

signal name_entered(player_name: String)

const LETTERS: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const COLUMNS: int = 13
const KEY_SIZE: Vector2 = Vector2(112, 96)
const WIDE_KEY_SIZE: Vector2 = Vector2(360, 96)
const NAME_SIZE: int = 80
const HINT_SIZE: int = 38

var _name: String = ""
var _name_label: Label = null
var _hint: Label = null


func _ready() -> void:
	Audio.play_music(Audio.MUSIC_MAIN)
	var box: VBoxContainer = MenuScreen.build(self, 16)
	MenuScreen.heading(box, UiText.text("players", "nameHeading"))
	_name_label = MenuScreen.label(box, "")
	_name_label.add_theme_font_size_override("font_size", NAME_SIZE)
	_hint = MenuScreen.label(box, "")
	_hint.add_theme_font_size_override("font_size", HINT_SIZE)
	var grid: GridContainer = GridContainer.new()
	grid.columns = COLUMNS
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	box.add_child(grid)
	for letter in LETTERS:
		MenuScreen.button(grid, letter, KEY_SIZE).pressed.connect(_type.bind(letter))
	var row: HBoxContainer = MenuScreen.row(box, 16)
	MenuScreen.button(row, UiText.text("players", "space"), WIDE_KEY_SIZE).pressed.connect(_type.bind(" "))
	MenuScreen.button(row, UiText.text("players", "delete"), WIDE_KEY_SIZE).pressed.connect(_delete)
	MenuScreen.button(row, UiText.text("players", "done"), WIDE_KEY_SIZE).pressed.connect(_done)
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
