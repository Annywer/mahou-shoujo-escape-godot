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
const RecordingIcon = preload("res://items/recording.svg")
const Capsule = preload("res://items/shock_capsule.tres")
const Remote := preload("res://items/remote.gd")
const RARITY_REVISION := 8
const REMOTE_REVISION := 9
const SKILL_REVISION := 10
const UNCOMMON_REVISION := 11
const RARE_REVISION := 12
const GARTER_REVISION := 13
const Skills := preload("res://player/skills.gd")
const RECORDINGS := Skills.NAMES
const LEGACY_RECORDINGS := {&"punch":"近身打", &"kick":"飞踢"}
# Per random slot, in percent. Mandatory credentials and the starting wire are separate.
const MEDIA_END := 35 # First 12% recordings, next 23% documents.
const ODDS := [[80,19,1], [55,40,5], [30,55,15]]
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

static func garter()->Item:
	var item:=Item.new()
	item.is_garter=true
	item.display_name="腿环"
	item.rarity=Item.Rarity.UNCOMMON
	item.tier=2
	item.icon=preload("res://items/garter.svg")
	item.installable=false
	item.reusable=true
	item.inspection_note="手持时可戴在空着的大腿根，提供两格收纳。被替换时，腿环和存放的物品会掉在脚边。"
	return item

static func tool(index:int)->Item:
	var spec:Array=TOOLS[index]
	var item:Item=spec[0].duplicate()
	if VARIANT_MODELS.has(index):
		item.inspection_note=""
		item.inspect_model=VARIANT_MODELS[index]
		item.pixel_inspection=true
	item.display_name=spec[1]
	item.tier=1 if index<4 else (2 if index<6 else 3)
	item.rarity=item.tier as Item.Rarity
	item.maximum_uses=spec[2]
	item.effect_fraction=spec[3]
	item.use_time_factor=spec[4]
	if index in [1,6]: item.icon=Shears
	return item

static func document(index:int)->Item:
	var item:=Item.new()
	item.tier=1+floori(index/2.)
	item.rarity=item.tier as Item.Rarity
	item.document_id=FILES[index][0]
	item.display_name=FILES[index][1]
	item.icon=Paper
	item.inspect_model=load("res://pixel_top/models/doc-%s.glb" % item.document_id)
	item.pixel_inspection=true
	item.installable=false
	return item

static func recording(skill:StringName,level:int)->Item:
	var item:=Item.new()
	item.recording_id=skill
	if RECORDINGS.has(skill): level=Skills.group(skill)+1
	item.tier=level
	item.rarity=level as Item.Rarity
	if RECORDINGS.has(skill):
		item.display_name="%s录像带" % RECORDINGS[skill]
		item.inspection_note="带出工厂后，学习或升级「%s」。" % RECORDINGS[skill]
	else:
		item.display_name="%s录像带·%d级" % [LEGACY_RECORDINGS[skill],level]
	item.icon=RecordingIcon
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

static func master_key()->Item:
	var key:=restraint_key()
	key.display_name="万能钥匙"
	key.key_for=&""
	key.tier=3
	key.rarity=Item.Rarity.RARE
	key.inspection_note="可打开一把门锁、保险柜锁或拘束具锁。"
	return key

static func enemy_key(rng:RandomNumberGenerator)->Item:
	return master_key() if rng.randf()<0.2 else restraint_key()

static func access_card(room:String,code:StringName)->Item:
	var card:Item=Card.duplicate()
	card.tier=3 if room in ["东侧大门","基地大门"] else 2
	card.display_name=room+"钥匙卡"
	card.inspection_note=""
	card.key_for=code
	return card

# Hundredths of a percentage point, taken from the common share.
static func media_bonus(initial_alert:int)->Vector2i:
	return Vector2i(4,2)*clampi(initial_alert,0,100)

static func roll_rarity(box_tier:int, roll:float, lucky:=false, media_alert:=0)->Item.Rarity:
	var odds:Array=ODDS[box_tier-1]
	var bonus:=media_bonus(media_alert)
	var draw:=roundi(roll*100)+(500 if lucky else 0)
	if draw<odds[0]*100-bonus.x-bonus.y: return Item.Rarity.COMMON
	if draw<(odds[0]+odds[1])*100-bonus.y: return Item.Rarity.UNCOMMON
	return Item.Rarity.RARE

# Prefer local stock within the chosen rarity. Never reroll the rarity for an empty local pool.
static func _local_index(room:String, specs:Array, first:int, end:int)->int:
	var local:=[]
	for i in range(first,end):
		if room in specs[i].back(): local.append(i)
	return randi_range(first,end-1) if local.is_empty() else local.pick_random()

static func _reward(room:String, rarity:Item.Rarity, roll:int, revision:int)->Item:
	if roll<12:
		if revision<SKILL_REVISION: return recording(LEGACY_RECORDINGS.keys().pick_random(),rarity)
		if revision>=RARE_REVISION and rarity==Item.Rarity.RARE: return recording(Skills.RARE.pick_random(),rarity)
		if rarity==Item.Rarity.COMMON: return recording(Skills.COMMON.pick_random(),rarity)
		if revision>=UNCOMMON_REVISION and rarity==Item.Rarity.UNCOMMON:
			return recording(Skills.UNCOMMON.pick_random(),rarity)
	if roll<MEDIA_END: return document(_local_index(room,FILES,2*rarity-2,2*rarity))
	if rarity==Item.Rarity.UNCOMMON:
		if roll<57: return Capsule.duplicate()
		if roll<74: return restraint_key()
		if revision>=GARTER_REVISION and roll<84: return garter()
	var start:int=[0,4,6][rarity-1]
	var end:int=[4,6,8][rarity-1]
	return tool(_local_index(room,TOOLS,start,end))

static func populate(bins:Array, gates:Dictionary, revision:=GARTER_REVISION, debug_card:=false, lucky:=false, initial_alert:=0)->Fixture:
	if revision<RARITY_REVISION:
		return _legacy_stock(bins,gates,revision<4,debug_card)
	var stock:=_fill_boxes(bins,gates,revision,debug_card,lucky,initial_alert)
	var shuffled:Array=stock.bins
	if revision>=REMOTE_REVISION:
		# Only random slot rolls count toward the rare guarantee.
		if not stock.has_rare:
			var box:=_weighted_box(shuffled,Item.Rarity.RARE)
			if (revision<SKILL_REVISION or revision>=RARE_REVISION) and randi()%2:
				var options:Array=Skills.RARE if revision>=RARE_REVISION else LEGACY_RECORDINGS.keys()
				box.loot.append(recording(options.pick_random(),3))
			else:
				box.loot.append(document(_local_index(box.room,FILES,4,6)))
		var candidates:=shuffled.duplicate()
		for i in 4:
			var remote:=Remote.new(i==0)
			if candidates.is_empty(): candidates=shuffled.duplicate()
			var box:=_weighted_box(candidates,remote.rarity)
			box.loot.append(remote)
			candidates.erase(box)
	return stock.exit_safe

static func _fill_boxes(bins:Array,gates:Dictionary,revision:int,debug_card:bool,lucky:=false,initial_alert:=0)->Dictionary:
	var has_rare:=false
	var exit_safe:Fixture
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	for box:Fixture in shuffled:
		if box.room=="监控室" and box.kind=="safe": exit_safe=box
		var count:=2 if randf()<0.6 else 1
		for i in count:
			# Keep the original draw order and integer rolls for old saves.
			var roll:=randi_range(0,9999)/100.0 if initial_alert>0 else float(randi_range(0,99))
			var category:=randi_range(0,99)
			var rarity:=roll_rarity(box.tier,roll,lucky and revision>=RARE_REVISION,initial_alert if category<MEDIA_END else 0)
			has_rare=has_rare or rarity==Item.Rarity.RARE
			box.loot.append(_reward(box.room,rarity,category,revision))
	# Preserve the key chain independently of slot rolls, even in a run with no rares.
	var blocked:=gates.keys()+["员工休息室"]
	for room:String in gates:
		if room=="基地大门":
			if not debug_card: exit_safe.loot.push_front(access_card(room,gates[room]))
		else:
			place(shuffled,access_card(room,gates[room]),[],blocked)
	place_keys(shuffled,gates)
	return {"has_rare":has_rare,"bins":shuffled,"exit_safe":exit_safe}

static func _weighted_box(bins:Array,rarity:Item.Rarity)->Fixture:
	var total:=0
	for box:Fixture in bins: total+=ODDS[box.tier-1][rarity-1]
	var roll:=randi_range(0,total-1)
	for box:Fixture in bins:
		roll-=ODDS[box.tier-1][rarity-1]
		if roll<0: return box
	return bins.back()

# Saves before revision 8 index their items, springs and hooks by the old random sequence.
static func _legacy_stock(bins:Array, gates:Dictionary, legacy:bool, debug_card:bool)->Fixture:
	var exit_safe:Fixture
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	var premium_files:=[4,5]
	premium_files.shuffle()
	for bin:Fixture in shuffled:
		if bin.room=="监控室" and bin.kind=="safe":
			exit_safe=bin
		if bin.tier==3:
			bin.loot.append(document(premium_files.pop_back()) if not premium_files.is_empty() else tool(7))
	for index:int in premium_files:place(shuffled,document(index),FILES[index][2])
	for index in [0,0,1,1,2,3]:place(shuffled,document(index),FILES[index][2])
	var blocked:=gates.keys()
	blocked.append("员工休息室")
	for room:String in gates:
		var excluded:=blocked.duplicate()
		# Older saves index their item records by the original seeded placement.
		if not legacy and debug_card and room in ["东侧大门","基地大门"]:continue
		for copy in (randi_range(1,2) if legacy else 1):
			var card:=access_card(room,gates[room])
			if room in ["东侧大门","基地大门"] and exit_safe:
				exit_safe.loot.push_front(card)
			else:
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
	return exit_safe

# Room credentials stay where they were left. Each other item has one owner,
# even when a stack member belongs to both the initial stock and a carried stack.
static func redistribute(stock:Dictionary, loose:Array, retained:Array, rng:RandomNumberGenerator)->void:
	var keep:Dictionary={}
	for item:Item in retained:
		if not item:continue
		keep[item]=true
		for file in item.stack_members:keep[file]=true
	var bins:=stock.keys()
	var pool:Dictionary={}
	for box:Fixture in bins:
		# Only the original stock is replenished. A summoned tool keeps its wear.
		for item:Item in stock[box]:
			if not keep.has(item):item.uses_spent=0
		for item:Item in stock[box]+box.loot:
			if not item.is_room_key():pool[item]=true
		box.loot=box.loot.filter(func(item):return item.is_room_key())
	for item:Item in loose:
		if not item.is_room_key():pool[item]=true
	var items:=pool.keys()
	var starter:=false
	for i in range(items.size()-1,-1,-1):
		var j:=rng.randi_range(0,i)
		var item:Item=items[j]
		items[j]=items[i]
		if keep.has(item):continue
		item.stack_members.clear()
		item.quantity=1
		item.height=Item.Height.LOW
		# Keep an escape tool accessible after the cell is locked again.
		var wire:=not starter and item.use_method==Item.Binding.Method.PICK and item.maximum_uses==1
		var safe_key:=String(item.key_for).begins_with("safe_")
		var chosen:Fixture
		var total:=0.0
		for box:Fixture in bins:
			if wire and (box.room!="旧工具间" or box.kind=="safe"):continue
			if safe_key and box.kind=="safe":continue
			var affinity:float=[8.0,2.0,1.0][absi(box.tier-item.rarity)]
			var weight:=affinity/pow(1.0+box.loot.size(),2)
			total+=weight
			if rng.randf()*total<weight:chosen=box
		chosen.loot.append(item)
		starter=starter or wire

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
