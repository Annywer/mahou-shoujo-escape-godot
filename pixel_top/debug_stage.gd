extends "res://factory/factory.gd"

const MODELS := {
	Detail.BED:"cot",Detail.WALL:"wall",Detail.CREVICE:"crevice",
	Detail.LOCKER:"locker-tall",Detail.OPEN_LOCKER:"locker-tall-open",
	Detail.KNOB:"hinged-panel",Detail.READER:"card-reader",Detail.RACK:"rack",
	Detail.CRATE:"crate",Detail.DRONE:"patrol-drone",Detail.BOX:"patrol-box"
}

const THUMBNAILS := {
	"cot":preload("res://pixel_top/furniture/cot.png"),
	"wall":preload("res://pixel_top/wall.png"),
	"rack":preload("res://pixel_top/rack.png"),
	"crate":preload("res://pixel_top/crate.png"),
	"locker-tall":preload("res://pixel_top/locker-tall.png"),
	"sliding-panel":preload("res://pixel_top/sliding-panel.png"),
	"hinged-panel":preload("res://pixel_top/hinged-panel.png"),
	"access-panel":preload("res://pixel_top/access-panel.png"),
	"card-reader":preload("res://pixel_top/card-reader.png")
}

func _ready()->void:
	super()
	$RoomSight.show_known_walls=true
	preload("res://pixel_top/door_art.gd").apply($Doors)
	bed.overhead_art=preload("res://pixel_top/furniture/cot.png")
	$Equipment/StorageRack.overhead_art=preload("res://pixel_top/rack.png")
	$Equipment/StorageCrate.overhead_art=preload("res://pixel_top/crate.png")
	locker.visual_panel=preload("res://pixel_top/storage/tall-leaf.png")
	locker.visual_handle=preload("res://pixel_top/storage/bar.png")
	for prop in [bed,locker,$Equipment/StorageRack,$Equipment/StorageCrate]:
		prop.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		prop.queue_redraw()

func describe_fixture(subject:Variant,inspect_contents:=true)->Array:
	var info:=super(subject,inspect_contents)
	if info.is_empty():return info
	var model:String=MODELS.get(info[2],"")
	if subject is AccessDoor:model="access-panel"
	elif info[2] in [Detail.DOOR,Detail.OPEN_DOOR]:model="sliding-panel"
	if model.is_empty():return info
	var result:=info.slice(0,4)
	if THUMBNAILS.has(model):result[2]=THUMBNAILS[model]
	if result.size()==3:result.append("")
	result.append("res://pixel_top/models/"+model+".glb")
	return result
