extends Control
## Chapter-complete card: the completion line, stats from the data template, Continue.

signal continue_pressed

## True after the last chapter: only the end card is shown (the stats belong to a single chapter).
var game_complete: bool = false

const HEADING_SIZE: int = 60
const END_CARD_SIZE: int = 120
const ICON_SIZE: float = 64.0
## Between the parts of the summary template.
const PART_SEPARATOR: String = " · "


func _ready() -> void:
	var box: VBoxContainer = MenuScreen.build(self, 40)
	# "Chapter 1 complete — The Shepherd. Next: The Hero.": the first sentence is the heading.
	var closing: PackedStringArray = _closing_text().split(". ", true, 1)
	MenuScreen.heading(box, closing[0].trim_suffix("."), END_CARD_SIZE if game_complete else HEADING_SIZE)
	if not game_complete:
		_add_stats(box)
	if closing.size() > 1:
		MenuScreen.label(box, closing[1]).add_theme_constant_override("outline_size", 10)
	var b: Button = MenuScreen.button(MenuScreen.row(box), UiText.continue_label(), Vector2(480, 108))
	b.pressed.connect(continue_pressed.emit)
	b.grab_focus()


## One part of the template per line, the first two with their icon. A part with nothing to say is left out.
func _add_stats(box: VBoxContainer) -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(panel)
	var lines: VBoxContainer = VBoxContainer.new()
	panel.add_child(lines)
	var counts: HBoxContainer = MenuScreen.row(lines, 24)
	var icons: Array = [IconShape.Kind.SHEEP, IconShape.Kind.STONE]
	var parts: PackedStringArray = _summary_text().split(PART_SEPARATOR)
	for i in parts.size():
		if parts[i].strip_edges().ends_with(":"):
			continue
		if i < icons.size():
			counts.add_child(IconShape.new(icons[i], ICON_SIZE))
			MenuScreen.label(counts, parts[i])
		else:
			var l: Label = MenuScreen.label(lines, parts[i])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 1100


func _summary_text() -> String:
	var names: PackedStringArray = PackedStringArray()
	for id in RunState.model.blessings:
		var card_name: String = str(BalanceData.blessing_card(id).get("name", String(id)))
		if not names.has(card_name):
			names.append(card_name)
	var stats: Dictionary = RunState.model.stats
	return UiText.summary_template() \
		.replace("{sheepSaved}", str(stats.get("sheep_saved", 0))) \
		.replace("{stonesThrown}", str(stats.get("stones_thrown", 0))) \
		.replace("{blessings}", ", ".join(names))


func _closing_text() -> String:
	var line: Dictionary = LineBook.line(StringName(str(RunState.chapter_data.get("completeCard", ""))))
	var text: String = str(line.get("text", ""))
	var ref: String = str(line.get("reference", ""))
	if not ref.is_empty():
		text += "\n" + ref
	return text
