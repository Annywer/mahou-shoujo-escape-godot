extends HBoxContainer

const Style := preload("res://factory/interface_finish.gd")
const Reduced := Color("#ff9298")
const Raised := Color("#89dbab")
var amount: Label
var bonus: Label
var last_values := Vector3i(-1, -1, -1)

func _init(points := 19) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 2)
	amount = Style.label("", points, Color.WHITE)
	bonus = Style.label("", maxi(13, points - 3), Style.Highlight)
	for label in [amount, bonus]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	bonus.hide()

func display(personal: int, base: int, scene_bonus: int) -> void:
	var values := Vector3i(personal, base, scene_bonus)
	if values == last_values:
		return
	last_values = values
	amount.text = str(personal)
	var color := Color.WHITE
	if personal < base:
		color = Reduced
	elif personal > base:
		color = Raised
	amount.add_theme_color_override("font_color", color)
	bonus.visible = scene_bonus != 0
	bonus.text = "(%+d)" % scene_bonus if bonus.visible else ""
