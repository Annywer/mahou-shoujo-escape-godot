extends "res://player/upper_rope_set.gd"

const StandingLayer := preload("res://factory/standing_layer.gd")

# Frame the head and hands in source pixels. Hair beyond this span can bleed
# off the sides of a narrow HUD without changing the figure's proportions.
const BACKS := [
	{"art":"japanese", "center":525, "span":554, "crown":0, "eyes":Vector4(388,332,504,321), "waist":958, "tape":608},
	{"art":"straight", "center":544, "span":552, "crown":0, "eyes":Vector4(427,305,546,323), "waist":1000, "tape":1136},
	{"art":"prayer", "center":527, "span":570, "crown":32, "eyes":Vector4(374,294,483,356), "waist":1104, "tape":424}
]
static var frames := {}
var from_equipment := false
var taped: bool
var chest: bool
var crotch: bool

func _init(face: Front, method: Back, level: int, tape: bool, chest_rope: bool, crotch_rope: bool) -> void:
	super(face, method, level)
	taped = tape
	chest = chest_rope
	crotch = crotch_rope

static func _frame(sheet: String, region: Rect2, origin: Vector2) -> AtlasTexture:
	# These static plates have unique dimensions and fixed registration for each region.
	if not frames.has(region):
		var frame := AtlasTexture.new()
		frame.atlas = load("res://factory/art/portrait_rope_" + sheet + ".png")
		frame.region = region
		frame.margin = Rect2(origin, StandingLayer.CANVAS - region.size)
		frames[region] = frame
	return frames[region]

func front_frame() -> AtlasTexture:
	var col := front * 3 + grade - 2
	var row := int(back == Back.STRAIGHT) + 2 * int(chest)
	# Keep eight texels for mip filtering. Both cuts land on the base mesh's
	# 24 px grid, so moving vertices meet the replacement plate exactly.
	return _frame("front", Rect2(col * 662, row * 544 + 8, 662, 528), Vector2(0, 408))

static func crotch_frame(level: int) -> AtlasTexture:
	return _frame("crotch", Rect2((level - 2) * 662, 0, 662, 400), Vector2(0, 784))

func set_rear(layer: StandingLayer) -> void:
	var pose: Dictionary = BACKS[back]
	var path := "res://factory/art/portrait_rope_back_" + str(pose.art)
	var mat := layer.surface.material as ShaderMaterial
	if not layer.texture or layer.texture.resource_path != path + ".png":
		layer.texture = load(path + ".png")
		layer.sync_art()
		mat.set_shader_parameter(&"patches", load(path + "_atlas.png"))
		mat.set_shader_parameter(&"eyes", pose.eyes)
		mat.set_shader_parameter(&"crown", float(pose.crown))
		mat.set_shader_parameter(&"waist", float(pose.waist))
		mat.set_shader_parameter(&"tape_top", float(pose.tape))
	mat.set_shader_parameter(&"rope_grade", grade)
	mat.set_shader_parameter(&"taped", taped)
