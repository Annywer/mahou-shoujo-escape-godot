extends ColorRect

signal closed

const State := preload("res://factory/run_state.gd")
const Slots := State.Slots
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")

var stage
var saving := false
var rows: Array[Button] = []
# Keep the displayed snapshot until this menu closes or the slot is rewritten.
var records: Array[Dictionary] = []
var message: Label
var back := Button.new()
var confirm := Button.new()
var pending := 0
var blocked := ""

func _ready() -> void:
	name = "SaveMenu"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("#0c1023ad") if not stage else Color.TRANSPARENT
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",Style.window())
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	var header := Style.print_header(column)
	header.add_child(Style.label("保存游戏" if saving else "读取存档",26,Style.Print,true))
	if saving:
		blocked = State.blocked(stage)
	for i in Slots.COUNT:
		var button := Button.new()
		button.custom_minimum_size = Vector2(568,66)
		button.add_theme_font_size_override("font_size",20)
		button.pressed.connect(_choose.bind(i+1))
		column.add_child(button)
		Device.bind_menu_accept(button)
		rows.append(button)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	column.add_child(footer)
	message = Style.label(blocked,18,Style.Quiet)
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(message)
	confirm.text = "覆盖" if saving else "读取"
	confirm.theme_type_variation = &"PrimaryAction"
	confirm.hide()
	back.text = "返回"
	for button in [confirm,back]:
		button.custom_minimum_size = Vector2(96,42)
		footer.add_child(button)
		Device.bind_menu_accept(button)
	back.pressed.connect(_back)
	confirm.pressed.connect(_apply)
	var newest := -1
	var empty := -1
	records.resize(rows.size())
	for i in rows.size():
		_set_slot(i,Slots.read(i+1))
		var record := records[i]
		if empty < 0 and record.is_empty():
			empty = i
		if record.has("data") and (newest < 0 or record.data.time > records[newest].data.time):
			newest = i
	_enable_rows()
	var focus := empty if saving and empty >= 0 else newest
	if saving and focus < 0: focus = 0
	if focus < 0 or rows[focus].disabled: back.grab_focus()
	else: rows[focus].grab_focus()

func _set_slot(i: int, record: Dictionary) -> void:
	records[i] = record
	var caption: String = record.get("error","空存档")
	if record.has("data"):
		var data: Dictionary = record.data
		caption = "%s　%s　%s" % ["调试" if data.debug else "白给",data.room,data.time]
		if record.get("backup",false):
			caption += "　备份"
	rows[i].text = "0%d　　%s" % [i+1,caption]

func _enable_rows() -> void:
	for i in rows.size():
		rows[i].disabled = not blocked.is_empty() or (not saving and not records[i].has("data"))

func _choose(slot: int) -> void:
	pending = slot
	if saving and records[slot-1].is_empty():
		# A second instance may have filled an empty slot since the menu opened.
		_set_slot(slot-1,Slots.read(slot))
	if (saving and records[slot-1].is_empty()) or (not saving and not stage):
		_apply()
		return
	for row in rows:
		row.disabled = true
	message.text = "覆盖存档 %d？" % slot if saving else "读取存档 %d？未保存的进度会丢失。" % slot
	back.text = "取消"
	confirm.show()
	back.grab_focus()

func _apply() -> void:
	var slot := pending
	var shown := records[slot-1]
	var saved := saving and Slots.write(slot,State.capture(stage),shown)
	var current := Slots.read(slot)
	_set_slot(slot-1,current)
	if saved:
		_reset("已保存至存档 %d" % slot)
	elif not Slots.same_revision(shown,current):
		_reset("存档已更新，请重新选择")
	elif saving:
		_reset("保存失败，请检查存档目录和可用空间")
	elif not Slots.load_run(get_tree(),current.data):
		_reset("读取失败")

func _reset(text: String) -> void:
	message.text = text
	confirm.hide()
	back.text = "返回"
	_enable_rows()
	var row := rows[pending-1]
	pending = 0
	if row.disabled: back.grab_focus()
	else: row.grab_focus()

func _back() -> void:
	if pending:
		_reset("")
	else:
		set_process_input(false)
		hide()
		closed.emit()
		queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]):
		get_viewport().set_input_as_handled()
		_back()
