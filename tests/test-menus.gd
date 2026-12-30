extends RefCounted
## The menus sit in the sky of the drawn scene, inside the safe area, and never cover David and his flock.

const TMP: String = "user://test-menus-save.json"
const SKY: Vector2 = Vector2(1920 - 192, 1080 - 108 - MenuScreen.SCENE_HEIGHT)

var _old_path: String


func run(t: TestRunner) -> void:
	_old_path = SaveData.save_path
	SaveData.save_path = TMP
	_clean()
	SaveData.load_save()
	for i in SaveData.PLAYERS_MAX:
		SaveData.add_player("Wwwwwwwwww")
		SaveData.players[i].chapters_unlocked = i % 5 + 1
	SaveData.select_player(4)
	_fits(t, "title")
	_fits(t, "name-entry")
	_fits(t, "player-select")
	_fits(t, "chapter-select")
	_remove_player(t)
	_after_the_end(t)
	_every_chapter_card(t)
	_summary(t)
	_blessings(t)
	_words_on_parchment(t)
	RunState.end_run()
	_clean()
	SaveData.save_path = _old_path
	SaveData.load_save()


func _clean() -> void:
	for suffix in ["", ".bad", ".tmp", ".bak"]:
		if FileAccess.file_exists(TMP + suffix):
			DirAccess.remove_absolute(TMP + suffix)


func _open(name: String, set_up: Callable = Callable()) -> Control:
	var s: Control = (load("res://screens/%s/%s.tscn" % [name, name]) as PackedScene).instantiate() as Control
	if set_up.is_valid():
		set_up.call(s)
	return s


func _fits(t: TestRunner, name: String, set_up: Callable = Callable()) -> void:
	var s: Control = _open(name, set_up)
	t.root.add_child(s)
	_check(t, name, s)
	s.free()


func _check(t: TestRunner, name: String, s: Control) -> void:
	var sky: Control = s.find_children("*", "CenterContainer", true, false)[0] as Control
	var need: Vector2 = sky.get_combined_minimum_size()
	t.truthy(need.x <= SKY.x and need.y <= SKY.y, "%s fits above David and his flock (%s in %s)" % [name, need, SKY])
	for b in s.find_children("*", "Button", true, false):
		for column in b.find_children("*", "VBoxContainer", true, false):
			_words_fit(t, name, b as Button, column as VBoxContainer)


func _remove_player(t: TestRunner) -> void:
	var s: Control = _open("player-select")
	t.root.add_child(s)
	s.call("_show_step", 1)
	_check(t, "remove a player", s)
	s.call("_on_player", 0)
	_check(t, "remove, asked again", s)
	s.free()


## The journey after the last chapter has one more row. Left and right walk the whole mode row.
func _after_the_end(t: TestRunner) -> void:
	SaveData.model.finished = true
	var s: Control = _open("chapter-select")
	t.root.add_child(s)
	_check(t, "journey after the end", s)
	var modes: Array = s.get("_mode_buttons")
	for i in range(1, modes.size()):
		t.eq((modes[i - 1] as Control).find_valid_focus_neighbor(SIDE_RIGHT), modes[i], "RIGHT reaches mode %d" % (i + 1))
		t.eq((modes[i] as Control).find_valid_focus_neighbor(SIDE_LEFT), modes[i - 1], "LEFT goes back to mode %d" % i)
	for b in s.find_children("*", "Button", true, false):
		if (b as Button).text == UiText.text("journey", "startOver"):
			(b as Button).pressed.emit()
	_check(t, "journey, start again asked", s)
	s.free()
	SaveData.model.finished = false


## Wrapped words only know their height after a layout pass, so it is worked out from the font here.
func _words_fit(t: TestRunner, name: String, card: Button, column: VBoxContainer) -> void:
	var width: float = card.custom_minimum_size.x - 56.0
	var picture: Control = null
	for p in card.find_children("*", "TextureRect", true, false):
		picture = p as Control
	if column.get_parent() != card:
		width -= picture.custom_minimum_size.x + 16.0
	var height: float = 0.0
	for c in column.get_children():
		var l: Label = c as Label
		if l == null:
			height += (c as Control).custom_minimum_size.y
			continue
		var one_line: float = l.get_theme_font(&"font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size(&"font_size")).x
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text:
			t.truthy(one_line <= width, "%s: \"%s\" is not wider than its card" % [name, l.text])
		var lines: int = -1 if l.autowrap_mode != TextServer.AUTOWRAP_OFF else 1
		height += l.get_theme_font(&"font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, width, l.get_theme_font_size(&"font_size"), lines).y
	t.truthy(height <= card.custom_minimum_size.y - 24.0, "%s: the words fit on the card (%d px in %s)" % [name, height, card.custom_minimum_size])


func _every_chapter_card(t: TestRunner) -> void:
	var s: Control = _open("chapter-select")
	t.root.add_child(s)
	t.eq((s.get("_cards") as Array).size(), MenuScreen.CHAPTER_PICTURES.size(), "every chapter card has its own picture")
	s.free()


## The box in focus is pale: its words turn dark, and back again when it loses focus.
func _words_on_parchment(t: TestRunner) -> void:
	var s: Control = _open("player-select")
	t.root.add_child(s)
	var cards: Array = s.find_children("*", "Button", true, false).slice(0, 2)
	for i in 2:
		(cards[i] as Control).grab_focus()
		for k in 2:
			for l in (cards[k] as Node).find_children("*", "Label", true, false):
				var dark: bool = (l as Label).get_theme_color(&"font_color").get_luminance() < 0.3
				t.eq(dark, k == i, "card %d in focus: words of card %d" % [i, k])
	s.free()
	var holder: Control = Control.new()
	holder.theme = load(SafeArea.THEME_PATH) as Theme
	t.root.add_child(holder)
	var b: Button = MenuScreen.button(holder, "OK", Vector2.ZERO)
	b.grab_focus()
	for key in [&"font_focus_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
		t.truthy(b.get_theme_color(key).get_luminance() < 0.3, "%s is dark on the parchment" % key)
	b.release_focus()
	t.truthy(b.get_theme_color(&"font_hover_color").get_luminance() > 0.5, "...and light again without focus")
	b.pressed.emit()
	for cue in [&"menu-move", &"menu-ok"]:
		t.truthy(ResourceLoader.exists(Audio.cue_paths(cue)[0]), "%s has its file" % cue)
	t.eq((Audio.get("_menu_player") as AudioStreamPlayer).stream, load(Audio.cue_paths(&"menu-ok")[0]), "OK plays its sound")
	holder.free()


## With a chapter full of Blessings, and as the end card. Blessings are left out when there are none.
func _summary(t: TestRunner) -> void:
	for n in [1, 4, 5]:
		RunState.start_chapter(n, RunModel.Mode.NORMAL)
		for card in BalanceData.read_json("res://data/blessings.json").get("cards", []).slice(0, 6):
			RunState.model.blessings.append(StringName(str(card["id"])))
		var last: Callable = func(s: Control) -> void: s.set("game_complete", n == 5)
		_fits(t, "run-summary", last)
	RunState.start_chapter(1, RunModel.Mode.NORMAL)
	for with_blessing in [false, true]:
		if with_blessing:
			RunState.model.blessings.append(&"quick-feet")
		var s: Control = _open("run-summary")
		t.root.add_child(s)
		var shown: bool = false
		for l in s.find_children("*", "Label", true, false):
			shown = shown or (l as Label).text.begins_with("Blessings:")
		t.eq(shown, with_blessing, "the summary names the Blessings only when there are some")
		s.free()


func _blessings(t: TestRunner) -> void:
	var cards: Array = BalanceData.read_json("res://data/blessings.json").get("cards", [])
	for i in range(0, cards.size(), 3):
		_fits(t, "blessing-pick", func(s: Control) -> void: s.set("options", cards.slice(i, i + 3)))
