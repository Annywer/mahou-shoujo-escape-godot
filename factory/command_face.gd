extends Control

const Symbols := preload("res://factory/art/commands/field_symbols.svg")
const Glyphs := [&"punch",&"kick",&"perception",&"bolt",&"unlock",&"stand",&"sit",&"lie",&"gait",&"reverse",&"muscle",&"decoy",&"invisible",&"calm",&"burst",&"blade",&"remote_unlock",
	&"mouth",&"hands",&"eyes",&"mouth_blocked",&"hands_blocked",&"eyes_blocked",&"telekinesis",&"crouch",&"teleport"]
const Spell := preload("res://player/spell.gd")
const RemoteUnlock := preload("res://player/remote_spell.tres")
const SpellSymbols := {
	Spell.Effect.PERCEPTION: &"perception", Spell.Effect.BOLT: &"bolt", Spell.Effect.UNLOCK: &"unlock",
	Spell.Effect.MUSCLE: &"muscle", Spell.Effect.DECOY: &"decoy", Spell.Effect.INVISIBLE: &"invisible",
	Spell.Effect.CALM: &"calm", Spell.Effect.BURST: &"burst", Spell.Effect.BLADE: &"blade",
	Spell.Effect.TELEPORT: &"teleport",
}
static var icons: Dictionary[StringName, AtlasTexture] = {}
const Style := preload("res://factory/interface_finish.gd")
const BodyFont := preload("res://factory/art/fonts/body.otf")
const Blue := Color("#a6c4ed")
const Paper := Style.Paper
var button: Button
var glyph_cell := Rect2()
var accent := Blue
var posture := false

static func symbol_region(symbol: StringName) -> Rect2:
	var index := Glyphs.find(symbol)
	var edge := Symbols.get_width() / 5.0
	return Rect2((index % 5)*edge, floorf(index / 5.0)*edge, edge, edge)

static func symbol_texture(symbol: StringName) -> AtlasTexture:
	if not icons.has(symbol):
		var icon := AtlasTexture.new()
		icon.atlas = Symbols
		icon.region = symbol_region(symbol)
		icon.filter_clip = true
		icons[symbol] = icon
	return icons[symbol]

static func spell_texture(spell: Spell) -> AtlasTexture:
	return symbol_texture(&"remote_unlock" if spell == RemoteUnlock else SpellSymbols[spell.effect])

func mount(target: Button, symbol: StringName, is_pose := false) -> void:
	button = target
	glyph_cell = symbol_region(symbol)
	posture = is_pose
	name = "CommandArt"
	var blank := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, blank)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		button.add_theme_color_override(state, Color.TRANSPARENT)
	button.clip_text = true
	button.custom_minimum_size = Vector2(70 if posture else 46, 36)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(self)
	button.move_child(self, 0)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.draw.connect(queue_redraw)

func _tab(highlight: bool, selected: bool) -> void:
	var surface := Style.Gold if selected else (Color("#31465b") if highlight else Color("#1b2a3c"))
	draw_rect(Rect2(Vector2.ZERO,size),surface)
	if not selected:
		draw_rect(Rect2(Vector2.ZERO,size),Style.Gold if highlight else Style.Rim,false,1)
	else:
		Style.spark(self,Vector2(7,7),4,Color("#966438"))

func _badge(pos: Vector2, text: String, selected: bool, disabled: bool) -> float:
	if text.is_empty():
		return 0.0
	var width := maxf(16, ceilf(BodyFont.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x)+5)
	draw_rect(Rect2(pos+Vector2(0,1),Vector2(width,17)), Color("#131726"))
	draw_rect(Rect2(pos,Vector2(width,16)), Color("#584531") if selected else Color("#34445b"))
	draw_line(pos+Vector2(2,0),pos+Vector2(width-2,0),Style.Gold if selected else Color("#74809f"),1)
	var color := Color("#edebff") if selected else (Color("#b7bfd5") if disabled else Color("#dce3f7"))
	draw_string(BodyFont,pos+Vector2(0,13),text,HORIZONTAL_ALIGNMENT_CENTER,width,13,color)
	return width+7

func _draw() -> void:
	var mode := button.get_draw_mode()
	var hovered := mode in [BaseButton.DRAW_HOVER, BaseButton.DRAW_HOVER_PRESSED] or button.has_focus()
	var selected := posture and button.toggle_mode and button.button_pressed
	var pressed := mode in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
	var disabled := button.disabled
	var parts := button.text.split("  ",false,1)
	if parts.is_empty():
		return
	var title := parts[-1]
	var key := parts[0] if parts.size()>1 else ""
	var center := Vector2(17, roundf(size.y*0.5))
	var tint := Style.Midnight if selected else (Color("#96a0ba") if disabled else (Paper if posture else accent))
	var text_color := Style.Midnight if selected else (Color("#c2cce2") if disabled else Paper)
	if posture:
		_tab(hovered or pressed,selected)
		var compact := size.x < 88 and not key.is_empty()
		var points := (15 if size.x >= 76 else 14) if compact else 17
		var width := BodyFont.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
		var badge_w := 0.0 if key.is_empty() else maxf(16,BodyFont.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+5)+3
		var icon_w := 18 if compact else 26
		var left := roundf((size.x-icon_w-width-badge_w)*0.5)
		center.x = left + icon_w*0.5
		draw_string(BodyFont,Vector2(left+icon_w, center.y+5),title,HORIZONTAL_ALIGNMENT_LEFT,-1,points,text_color)
		_badge(Vector2(left+icon_w+width+3,center.y-8),key,selected,disabled)
	else:
		var fill := Color("#493f42") if hovered or pressed else Color("#292938")
		draw_rect(Rect2(Vector2.ZERO,size),fill)
		draw_rect(Rect2(Vector2.ZERO,size),Color("#f3c590") if hovered else Style.Edge,false,1)
		var narrow := size.x<74
		center = Vector2(roundf(size.x/2),roundf(size.y*.45))
		_badge(Vector2(4,4),key,false,disabled)
		draw_string(BodyFont,Vector2(0,size.y-8),title,HORIZONTAL_ALIGNMENT_CENTER,size.x,15 if narrow else 17,text_color)
	var extent := Vector2.ONE * ((10 if size.x < 88 and not key.is_empty() else 12) if posture else (14 if size.x < 74 else 17))
	draw_texture_rect_region(Symbols,Rect2(center-extent,extent*2),glyph_cell,tint)
	if button.has_focus():
		draw_line(Vector2(5,size.y-1),Vector2(size.x-6,size.y-1),accent,2,true)
