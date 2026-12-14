extends RefCounted

const Body := preload("res://player/body_parts.gd")
const Binding := Body.Binding
const Balance := preload("res://player/balance_struggle.gd")
const Slip := Body.Slip
signal manual_effort
signal qte_started
signal qte_stamina_spent(amount: float)
signal forced_release(side: int)
signal qte_interrupted
const Inventory := preload("res://player/inventory.gd")
const Item := Inventory.Item
const WALL_SOURCE := Inventory.Slot.FEET + 1
const MAGIC_SOURCE := WALL_SOURCE + 1
var telekinesis
const TOOL_METHODS := [Binding.Method.CUT, Binding.Method.OIL, Binding.Method.KEY, Binding.Method.PICK]
enum Action { UNAVAILABLE, CHANNEL, TIMER, BALANCE, SLIP, TOOL }
const FINISH_SECONDS := 2.0
const FINISH_DRAIN := 3.0
const TOOL_SECONDS := [2.0, 2.8, 3.6, 4.4]

var actor: CharacterBody2D
var body: Body
var find_installation: Callable
var installation: Node2D:
	get: return find_installation.call() if find_installation.is_valid() else null
var target: Binding
var balance: Balance
var slip_round: Slip
var paying_qte_stamina := false
var slot: StringName
var method: Binding.Method
var _tool: Item
var _tool_source := -1
var _channel_oiled := false
var _channel_started := false
const PickTrial := preload("res://factory/lockpick_trial.gd")
var picking := false
var _muscle_used := false
var progress := 0.0
var elapsed: float:
	get: return progress * duration
var _base_duration := 0.0
var duration: float:
	get:
		var seconds: float = TOOL_SECONDS[body.impairment_at(slot)] if _tool else _base_duration
		return seconds * actor.action_time_factor() * (actor.tool_time_factor(_tool) if _tool else 1.0)

func _init(player: CharacterBody2D, parts: Body) -> void:
	actor = player
	body = parts
	body.equipment_changed.connect(_refresh_balance_region)

func _refresh_balance_region() -> void:
	if balance:
		balance.other_region_levels = body.other_restraint_levels(slot)

func can_untie(point: StringName) -> bool:
	var item := reachable_fastening(point)
	return item != null and item.allows(Binding.Method.UNTIE)

func reachable_fastening(point: StringName) -> Binding:
	var item := body.binding_at(point)
	if body.covered_by_armbinder(point) or not item or not item.has_hand_fastening or not _hand_reaches(point):
		return null
	return item if body.arm_grade == 0 or item.kind in [Binding.Kind.BELT, Binding.Kind.FINE_BELT, Binding.Kind.HIGH_HEELS] else null

func _hand_reaches(point: StringName) -> bool:
	var grade := body.arm_grade
	if grade == 0:
		return true
	if grade > 2 or actor.posture == actor.Posture.SUPINE:
		return false
	match point:
		&"thigh_root": return true
		&"mid_thigh": return grade == 1
		&"ankle", &"sole", &"toes", &"footwear": return actor.posture == actor.Posture.SITTING
	return false

func tool_at(point: StringName, source: int) -> Item:
	if actor.locked or target:
		return null
	var binding := body.binding_at(point)
	return _reachable_tool(point, source, binding) if binding else null

func _reachable_tool(point: StringName, source: int, binding: Binding) -> Item:
	if body.covered_by_armbinder(point):
		return null
	if source == MAGIC_SOURCE:
		return _tool if _tool and telekinesis.available(_tool, point) else null
	if source == WALL_SOURCE:
		var site := installation
		var installed: Item = site.tool_at(actor, point) if site else null
		return installed if installed and installed.can_use_on(binding) else null
	if not Inventory.is_hand(source) or not actor.inventory.slot_enabled(source):
		return null
	var tool: Item = actor.inventory.item_at(source)
	if not tool or not tool.can_use_on(binding):
		return null
	if point in [&"wrist", &"palm", &"fingers"]:
		return tool
	return tool if _hand_reaches(point) else null

func tool_sources(point: StringName) -> Dictionary[int, Item]:
	var sources: Dictionary[int, Item] = {}
	for source: int in [Inventory.Slot.LEFT_HAND, Inventory.Slot.RIGHT_HAND, WALL_SOURCE]:
		var tool := tool_at(point, source)
		if tool:
			sources[source] = tool
	return sources

func _body_action(point: StringName, item: Binding, way: Binding.Method, allow_current := false) -> Action:
	var busy := target != null and not (allow_current and target == item and point == slot)
	if actor.locked or busy or not item:
		return Action.UNAVAILABLE
	if way == Binding.Method.UNTIE:
		return Action.TIMER if can_untie(point) else Action.UNAVAILABLE
	if way == Binding.Method.STRUGGLE and item.struggle_damage_limit(actor.struggle_strength_at(point)) <= 0.0:
		return Action.UNAVAILABLE
	if way not in [Binding.Method.STRUGGLE, Binding.Method.SLIP] or not body.allows_active(item, way, actor.dexterity_at(point)) or actor.stamina <= 0.0:
		return Action.UNAVAILABLE
	if item.state(way) >= Binding.State.LOOSE:
		return Action.CHANNEL
	return Action.BALANCE if way == Binding.Method.STRUGGLE else Action.SLIP

func _tool_for(point: StringName, source: int, way: Binding.Method) -> Item:
	var tool := tool_at(point, source)
	return tool if tool and tool.use_method == way else null

func can_choose_qte_method(point: StringName, way: Binding.Method) -> bool:
	return _body_action(point, body.binding_at(point), way, balance != null or slip_round != null) != Action.UNAVAILABLE

func can_start(point: StringName, way: Binding.Method, source := -1) -> bool:
	if way in TOOL_METHODS:
		return _tool_for(point, source, way) != null
	return _body_action(point, body.binding_at(point), way) != Action.UNAVAILABLE

func start_remote(point: StringName, tool: Item) -> bool:
	if target or actor.locked or not telekinesis.available(tool, point):
		return false
	_tool = tool
	if start(point, tool.use_method, MAGIC_SOURCE):
		return true
	_tool = null
	return false

func start(point: StringName, way: Binding.Method, source := -1) -> bool:
	var item := body.binding_at(point)
	var action: Action
	if way in TOOL_METHODS:
		var tool := _tool_for(point, source, way)
		if not tool:
			return false
		_tool = tool
		_tool_source = source
		action = Action.TOOL
	else:
		action = _body_action(point, item, way)
		if action == Action.UNAVAILABLE:
			return false
	if way == Binding.Method.STRUGGLE and actor.muscle_uses > 0:
		actor.muscle_active = true
		_muscle_used = false
	actor.voluntary_action.emit()
	slot = point
	method = way
	target = item
	if action not in [Action.BALANCE, Action.SLIP]:
		manual_effort.emit()
	match action:
		Action.BALANCE:
			bind_balance(Balance.new(item, actor.struggle_strength_at(point), randi(), item.action_dexterity(actor.dexterity_at(point))))
			_refresh_balance_region()
			balance.hold_factor = actor.action_time_factor()
			qte_started.emit()
		Action.SLIP:
			bind_slip(Slip.new(item, item.action_dexterity(actor.dexterity_at(point))))
			slip_round.hold_factor = actor.attribute_time_factor(slip_round.dexterity)
			qte_started.emit()
		Action.CHANNEL:
			_channel_oiled = way == Binding.Method.SLIP and item.oiled_slips > 0
			progress = 1.0 - item.remaining_ratio(way) / Binding.LOOSE_RATIO
		Action.TIMER:
			_base_duration = FINISH_SECONDS * maxi(1, body.occupied_neighbors(point, way).size())
	return true

func bind_balance(game: Balance) -> void:
	balance = game
	balance.zone_scored.connect(_resolve_struggle_zone)

func bind_slip(game: Slip) -> void:
	slip_round = game
	slip_round.stroke_resolved.connect(_resolve_slip)

func _use_muscle() -> void:
	if actor.muscle_active and not _muscle_used:
		actor.muscle_uses -= 1
		_muscle_used = true

func cancel() -> void:
	picking = false
	actor.muscle_active = false
	if slip_round:
		slip_round.stroke_resolved.disconnect(_resolve_slip)
		slip_round = null
	if balance:
		balance.zone_scored.disconnect(_resolve_struggle_zone)
		balance = null
	_tool = null
	_tool_source = -1
	_channel_oiled = false
	_channel_started = false
	target = null
	slot = &""
	progress = 0.0
	_base_duration = 0.0

func advance(delta: float) -> void:
	if not target or delta <= 0.0:
		return
	if actor.locked or body.binding_at(slot) != target or (target.gear and not body.allows_active(target, method, actor.dexterity_at(slot))):
		cancel()
		return
	if slip_round:
		if not body.allows_active(target, Binding.Method.SLIP, actor.dexterity_at(slot)):
			cancel()
			return
		var dex := target.action_dexterity(actor.dexterity_at(slot))
		if slip_round.dexterity != dex:
			slip_round.set_dexterity(dex)
		if slip_round.finished():
			cancel()
			return
		slip_round.refresh_stage()
		slip_round.hold_factor = actor.attribute_time_factor(slip_round.dexterity)
		if slip_round.needs_frame():
			_pay_qte(slip_round.advance(delta, actor.stamina_budget()))
		return
	if balance:
		var force: int = actor.struggle_strength_at(slot)
		if target.struggle_damage_limit(force) <= 0.0:
			finish_balance()
			return
		var dex := target.action_dexterity(actor.dexterity_at(slot))
		if balance.strength != force or balance.dexterity != dex:
			balance.set_attributes(force, dex)
		balance.hold_factor = actor.action_time_factor()
		if balance.held[0] or balance.held[1]:
			_use_muscle()
		_pay_qte(balance.advance(delta, actor.stamina_budget()))
		if not balance:
			return
		if actor.stamina <= 0.0:
			balance.phase = Balance.Phase.FINISHED
		if balance.phase == Balance.Phase.FINISHED:
			finish_balance()
		return
	if _tool:
		if _reachable_tool(slot, _tool_source, target) != _tool or _tool.use_method != method:
			cancel()
		elif method==Binding.Method.PICK:
			if not picking:
				begin_pick()
		elif _advance_bar(delta, duration):
			_finish_tool()
		return
	if method == Binding.Method.UNTIE:
		if not can_untie(slot):
			cancel()
		elif _advance_bar(delta, duration):
			var point := slot
			cancel()
			actor.action_resolved.emit(body.take_off(point))
		return
	if _body_action(slot, target, method, true) != Action.CHANNEL:
		cancel()
		return
	var item := target
	var point := slot
	var time_factor: float = actor.attribute_time_factor(target.action_dexterity(actor.dexterity_at(point))) if method == Binding.Method.SLIP else actor.action_time_factor()
	var funded := minf(delta, actor.stamina_budget() / FINISH_DRAIN)
	if funded > 0.0:
		_use_muscle()
	var used := body.advance_loose_escape(point, method, actor.struggle_strength_at, actor.dexterity_at,
			funded / time_factor, can_untie(point), _channel_oiled, not _channel_started)
	_channel_started = target == item and used > 0.0
	actor.spend_stamina(used * time_factor * FINISH_DRAIN)
	if body.binding_at(point) != item:
		if target == item:
			cancel()
		actor.action_resolved.emit(true)
	elif target == item:
		if actor.stamina <= 0.0 or _body_action(point, item, method, true) != Action.CHANNEL:
			cancel()
		else:
			progress = 1.0 - item.remaining_ratio(method) / Binding.LOOSE_RATIO

func _advance_bar(delta: float, seconds: float) -> bool:
	progress = minf(1.0, progress + delta / seconds)
	return is_equal_approx(progress, 1.0)

func begin_pick(saved := {}) -> void:
	picking = true
	PickTrial.begin(actor, target, actor.tool_time_factor(_tool), _pick_result.bind(target, _tool), slot, saved)

func _pick_result(result:int, original:Binding, tool:Item)->void:
	if not picking or target!=original or _tool!=tool:return
	if body.binding_at(slot)!=original or _reachable_tool(slot,_tool_source,original)!=tool:
		cancel()
	elif result==PickTrial.Result.OPEN:
		_finish_tool()
	else:
		var source:=_tool_source
		cancel()
		if result==PickTrial.Result.BROKEN:
			_spend_tool(source, tool)
			actor.action_reported.emit("开锁失败", &"blocked")
		else:
			actor.action_reported.emit("取消开锁", &"info")
		actor.action_resolved.emit(false)

func _spend_tool(source: int, tool: Item) -> void:
	if source == MAGIC_SOURCE:
		telekinesis.spend(tool)
	elif source == WALL_SOURCE:
		tool.use_once()
		installation.tool_used()
	else:
		actor.inventory.use_held(source)

func _finish_tool() -> void:
	var tool := _tool
	var source := _tool_source
	var point := slot
	var way := method
	var scale := 0.5 if Inventory.is_hand(source) and actor.inventory.hand_capacity == 1 else 1.0
	var fraction := tool.effect_fraction * scale
	cancel()
	_spend_tool(source, tool)
	if way in [Binding.Method.KEY, Binding.Method.PICK]:
		body.unlock(point)
	else:
		body.apply_tool(point, way, fraction)
	actor.action_resolved.emit(true)

func finish_balance() -> void:
	if not balance:
		return
	balance.phase = Balance.Phase.FINISHED
	cancel()

func _resolve_struggle_zone() -> void:
	var game := balance
	_resolve_escape(slot, method, game)
	if balance != game or body.binding_at(slot) != target or target.struggle_damage_limit(actor.struggle_strength_at(slot)) <= 0.0:
		game.phase = Balance.Phase.FINISHED

func _resolve_escape(point: StringName, way: Binding.Method, result: Balance = null, grade := Slip.Grade.CLEAN) -> bool:
	var hand_assisted := way == Binding.Method.STRUGGLE and can_untie(point)
	return body.resolve_escape(point, way, actor.struggle_strength_at, actor.dexterity_at, result, grade, hand_assisted)

func _pay_qte(cost: float) -> void:
	# Resource changes from this payment are emitted synchronously, including interruptions.
	paying_qte_stamina = true
	var paid: float = actor.spend_stamina(cost)
	paying_qte_stamina = false
	if paid > 0.0:
		qte_stamina_spent.emit(paid)
	var chance: float = actor.pleasure.release_chance(paid)
	if chance <= 0.0 or actor.locked or actor.pleasure.rng.randf() >= chance:
		return
	var game: Variant = balance if balance else slip_round
	if not game or (balance and balance.phase == Balance.Phase.FINISHED) or (slip_round and slip_round.finished()):
		return
	if not game.held.has(true):
		return
	for side in 2:
		if game.held[side]:
			game.press(side, false)
			forced_release.emit(side)
	qte_interrupted.emit()

func _resolve_slip(grade: Slip.Grade) -> void:
	if body.binding_at(slot) != target or not target or slip_round.finished():
		cancel()
		return
	_resolve_escape(slot, method, null, grade)
