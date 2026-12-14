extends RefCounted

const Loot := preload("res://factory_loot.gd")
const Ground := preload("res://factory/ground_pickup.gd")
const Item := preload("res://items/item.gd")
const ShockCapsule := preload("res://items/shock_capsule.gd")
const Capsule := preload("res://items/shock_capsule.tres")

const AIRBORNE := ["_elapsed","_start","_landing","_direction","_at_side","_lift","_scatter","_throw_scale","_fall_height"]

# A document can belong to the original cabinet and a carried stack at once.
# Keep one ID per instance so confiscation and restocking still agree.
var pool: Array[Item] = [null]
var ids := {}
var box_indices := {}

func _init(stage) -> void:
	for i in stage.containers.size():
		var box = stage.containers[i]
		box_indices[box] = i
		for item in stage._initial_stock[box]:
			id(item)

func id(item: Item) -> int:
	if item == null:
		return 0
	if not ids.has(item):
		ids[item] = pool.size()
		pool.append(item)
	return ids[item]

func list(items: Array) -> Array:
	return items.map(id)

func resolve(numbers: Array) -> Array:
	return numbers.map(func(i): return pool[i])

func capture(stage) -> Dictionary:
	var inv = stage.player.inventory
	var data := {"held":list(inv._contents), "pockets":list(inv.pockets), "selected":inv.selected,
		"ground":[], "sites":[], "records":[]}
	for node in stage.get_node("GroundItems").get_children():
		if node.item and not node.is_queued_for_deletion():
			var drop := [id(node.item),node.global_position]
			if not node.settled:
				var flight := {}
				for field in AIRBORNE:
					flight[field] = node.get(field)
				drop.append(flight)
			data.ground.append(drop)
	for site in stage.crevices:
		data.sites.append([id(site.item),site.height])
	var i := 1
	while i < pool.size():
		var item := pool[i]
		data.records.append([item.uses_spent,item.quantity,item.height,list(item.merged_documents),item.key_for,
			item.tier,item.display_name,item is ShockCapsule])
		i += 1
	return data

func _extra(record: Array) -> Item:
	if record[7]:
		return Capsule.duplicate()
	var code: StringName = record[4]
	var item: Item
	if code == Loot.BindingKey.key_for:
		item = Loot.restraint_key()
	elif String(code).begins_with("access_"):
		item = Loot.access_card("",code)
	else:
		item = Loot.key_for("",code)
	item.tier = record[5]
	item.display_name = record[6]
	return item

func restore(stage, data: Dictionary) -> void:
	while pool.size() <= data.records.size():
		id(_extra(data.records[pool.size()-1]))
	for i in data.records.size():
		var item := pool[i+1]
		var row: Array = data.records[i]
		item.uses_spent = row[0]
		item.quantity = row[1]
		item.height = row[2]
		item.merged_documents.assign(resolve(row[3]))
	for row: Array in data.ground:
		var node := Ground.new()
		stage.get_node("GroundItems").add_child(node)
		node.global_position = row[1]
		node.item = pool[row[0]]
		node._support_height = stage.player.support_height_at
		if row.size() == 2:
			node._settle()
		else:
			node._owner_rid = stage.player.get_rid()
			for field in AIRBORNE:
				node.set(field,row[2][field])
		stage._register_ground(node)
	for i in data.sites.size():
		var site = stage.crevices[i]
		site.item = pool[data.sites[i][0]]
		site.height = data.sites[i][1]
		site.queue_redraw()
	var inv = stage.player.inventory
	inv._contents.assign(resolve(data.held))
	inv.pockets.assign(resolve(data.pockets))
	inv.selected = data.selected
	inv.feet_occupancy_changed.emit()
	inv.changed.emit()
