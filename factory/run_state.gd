extends RefCounted

const Round := preload("res://player/balance_struggle.gd")
const Slip := preload("res://player/slip_practice.gd")
const PickTrial := preload("res://factory/lockpick_trial.gd")
const Slots := preload("res://factory/save_slots.gd")
const Items := preload("res://factory/save_items.gd")
const Binding := preload("res://player/restraint.gd")
const Hinge := preload("res://factory/hinged_door.gd")
const Track := preload("res://cabinet_track.gd")
const Openable := preload("res://factory/openable.gd")
const ReaderDoor := preload("res://factory/access_door.gd")
const Bolt := preload("res://factory/magic_bolt.gd")
const FLIGHT := ["global_position","direction","charge","damage","_remaining","_trail"]
const Survey := preload("res://factory/save_survey.gd")

const VITALS := ["mana","mana_stored","mana_refill_limit","mana_clock","stamina","exhausted",
	"muscle_uses","blade_uses","invisible_left","jump_preparation","reverse_mode","_prefer_hop","_prefer_scoot","bounce_left"]
const MOTION := ["posture_target","posture_progress","_pending_posture","_hop_supported","_hop_sprinting","_travel_reported",
	"windup_elapsed","_hop_chain_started","_stick_grace_left"]
const BALANCE := ["added","idle","extra_letters","sequence","cursor","remaining"]
const HOLD := ["_hold_source","_hold_slot","_held_seconds","_nudging","_hold_relocates","_mouse_drag"]
const STEP := ["active","cooldown","phase","_direction","_distance","_travelled","_cost","_duration","_grounded"]
const BED_MOVE := ["transferring","elapsed","retreat","travel_direction"]
const TRANSFER := ["_transfer_source","transfer_destination","transfer_progress"]
const FIELD_ACTION := ["slot","method","progress","_base_duration","_tool_source","_channel_oiled","_channel_started","_muscle_used"]
const CAST := ["cast_progress","_cast_location","_cast_slot","bolt_charge"]
const TECHNIQUES := ["punch_left","kick_left","kick_duration","swing","swing_left","swing_angle","swing_reach","hand_side"]
const EFFECTS := ["value","_decay_wait","mark_left","lock_left","lock_duration","after_left","_next_after","calm_left","calm_rate"]
const WEAR := ["navy","dildo_gag","has_lock","max_durability","durability","slip_max_durability","slip_durability","oiled_slips"]
const UNIT := ["position","rotation","health","mode","stock","reload_left","sight_cooldown","reported_sighting","pursuing_decoy",
	"spotted_for","memory_left","last_seen","sound_origin","_look_time","_blocked_time","attack_wait",
	"down_left","down_duration","_tilt","_distance","flight_height"]
const SHIFT := ["_summon_left","_inspection_left","_hunt_active","_visit","_visit_time","_scan_decoy","_handover_left",
	"_last_count","_last_locks","_recovering","_resumed_while_exhausted"]

static func _take(obj, names: Array) -> Dictionary:
	var result := {}
	for field in names:
		result[field] = obj.get(field)
	return result

static func _put(obj, names: Array, values: Dictionary) -> void:
	for field in names:
		if values.has(field):
			obj.set(field,values[field])

static func blocked(stage) -> String:
	var p = stage.player
	var e = stage.get_node("PatrolEncounter")
	if stage.escaped:
		return "本局已结束"
	if p.being_escorted and not e._carrier:
		return "收押结束后可存档"
	return ""

static func capture(stage) -> Dictionary:
	var p = stage.player
	var book := Items.new(stage)
	var data := {"time":Time.get_datetime_string_from_system(false,true),"debug":stage.debug_factory,"id":p.build.progress.run_id,
		"room":stage.get_node("Floor").location_at(p.position),"seed":stage.run_seed,"prior":stage.prior_duct,"layout_revision":stage.layout_revision,
		"build":{"points":p.build.points,"sensitivity":p.build.sensitivity,"spells":[]}}
	for spell in p.build.loadout:
		data.build.spells.append(spell.resource_path)
	data.actor = _actor(p)
	data.world = _world(stage,book)
	data.items = book.capture(stage)
	if not p.crouch_pickup.is_empty() and p.inventory.selected == p.crouch_pickup.selected and book.ids.has(p.crouch_pickup.item):
		data.crouch_pickup = {"item":book.ids[p.crouch_pickup.item], "slot":p.crouch_pickup.slot}
	data.shift = _shift(stage,book)
	data.survey = Survey.capture(stage,book)
	var pick = stage.get_tree().get_first_node_in_group(&"active_lockpick")
	if pick:
		data.pick = _take(pick,PickTrial.FIELDS)
	var trial = stage.get_node("Overlay/Location/StruggleTrial")
	if trial.live and trial.shade.visible:
		var slip = trial.slip_board.trial
		var game = slip if slip else trial.round_state
		data.trial = {"slot":trial.target_slot,"sheet":trial.inspector.backdrop.visible,
			"slip":slip != null,"start":trial._slip_start,"rng":game._rng.state,
			"sources":trial.sources,"released":trial.released_until_up,
			"state":_take(game,Slots.SLIDE if slip else Slots.PULL)}
		if trial.binding != p.body.binding_at(trial.target_slot):
			data.trial.removed = _binding_state(trial.binding)
	if p.escape.target:
		data.action = _take(p.escape,FIELD_ACTION)
		data.action.muscle = p.muscle_active
		if pick and trial.inspector.backdrop.visible:
			data.action.sheet = true
		if p.escape._tool:
			data.action.tool = book.ids[p.escape._tool]
	if p.inventory.handle_slot >= 0:
		data.grip = {"door":stage.openables.find(stage._gripped_fixture()),"slot":p.inventory.handle_slot,
			"offset":p._contact_offset,"aim":p._grip_aim_rotation,"drag":p._drag_goal.is_valid()}
	if is_instance_valid(stage.hold_target) and not stage.hold_target.is_queued_for_deletion():
		data.hold = _take(stage,HOLD)
		if stage.hold_target is Openable:
			data.hold.door = stage.openables.find(stage.hold_target)
		else:
			data.hold.pickup = stage.pickups.find(stage.hold_target)
	if p.casting:
		data.cast = _take(p,CAST)
		data.cast.spell = p.casting.resource_path
		if p.casting_scene_unlock():
			data.cast.door = stage.openables.find(p.casting_fixture())
		elif p.casting == p.BOLT and is_instance_valid(p._cast_target):
			data.cast.target = stage.get_node("Patrols").get_children().find(p._cast_target)
	# Survey rows, traps and loadout collections still belong to the live scene.
	return data.duplicate(true)

# The build must be installed before the player and HUD enter the tree.
static func prepare(stage) -> void:
	var tree: SceneTree = stage.get_tree()
	if not tree.has_meta(Slots.PENDING):
		stage.get_node("Player").build.progress.run_id = Crypto.new().generate_random_bytes(16).hex_encode()
		stage.run_seed = randi()
		stage.prior_duct = tree.get_meta(&"last_tool_duct",[])
		return
	var data: Dictionary = tree.get_meta(Slots.PENDING)
	tree.remove_meta(Slots.PENDING)
	stage.resume_data = data
	stage.run_seed = data.seed
	stage.layout_revision = data.get("layout_revision",1)
	stage.prior_duct = data.prior
	var p = stage.get_node("Player")
	p.build.progress.run_id = data.id
	p.build.points = data.build.points
	p.build.sensitivity.assign(data.build.sensitivity)
	p.build.loadout.clear()
	for path in data.build.spells:
		for spell in p.Talents.OPTIONS:
			if spell.resource_path == path:
				p.build.equip(spell,true)

static func restore(stage) -> void:
	var data: Dictionary = stage.resume_data
	stage.resume_data = {}
	var book := Items.new(stage)
	if not _matches(stage,data,book):
		stage.get_tree().set_meta(&"load_error","存档与当前地图不匹配")
		stage.get_tree().change_scene_to_file.call_deferred("res://factory/title_screen.tscn")
		return
	_restore_actor(stage.player,data.actor)
	book.restore(stage,data.items)
	_restore_world(stage,book,data.world)
	_restore_shift(stage,data.shift)
	_restore_actions(stage,data,book)
	stage.camera.global_position = stage.player.global_position
	stage.camera.reset_smoothing()
	stage.camera.force_update_scroll()
	Survey.restore(stage,book,data.survey)
	stage._refresh_counter()
	stage.minimap.follow(stage.player.position,stage.player.marker.global_rotation)

# Rebind to the restored objects without replaying action requests or costs.
static func _restore_actions(stage, data: Dictionary, book: Items) -> void:
	var p = stage.player
	var sheet = stage.get_node("Overlay/Location/BodyInspector")
	if data.has("action"):
		var action: Dictionary = data.action
		sheet._select(action.slot)
		_put(p.escape,FIELD_ACTION,action)
		p.escape.target = p.body.binding_at(action.slot)
		p.escape._tool = book.pool[action.get("tool",0)]
		if p.escape._tool_source == p.escape.MAGIC_SOURCE:
			p.escape.telekinesis.restore_origin(stage, p.escape._tool)
		p.muscle_active = action.muscle
		if not data.has("trial"):
			if action.get("sheet",false):
				sheet.launcher.hide()
				sheet.backdrop.show()
			sheet.begin_field_read()
			sheet._refresh_selected()
	elif data.has("cast") and data.cast._cast_slot != &"":
		sheet._select(data.cast._cast_slot)
	var actor: Dictionary = data.actor
	_put(p,MOTION,actor.get("motion",{}))
	if data.has("crouch_pickup") and p.posture_target == p.Posture.CROUCHING:
		var request: Dictionary = data.crouch_pickup
		var id: int = request.get("item",0)
		if id > 0 and id < book.pool.size() and p.inventory.is_hand(p.inventory.selected):
			var item := book.pool[id]
			for box in stage.containers:
				if box.loot.has(item):
					p.crouch_pickup = {"target":box, "item":item, "slot":request.slot, "selected":p.inventory.selected}
					break
			if p.crouch_pickup.is_empty():
				for pickup in stage.pickups:
					if pickup.item == item:
						p.crouch_pickup = {"target":pickup, "item":item, "slot":request.slot, "selected":p.inventory.selected}
						break
	_put(p.step,STEP,actor.get("step",{}))
	if actor.has("bed_move"):
		_put(p.bed,BED_MOVE,actor.bed_move)
	if actor.has("transfer"):
		_put(p,TRANSFER,actor.transfer)
		p._transfer_outgoing = p.inventory.item_at(p._transfer_source)
		p._transfer_returning = p.inventory.item_at(p.transfer_destination)
	if data.has("grip"):
		var grip: Dictionary = data.grip
		var door = stage.openables[grip.door]
		door.attach_grip(p,grip.slot)
		p.marker.global_rotation = actor.heading
		p._contact_offset = grip.offset
		p._grip_aim_rotation = grip.aim
		if grip.drag:
			p.begin_handle_drag(door.pointer_destination,Vector2.ZERO,door.mouse_swivel)
			p._drag_needs_origin = true
	# Never synthesize a held key when loading from the title screen.
	if data.has("hold") and Input.is_action_pressed(data.hold._hold_source):
		var hold: Dictionary = data.hold
		var target = stage.openables[hold.door] if hold.has("door") else stage.pickups[hold.pickup]
		_put(stage,HOLD,hold)
		stage.hold_target = target
		stage._hold_item = stage._interaction_item(target,stage._hold_slot)
		var cue = stage._interaction_cue(target,stage._hold_slot,stage._nudging)
		stage.hold_notice_changed.emit(stage._interaction_line(target,stage._hold_slot,cue,false))
	if data.has("trial"):
		_restore_trial(stage,sheet,data.trial)
	if data.has("pick"):
		var pick: Dictionary = data.pick
		if pick.door_index >= 0:
			stage.begin_door_pick(stage.openables[pick.door_index],pick.tool_slot,pick)
		else:
			p.escape.begin_pick(pick)
	if not data.has("cast"):
		return
	var cast: Dictionary = data.cast
	for spell in [p.PERCEPTION,p.BOLT,p.UNLOCK] + p.build.loadout:
		if spell.resource_path == cast.spell:
			p.casting = spell
			break
	_put(p,CAST,cast)
	if cast.get("door",-1) >= 0:
		p._cast_target = stage.openables[cast.door]
	elif cast.get("target",-1) >= 0:
		p._cast_target = stage.get_node("Patrols").get_child(cast.target)
	elif p._cast_slot != &"":
		p._cast_target = p.body.binding_at(p._cast_slot)

# Reconnect scoring before the board listens. Restoring never starts or settles a new attempt.
static func _restore_trial(stage, sheet, saved: Dictionary) -> void:
	var trial = stage.get_node("Overlay/Location/StruggleTrial")
	var escape = stage.player.escape
	var item = _binding(saved.removed) if saved.has("removed") else stage.player.body.binding_at(saved.slot)
	if not escape.target:
		sheet._select(saved.slot)
	if saved.sheet:
		sheet.launcher.hide()
		sheet.backdrop.show()
	var state: Dictionary = saved.state
	if saved.slip:
		var slip := Slip.new(item,state.dexterity,0)
		_put(slip,Slots.SLIDE,state)
		slip._rng.state = saved.rng
		escape.bind_slip(slip)
		trial.present_round(saved.slot,item,null,slip)
		trial._slip_start = saved.start
	else:
		var game := Round.new(item,state.strength,0,state.dexterity)
		_put(game,Slots.PULL,state)
		game._rng.state = saved.rng
		if game.phase != Round.Phase.FINISHED:
			escape.bind_balance(game)
		trial.present_round(saved.slot,item,game,null)
	trial.sources = saved.sources
	trial.released_until_up = saved.released
	trial.resume_from_menu()

static func _matches(stage,data: Dictionary,book: Items) -> bool:
	var w: Dictionary = data.world
	if w.boxes.size() != stage.containers.size() or w.doors.size() != stage.openables.size() or w.springs.size() != stage.mana_springs.size():
		return false
	var memory = stage.get_node("RoomSight").memory
	if not memory.bounds.has_point(data.actor.position) or data.survey.rows.size() != memory.image.get_height():
		return false
	if data.items.records.size() < book.pool.size()-1 or data.items.sites.size() != stage.crevices.size() or w.vents.size() != stage.ducts.size():
		return false
	for i in w.boxes.size():
		if w.boxes[i].at != stage.containers[i].position or w.boxes[i].kind != stage.containers[i].kind:
			return false
	for i in w.springs.size():
		if w.springs[i][0] != stage.mana_springs[i].position:
			return false
	return true

static func _binding_state(item: Binding) -> Dictionary:
	var row := _take(item,WEAR)
	row.kind = item.kind
	row.level = item._practice_level
	row.advanced = item.advanced
	return row

static func _bindings(worn: Dictionary, active := {}) -> Dictionary:
	var result := {}
	for slot in worn:
		var item: Binding = worn[slot]
		if item.gear and slot != item.gear.covered[0]:
			continue
		var row := _binding_state(item)
		if active.has(item):
			row.timing = _take(active[item],["spent","elapsed"])
		result[slot] = row
	return result

static func _binding(row: Dictionary) -> Binding:
	var item := Binding.new(row.kind,row.level,row.advanced)
	_put(item,WEAR,row)
	return item

static func _actor(p) -> Dictionary:
	var data := {"position":p.global_position,"heading":p.marker.global_rotation,"posture":p.posture,
		"bed":p.bed.on_surface,"values":_take(p,VITALS),"effects":_take(p.pleasure,EFFECTS),
		"nipple_rings":p.body.nipple_rings,
		"wear":_bindings(p.body._worn,p.body.active_gear),"balance":_take(p.balance,BALANCE),
		"cooldowns":_take(p.techniques,TECHNIQUES),"step":_take(p.step,STEP),"motion":_take(p,MOTION),
		"rng":[p.spell_rng.state,p.pleasure.rng.state,p.balance.rng.state]}
	if p.transfer_destination >= 0:
		data.transfer = _take(p,TRANSFER)
	if p.bed.transferring:
		data.bed_move = _take(p.bed,BED_MOVE)
	return data

static func _restore_actor(p, data: Dictionary) -> void:
	var body = p.body
	body.nipple_rings = data.get("nipple_rings", false) == true
	body._worn.clear()
	body.active_gear.clear()
	body._timed_gear.clear()
	for slot in data.wear:
		var row: Dictionary = data.wear[slot]
		var item := _binding(row)
		body._install_binding(slot,item)
		if row.has("timing") and body.active_gear.has(item):
			_put(body.active_gear[item],["spent","elapsed"],row.timing)
	var sleeve = body.binding_at(&"armbinder")
	if sleeve:
		for point in body.BAND_SITES:
			if body.is_worn(point):
				sleeve.reinforcements.append(body.binding_at(point))
	body._refresh_equipment()
	p.marker.global_rotation = data.heading
	p.bed.on_surface = data.bed
	p.apply_fitted_posture(data.posture,data.position)
	p.pleasure.set_block_signals(true)
	_put(p.pleasure,EFFECTS,data.effects)
	p.pleasure.set_block_signals(false)
	p._last_stamina_limit = p.stamina_limit
	p.set_block_signals(true)
	_put(p,VITALS,data.values)
	p.set_block_signals(false)
	p.balance.set_block_signals(true)
	_put(p.balance,BALANCE,data.balance)
	p.balance.set_block_signals(false)
	_put(p.techniques,TECHNIQUES,data.cooldowns)
	p.spell_rng.state = data.rng[0]
	p.pleasure.rng.state = data.rng[1]
	p.balance.rng.state = data.rng[2]
	# Refresh bound meters without replaying resource gains or losses.
	p.stamina_changed.emit()
	p.mana_changed.emit(0.0)
	p.mana_storage_changed.emit()
	p.pleasure.value_changed.emit(0.0)
	p.pleasure.changed.emit()
	p.gait_changed.emit()

static func _door_offset(door) -> float:
	return door.angle if door is Hinge else (door.progress if door is Track else door.slide)

static func _world(stage,book: Items) -> Dictionary:
	var w := {"boxes":[],"doors":[],"springs":[],"vents":[],"total":stage.total,
		"trap_rng":stage.traps.rng.state,"drop_rng":stage.drop_rng.state,
		"traps":stage.traps.plates,"spent":stage.traps.spent,"previous":stage.traps._previous,"closing":[]}
	for box in stage.containers:
		w.boxes.append({"at":box.position,"kind":box.kind,"loot":book.list(box.loot),"searched":box.searched})
	for door in stage.openables:
		var row := {"lock":door.has_lock,"open":door.opened,"offset":_door_offset(door)}
		if door is ReaderDoor:
			row.reader = door.reader_state(stage.player)
		w.doors.append(row)
	for door in stage._pending_closures:
		w.closing.append(stage.openables.find(door))
	for spring in stage.mana_springs:
		if spring == stage.channel:
			w.channel = w.springs.size()
		w.springs.append([spring.position,spring.remaining])
	for vent in stage.ducts:
		w.vents.append(vent.hits)
	return w

static func _restore_world(stage,book: Items,w: Dictionary) -> void:
	stage.total = w.total
	for i in w.boxes.size():
		var box = stage.containers[i]
		box.loot.assign(book.resolve(w.boxes[i].loot))
		box.searched = w.boxes[i].searched
		box.queue_redraw()
	for i in w.doors.size():
		var door = stage.openables[i]
		var row: Dictionary = w.doors[i]
		door.has_lock = row.lock
		if door is ReaderDoor:
			door.restore_reader(row.reader,stage.player)
		if door.opened != row.open:
			# Restoring an open safe must not trigger a new alarm.
			door.set_block_signals(true)
			door.opened = row.open
			door.set_block_signals(false)
		if _door_offset(door) == row.offset:
			continue
		if door is Hinge:
			door.angle = row.offset
			door._leaf.transform = door._panel_transform(door.angle)
			door._leaf.force_update_transform()
			door.panel_moved.emit()
		elif door is Track:
			door.progress = row.offset
			door.panel_moved.emit()
		else:
			door.slide = row.offset
			door._update_panel()
		door.queue_redraw()
	for i in w.closing:
		stage._pending_closures.append(stage.openables[i])
	var channel: int = w.get("channel",-1)
	for i in w.springs.size():
		var spring = stage.mana_springs[i]
		if i == channel:
			stage.channel = spring
		spring.remaining = w.springs[i][1]
		spring.visible = spring.remaining > 0
		spring.set_process(spring.visible)
	for i in w.vents.size():
		stage.ducts[i].hits = w.vents[i]
		stage.ducts[i].queue_redraw()
	stage.traps.plates.assign(w.traps)
	stage.traps.spent.assign(w.spent)
	stage.traps._previous.assign(w.previous)
	stage.traps.rng.state = w.get("trap_rng",stage.traps.rng.state)
	stage.drop_rng.state = w.get("drop_rng",stage.drop_rng.state)
	stage.traps.queue_redraw()

static func _shift(stage,book: Items) -> Dictionary:
	var e = stage.get_node("PatrolEncounter")
	var units: Array = e.patrols.get_children()
	var data := {"alert":e.alert.value,"timers":_take(e,SHIFT),"rng":e.rng.state,
		"loadout":_bindings(e._last_loadout),"visitor":units.find(e._visitor),
		"dispatch":units.find(e._dispatch),"passages":{},"safes":[],"units":[],"bolts":[]}
	for door in e._passages:
		data.passages[stage.openables.find(door)] = e._passages[door]
	for box in e._opened_safes:
		data.safes.append(book.box_indices[box])
	for unit in units:
		var row := _take(unit,UNIT)
		row.kind = unit.kind
		row.reserve = e._reserve.has(unit)
		row.former = e._former_combatants.has(unit)
		if unit in e._pending_defeat:
			row.pending = true
		row.route = unit.circuit
		data.units.append(row)
	for node in stage.get_children():
		if node is Bolt and node._impact_left == 0.0 and not node.is_queued_for_deletion():
			var shot := _take(node,FLIGHT)
			shot.target = units.find(node.target) if is_instance_valid(node.target) else -1
			data.bolts.append(shot)
	if e._carrier:
		var escort := {"carrier":units.find(e._carrier),"phase":e._stage,"trail":e._trail,
			"fitting":e._fitting_slots,"passages":[],"route":[]}
		for door in e._escort_passages:
			escort.passages.append(stage.openables.find(door))
		for step in e._route:
			var waypoint := {"at":step.at}
			if step.has("door"):
				waypoint.door = stage.openables.find(step.door)
			escort.route.append(waypoint)
		data.escort = escort
	if e.decoy:
		data.decoy = {"at":e.decoy.global_position,"left":e.decoy_left,"count":e._decoy_count,"locks":e._decoy_locks}
	return data

static func _restore_shift(stage, data: Dictionary) -> void:
	var e = stage.get_node("PatrolEncounter")
	e.alert.value = data.alert
	_put(e,SHIFT,data.timers)
	for slot in data.loadout:
		e._last_loadout[slot] = _binding(data.loadout[slot])
	for i in data.safes:
		e._opened_safes[stage.containers[i]] = true
	for i in data.passages:
		e._passages[stage.openables[i]] = data.passages[i]
	if data.has("decoy"):
		e._place_decoy()
		e.decoy.global_position = data.decoy.at
		e.decoy_left = data.decoy.left
		e._decoy_count = data.decoy.count
		e._decoy_locks.assign(data.decoy.locks)
		e.decoy.update_projection(e.decoy_left,stage.player.global_position)
	if stage.player.invisible_left > 0:
		e._visibility_changed(true)
	for i in data.units.size():
		var row: Dictionary = data.units[i]
		var unit
		if i < e.patrols.get_child_count():
			unit = e.patrols.get_child(i)
			unit.apply_alert(e.alert.tier)
		else:
			unit = e._create_unit(row.kind)
		unit.assign_circuit(row.route,0)
		_put(unit,UNIT,row)
		unit._sync_collision()
		unit.queue_redraw()
		if row.reserve:
			e._reserve.append(unit)
		if row.former:
			e._former_combatants.append(unit)
		if row.get("pending",false):
			e._pending_defeat.append(unit)
		if i == data.dispatch:
			e._dispatch = unit
		if i == data.visitor:
			e._visitor = unit
	if data.has("escort"):
		# Arrival can already have committed the alert increase and confiscation.
		var escort: Dictionary = data.escort
		e.attach_carrier(e.patrols.get_child(escort.carrier))
		e._stage = escort.phase
		e._trail = escort.trail
		e._fitting_slots.assign(escort.fitting)
		for i in escort.passages:
			e._escort_passages.append(stage.openables[i])
		for step in escort.route:
			var waypoint := {"at":step.at}
			if step.has("door"):
				waypoint.door = stage.openables[step.door]
			e._route.append(waypoint)
		e.queue_redraw()
	for shot in data.get("bolts",[]):
		var bolt := Bolt.new()
		stage.add_child(bolt)
		_put(bolt,FLIGHT,shot)
		if shot.target >= 0:
			bolt.target = e.patrols.get_child(shot.target)
		bolt.resume_flight(stage.player,stage.get_node("Sight"))
	e.rng.state = data.rng
	e.alert_changed.emit()
