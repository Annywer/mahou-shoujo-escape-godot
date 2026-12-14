extends StyleBoxTexture

const Plates := [
	preload("res://factory/art/commands/rail_tech.png"),
	preload("res://factory/art/commands/rail_magic.png"),
	preload("res://factory/art/commands/rail_items.png")
]

func _init(kind := 0) -> void:
	texture = Plates[kind]
	texture_margin_left = 20
	texture_margin_right = 22
	texture_margin_top = 18
	texture_margin_bottom = 16
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		set_content_margin(side, 0)
