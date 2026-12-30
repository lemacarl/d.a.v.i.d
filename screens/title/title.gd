extends Control
## Title: heading and prompt from data, in the sky of the drawn evening scene.

signal start_requested

const HEADING_SIZE: int = 150


func _ready() -> void:
	Audio.play_music(Audio.MUSIC_MAIN)
	var box: VBoxContainer = MenuScreen.build(self, 56)
	var parts: PackedStringArray = UiText.title_parts()
	if not parts[1].is_empty():
		MenuScreen.heading(box, parts[0], HEADING_SIZE)
	var ok: Button = MenuScreen.button(MenuScreen.row(box), parts[1] if not parts[1].is_empty() else parts[0], Vector2(620, 116))
	ok.pressed.connect(start_requested.emit)
	ok.grab_focus()
