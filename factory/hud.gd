extends Control

const SpellReadout := preload("res://factory/spell_readout.gd")
const Actor := preload("res://player/player.gd")
const Factory := preload("res://factory/factory.gd")
const SearchFixture := preload("res://search_fixture.gd")
const FixtureArt := preload("res://factory/art/fixture_details.webp")
const ArtSize := Vector2i(480, 240)

@onready var factory: Factory = $"../.."
@onready var floor_plan = $"../../Floor"
@onready var player: Actor = $"../../Player"
@onready var input_device = $"../../InputDevice"
var console := preload("res://factory/command_panel.gd").new()
var room := ""
var _room_position := Vector2.INF
var _on_bed := false
var hero_voice := preload("res://factory/hero_voice.gd").new()
var ui_sounds := preload("res://factory/ui_sounds.gd").new()
var acquisition := preload("res://factory/acquisition_feedback.gd").new()
var event_log := preload("res://factory/event_log.gd").new()
const ActionFeed := preload("res://factory/action_feed.gd")
var action_feed := ActionFeed.new()
var sheet_feed := ActionFeed.new()
var value_feedback := preload("res://factory/value_feedback.gd").new()
var detail_window := preload("res://factory/detail_window.gd").new()
var nearby_lens: Button
var findings_lens: Button
var ui_font := preload("res://factory/art/fonts/body.otf")
var door_prompt := Label.new()
var pickup_list := ItemList.new()
var listed_pickups: Array[Factory.Pickup] = []
var hold_bar := ProgressBar.new()
var prompt_target: Node2D:
	get:
		return prompt_target if is_instance_valid(prompt_target) and not prompt_target.is_queued_for_deletion() else null
var nudge_prompt := Label.new()
var nudge_mouth := SpellReadout.PartMark.new(&"mouth")
var nudge_skin: StyleBoxFlat
var nudge_spell_skin: StyleBoxFlat
var info_panel := PanelContainer.new()
var info_title := Label.new()
var info_art:Variant
var info_summary := Label.new()
var height_badge := preload("res://factory/height_badge.gd").new()
var fixture_marks := preload("res://factory/fixture_marks.gd").new()
var info_picture := content_icon()
var facility_preview := preload("res://factory/facility_preview.gd").new()
var info_door_type := Label.new()
var crevice_actions := VBoxContainer.new()

func _ready() -> void:
	theme = Theme.new()
	theme.default_font = ui_font
	preload("res://factory/interface_finish.gd").configure(theme)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#1d2236f5")
	box.border_color = Color("#7986a8")
	box.set_border_width_all(1)
	box.set_corner_radius_all(3)
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	door_prompt.add_theme_stylebox_override("normal", box)
	door_prompt.add_theme_font_size_override("font_size", 15)
	door_prompt.add_theme_color_override("font_color", Color("#e8eafa"))
	door_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	door_prompt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	door_prompt.gui_input.connect(_prompt_input)
	add_child(door_prompt)
	move_child(door_prompt, 0)
	door_prompt.hide()
	_setup_pickup_list(box)
	for control: Control in [door_prompt, nudge_prompt, pickup_list]:
		control.gui_input.connect(_pickup_wheel.bind(control))
	hold_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold_bar.show_percentage = false
	hold_bar.max_value = 1.0
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#3a425c")
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("#b2b9fa")
	hold_bar.add_theme_stylebox_override("background", track)
	hold_bar.add_theme_stylebox_override("fill", fill)
	door_prompt.add_child(hold_bar)
	hold_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hold_bar.offset_top = 0
	hold_bar.offset_bottom = 4
	hold_bar.hide()
	info_panel.add_theme_stylebox_override("panel", box)
	info_panel.position = Vector2(20, 70)
	info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	info_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 5)
	info_title.add_theme_font_size_override("font_size", 16)
	info_title.add_theme_color_override("font_color", Color("#adc4ee"))
	var heading := HBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_constant_override("separation", 8)
	info_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_door_type.add_theme_font_size_override("font_size", 14)
	info_door_type.add_theme_color_override("font_color", Color("#bdc8df"))
	heading.add_child(info_title)
	heading.add_child(info_door_type)
	lines.add_child(heading)
	var summary_row := HBoxContainer.new()
	summary_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(summary_row)
	info_picture.custom_minimum_size=Vector2(78,54)
	summary_row.add_child(info_picture)
	facility_preview.custom_minimum_size = Vector2(86,62)
	facility_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary_row.add_child(facility_preview)
	info_summary.custom_minimum_size.x=140
	info_summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	info_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	info_summary.add_theme_font_size_override("font_size",14)
	var summary_column := VBoxContainer.new()
	summary_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	summary_row.add_child(summary_column)
	summary_column.add_child(info_summary)
	summary_column.add_child(height_badge)
	fixture_marks.mount(summary_row, lines)
	crevice_actions.add_theme_constant_override("separation", 6)
	lines.add_child(crevice_actions)
	crevice_actions.hide()
	info_panel.add_child(lines)
	add_child(info_panel)
	move_child(info_panel, 0)
	info_panel.hide()
	nudge_skin = box
	nudge_spell_skin = box.duplicate()
	nudge_spell_skin.content_margin_left += 21
	nudge_prompt.add_theme_stylebox_override("normal", nudge_skin)
	nudge_prompt.add_child(nudge_mouth)
	nudge_mouth.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	nudge_mouth.position.x = box.content_margin_left
	nudge_mouth.hide()
	nudge_prompt.add_theme_font_size_override("font_size", 14)
	nudge_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	nudge_prompt.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	nudge_prompt.gui_input.connect(_nudge_input)
	add_child(nudge_prompt)
	move_child(nudge_prompt, 0)
	nudge_prompt.hide()
	console.name = "CommandPanel"
	add_child(console)
	move_child(console, 0)
	var binding_audio := preload("res://factory/binding_audio.gd").new()
	add_child(binding_audio)
	add_child(preload("res://factory/hop_audio.gd").new(player))
	player.body.binding_equipped.connect(binding_audio.on_tension)
	player.body.struggle_tension.connect(binding_audio.on_tension)
	$StruggleTrial.practice_tension.connect(binding_audio.on_tension)
	add_child(ui_sounds)
	ui_sounds.field.bind(player)
	player.action_resolved.connect(ui_sounds.result)
	add_child(acquisition)
	move_child(acquisition,$BodyInspector.get_index())
	add_child(action_feed)
	move_child(action_feed,$BodyInspector.get_index())
	factory.hold_notice_changed.connect(event_log.attempt)
	player.action_reported.connect(event_log.record)
	player.action_reported.connect(action_feed.report)
	player.posture_changed.connect(_report_posture)
	player.spell_cast.connect(func(_spell: Actor.Spell, result: int, _method: int):
		if result != Actor.Spell.Result.STARTED:
			ui_sounds.result(result == Actor.Spell.Result.SUCCESS)
	)
	player.techniques.strike.connect(func(move, _direction, _reach, _heights, _damage):
		if move == Actor.Techniques.Move.PUNCH:
			action_feed.report("你挥出一拳", &"punch")
		else:
			action_feed.report("你踢出一脚", &"kick")
	)
	add_child(value_feedback)
	move_child(value_feedback, 0)
	var trial := $StruggleTrial
	trial.voice.portrait = console.portrait
	trial.voice.feed.barks = action_feed.barks
	value_feedback.track(player, trial.portrait)
	trial.shade.visibility_changed.connect(func():
		player.pleasure.decay_paused = trial.live and trial.shade.visible
		if trial.shade.visible:
			value_feedback.move_to(trial.portrait)
		else:
			value_feedback.move_to(self)
			move_child(value_feedback, 0))
	player.inventory.received.connect(_item_received)
	detail_window.name = "DetailWindow"
	add_child(detail_window)
	var bag = $InventoryBar
	bag.examine_requested.connect(func(item): detail_window.show_item(item,player.inventory.slot_label(player.inventory.selected),bag.caption))
	nearby_lens = detail_window.mount_lens(heading, _inspect_nearby)
	findings_lens = detail_window.mount_lens($MagicHUD.finding_heading, _inspect_finding)
	$MagicHUD.finding_heading.move_child(findings_lens,1)
	findings_lens.visible = $MagicHUD.picture.visible
	add_child(preload("res://factory/pleasure_vignette.gd").new(player.pleasure))
	var cutin := preload("res://factory/climax_cutin.gd").new(player.pleasure)
	add_child(cutin)
	action_feed.climax_line_selected.connect(cutin.present)
	var pause_menu := preload("res://factory/pause_menu.gd").new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	add_child(event_log)
	event_log.bind(player, action_feed, factory.hold_progress, $BodyInspector.names_by_point)
	add_child(hero_voice)
	hero_voice.bind(player, pause_menu)
	factory.mana_absorption_started.connect(hero_voice.effort)
	action_feed.spoken_action.connect(hero_voice.field_action)
	hero_voice.balance_spoken.connect(action_feed.show_balance_line)
	$BodyInspector.backdrop.add_child(sheet_feed)
	sheet_feed.process_mode = Node.PROCESS_MODE_ALWAYS
	sheet_feed.beside = $BodyInspector.sheet
	$BodyInspector.backdrop.hidden.connect(sheet_feed.clear_messages)
	hero_voice.event_spoken.connect(_show_event_line)
	hero_voice.chant_stopped.connect(func():
		action_feed.discard_chant()
		sheet_feed.discard_chant())
	trial.voice.line_selected.connect(hero_voice.trial_action)
	action_feed.hidden.connect(hero_voice.clear_pending)
	trial.shade.hidden.connect(hero_voice.clear_pending)
	player.impacted.connect(hero_voice.impact)
	player.escape.manual_effort.connect(hero_voice.effort)
	trial.effort_spent.connect(hero_voice.effort)
	console.pause_button.pressed.connect(pause_menu.open_menu)
	action_feed.configure(player, console.portrait, console.dock, [$BodyInspector.backdrop, trial.shade, detail_window, pause_menu])

func _show_event_line(family: StringName, take: int, seconds: float) -> void:
	var feed := action_feed
	if $StruggleTrial.shade.visible:
		feed = $StruggleTrial.voice.feed
	elif $BodyInspector.backdrop.visible:
		feed = sheet_feed
	if feed.is_visible_in_tree():
		feed.post_speech(ActionFeed.Barks.EVENT_LINES[family][take], console.portrait, player.voice_tier(), seconds, family)

func set_restraint_controls(active: bool) -> void:
	player.set_restraint_controls(active)
	factory.set_field_input_enabled(not active)
	for control: Control in [$PostureControls, $InventoryBar, $TechniqueBar, $MagicHUD, door_prompt, nudge_prompt, pickup_list]:
		control.process_mode = Node.PROCESS_MODE_DISABLED if active else Node.PROCESS_MODE_INHERIT

func _item_received(item: Actor.Item, slot: int) -> void:
	var dest: Control = $InventoryBar.buttons[slot]
	var start := player.get_global_transform_with_canvas().origin
	acquisition.picked(item, start, dest)

func _report_posture(pose: Actor.Posture) -> void:
	if player.being_escorted or hero_voice.pending_physical == Actor.PhysicalCue.FELL:
		return
	match pose:
		Actor.Posture.STANDING: player.action_reported.emit("你站了起来", &"stand")
		Actor.Posture.CROUCHING: player.action_reported.emit("你蹲了下来", &"info")
		Actor.Posture.SITTING: player.action_reported.emit("你坐在了床上" if player.bed and player.bed.on_surface else "你坐了下来", &"sit")
		Actor.Posture.SUPINE: player.action_reported.emit("你仰躺下来", &"lie")

func _inspect_nearby() -> void:
	var info: Array = factory.fixture_info(prompt_target)
	var site := factory.nearby_crevice()
	detail_window.show_facility(info,site != null,nearby_lens,site)

func _inspect_finding() -> void:
	var survey = factory.perception
	if survey.selected < 0:
		return
	var entry: Dictionary = survey.findings[survey.selected]
	if entry.key is Actor.Item:
		detail_window.show_item(entry.key,entry.detail,findings_lens)
	else:
		var info: Array = factory.describe_fixture(entry.key,false)
		detail_window.show_facility(info,false,findings_lens,factory.crevice_for(entry.key))
		var anchor: Vector2 = survey.anchor_for(entry)
		if detail_window.visible and anchor != Vector2.INF:
			detail_window.section.text = floor_plan.location_at(anchor)

func _setup_pickup_list(box: StyleBoxFlat) -> void:
	pickup_list.name = "PickupList"
	pickup_list.focus_mode = Control.FOCUS_NONE
	pickup_list.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pickup_list.fixed_icon_size = Vector2i(28, 28)
	pickup_list.add_theme_font_size_override("font_size", 15)
	pickup_list.add_theme_constant_override("v_separation", 8)
	pickup_list.add_theme_constant_override("icon_margin", 8)
	pickup_list.add_theme_color_override("font_color", Color("#e2e6fc"))
	pickup_list.add_theme_color_override("font_selected_color", Color("#fff1ce"))
	pickup_list.add_theme_stylebox_override("panel", box)
	for state in ["selected", "selected_focus", "hovered", "hovered_selected"]:
		var skin := StyleBoxFlat.new()
		skin.bg_color = Color("#323b5a") if state == "hovered" else Color("#524c70")
		if state != "hovered":
			skin.border_color = Color("#ffdb96")
			skin.border_width_left = 3
		skin.set_corner_radius_all(3)
		pickup_list.add_theme_stylebox_override(state, skin)
	pickup_list.item_selected.connect(_choose_pickup)
	pickup_list.hide()
	add_child(pickup_list)
	move_child(pickup_list, 0)

func _choose_pickup(index: int) -> void:
	if index < listed_pickups.size() and is_instance_valid(listed_pickups[index]):
		factory.select_pickup(listed_pickups[index])

func _sync_pickup_list() -> void:
	var choices := factory.pickup_choices
	if choices.size() < 2 or player.restraint_controls or factory.aimed_spell:
		if pickup_list.visible:
			listed_pickups.clear()
			pickup_list.hide()
			factory.perception._refresh_drawing()
		return
	if choices != listed_pickups:
		listed_pickups.assign(choices)
		pickup_list.clear()
		for pickup in choices:
			var index := pickup_list.add_item(pickup.item.inventory_label(), pickup.item.icon)
			pickup_list.set_item_tooltip_enabled(index, false)
		pickup_list.show()
		factory.perception._refresh_drawing()
	var index := choices.find(prompt_target)
	if index >= 0 and not pickup_list.is_selected(index):
		pickup_list.select(index)
		pickup_list.ensure_current_is_visible()

# Keep the rows still when switching between objects at different positions.
func _place_pickup_list(center: Vector2) -> void:
	var top := console.map_header.size.y
	var bounds := Rect2(0, top, console.dock.size.x, console.dock.position.y - top).grow(-10)
	var gap := 4.0
	var extra := nudge_prompt.size.x + gap if nudge_prompt.visible else 0.0
	var width := maxf(226.0, door_prompt.size.x + extra)
	var height := minf(36.0 * listed_pickups.size() + 14.0, bounds.size.y - door_prompt.size.y - gap)
	var x := center.x + 54.0
	if x + width > bounds.end.x:
		x = center.x - 54.0 - width
	var full_height := height + gap + door_prompt.size.y
	var y := clampf(center.y - full_height * 0.5, bounds.position.y, bounds.end.y - full_height)
	pickup_list.size = Vector2(width, height)
	pickup_list.position = Vector2(maxf(bounds.position.x, x), y).round()
	door_prompt.position = pickup_list.position + Vector2(0, height + gap)
	if nudge_prompt.visible:
		nudge_prompt.position = door_prompt.position + Vector2(door_prompt.size.x + gap, 0)

func _pickup_wheel(event: InputEvent, control: Control) -> void:
	if pickup_list.visible and event is InputEventMouseButton and factory.cycle_pickup_wheel(event):
		control.accept_event()

# A tap on a row and its action can arrive before the next HUD frame.
func _prompt_action_target() -> Node2D:
	if not pickup_list.visible:
		return prompt_target
	var index := pickup_list.get_selected_items()
	if index.is_empty() or index[0] >= listed_pickups.size():
		return null
	var pickup := listed_pickups[index[0]]
	return pickup if is_instance_valid(pickup) and pickup == factory.interaction_target() else null

func _nudge_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action_pressed("move_to_pointer"):
		if not factory.try_interact(_prompt_action_target(), &"move_to_pointer", true):
			ui_sounds.result(false)
		nudge_prompt.accept_event()

func _prompt_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.is_action_pressed("move_to_pointer"):
		if not factory.try_interact(_prompt_action_target(), &"move_to_pointer"):
			ui_sounds.result(false)
		door_prompt.accept_event()

func detail_texture(tile: Variant) -> Texture2D:
	if tile is Texture2D:return tile
	if tile < 0:
		return null
	if tile in [Factory.Detail.DRONE, Factory.Detail.BOX]:
		var image := AtlasTexture.new()
		image.atlas = Factory.Patrol.DroneArt if tile == Factory.Detail.DRONE else Factory.Patrol.BoxArt
		image.region = Rect2(0, 0, image.atlas.get_height(), image.atlas.get_height())
		return image
	if tile == Factory.Detail.RACK:
		return preload("res://factory/art/rack.webp")
	if tile == Factory.Detail.CRATE:
		return preload("res://factory/art/case.webp")
	if tile == Factory.Detail.READER:
		return Factory.AccessDoor.Reader.ReaderArt
	if tile == Factory.Detail.KNOB:
		return preload("res://factory/art/round_knob_detail.png")
	if tile == Factory.Detail.CREVICE:
		return preload("res://factory/art/wall_crevice_detail.png")
	var texture := AtlasTexture.new()
	texture.filter_clip = true
	texture.atlas = FixtureArt
	texture.region = Rect2i(Vector2i(tile % 3, floori(tile / 3.0)) * ArtSize, ArtSize)
	return texture

static func content_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.hide()
	return icon

func show_contents(icon: TextureRect, tile: Variant, inspect_contents: bool, site: Factory.WallCrevice) -> void:
	if tile is Texture2D:
		icon.hide()
		return
	var stored: Actor.Item
	if tile == Factory.Detail.OPEN_LOCKER:
		stored = factory.locker.shelf.item
	elif tile == Factory.Detail.CREVICE and site and (inspect_contents or factory.perception.sensed.has(site.item)):
		stored = site.item
	icon.visible = stored != null
	icon.texture = stored.icon if stored else null
	if stored:
		var box := Rect2(.42,.41,.17,.23) if tile == Factory.Detail.CREVICE else Rect2(.397,.438,.116,.151)
		icon.anchor_left = box.position.x
		icon.anchor_top = box.position.y
		icon.anchor_right = box.end.x
		icon.anchor_bottom = box.end.y

func _place_prompts(anchor: Vector2, above: bool) -> void:
	var extra := nudge_prompt.size.y + 4.0 if nudge_prompt.visible else 0.0
	var group_height := door_prompt.size.y + extra if door_prompt.visible else nudge_prompt.size.y
	var bounds := Rect2(Vector2.ZERO, Vector2(console.dock.size.x, console.dock.position.y)).grow(-8)
	var top := anchor.y - 23.0 - group_height if above else anchor.y + 23.0
	top = clampf(top, bounds.position.y, maxf(bounds.position.y, bounds.end.y - group_height))
	var y := top + extra if above else top
	var x := clampf(anchor.x - door_prompt.size.x * 0.5, bounds.position.x, maxf(bounds.position.x, bounds.end.x - door_prompt.size.x))
	door_prompt.position = Vector2(x, y).round()
	if nudge_prompt.visible:
		x = clampf(anchor.x - nudge_prompt.size.x * 0.5, bounds.position.x, maxf(bounds.position.x, bounds.end.x - nudge_prompt.size.x))
		nudge_prompt.position = Vector2(x, top if above or not door_prompt.visible else top + door_prompt.size.y + 4.0).round()

func _set_prompt_text(label: Label, caption: String) -> void:
	if label.text != caption:
		label.text = caption
		label.reset_size()

func _process(_delta: float) -> void:
	prompt_target = factory.interaction_target()
	_sync_pickup_list()
	var in_detail: bool = prompt_target is Factory.WallCrevice and not pickup_list.visible
	if in_detail != crevice_actions.visible:
		var prompt_parent: Control = crevice_actions if in_detail else self
		door_prompt.reparent(prompt_parent, false)
		nudge_prompt.reparent(prompt_parent, false)
		crevice_actions.visible = in_detail
	var info: Array = factory.fixture_info(prompt_target) if in_detail or factory.perception.selected < 0 else []
	info_panel.visible = not info.is_empty()
	if info_panel.visible:
		var compact := fixture_marks.present(info)
		info_title.text = info.back().title if compact else info[0]
		height_badge.present([] if compact else info)
		info_summary.get_parent().visible = not compact
		var summary: String = info[1]
		if factory.perception.selected < 0 and info[2] is int and info[2] == Factory.Detail.CREVICE:
			var site := factory.nearby_crevice()
			if site and not site.item:
				summary += "\n" + Factory.WallCrevice.install_hint(player.inventory)
		info_summary.text = summary
		if not is_same(info_art,info[2]):
			info_art = info[2]
			info_picture.texture = detail_texture(info_art)
		info_picture.visible = not facility_preview.present(info) and info_picture.texture != null
		info_door_type.text = info[3] if info.size() > 3 else ""
		info_door_type.visible = not compact and not info_door_type.text.is_empty()
		nearby_lens.accessibility_name = "查看" + info_title.text
	if prompt_target:
		var slot := factory.interaction_slot(prompt_target)
		var action: String = prompt_target.interaction_label(player, slot, false) if pickup_list.visible else prompt_target.interaction_label(player, slot)
		var cursor := Control.CURSOR_POINTING_HAND
		var gripped: bool = prompt_target is Factory.Openable and prompt_target.is_gripped()
		var caption: String = input_device.interaction_hint(action, not gripped and factory.needs_hold(prompt_target, slot))
		if prompt_target is Factory.ManaSpring:
			if factory.channel == prompt_target:
				caption = input_device.interaction_hint("停止吸收 · " + action)
			elif player.mana_room <= 0.000001:
				caption = "%s　魔力已满" % action
				cursor = Control.CURSOR_ARROW
			else:
				caption = input_device.interaction_hint("吸收 · " + action)
		var locked_fixture := prompt_target is Factory.Openable and bool(prompt_target.has_lock)
		# The cabinet card already shows the lock. Keep tool and spell actions.
		var cabinet := (prompt_target if prompt_target is SearchFixture else prompt_target.get_parent()) as SearchFixture
		var lock_only := locked_fixture and slot < 0
		door_prompt.visible = not (lock_only and info_panel.visible and cabinet)
		if lock_only:
			caption = action
			cursor = Control.CURSOR_ARROW
		if factory.hold_target == prompt_target and factory._nudging:
			caption = prompt_target.nudge_label(player, factory._hold_slot) if prompt_target is Factory.WallCrevice else "移到身侧"
		door_prompt.mouse_default_cursor_shape = cursor
		_set_prompt_text(door_prompt, caption)
		hold_bar.visible = prompt_target == factory.hold_target
		if hold_bar.visible:
			hold_bar.value = factory.hold_progress()
		var contact: Vector2 = prompt_target.handle_toward(player.global_position) if prompt_target is Factory.Openable and not locked_fixture else prompt_target.interaction_point()
		if prompt_target.has_method("display_contact"): contact = prompt_target.display_contact(contact)
		var anchor: Vector2 = prompt_target.get_canvas_transform() * contact
		# Offset to the side opposite the actor to keep the direction marker visible.
		var actor_screen := player.get_global_transform_with_canvas().origin
		var above := actor_screen.y >= anchor.y
		if cabinet:
			# Anchor the action outside the case, away from its handle.
			var bounds := cabinet.get_global_transform_with_canvas() * cabinet.frame
			anchor.y = minf(anchor.y, bounds.position.y) if above else maxf(anchor.y, bounds.end.y)
		var extra_text := ""
		var nudge_slot: int = prompt_target.nudge_slot(player) if prompt_target is Factory.Pickup and factory.hold_target == null else -1
		var show_mouth := false
		if nudge_slot >= 0 and not prompt_target.relocates(player, slot):
			var action_label: String = prompt_target.nudge_label(player, nudge_slot) if prompt_target is Factory.WallCrevice else "移到身侧"
			extra_text = input_device.interaction_hint(action_label, true, true)
		elif locked_fixture and factory.hold_target == null:
			var spell := player.unlock_spell()
			var readout: SpellReadout = $MagicHUD.spell_readout(spell)
			show_mouth = readout.method != Actor.Spell.Method.NONE
			extra_text = input_device.interaction_hint(spell.resource_name + "　" + readout.summary_text, false, true) if show_mouth else ""
		if nudge_mouth.visible != show_mouth:
			nudge_mouth.visible = show_mouth
			nudge_prompt.add_theme_stylebox_override("normal", nudge_spell_skin if show_mouth else nudge_skin)
			nudge_prompt.tooltip_text = "施法部位　口部" if show_mouth else ""
			nudge_prompt.accessibility_description = nudge_prompt.tooltip_text
		nudge_prompt.visible = not extra_text.is_empty()
		if nudge_prompt.visible:
			_set_prompt_text(nudge_prompt, extra_text)
		if pickup_list.visible:
			_place_pickup_list(actor_screen)
		elif not in_detail:
			_place_prompts(anchor, above)
	else:
		nudge_prompt.hide()
		var unlocking := player.casting_scene_unlock()
		door_prompt.visible = unlocking or factory.bed.transferring
		if door_prompt.visible:
			if unlocking:
				_set_prompt_text(door_prompt, "开锁术")
				hold_bar.value = player.cast_progress
			else:
				_set_prompt_text(door_prompt, "下床" if factory.bed.on_surface else "上床")
				hold_bar.value = factory.bed.elapsed / factory.bed.duration(player)
			_place_prompts(player.get_global_transform_with_canvas().origin, true)
			hold_bar.show()
	if player.position != _room_position or _on_bed != factory.bed.on_surface:
		_room_position = player.position
		_on_bed = factory.bed.on_surface
		room = floor_plan.location_at(_room_position)
		if _on_bed:
			room += " · 床面"
		if console.location.text != room:
			console.location.text = room
