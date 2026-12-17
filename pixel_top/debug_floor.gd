extends "res://pixel_top/floor.gd"

func _ready()->void:
	signage_font=ThemeDB.fallback_font
	_build_debug_layout()
	for room in ROOMS:
		_add_patch(room[2],room[0],room[0])
	_add_patch(HALL,"走廊","环廊")
	_add_patch(EXIT_LANDING,"出口","东侧出口")
	_apply_pixel_finishes()

func _add_patch(tiles:Rect2i,label:String,finish:String)->void:
	_register_patch({"area":Rect2(tiles.position*CELL,tiles.size*CELL),"name":label,"finish":finish})

func _draw()->void:
	if patches.is_empty():return
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	draw_rect(Rect2(view_bounds()).grow(BORDER),Color("#181e27"))
	for patch in patches:
		_draw_floor_patch(patch.area,patch.sheet,patch.period)
	_draw_room_edging()
	for room in ROOMS:
		_draw_threshold(room[2],room[1])
	for wall in walls:_paint_wall(self,wall)
	draw_set_transform(Vector2.ZERO)
	_draw_wall_connections(self)
