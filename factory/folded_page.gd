extends StyleBoxFlat

var blush := 0.0:
	set(amount):
		blush = amount
		border_color = Color("#626c8a").lerp(Color("#cd9ab9"), amount)
		bg_color = Color("#22263c").lerp(Color("#443249"), amount * 0.6)

func _init() -> void:
	blush = 0.0
	set_corner_radius_all(7)
	set_border_width_all(1)
	shadow_color = Color("#070a177a")
	shadow_size = 10
	shadow_offset = Vector2(0, 5)
	set_content_margin(SIDE_LEFT, 20)
	set_content_margin(SIDE_RIGHT, 20)
	set_content_margin(SIDE_TOP, 18)
	set_content_margin(SIDE_BOTTOM, 18)
