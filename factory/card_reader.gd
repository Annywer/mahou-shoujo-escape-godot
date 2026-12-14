@tool
extends Node2D

const Actor := preload("res://player/player.gd")
const ReaderArt := preload("res://factory/art/card_reader.png")
const FACE := Rect2(-5.0, -3.0, 10.0, 6.0)
const ART_RECT := Rect2(-8.5, -4.75, 17.0, 9.5)
var art_bounds:=ART_RECT
var visual_art: Texture2D
var progress := 0.0
var granted := false

func _enter_tree() -> void:
	add_to_group(&"survey_fixtures")

func survey_bounds() -> Rect2:
	return global_transform * FACE

func in_front(actor: Actor) -> bool:
	var local := to_local(actor.global_position)
	return local.y > 0.0 and local.length_squared() <= Actor.Footprint.CONTACT_REACH ** 2

func card_slot(actor: Actor, code: StringName) -> int:
	if not in_front(actor):
		return -1
	for slot: int in Actor.PICKUP_ORDER:
		var card := actor.inventory.item_at(slot)
		if not card or card.key_for != code or not actor.inventory.slot_enabled(slot):
			continue
		if actor.reaches_height(slot, Actor.Item.Height.HIGH, global_position):
			return slot
	return -1

func display(value: float, unlocked: bool) -> void:
	if is_equal_approx(value, progress) and granted == unlocked:
		return
	progress = value
	granted = unlocked
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(visual_art if visual_art else ReaderArt, art_bounds, false)
	var strip:=Rect2(-2.55,-2.4,5.1,.95)
	if art_bounds!=ART_RECT:
		strip=Rect2(-1.65,-1.15,3.3,.65)
	draw_rect(strip,Color("#1e313d"))
	if granted:
		draw_rect(strip, Color("#8ce5b5"))
	elif progress > 0.0:
		draw_rect(Rect2(strip.position,Vector2(strip.size.x*progress,strip.size.y)), Color("#8fe6eb"))
	else:
		draw_circle(strip.position+Vector2.ONE*strip.size.y*.5, strip.size.y*.54, Color("#ffb770"), true, -1, true)
