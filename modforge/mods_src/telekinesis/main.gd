extends Node
# 念动力
# 原版工厂本身有 telekinesis 控制器（world_loot/shared_control）。
# 这里做三件事：确保控制器存在；远程抓最近的地面物品；可解锁高级开锁术。

var api
var status: Label
var active := true
var auto_unlock := true
var tick := 0.0
var last_player

func mod_init(a) -> void:
	api = a
	var saved = api.load_json("settings")
	if saved is Dictionary:
		active = bool(saved.get("active", true))
		auto_unlock = bool(saved.get("auto_unlock", true))
	api.add_tab("念动力", func(p): _build(p))
	set_process(true)
	api.log("telekinesis loaded")

func _build(p: VBoxContainer) -> void:
	var title := Label.new()
	title.text = "念动力"
	title.add_theme_font_size_override("font_size", 24)
	p.add_child(title)
	var desc := Label.new()
	desc.text = "不用走到物品旁边也能抓取；优先走原版 telekinesis 控制器，失败时直接放进背包。"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(desc)
	var on := CheckBox.new()
	on.text = "启用念动力（自动补控制器）"
	on.set_pressed_no_signal(active)
	on.toggled.connect(_on_active)
	p.add_child(on)
	var unlock := CheckBox.new()
	unlock.text = "自动解锁全部法术（含高级开锁术）"
	unlock.set_pressed_no_signal(auto_unlock)
	unlock.toggled.connect(_on_unlock)
	p.add_child(unlock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	var grab := Button.new()
	grab.text = "抓取最近物品"
	grab.custom_minimum_size = Vector2(190, 52)
	grab.pressed.connect(_grab_nearest)
	row.add_child(grab)
	var save := Button.new()
	save.text = "保存开关"
	save.custom_minimum_size = Vector2(130, 52)
	save.pressed.connect(_save)
	row.add_child(save)
	status = Label.new()
	status.text = "等待进入游戏……"
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(status)
	_update_status()

func _on_active(v: bool) -> void:
	active = v
	_save()
	_update_status()

func _on_unlock(v: bool) -> void:
	auto_unlock = v
	_save()
	_ensure()

func _save() -> void:
	api.save_json("settings", {"active": active, "auto_unlock": auto_unlock})

func _process(dt: float) -> void:
	var p = api.player()
	if p == null:
		return
	if p != last_player:
		last_player = p
		_ensure()
	if not active:
		return
	tick += dt
	if tick < 1.0:
		return
	tick = 0.0
	_ensure()

func _ensure() -> void:
	var p = api.player()
	if p == null:
		return
	if auto_unlock and not bool(p.get("debug_all_spells")):
		p.set("debug_all_spells", true)
	var esc = p.get("escape")
	if esc == null:
		return
	if esc.get("telekinesis") != null:
		return
	var st = api.find_one("pixel_top/stage.gd")
	if st == null:
		return
	var loot = st.get("loot")
	if loot == null:
		return
	var script = load("res://shared_control.gd")
	if script == null:
		return
	var tk = script.new(st.get("perception"))
	tk.set("stock", loot)
	esc.set("telekinesis", tk)
	api.log("telekinesis controller installed")

func _grab_nearest() -> void:
	var p = api.player()
	if p == null:
		_notify("先进入游戏")
		return
	var st = api.find_one("pixel_top/stage.gd")
	if st == null:
		_notify("找不到工厂场景")
		return
	var holder = st.get_node_or_null("GroundItems")
	if holder == null:
		_notify("当前场景没有地面物品")
		return
	var best = null
	var best_d := 4096.0
	for c in holder.get_children():
		if c.get("item") == null:
			continue
		var d: float = p.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	if best == null:
		_notify("附近 4096 内没有可抓取物品")
		return
	var item = best.get("item")
	var loot = st.get("loot")
	var req_ok := false
	var cb := Callable(self, "_take").bind(best)
	if loot != null and loot.has_method("request"):
		req_ok = bool(loot.call("request", best, item, true, cb))
		if req_ok:
			_notify("念动力：抓取中（距离 %d）" % int(best_d))
			_update_status()
			return
	var took := _take(best)
	api.log("telekinesis request=%s take=%s" % [str(req_ok), str(took)])
	if took:
		_notify("念动力：已抓进背包")
	else:
		_notify("背包已满或该物品不可抓取")
	_update_status()

func _take(ground) -> bool:
	var p = api.player()
	if p == null or ground == null or ground.get("item") == null:
		return false
	var item = ground.get("item")
	# 原生拾取：空手/手被绑时游戏自己会决定用脚或口袋，成功率最高
	if ground.has_method("take"):
		var r = ground.call("take")
		if bool(r) or ground.get("item") == null:
			return true
	if ground.has_method("finish_remote_pickup"):
		ground.call("finish_remote_pickup")
		if ground.get("item") == null:
			return true
	var inv = p.get("inventory")
	if inv == null or not inv.has_method("receive"):
		return false
	inv.call("receive", item)
	if not _contains(inv, item):
		return false
	ground.set("item", null)
	ground.queue_free()
	if inv.has_signal("changed"):
		inv.emit_signal("changed")
	return true

func _contains(inv, item) -> bool:
	if inv == null or item == null or not inv.has_method("item_at"):
		return true
	for i in 4:
		if inv.call("item_at", i) == item:
			return true
	return false

func _update_status() -> void:
	if status == null:
		return
	var p = api.player()
	if p == null:
		status.text = "等待进入游戏……"
		return
	var esc = p.get("escape")
	var has_tk := esc != null and esc.get("telekinesis") != null
	status.text = "念动力：%s　控制器：%s　全部法术：%s" % [
		"开" if active else "关",
		"已就绪" if has_tk else "缺失",
		"已解锁" if bool(p.get("debug_all_spells")) else "未解锁"]

func _notify(t: String) -> void:
	api.notify(t)
	if status != null:
		status.text = t
