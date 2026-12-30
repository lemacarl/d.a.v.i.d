class_name BlessingCard
extends Button
## One Blessing: name, one-line effect and verse reference. Fields come from data/blessings.json.

const CARD_SIZE: Vector2 = Vector2(540, 340)
const REFERENCE_SIZE: int = 34

var card_id: StringName = &""


func setup(card: Dictionary) -> void:
	card_id = StringName(str(card.get("id", "")))
	custom_minimum_size = CARD_SIZE
	UiFocus.bind(self)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	MenuScreen.fill_card(self, box, 28)
	MenuScreen.label(box, str(card.get("name", "")), &"CardTitle").autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var effect: Label = MenuScreen.label(box, str(card.get("effect", "")), &"CardText")
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	effect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var reference: Label = MenuScreen.label(box, str(card.get("reference", "")), &"CardText")
	reference.add_theme_font_size_override("font_size", REFERENCE_SIZE)
