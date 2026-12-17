extends OptionButton

static var _pending := ConfigFile.new()
static var settings_path := "user://display.cfg":
	set(path):
		settings_path = path
		_pending.clear()
const BORDERLESS := Vector2i.ZERO
const EXCLUSIVE := Vector2i(-1, -1)

static var portrait_compat := _portrait_default()

static func _portrait_default() -> bool:
	if not OS.has_feature("android"): return false
	var cfg := ConfigFile.new()
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var fallback := adapter.contains("maleoon") or adapter.contains("maleon")
	if cfg.load(settings_path) != OK: return fallback
	return cfg.get_value("portrait", "compatibility", fallback)

static func pixel_pending() -> bool:
	return _pending.has_section_key("map", "pixel_actor")

static func pixel_enabled() -> bool:
	if pixel_pending():
		return _pending.get_value("map", "pixel_actor")
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	return cfg.get_value("map", "pixel_actor", true) != false

static func store_option(section: String, key: String, value: Variant) -> bool:
	# Keep session changes across scenes and retry them together on the next write.
	_pending.set_value(section, key, value)
	var cfg := ConfigFile.new()
	var result := cfg.load(settings_path)
	var path := ProjectSettings.globalize_path(settings_path)
	if result == ERR_PARSE_ERROR:
		# ConfigFile keeps the readable prefix. Preserve the original before repairing it.
		var backup := path + ".bad." + FileAccess.get_md5(path)
		if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(path, backup) != OK: return false
	elif result not in [OK, ERR_FILE_NOT_FOUND]:
		return false
	for group in _pending.get_sections():
		for option in _pending.get_section_keys(group):
			cfg.set_value(group, option, _pending.get_value(group, option))
	var temp := path + ".%d.tmp" % OS.get_process_id()
	if cfg.save(temp) != OK: return false
	if DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return false
	_pending.clear()
	return true

const Sizes := [Vector2i(1024,640), Vector2i(1280,720), Vector2i(1280,800),
	Vector2i(1440,900), Vector2i(1600,900), Vector2i(1680,1050), Vector2i(1920,1080),
	Vector2i(1920,1200), Vector2i(2560,1440), Vector2i(2560,1600)]
static var loaded := false

func _ready() -> void:
	name = "Resolution"
	if OS.has_feature("mobile"):
		hide()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	custom_minimum_size = Vector2(240, 38)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_font_size_override("font_size", 18)
	add_item("独占全屏")
	set_item_metadata(0, EXCLUSIVE)
	add_item("无边框窗口")
	set_item_metadata(1, BORDERLESS)
	var win := get_window()
	for dims: Vector2i in Sizes:
		add_item("分辨率　%d × %d" % [dims.x, dims.y])
		set_item_metadata(item_count - 1, dims)
	if not loaded:
		loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(settings_path) == OK and cfg.has_section_key("window","size") and "--resolution" not in OS.get_cmdline_args():
			var saved = cfg.get_value("window", "size")
			if saved is Vector2i and (saved in [EXCLUSIVE, BORDERLESS] or saved in Sizes):
				_apply(saved)
	item_selected.connect(_choose)
	win.size_changed.connect(_sync)
	visibility_changed.connect(_sync)
	_sync()

func _sync() -> void:
	if not is_visible_in_tree(): return
	var win := get_window()
	var limit := DisplayServer.screen_get_usable_rect(win.current_screen).size
	var current := win.size
	if win.mode == Window.MODE_FULLSCREEN: current = BORDERLESS
	elif win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN: current = EXCLUSIVE
	select(-1)
	for i in item_count:
		var dims: Vector2i = get_item_metadata(i)
		set_item_disabled(i, dims.x > limit.x or dims.y > limit.y)
		if current == dims: select(i)
	if selected < 0:
		text = "分辨率　%d × %d" % [current.x, current.y]

func _choose(index: int) -> void:
	if is_item_disabled(index): return
	var dims: Vector2i = get_item_metadata(index)
	_apply(dims)
	if not store_option("window", "size", dims): push_warning("Could not save window mode.")

func _apply(dims: Vector2i) -> void:
	var win := get_window()
	# Godot's non-exclusive fullscreen is a borderless desktop window.
	# Manually resizing an undecorated window to screen size triggers exclusive mode on Windows.
	if dims == BORDERLESS or dims == EXCLUSIVE:
		win.mode = Window.MODE_FULLSCREEN if dims == BORDERLESS else Window.MODE_EXCLUSIVE_FULLSCREEN
	else:
		var area := DisplayServer.screen_get_usable_rect(win.current_screen)
		if dims.x > area.size.x or dims.y > area.size.y: return
		win.mode = Window.MODE_WINDOWED
		win.size = dims
		win.move_to_center()
	_sync.call_deferred()
