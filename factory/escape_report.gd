extends ColorRect

const Progress := preload("res://player/escape_progress.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Body := preload("res://factory/art/fonts/body.otf")
const Papers := preload("res://factory_loot.gd").Papers
const Alert := preload("res://factory/alert_rules.gd")
const Tones := preload("res://factory/shift_strip.gd").Tones
signal map_requested
var page := Control.new()
var restart := Button.new()
var home := Button.new()
var retry := Button.new()
var map := Button.new()
var cargo: Progress.Cargo
var alert := 0
var searched := 0
var preview := false
var progress: Progress
var exit_line := ""
var tape_scroll := ScrollContainer.new()
var tapes := HFlowContainer.new()
var before := 0
var target := 0
var shown_xp := 0
var saved := false
var error := ""

func present(profile: Progress, carried: Progress.Cargo, alert_value: int, boxes: int, debug: bool) -> void:
	progress = profile
	cargo = carried
	alert = alert_value
	searched = boxes
	preview = debug
	before = progress.credit
	target = mini(Progress.LIMIT, before + progress.unclaimed(cargo.earned(alert)))
	for entry in tapes.get_children(): entry.free()
	tape_scroll.visible = not cargo.recordings.is_empty()
	tape_scroll.scroll_vertical = 0
	var added := progress.gains(cargo.recordings)
	for id in cargo.recordings:
		var count: int = added.get(id,0)
		var rank := Progress.Skills.level(count+progress.tapes.get(id,0),id)
		var label: String = Progress.Skills.NAMES[id]
		if preview: label += " ×%d" % cargo.recordings[id]
		elif not count: label += " 已结算"
		elif rank>progress.skill_level(id): label += " 升至%d级" % rank if rank>1 else " 已学会"
		elif progress.skill_level(id)==3: label += " 已满级"
		else: label += " +%d" % count
		tapes.add_child(Style.label(label,16,Style.Gold))
	shown_xp = before
	_save()
	show()
	if target > before:
		var gain := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		gain.tween_interval(.15)
		gain.tween_method(_show_xp, before, target, .85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	home.grab_focus()
	Style.reveal(page)

func _show_xp(value: int) -> void:
	shown_xp = value
	page.queue_redraw()

func _save() -> void:
	saved = not preview and progress.bank(target,cargo.recordings)
	retry.visible = not preview and not saved
	error = "进度未保存，请重试后再离开。" if retry.visible else ""
	if saved and is_visible_in_tree(): home.grab_focus()
	page.queue_redraw()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	color = Color("#080e1bf0")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme(Body, 19)
	add_child(page)
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.size = Vector2(980,560)
	page.position = (size - page.size) * .5
	page.draw.connect(_draw_page)
	tape_scroll.position = Vector2(376,50)
	tape_scroll.size = Vector2(560,56)
	tape_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(tape_scroll)
	tapes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tapes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tapes.alignment = FlowContainer.ALIGNMENT_END
	tapes.add_theme_constant_override("h_separation",16)
	tapes.add_theme_constant_override("v_separation",2)
	tape_scroll.add_child(tapes)
	_action(map, "查看地图", 44, 136, func(): map_requested.emit())
	_action(retry, "重试保存", 196, 140, _save)
	_action(restart, "再来一局" if OS.has_feature("mobile") else "再来一局　R", 582, 166, _leave.bind(true))
	_action(home, "返回标题", 766, 170, _leave.bind(false))
	home.theme_type_variation = &"PrimaryAction"
	hide()

func _action(button: Button, title: String, x: float, width: float, callback: Callable) -> void:
	page.add_child(button)
	button.text = title
	button.position = Vector2(x,478)
	button.size = Vector2(width,48)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	Device.bind_menu_accept(button)

func _leave(again: bool) -> void:
	var tree := get_tree()
	var status := tree.reload_current_scene() if again else tree.change_scene_to_file("res://factory/title_screen.tscn")
	if status == OK:
		tree.paused = false
	else:
		error = "场景加载失败，请重试。"
		page.queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		get_viewport().set_input_as_handled()
		_leave(true)

func _text(x: float, y: float, words: String, points: int, ink: Color, width := -1.0, heading := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_RIGHT if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	page.draw_string(Style.Display if heading else Body,Vector2(x,y),words,align,width,points,ink)

func _draw_page() -> void:
	page.draw_style_box(Style.box(Style.Inset, Style.Edge, 0,0,8), Rect2(Vector2.ZERO,page.size))
	page.draw_rect(Rect2(1,1,978,110),Style.Plate)
	page.draw_line(Vector2(0,111),Vector2(980,111),Style.Edge)
	var crest := Vector2(77,56)
	page.draw_circle(crest,33,Style.Gold,false,1.5,true)
	page.draw_arc(crest,39,.22,PI-.22,48,Style.Gold,1,true)
	page.draw_arc(crest,39,PI+.22,TAU-.22,48,Style.Gold,1,true)
	Style.draw_key(page,crest+Vector2(-10,8),10,-.65,Style.Gold)
	for side in [-1,1]: Style.spark(page,crest+Vector2(39*side,0),6,Style.Gold)
	_text(141,62 if exit_line else 71,"撤离成功",40,Style.Gold,-1,true)
	if exit_line: _text(143,92,exit_line,16,Style.Paper)
	_text(450,42 if tape_scroll.visible else 64,"基地大门　　·　　已搜空 %d 个容器" % searched if searched > 0 else "基地大门",19,Style.Quiet,486)
	if tape_scroll.visible: _text(313,84,"录像带",16,Style.Gold)
	_text(44,166,"带回资料",26,Style.Paper,-1,true)
	_text(250,164,"%d 份" % cargo.count,22,Style.Mint,181)
	for i in 3:
		var y := 209 + i * 40
		var tone: Color = Style.QualityInk[i+1]
		page.draw_texture_rect(Papers[i], Rect2(44,y-22,26,26),false)
		_text(81,y,Progress.Inventory.Item.RARITY_NAMES[i+1]+"资料",19,tone)
		_text(202,y,"× %d" % cargo.tiers[i],19,Style.Quiet)
		_text(280,y,"%d 点经验" % (cargo.tiers[i]*(i+1)),19,Style.Paper,151)
	page.draw_line(Vector2(44,309),Vector2(431,309),Style.Edge)
	_text(44,342,"撤离奖励",19,Style.Paper)
	_text(280,342,"%d 点经验" % Progress.ESCAPE_XP,19,Style.Paper,151)
	var rank := Alert.tier_for(alert)
	_text(44,379,"%s　%d" % [Alert.NAMES[rank],alert],19,Tones[rank])
	_text(300,379,"+%d%%" % alert,21,Tones[rank],131)
	var replay := not preview and target - before < cargo.earned(alert) and target < Progress.LIMIT
	_text(44,428,"补发经验" if replay else "本局经验",20,Style.Paper)
	_text(213,428,"+%s" % Progress.format_credit(target - before if replay else cargo.earned(alert)),32,Style.Gold,218)
	page.draw_line(Vector2(477,148),Vector2(477,429),Style.Edge)
	_draw_reward()
	if not error.is_empty(): _text(44,461,error,16,Color("#ffac94"))

func _draw_reward() -> void:
	var old := Progress.level_at(before)
	var level := Progress.level_at(shown_xp)
	var full := level == Progress.MAX_LEVEL
	_text(525,166,"角色等级",26,Style.Paper,-1,true)
	if preview: _text(693,164,"调试预览 · 不保存",17,Style.Quiet,243)
	elif level > old and saved: _text(734,164,"天赋点 +%d" % (level-old),22,Style.Mint,202)
	if level > old:
		_text(527,252,str(old),52,Style.Quiet)
		page.draw_line(Vector2(620,234),Vector2(689,234),Style.Edge,2)
		page.draw_polyline(PackedVector2Array([Vector2(676,225),Vector2(689,234),Vector2(676,243)]),Style.Highlight,2,true)
		_text(718,253,str(level),62,Style.Gold)
		Style.spark(page,Vector2(811,215),9,Style.Gold)
	else:
		_text(527,253,str(level),62,Style.Gold)
		_text(614,251,"级",24,Style.Quiet)
	_text(525,312,"经验",18,Style.Quiet)
	_text(676,312,Progress.xp_label(shown_xp),19,Style.Paper,260)
	var left := shown_xp % Progress.PER_LEVEL
	var fill := 1.0 if full else float(left) / Progress.PER_LEVEL
	page.draw_rect(Rect2(525,330,409,11),Style.Edge)
	page.draw_rect(Rect2(525,330,409*fill,11),Style.Gold if full else Style.Mint)
	for i in range(1,10): page.draw_rect(Rect2(525+roundi(i*40.9),330,2,11),Style.Inset)
	_text(525,386,"天赋点上限",19,Style.Paper)
	var points := str(Progress.capacity(shown_xp))
	if level > old: points = "%d  →  %s" % [Progress.capacity(before),points]
	_text(716,386,points,22,Style.Mint,220)
	if shown_xp != target or preview or not saved: return
	if level > old:
		_text(525,426,"前往「天赋配置」分配天赋点。",18,Style.Quiet)
	elif not full:
		_text(525,426,"还差 %s 点经验升级" % Progress.format_credit(Progress.PER_LEVEL - left),18,Style.Quiet)
