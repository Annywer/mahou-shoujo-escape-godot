extends SceneTree

const Loot := preload("res://factory_loot.gd")
const Item := Loot.Item
const Progress := preload("res://player/escape_progress.gd")
const Inventory := Progress.Inventory
const Slots := preload("res://factory/save_slots.gd")
const Catalog := preload("res://factory/guide_catalog.gd")
const State := preload("res://factory/run_state.gd")
var failures := 0
var costs := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, label:String) -> void:
	if ok: return
	failures += 1
	if failures<8: push_error("Loot: "+label)

func inventory() -> void:
	var bag := Inventory.new()
	var slot := Inventory.Slot.LEFT_HAND
	var low := Item.Height.LOW
	var tape := Loot.recording(&"kick",2)
	check(bag.receive(tape,slot,low),"receive recording")
	check(not bag.receive(Loot.recording(&"punch",2),slot,low),"other skill")
	check(not bag.receive(Loot.recording(&"kick",1),slot,low),"other level")
	check(not bag.receive(Loot.document(2),slot,low),"document in recording stack")
	for i in 20: check(bag.receive(Loot.recording(&"kick",2),slot,low),"stack tape")
	check(tape.quantity==21 and tape.stack_members.size()==20 and tape.documents().is_empty(),"recording identity")
	bag.move_pocket_item(slot,Inventory.Slot.size(),low)
	bag.pocket_used.connect(func():costs+=1)
	bag.can_access_pocket = func(cost): return cost==0
	check(bag.receive(Loot.recording(&"kick",2),slot,low) and costs==1 and tape.quantity==22,"pocket stacking")
	check(bag.receive(Loot.recording(&"kick",2),slot,low,low,5) and costs==1 and tape.quantity==22,"no mana fallback")
	var other := Inventory.Slot.RIGHT_HAND
	for i in [0,2,4]:
		check(bag.receive(Loot.document(i),other,low),"mixed documents")
	var cargo := Progress.Cargo.new(bag,&"access_基地大门")
	check(cargo.tiers==[1,1,1] and cargo.score==6 and cargo.count==3,"only files pay")
	var categories := {}
	for row in Catalog.entries(Catalog.Page.ITEMS):
		categories[row.item.category()] = true
		check(row.facts.has("稀有度"),"rarity in guide")
	check(categories.size()==4,"catalog categories")
	for tier in range(1,4):
		var counts := [0,0,0]
		for roll in 100: counts[Loot.roll_rarity(tier,roll)-1]+=1
		check(counts==Loot.ODDS[tier-1],"odds boundaries")
		var lucky := [0,0,0]
		for roll in 100: lucky[Loot.roll_rarity(tier,roll,true)-1]+=1
		check(lucky==[counts[0]-5,counts[1],counts[2]+5],"lucky odds boundaries")

		for alert in [1,25,50,100]:
			for luck in [false,true]:
				var outcomes := [0,0,0]
				for roll in 10000:
					outcomes[Loot.roll_rarity(tier,roll/100.0,luck,alert)-1]+=1
				var base := lucky if luck else counts
				check(outcomes==[100*base[0]-6*alert,100*base[1]+4*alert,100*base[2]+2*alert],"media odds per initial alert")

func sweep(stage, revision: int) -> void:
	var expected := {}
	for id in Loot.Skills.COMMON: expected[id] = Item.Rarity.COMMON
	if revision >= Loot.UNCOMMON_REVISION:
		for id in Loot.Skills.UNCOMMON: expected[id] = Item.Rarity.UNCOMMON
	if revision >= Loot.RARE_REVISION:
		for id in Loot.Skills.RARE: expected[id] = Item.Rarity.RARE
		check(expected.size()==Loot.RECORDINGS.size() and expected.has_all(Loot.RECORDINGS.keys()),"all skills assigned a recording rarity")
	var totals := [[0,0,0],[0,0,0],[0,0,0]]
	var no_rare := 0
	var videos := {}
	var required := {}
	for gate in stage.new_doors:
		required[gate.access_code if "access_code" in gate else gate.lock_kind] = true
	for box in stage.containers:
		if box.kind=="safe": required[box.door.lock_kind] = true
	for i in 500:
		seed(i)
		for box in stage.containers: box.loot.clear()
		# Replay the same rolls before the four fixed devices and optional bonus.
		Loot._fill_boxes(stage.containers,stage.card_rooms,revision,false)
		var lengths := {}
		var rolled_rare := false
		for box in stage.containers:
			lengths[box]=box.loot.size()
			for item in box.loot:
				if item.rarity==Item.Rarity.RARE: rolled_rare=true
			box.loot.clear()
		seed(i)
		var safe := Loot.populate(stage.containers,stage.card_rooms,revision)
		var devices := [0,0,0]
		var bonus := 0
		for box in stage.containers:
			var seen := false
			for extra in box.loot.slice(lengths[box]):
				if extra is Loot.Remote:
					check(not seen,"remote boxes must differ")
					seen=true
					devices[extra.rarity-1]+=1
				else:
					check(extra.rarity==Item.Rarity.RARE and (extra.document_id != &"" or (revision>=Loot.RARE_REVISION and extra.recording_id in Loot.Skills.RARE)),"bonus type")
					bonus+=1
			box.loot.resize(lengths[box])
		check(devices==[3,0,1],"remote count")
		check(bonus==int(not rolled_rare),"guarantee only on dry rolls")
		var keys := {}
		var rare := false
		# A random wire is identical to the guaranteed one. Only discount a leading
		# wire from a box with at least one other reward, preferring a three-item box.
		var start: Item
		var largest := 1
		for box in stage.containers:
			if box.room!="旧工具间" or box.kind=="safe": continue
			var head: Item = box.loot.front()
			if head.use_method!=Item.Binding.Method.PICK or head.maximum_uses!=1: continue
			var size: int = box.loot.filter(func(it): return not required.has(it.key_for)).size()
			if size>largest:
				start = head
				largest = size
		for box in stage.containers:
			var rewards := 0
			for item: Item in box.loot:
				if item.rarity==Item.Rarity.RARE: rare=true
				if item.is_room_key() or String(item.key_for).begins_with("safe_"):
					check(not keys.has(item.key_for),"duplicate credential")
					keys[item.key_for] = true
					check(item.key_for!=Loot.room_lock_id(box.room) and item.key_for!=stage.card_rooms.get(box.room),"self key")
					if item.key_for==stage.exit_gate.access_code: check(box==safe,"exit safe")
					elif String(item.key_for).begins_with("safe_"):
						check(box.kind!="safe" and not String(item.key_for).begins_with("safe_"+box.room+"_"),"safe loop")
					continue
				if item==start: continue
				rewards += 1
				totals[box.tier-1][item.rarity-1] += 1
				if item.recording_id:
					check(expected.get(item.recording_id)==item.rarity,"recording ID and rarity for layout %d" % revision)
					videos[item.recording_id] = true
			check(rewards in [1,2],"random slots %s %d roll %d" % [box.room,rewards,i])
		check(start and keys.size()==required.size() and keys.has_all(required.keys()),"required items")
		if not rare: no_rare+=1
	check(no_rare>0 and no_rare<500,"both guarantee branches")
	check(videos.has_all(expected.keys()),"all recordings for layout %d" % revision)
	for i in 3:
		var count:int=totals[i][0]+totals[i][1]+totals[i][2]
		if count==0: continue
		for j in 3:
			var p:float=Loot.ODDS[i][j]/100.0
			check(absf(totals[i][j]-count*p)<6*sqrt(count*p*(1-p)),"sample distribution")
	print("Layout ",revision,": 500 rolls on ",stage.containers.size()," containers: ",totals," bonus runs: ",no_rare)

func run() -> void:
	inventory()
	var play: String = ProjectSettings.get_setting_with_override("application/run/play_scene")
	for revision in [7,Loot.RARITY_REVISION,Loot.REMOTE_REVISION,Loot.SKILL_REVISION,Loot.UNCOMMON_REVISION,Loot.RARE_REVISION]:
		var stage = load(play).instantiate()
		stage.layout_revision = revision
		seed(893)
		root.add_child(stage)
		current_scene = stage
		await physics_frame
		var bag = stage.player.inventory
		var tape := Loot.recording(&"kick",2)
		bag.pockets[0] = tape
		bag._merge_stack(tape,Loot.recording(&"kick",2))
		var sensed = stage.perception._summarize([tape,Loot.recording(&"punch",2),Loot.recording(&"kick",3)])
		check(sensed.items.size()==3 and sensed.items[0].count==2,"sensed recording groups")
		var row = preload("res://container_contents.gd").item_row(tape.inventory_label(),tape.icon,tape.rarity)
		check(row.get_child(-1).text=="罕见","recording badge")
		row.free()
		var fingerprint := []
		for box in stage.containers: fingerprint.append(box.loot.map(func(item):return item.display_name))
		var data := State.capture(stage)
		data.erase("initial_alert") # Older runs have no bonus.
		check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"load")
		await scene_changed
		await physics_frame
		stage = current_scene
		check(not has_meta(&"load_error") and stage.layout_revision==revision,"layout version")
		var copy: Item = stage.player.inventory.pockets[0]
		check(copy.recording_id==&"kick" and copy.tier==2 and copy.quantity==2 and copy.stack_members[0].recording_id==copy.recording_id,"tape load")
		for i in stage.containers.size():
			check(fingerprint[i]==stage.containers[i].loot.map(func(item):return item.display_name),"stock replay")
		stage.reset_after_custody()
		check(copy.quantity==2 and stage.player.inventory.pockets[0]==copy,"custody retains recording stack")
		for box in stage.containers:
			check(not box.loot.has(copy) and not box.loot.has(copy.stack_members[0]),"no duplicated recording")
		if revision>=Loot.SKILL_REVISION: sweep(stage,revision)
		unload_current_scene()
		await process_frame
	await create_timer(0.6).timeout
	print("RARITY failures ",failures)
	quit(int(failures>0))
