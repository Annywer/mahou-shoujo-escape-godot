extends Control

const Style := preload("res://factory/interface_finish.gd")
const Progress := preload("res://player/escape_progress.gd")
const Gate := preload("res://factory/access_door.gd")
const Fixture := preload("res://search_fixture.gd")
const Paper := preload("res://items/paper.svg")
var objective := ""
var cargo: Progress.Cargo
var exit: Gate
var vault: Fixture
var inventory: Progress.Inventory
var _open := false

func bind(bag: Progress.Inventory, gate: Gate, map: Control, exit_safe: Fixture) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(map.size.x, 65)
	inventory = bag
	exit = gate
	vault = exit_safe
	if vault: vault.item_taken.connect(_update_goal.unbind(1))
	inventory.changed.connect(_update_cargo)
	_update_cargo()

func _update_cargo() -> void:
	cargo = Progress.Cargo.new(inventory, exit.access_code)
	_update_goal()

func _process(_delta: float) -> void:
	var cleared := exit.enemy_access or exit.phase != Gate.Phase.SECURED
	if cleared != _open:
		_open = cleared
		_update_goal()

func _update_goal() -> void:
	if _open:
		objective = "从大门撤离"
	elif cargo.held_card:
		objective = "到大门刷卡"
	elif cargo.thigh_card:
		objective = "从大腿根取出钥匙卡"
	elif cargo.stored_card:
		objective = "从背包取出钥匙卡"
	elif vault and vault.loot.any(func(item): return item.key_for == exit.access_code):
		objective = "打开监控室保险柜"
	else:
		objective = "找到基地大门钥匙卡"
	accessibility_name = "主任务　%s。次要任务　收集资料，已持有 %d 份。" % [objective, cargo.count]
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(Vector2.ZERO, size), Color("#111725f0"))
	draw_rect(Rect2(0,0,2,33), Style.Gold)
	draw_rect(Rect2(0,33,2,32), Style.Mint)
	Style.draw_key(self,Vector2(15,20),4.5,-.63,Style.Gold)
	draw_string(font,Vector2(26,23),objective,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.Gold)
	draw_line(Vector2(12,33),Vector2(size.x-10,33),Style.Rim)
	draw_texture_rect(Paper,Rect2(6,40,18,18),false)
	draw_string(font,Vector2(27,55),"收集资料",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Style.Print)
	draw_string(font,Vector2(96,55),"%d 份" % cargo.count,HORIZONTAL_ALIGNMENT_RIGHT,size.x-105,17,Style.Mint)
