@tool
extends "res://factory/hinged_door.gd"

const Item := preload("res://items/item.gd")
const Shelf := preload("res://factory/shelf_pickup.gd")
const LockerArt := preload("res://factory/art/locker.webp")
const ShelfArt := preload("res://factory/art/locker_shelf.webp")
const PanelArt := preload("res://factory/art/locker_leaf.webp")
const FOOTPRINT := Vector2(36, 22)
const FRAME := 1.0
const HINGE := FOOTPRINT * 0.5 - Vector2(FRAME, FRAME)
const LENGTH := FOOTPRINT.x - 2.0 * FRAME
const THICKNESS := 1.65
const HANDLE_RADIUS := LENGTH - 4.0
const HANDLE_CENTER := Vector2(-HANDLE_RADIUS, 0.45)

@export var initial_item: Item
@onready var shelf: Shelf = $Shelf

func _init() -> void:
	hinge = HINGE
	leaf_size = Vector2(LENGTH, THICKNESS)
	handle_center = HANDLE_CENTER
	leaf_art = PanelArt

func survey_bounds() -> Rect2:
	return super().merge(global_transform * Rect2(-FOOTPRINT * 0.5, FOOTPRINT))

func _ready() -> void:
	pick_bounds = Rect2(-FOOTPRINT * 0.5, FOOTPRINT)
	if Engine.is_editor_hint():
		return
	if initial_item:
		shelf.stock(initial_item, Item.Height.MEDIUM)
	var solid := CollisionShape2D.new()
	solid.shape = Footprints.shape_for(LockerArt, FOOTPRINT)
	add_child(solid)

	super()
	open_changed.connect(shelf.refresh)

func _draw() -> void:
	var case := Rect2(-FOOTPRINT * 0.5, FOOTPRINT)
	var panel := Rect2(-LENGTH, -THICKNESS * 0.5, LENGTH, THICKNESS)
	if visual_panel:
		draw_texture_rect(preload("res://pixel_top/storage/locker-tall.png"),case,false)
		draw_set_transform(HINGE,-angle)
		draw_texture_rect(visual_panel,panel,false)
		draw_texture_rect(visual_handle,Rect2(handle_center-Vector2(3,1.25),Vector2(6,2.5)),false)
		draw_set_transform(Vector2.ZERO)
		return
	Shadow.paint(self, case.grow(-0.5), 1.0)
	Shadow.paint(self, panel, 0.85, HINGE, -angle)
	draw_texture_rect(LockerArt, case, false)
	if opened:
		var recess := Rect2(-FOOTPRINT.x * 0.5 + 2.4, -3.6, FOOTPRINT.x - 4.8, 12.9)
		draw_texture_rect(ShelfArt, recess, false)
	draw_set_transform(HINGE, -angle)
	draw_texture_rect(PanelArt, panel, false)
	draw_set_transform(Vector2.ZERO)
