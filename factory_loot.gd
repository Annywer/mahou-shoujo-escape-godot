extends RefCounted

const Item = preload("res://items/item.gd")
const Fixture = preload("res://search_fixture.gd")
const Wire = preload("res://items/slender_wire.tres")
const Saw = preload("res://items/rusty_saw.tres")
const Knife = preload("res://items/sharp_knife.tres")
const Oil = preload("res://items/squeeze_oil.tres")
const Card = preload("res://items/exit_keycard.tres")
const Key = preload("res://items/cell_door_key.tres")
const BindingKey = preload("res://items/restraint_key.tres")
const Paper = preload("res://items/paper.svg")
const Shears = preload("res://items/shears.svg")

# Template, name, uses, effect, time, eligible rooms.
const TOOLS = [
	[Saw,"生锈的锯条",3,.05,1.,["旧工具间","旧件间","退件库"]],
	[Knife,"剪刀",5,.05,1.,["包装杂物间","发货间","员工休息室"]],
	[Wire,"细长的铁丝",1,0.,4.,["旧工具间","旧件间","退件库"]],
	[Oil,"小袋润滑油",1,.1,1.,["零件库","暂存间","清洁杂物间"]],
	[Knife,"锋利的小刀",10,.1,1.,["旧工具间","零件库","机体装配间"]],
	[Oil,"挤压型润滑油",3,.1,1.,["机体装配间","机体测试间","束具加工间"]],
	[Knife,"裁皮剪",8,.15,1.,["束具加工间","试制间"]],
	[Wire,"开锁工具组",3,0.,2.,["试制间","整机测试间"]]]
const VARIANT_MODELS = {
	1: preload("res://pixel_top/models/scissors.glb"),
	3: preload("res://pixel_top/models/oil-pouch.glb"),
	6: preload("res://pixel_top/models/leather-shears.glb"),
	7: preload("res://pixel_top/models/pick-kit.glb")
}
const FILES = [
	[&"packing","装箱单",["包装杂物间","暂存间","发货间"]],
	[&"returns","退件单",["退件库","旧件间"]],
	[&"test","机体测试记录",["机体测试间","整机测试间"]],
	[&"inspection","锁扣检验单",["束具加工间","试制间"]],
	[&"drone","无人机装配图",["机体装配间","档案室"]],
	[&"latch","锁扣设计图",["试制间","档案室"]]]

static func tool(index:int)->Item:
	var spec:Array=TOOLS[index]
	var item:Item=spec[0].duplicate()
	if VARIANT_MODELS.has(index):
		item.inspection_note=""
		item.inspect_model=VARIANT_MODELS[index]
		item.pixel_inspection=true
	item.display_name=spec[1]
	item.tier=1 if index<4 else (2 if index<6 else 3)
	item.maximum_uses=spec[2]
	item.effect_fraction=spec[3]
	item.use_time_factor=spec[4]
	if index in [1,6]: item.icon=Shears
	return item

static func document(index:int)->Item:
	var item:=Item.new()
	item.tier=1+floori(index/2.)
	item.document_id=FILES[index][0]
	item.display_name=FILES[index][1]
	item.icon=Paper
	item.inspect_model=load("res://pixel_top/models/doc-%s.glb" % item.document_id)
	item.pixel_inspection=true
	item.installable=false
	return item

static func place(bins:Array, item:Item, eligible:Array, excluded:Array=[])->Fixture:
	var best:Fixture
	for bin:Fixture in bins:
		if (not eligible.is_empty() and bin.room not in eligible) or bin.room in excluded:continue
		if not best or bin.loot.size()<best.loot.size():best=bin
	assert(best != null)
	best.loot.append(item)
	return best

static func restraint_key()->Item:
	var key:Item=BindingKey.duplicate()
	key.tier=2
	return key

static func access_card(room:String,code:StringName)->Item:
	var card:Item=Card.duplicate()
	card.tier=3 if room=="东侧大门" else 2
	card.display_name=room+"钥匙卡"
	card.inspection_note=""
	card.key_for=code
	return card

static func populate(bins:Array, gates:Dictionary)->void:
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	var premium_files:=[4,5]
	premium_files.shuffle()
	for bin:Fixture in shuffled:
		if bin.tier==3:
			bin.loot.append(document(premium_files.pop_back()) if not premium_files.is_empty() else tool(7))
	for index:int in premium_files:place(shuffled,document(index),FILES[index][2])
	for index in [0,0,1,1,2,3]:place(shuffled,document(index),FILES[index][2])
	var blocked:=gates.keys()
	blocked.append("员工休息室")
	for room:String in gates:
		var excluded:=blocked.duplicate()
		for copy in randi_range(1,2):
			var card:=access_card(room,gates[room])
			excluded.append(place(shuffled,card,[],excluded).room)
	for i in randi_range(2,3):
		place(shuffled,restraint_key(),["束具加工间","试制间","退件库"])
	for i in [6,7]:place(shuffled,tool(i),TOOLS[i][5])
	var count:=0
	for bin:Fixture in shuffled:count+=bin.loot.size()
	var budget:=roundi(bins.size()*1.6)
	while count<budget or shuffled.any(func(bin):return bin.loot.is_empty()):
		var best:Fixture=shuffled[0]
		for bin:Fixture in shuffled:
			if bin.loot.size()<best.loot.size():best=bin
		var choices:Array=[]
		for i in 6:
			if best.room in TOOLS[i][5]:choices.append(i)
		if choices.is_empty():
			# Local paperwork also fills archive and laboratory shelves.
			var local:Array=[]
			for i in FILES.size():
				if best.room in FILES[i][2]:local.append(i)
			if local.is_empty():best.loot.append(tool(2))
			else:best.loot.append(document(local.pick_random()))
		else:best.loot.append(tool(choices.pick_random()))
		count+=1
	place_keys(shuffled,gates)
	var drops := bins.duplicate()
	drops.shuffle()
	for bin:Fixture in drops.slice(0,randi_range(3,5)):
		bin.loot.append(preload("res://items/shock_capsule.tres").duplicate())

static func room_lock_id(room:String)->StringName:
	return StringName("room_"+room)

static func key_for(label:String,lock_id:StringName)->Item:
	var key:Item=Key.duplicate()
	key.display_name=label+"钥匙"
	key.key_for=lock_id
	key.inspection_note=""
	return key

static func place_keys(bins:Array,gates:Dictionary)->void:
	const START:="旧工具间"
	var open_bins:Array=[]
	var next_rooms:Array[String]=[]
	var accessible:Array[String]=[START]
	for bin:Fixture in bins:
		if bin.kind!="safe":
			open_bins.append(bin)
		if bin.room!=START and not gates.has(bin.room) and bin.room not in next_rooms:
			next_rooms.append(bin.room)
	next_rooms.shuffle()
	for bin:Fixture in open_bins:
		if bin.room==START:
			bin.loot.push_front(tool(2))
			break
	for room:String in next_rooms:
		place(open_bins,key_for(room,room_lock_id(room)),accessible)
		accessible.append(room)
	place(open_bins,key_for(START,room_lock_id(START)),accessible,[START])
	for bin:Fixture in bins:
		if bin.kind=="safe":
			place(open_bins,key_for(bin.title(),bin.door.lock_kind),accessible,[bin.room])
