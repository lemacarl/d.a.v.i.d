extends Control
## Between stages: the stage-cleared line and three Blessing cards. Left/right and OK.

signal blessing_chosen(id: StringName)

const HEADING_SIZE: int = 54

## Set by the caller before adding to the tree: Array of card dictionaries.
var options: Array = []


func _ready() -> void:
	var box: VBoxContainer = MenuScreen.build(self, 40)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var line: Dictionary = LineBook.pick(&"stage-cleared", rng)
	MenuScreen.heading(box, str(line.get("text", "")), HEADING_SIZE)
	var row: HBoxContainer = MenuScreen.row(box, 32)
	var first: BlessingCard = null
	for c in options:
		var card: BlessingCard = BlessingCard.new()
		card.setup(c as Dictionary)
		card.pressed.connect(_on_pick.bind(card))
		row.add_child(card)
		if first == null:
			first = card
	if first != null:
		first.grab_focus()


func _on_pick(card: BlessingCard) -> void:
	blessing_chosen.emit(card.card_id)
