extends Control
## Debug-only stage picker (see DevTools): one column per chapter, one button per stage. Choosing a
## stage starts that chapter in the current mode and goes straight to the stage. Back returns to
## the chapter select (main.gd).

signal stage_chosen(chapter: int, stage_id: StringName)

const CHAPTER_COUNT: int = 4
const COLUMN_WIDTH: float = 400.0
const BUTTON_HEIGHT: float = 72.0
const HEADING_SIZE: int = 40
const STAGE_FONT_SIZE: int = 26


func _ready() -> void:
	add_child(MenuBackdrop.new(0.7))
	var safe: SafeArea = SafeArea.new()
	add_child(safe)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 24)
	safe.add_child(box)
	var heading: Label = Label.new()
	heading.text = "Jump to a stage (debug build)"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", HEADING_SIZE)
	box.add_child(heading)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	box.add_child(scroll)
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	cols.add_theme_constant_override("separation", 24)
	scroll.add_child(cols)
	var first: Button = null
	for n in range(1, CHAPTER_COUNT + 1):
		var col: VBoxContainer = VBoxContainer.new()
		col.custom_minimum_size.x = COLUMN_WIDTH
		col.add_theme_constant_override("separation", 12)
		cols.add_child(col)
		var title: Label = Label.new()
		title.text = "%d  %s" % [n, str(BalanceData.read_json(RunState.CHAPTER_PATH % n).get("title", ""))]
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(title)
		var defs: Array[StageDef] = StageDef.load_chapter(n)
		for i in defs.size():
			var b: Button = _stage_button(n, i, defs[i])
			col.add_child(b)
			if first == null:
				first = b
	if first != null:
		first.grab_focus()


func _stage_button(chapter: int, index: int, def: StageDef) -> Button:
	var b: Button = Button.new()
	b.text = "%d. %s" % [index + 1, def.title if not def.title.is_empty() else str(def.id)]
	b.custom_minimum_size = Vector2(COLUMN_WIDTH, BUTTON_HEIGHT)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", STAGE_FONT_SIZE)
	b.tooltip_text = str(def.id)
	b.set_meta(&"stage_id", def.id)
	b.pressed.connect(stage_chosen.emit.bind(chapter, def.id))
	return b
