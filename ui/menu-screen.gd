class_name MenuScreen
extends RefCounted
## The shared layout of the menus: the drawn evening scene, with the menu centred in its sky so that David and
## his flock stay in view below. Change the layout of every menu here, and its look in theme/shepherd-theme.tres.

## Height kept free for David and his flock, above the safe margin.
const SCENE_HEIGHT: float = 270.0
const GILDED: Shader = preload("res://ui/gilded.gdshader")
const FADE_SEC: float = 0.35
const CHAPTER_PICTURES: Array[Texture2D] = [
	preload("res://ui/chapter-1.webp"), preload("res://ui/chapter-2.webp"), preload("res://ui/chapter-3.webp"),
	preload("res://ui/chapter-4.webp"), preload("res://ui/chapter-5.webp"),
]


## Fills `screen` and returns the column that holds its contents.
static func build(screen: Control, separation: int = 28) -> VBoxContainer:
	screen.add_child(MenuBackdrop.new())
	var safe: SafeArea = SafeArea.new()
	screen.add_child(safe)
	var page: VBoxContainer = VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	safe.add_child(page)
	var sky: CenterContainer = CenterContainer.new()
	sky.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(sky)
	var ground: Control = Control.new()
	ground.custom_minimum_size.y = SCENE_HEIGHT
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(ground)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	sky.add_child(box)
	fade_in(box)
	return box


static func fade_in(c: CanvasItem) -> void:
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, FADE_SEC)


## A heading in carved letters with the flourish under it.
static func heading(parent: Control, text: String, font_size: int = 64) -> Label:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	parent.add_child(box)
	var l: Label = label(box, text, &"Heading")
	l.add_theme_font_size_override("font_size", font_size)
	var gold: ShaderMaterial = ShaderMaterial.new()
	gold.shader = GILDED
	l.material = gold
	l.resized.connect(func() -> void: gold.set_shader_parameter(&"box", l.size))
	box.add_child(Flourish.new(font_size * 11.0))
	return l


## A centred label in one of the theme's label styles (Heading, CardTitle, CardText or the plain Label).
static func label(parent: Control, text: String, style: StringName = &"") -> Label:
	var l: Label = Label.new()
	l.text = text
	l.theme_type_variation = style
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func row(parent: Control, separation: int = 24) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", separation)
	parent.add_child(r)
	return r


static func button(parent: Control, text: String, min_size: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UiFocus.bind(b)
	parent.add_child(b)
	return b


## Lays `content` over the whole of a card button, `margin` px inside its edge.
static func fill_card(card: Button, content: Control, margin: int) -> void:
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, margin)


## A small crown on the picked one of a row of toggle buttons, also visible while that button has focus.
static func mark_chosen(b: Button) -> void:
	b.draw.connect(func() -> void:
		if b.button_pressed:
			Flourish.draw_crown(b, Vector2(44, b.size.y * 0.5)))


## The portrait of David in chapter `n`, `width` px wide.
static func chapter_picture(n: int, width: float) -> TextureRect:
	var t: TextureRect = TextureRect.new()
	t.texture = CHAPTER_PICTURES[clampi(n, 1, CHAPTER_PICTURES.size()) - 1]
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(width, roundf(width * t.texture.get_height() / t.texture.get_width()))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
