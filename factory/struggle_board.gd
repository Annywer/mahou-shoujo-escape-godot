extends Control

const Style := preload("res://factory/interface_finish.gd")
const Round := preload("res://player/balance_struggle.gd")
const BG := Color("#121d2a")
const LINE := Color("#344555")
const DIM := Color("#8496a4")
const METAL := Color("#d3dde0")
const MINT := Color("#79d9c5")
const AMBER := Color("#ebbd80")
const CORAL := Color("#fa9279")
var track_y: float:
	get: return maxf(90.0, size.y * 0.5)

const Instrument := preload("res://factory/qte_instrument.gd")
var flash := 0.0
var flash_positions := PackedVector2Array()
var round_state: Round
var keys := PackedStringArray(["A", "D"])

func key_origin(side: int) -> Vector2:
	return Instrument.key_origin(size.x, track_y + 40, side)

func _draw() -> void:
	if not round_state:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Style.Plate)
	_draw_progress()
	var mid := size.x * 0.5
	var pitch := (mid - 20.0) / Round.RAIL_LENGTH
	var rail := Rect2(20, track_y-20, size.x-40, 40)
	draw_rect(rail, Color("#181e31"))
	for i in range(41):
		var at := rail.position.x+rail.size.x*i/40
		draw_line(Vector2(at,rail.end.y),Vector2(at,rail.end.y-(9 if i%5==0 else 4)),Color("#8592b0"),1)
	for y in [rail.position.y, rail.end.y]:
		draw_line(Vector2(rail.position.x,y),Vector2(rail.end.x,y),LINE,1)
	draw_dashed_line(Vector2(mid, track_y - 44), Vector2(mid, track_y + 43), DIM, 1, 3)
	for side in 2:
		if round_state.zones[side].y > 0.0:
			_draw_zone(side, mid, pitch)
	var lx := mid - pitch * round_state.ends.x
	var rx := mid + pitch * round_state.ends.y
	_draw_strap(lx, rx)
	for side in 2:
		var x := lx if side == 0 else rx
		var ink := METAL
		if round_state.on_target(side):
			ink = MINT
		elif round_state.held[side] and round_state.phase != Round.Phase.FINISHED:
			ink = AMBER
		Instrument.shuttle(self,x,track_y,ink)
		Instrument.keycap(self, key_origin(side), keys[side], round_state.zones[side].y > 0.0, round_state.held[side])
	if flash>0:
		var tint := MINT
		tint.a = flash
		for pos in flash_positions:
			draw_arc(pos,12+(1-flash)*29,0,TAU,40,tint,1.8,true)

func _draw_progress() -> void:
	var top := track_y - 93.0
	var font := get_theme_default_font()
	var percent := preload("res://factory/restraint_meter.gd").format_amount(round_state.quality() * 100.0) + "%"
	draw_string(font, Vector2(18,top+28), "本轮进度", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Style.Print)
	draw_string(Style.Display, Vector2(0,top+31), percent, HORIZONTAL_ALIGNMENT_RIGHT, size.x-18, 25, Style.Print)
	var start := 100.0
	var width := size.x - start - 104.0
	var y := top + 29.0
	draw_line(Vector2(18,top+43), Vector2(size.x-18,top+43),Color("#545e7d"),1)
	var scored := round_state.scored_steps()
	for i in range(round_state.ordinary_zones + 1):
		var left := width * round_state.quality_after(i)
		var right := width * round_state.quality_after(i + 1)
		var segment := Rect2(start + left, y - 12.0, right - left - 3.0, 9.0)
		draw_rect(segment, Style.PrintedGreen if i < scored else Color("#444d69"))
		if i == scored and round_state.phase != Round.Phase.FINISHED:
			draw_rect(segment, Style.PrintedGreen, false, 1.5)

func score_pulse(ends: Vector2, scoring_side: int) -> void:
	var mid := size.x*.5
	var pitch := (mid-20)/Round.RAIL_LENGTH
	flash_positions.clear()
	for side in 2:
		if scoring_side < 0 or side == scoring_side:
			flash_positions.append(Vector2(mid+(-1 if side==0 else 1)*pitch*ends[side],track_y))
	flash = 1
	queue_redraw()

func _process(delta: float) -> void:
	if flash > 0:
		flash = maxf(flash-delta*2.8,0)
		queue_redraw()

func _draw_zone(side: int, mid: float, pitch: float) -> void:
	var zone := round_state.zones[side]
	var direction := -1.0 if side == 0 else 1.0
	var inner := mid + direction * pitch * zone.x
	var outer := mid + direction * pitch * zone.y
	var band := Rect2(minf(inner,outer), track_y-20, absf(outer-inner), 40)
	var aligned := round_state.on_target(side)
	var tint := Color("#c1f1c8") if aligned else Color("#95d8b0")
	draw_rect(band, Color("#36765b") if aligned else Color("#31564a"))
	var stripe_x := band.position.x + 4.0
	while stripe_x + 4.0 < band.end.x:
		draw_line(Vector2(stripe_x, band.end.y-2), Vector2(stripe_x+4, band.end.y-8),tint,1)
		stripe_x += 9.0
	draw_rect(Rect2(band.position,Vector2(band.size.x,3)),tint)
	for x in [inner,outer]:
		draw_line(Vector2(x,track_y-24),Vector2(x,track_y+20),tint,1.5)
	var progress := clampf(round_state.dwell / round_state.hold_seconds, 0.0, 1.0)
	var fill_end := lerpf(inner, outer, progress)
	draw_rect(Rect2(band.position.x,track_y+26,band.size.x,5),LINE)
	draw_rect(Rect2(minf(inner,fill_end),track_y+26,absf(fill_end-inner),5),Style.PrintedGreen)

func _draw_strap(lx: float, rx: float) -> void:
	var pull := round_state.pull_fraction
	var taut := smoothstep(0.0, 1.0, maxf(pull.x, pull.y))
	var bow := minf(19.0, (rx - lx) * 0.11) * (1.0 - taut)
	var skew := 0.8 * (pull.x - pull.y)
	var strap := PackedVector2Array()
	for i in 41:
		var t := i / 40.0
		var sag := bow * 4.0 * t * (1.0-t) * (1.0 + skew * (2.0*t-1.0))
		strap.append(Vector2(lerpf(lx,rx,t), track_y + sag))
	draw_polyline(strap,Color("#443632"),lerpf(13,10,taut),true)
	draw_polyline(strap,Color("#ab8467"),lerpf(8,6,taut),true)
	draw_polyline(strap,Color("#d3ac83").lerp(Color("#efd2a2"),taut),1.5,true)
	for i in range(2,39,2):
		draw_line(strap[i]+Vector2(0,2),strap[i].lerp(strap[i+1],0.6)+Vector2(0,2),Color("#71523f"),1)
	draw_set_transform(strap[20],(strap[21]-strap[19]).angle())
	draw_circle(Vector2.ZERO, 11, BG, true, -1, true)
	Instrument.dial(self,Vector2.ZERO,9.5,taut,MINT.lerp(AMBER,taut))
	draw_set_transform(Vector2.ZERO)
