extends Control
class_name JumpTitleScreen
## 标题页与关卡选择页。只负责展示与菜单操作，开始/继续/退出的副作用由 main.gd 执行。

signal start_requested
signal continue_requested
signal select_requested
signal level_requested(index: int)
signal custom_level_requested(index: int)
signal settings_changed(key: String, value: Variant)
signal quit_requested
signal back_requested

const VIEW_SIZE: Vector2 = Vector2(1280.0, 720.0)
const CREAM: Color = Color(0.965, 0.965, 0.83, 1.0)
const MINT: Color = Color(0.49, 0.86, 0.74, 1.0)
const AMBER: Color = Color(0.98, 0.76, 0.38, 1.0)
const MUTED: Color = Color(0.58, 0.68, 0.70, 1.0)
const INK: Color = Color(0.055, 0.12, 0.22, 1.0)
const BTN = Vector2(424.0, 44.0)
const BTN_GAP: float = 48.0
const BTN_X: float = 96.0
const BTN_Y: float = 348.0
const CARD_SIZE = Vector2(486.0, 132.0)
const CUSTOM_PAGE_SIZE: int = 8
const SETTINGS_ROWS: int = 5
const SETTINGS_SLIDER_X: float = 628.0
const SETTINGS_SLIDER_WIDTH: float = 292.0

var _font: Font
var _background: Texture2D
var _hero_texture: Texture2D
var _levels: Array[Dictionary] = []
var _custom_levels: Array[Dictionary] = []
var _settings: JumpSettingsStore
var _has_run: bool = false
var _selecting: bool = false
var _page_mode: String = "main"
var _menu_selected: int = 0
var _select_selected: int = 0
var _custom_selected: int = 0
var _custom_page: int = 0
var _settings_selected: int = 0
var _anim_time: float = 0.0
var _panel_style: StyleBoxFlat
var _button_style: StyleBoxFlat
var _button_selected_style: StyleBoxFlat
var _button_disabled_style: StyleBoxFlat
var _card_style: StyleBoxFlat
var _card_selected_style: StyleBoxFlat
var _card_done_style: StyleBoxFlat
var _back_style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 260
	size = VIEW_SIZE
	position = Vector2.ZERO
	_font = load("res://assets/fonts/FusionPixel12-zh_hans.otf.woff2")
	_background = load("res://assets/art/background/bg_title.png")
	_hero_texture = load("res://assets/art/characters/oopi_idle_00.png")
	_panel_style = _style(Color(0.032, 0.075, 0.14, 0.91), Color(0.30, 0.57, 0.54, 0.65), 1, 10)
	_button_style = _style(Color(0.06, 0.12, 0.21, 0.97), Color(0.36, 0.64, 0.58, 0.95), 2, 7)
	_button_selected_style = _style(AMBER, CREAM, 2, 7)
	_button_disabled_style = _style(Color(0.07, 0.11, 0.17, 0.72), Color(0.24, 0.32, 0.39, 0.6), 1, 7)
	_card_style = _style(Color(0.052, 0.10, 0.17, 0.98), Color(0.27, 0.45, 0.46, 0.95), 2, 8)
	_card_done_style = _style(Color(0.055, 0.125, 0.18, 0.98), Color(0.39, 0.62, 0.46, 0.95), 2, 8)
	_card_selected_style = _style(Color(0.12, 0.135, 0.15, 1.0), AMBER, 3, 8)
	_back_style = _style(Color(0.075, 0.13, 0.21, 0.98), Color(0.53, 0.64, 0.61, 0.9), 2, 8)
	visible = false


func _style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	return box


func bind_settings(store: JumpSettingsStore) -> void:
	_settings = store


func show_main(p_has_run: bool, p_levels: Array, p_custom_levels: Array = []) -> void:
	_has_run = p_has_run
	_levels.clear()
	_levels.assign(p_levels)
	_custom_levels.clear()
	_custom_levels.assign(p_custom_levels)
	_selecting = false
	_page_mode = "main"
	_menu_selected = 1 if _has_run else 0
	visible = true
	queue_redraw()


func show_level_select() -> void:
	_selecting = true
	_page_mode = "select"
	_select_selected = 0
	if not visible:
		visible = true
	queue_redraw()


func show_custom_page() -> void:
	_selecting = false
	_page_mode = "custom"
	_custom_selected = 0
	_custom_page = 0
	visible = true
	queue_redraw()


func show_settings_page() -> void:
	_selecting = false
	_page_mode = "settings"
	_settings_selected = 0
	visible = true
	queue_redraw()


func hide_title() -> void:
	visible = false


func is_selecting() -> bool:
	return visible and _selecting


func get_page_mode() -> String:
	return _page_mode


func get_main_button_rect(index: int) -> Rect2:
	return Rect2(BTN_X, BTN_Y + index * BTN_GAP, BTN.x, BTN.y)


func get_select_card_rect(index: int) -> Rect2:
	var col: int = index % 2
	var row: int = index / 2
	return Rect2(132.0 + col * 512.0, 156.0 + row * 144.0, CARD_SIZE.x, CARD_SIZE.y)


func get_select_back_rect() -> Rect2:
	return Rect2(460.0, 622.0, 360.0, 48.0)


func get_custom_card_rect(local_index: int) -> Rect2:
	var col: int = local_index % 2
	var row: int = local_index / 2
	return Rect2(132.0 + col * 512.0, 150.0 + row * 104.0, CARD_SIZE.x, 94.0)


func get_custom_back_rect() -> Rect2:
	return Rect2(460.0, 624.0, 360.0, 48.0)


func get_settings_row_rect(index: int) -> Rect2:
	return Rect2(316.0, 192.0 + index * 66.0, 648.0, 48.0)


func get_settings_back_rect() -> Rect2:
	return get_settings_row_rect(4)


func _process(delta: float) -> void:
	if visible:
		_anim_time += delta
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		_update_hover((event as InputEventMouseMotion).position)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			if _page_mode == "settings":
				_handle_settings_click(mouse.position)
			else:
				_update_hover(mouse.position)
				_activate_selected()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		match _page_mode:
			"select":
				_handle_select_key(key)
			"custom":
				_handle_custom_key(key)
			"settings":
				_handle_settings_key(key)
			_:
				_handle_main_key(key)
		get_viewport().set_input_as_handled()


func _handle_main_key(key: InputEventKey) -> void:
	match key.keycode:
		KEY_UP, KEY_W:
			_move_main(-1)
		KEY_DOWN, KEY_S:
			_move_main(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_activate_selected()
		KEY_ESCAPE:
			quit_requested.emit()


func _move_main(direction: int) -> void:
	for step in range(4):
		_menu_selected = wrapi(_menu_selected + direction, 0, 6)
		if _menu_selected != 1 or _has_run:
			return


func _handle_select_key(key: InputEventKey) -> void:
	match key.keycode:
		KEY_LEFT, KEY_A, KEY_UP, KEY_W:
			_select_selected = wrapi(_select_selected - 1, 0, _levels.size() + 1)
		KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
			_select_selected = wrapi(_select_selected + 1, 0, _levels.size() + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_activate_selected()
		KEY_ESCAPE, KEY_BACKSPACE:
			_back_requested()


func _handle_custom_key(key: InputEventKey) -> void:
	var total: int = _custom_levels.size() + 1
	match key.keycode:
		KEY_UP, KEY_W, KEY_LEFT, KEY_A:
			_custom_selected = wrapi(_custom_selected - 1, 0, total)
			_sync_custom_page()
		KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D:
			_custom_selected = wrapi(_custom_selected + 1, 0, total)
			_sync_custom_page()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_activate_custom()
		KEY_ESCAPE, KEY_BACKSPACE:
			_back_requested()


func _sync_custom_page() -> void:
	if _custom_selected >= _custom_levels.size():
		_custom_page = maxi(0, _custom_levels.size() - 1) / CUSTOM_PAGE_SIZE
	else:
		_custom_page = _custom_selected / CUSTOM_PAGE_SIZE


func _activate_custom() -> void:
	if _custom_selected < _custom_levels.size():
		custom_level_requested.emit(_custom_selected)
	else:
		_back_requested()


func _handle_settings_key(key: InputEventKey) -> void:
	match key.keycode:
		KEY_UP, KEY_W:
			_settings_selected = wrapi(_settings_selected - 1, 0, SETTINGS_ROWS)
			queue_redraw()
		KEY_DOWN, KEY_S:
			_settings_selected = wrapi(_settings_selected + 1, 0, SETTINGS_ROWS)
			queue_redraw()
		KEY_LEFT, KEY_A:
			_adjust_setting(_settings_selected, -1)
		KEY_RIGHT, KEY_D:
			_adjust_setting(_settings_selected, 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if _settings_selected == 4:
				_back_requested()
			else:
				_adjust_setting(_settings_selected, 1)
		KEY_ESCAPE, KEY_BACKSPACE:
			_back_requested()
		KEY_M:
			_set_setting("muted", not _settings.muted)
		KEY_F:
			_cycle_display_mode()


func _adjust_setting(row: int, direction: int) -> void:
	if _settings == null:
		return
	if row == 0:
		_set_setting("music_volume", clampf(snappedf(_settings.music_volume + direction * 0.05, 0.01), 0.0, 1.0))
	elif row == 1:
		_set_setting("sfx_volume", clampf(snappedf(_settings.sfx_volume + direction * 0.05, 0.01), 0.0, 1.0))
	elif row == 2:
		_set_setting("muted", not _settings.muted)
	elif row == 3:
		_cycle_display_mode()


func _cycle_display_mode() -> void:
	if _settings == null:
		return
	var modes: Array[String] = ["windowed", "fullscreen", "borderless"]
	var current_index: int = maxi(0, modes.find(_settings.display_mode))
	_set_setting("display_mode", modes[(current_index + 1) % modes.size()])


func _set_setting(key: String, value: Variant) -> void:
	if _settings == null or not _settings.set_value(key, value):
		return
	settings_changed.emit(key, value)
	queue_redraw()


func _update_hover(pos: Vector2) -> void:
	if _page_mode == "select":
		for i in range(_levels.size()):
			if get_select_card_rect(i).has_point(pos):
				_select_selected = i
				return
		if get_select_back_rect().has_point(pos):
			_select_selected = _levels.size()
	elif _page_mode == "custom":
		var page_start: int = _custom_page * CUSTOM_PAGE_SIZE
		for local_index in range(mini(CUSTOM_PAGE_SIZE, _custom_levels.size() - page_start)):
			if get_custom_card_rect(local_index).has_point(pos):
				_custom_selected = page_start + local_index
				return
		if get_custom_back_rect().has_point(pos):
			_custom_selected = _custom_levels.size()
			queue_redraw()
	elif _page_mode == "settings":
		for i in range(SETTINGS_ROWS):
			if get_settings_row_rect(i).has_point(pos):
				_settings_selected = i
				return
	else:
		for i in range(6):
			if i == 1 and not _has_run:
				continue
			if get_main_button_rect(i).has_point(pos):
				_menu_selected = i
				return


func _activate_selected() -> void:
	if _page_mode == "select":
		if _select_selected < _levels.size():
			level_requested.emit(_select_selected)
		else:
			_back_requested()
		return
	if _page_mode == "custom":
		_activate_custom()
		return
	if _page_mode == "settings":
		if _settings_selected == 4:
			_back_requested()
		elif _settings_selected < 4:
			# Clicking a row selects it; individual controls are handled below.
			_toggle_or_cycle_setting(_settings_selected)
		return
	match _menu_selected:
		0:
			start_requested.emit()
		1:
			if _has_run:
				continue_requested.emit()
		2:
			select_requested.emit()
			show_level_select()
		3:
			show_custom_page()
		4:
			show_settings_page()
		5:
			quit_requested.emit()


func _toggle_or_cycle_setting(row: int) -> void:
	if _settings == null:
		return
	if row == 2:
		_set_setting("muted", not _settings.muted)
	elif row == 3:
		_cycle_display_mode()


func _handle_settings_click(pos: Vector2) -> void:
	for i in range(SETTINGS_ROWS):
		if not get_settings_row_rect(i).has_point(pos):
			continue
		_settings_selected = i
		if i == 0 or i == 1:
			var volume: float = clampf((pos.x - SETTINGS_SLIDER_X) / SETTINGS_SLIDER_WIDTH, 0.0, 1.0)
			volume = snappedf(volume, 0.05)
			_set_setting("music_volume" if i == 0 else "sfx_volume", volume)
		elif i == 4:
			_back_requested()
		else:
			_toggle_or_cycle_setting(i)
		return


func _back_requested() -> void:
	_page_mode = "main"
	_selecting = false
	queue_redraw()
	back_requested.emit()


func _draw() -> void:
	if _background != null:
		draw_texture_rect(_background, Rect2(Vector2.ZERO, VIEW_SIZE), false)
	match _page_mode:
		"select":
			_draw_level_select()
		"custom":
			_draw_custom_levels()
		"settings":
			_draw_settings()
		_:
			_draw_main_menu()


func _draw_main_menu() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.012, 0.03, 0.07, 0.20), true)
	# 屋顶上升的小方灯，让标题背景有轻微的呼吸感。
	for i in range(12):
		var x: float = fposmod(i * 127.0 + _anim_time * (3.0 + float(i % 4) * 2.0), 1280.0)
		var y: float = 402.0 - float(i % 5) * 32.0 + sin(_anim_time * 0.6 + float(i)) * 4.0
		var alpha: float = 0.22 + 0.14 * sin(_anim_time * 1.2 + float(i) * 0.8)
		draw_rect(Rect2(int(x), int(y), 3, 3), Color(1.0, 0.80, 0.40, maxf(alpha, 0.05)), true)
	if _hero_texture != null:
		# O 从右侧屋顶探出头；原图 36×36，最近邻整数倍放大，仍是清脆的像素。
		draw_texture_rect(_hero_texture, Rect2(960.0, 465.0, 72.0, 72.0), false, Color(1, 1, 1, 0.96))
		draw_rect(Rect2(914.0, 545.0, 164.0, 14.0), Color(0.07, 0.15, 0.21, 0.9), true)
		draw_rect(Rect2(914.0, 545.0, 164.0, 4.0), Color(0.38, 0.78, 0.63, 0.9), true)

	draw_string(_font, Vector2(102.0, 196.0), "jump", HORIZONTAL_ALIGNMENT_LEFT, -1, 106, Color(0.015, 0.04, 0.08, 0.85))
	draw_string(_font, Vector2(97.0, 189.0), "jump", HORIZONTAL_ALIGNMENT_LEFT, -1, 106, AMBER)
	draw_string(_font, Vector2(102.0, 244.0), "O与机关城", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, CREAM)
	draw_string(_font, Vector2(102.0, 276.0), "别相信脚下的砖。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MINT)
	draw_string(_font, Vector2(102.0, 302.0), "六段短冒险 · 二十种机关 · 一次额外的空中机会", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)

	draw_style_box(_panel_style, Rect2(72.0, 334.0, 472.0, 310.0))
	var labels: Array[String] = ["开始游戏", "继续游戏", "关卡选择", "自定义关卡", "设置", "退出游戏"]
	for i in range(6):
		var rect: Rect2 = get_main_button_rect(i)
		var disabled: bool = i == 1 and not _has_run
		var selected: bool = _menu_selected == i and not disabled
		if disabled:
			draw_style_box(_button_disabled_style, rect)
		else:
			draw_style_box(_button_selected_style if selected else _button_style, rect)
		var fg: Color = INK if selected else (Color(0.48, 0.57, 0.61, 0.65) if disabled else CREAM)
		draw_string(_font, Vector2(rect.position.x + 34.0, rect.position.y + 30.0), labels[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, fg)
		if selected:
			draw_string(_font, Vector2(rect.position.x + 348.0, rect.position.y + 30.0), ">",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
		if disabled:
			draw_string(_font, Vector2(rect.position.x + rect.size.x - 150.0, rect.position.y + 29.0),
				"尚无进度", HORIZONTAL_ALIGNMENT_RIGHT, 126.0, 12, MUTED)

	draw_string(_font, Vector2(100.0, 686.0), "↑↓ / W S 选择    Enter / 空格 确认    也可直接点击",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	draw_string(_font, Vector2(924.0, 686.0), "原型版本 · 六段冒险", HORIZONTAL_ALIGNMENT_RIGHT, 260.0, 12, MUTED)


func _draw_level_select() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.012, 0.03, 0.07, 0.10), true)
	draw_style_box(_panel_style, Rect2(64.0, 54.0, 1152.0, 628.0))
	draw_string(_font, Vector2(94.0, 110.0), "关卡选择", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AMBER)
	draw_string(_font, Vector2(94.0, 138.0), "六段短冒险，任选一段重玩 · 完成记录仅在本次运行中保留",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	for i in range(_levels.size()):
		var info: Dictionary = _levels[i]
		var rect: Rect2 = get_select_card_rect(i)
		var cleared: bool = bool(info.get("cleared", false))
		var selected: bool = _select_selected == i
		draw_style_box(_card_selected_style if selected else (_card_done_style if cleared else _card_style), rect)
		if selected:
			draw_rect(Rect2(rect.position.x + 6.0, rect.position.y + 6.0,
				rect.size.x - 12.0, rect.size.y - 12.0), Color(0.98, 0.76, 0.38, 0.35), false, 1.0)
		draw_string(_font, Vector2(rect.position.x + 24.0, rect.position.y + 56.0),
			"%02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AMBER if selected else MUTED)
		draw_string(_font, Vector2(rect.position.x + 100.0, rect.position.y + 46.0),
			str(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 360.0, 22, CREAM)
		draw_string(_font, Vector2(rect.position.x + 100.0, rect.position.y + 78.0),
			"最佳用时  %s" % _format_time(float(info.get("best", -1.0))),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MINT if cleared else MUTED)
		draw_string(_font, Vector2(rect.position.x + rect.size.x - 154.0, rect.position.y + 42.0),
			"已通关" if cleared else "未通关", HORIZONTAL_ALIGNMENT_RIGHT, 130.0, 14,
			AMBER if cleared else MUTED)
		draw_line(Vector2(rect.position.x + 24.0, rect.position.y + 96.0),
			Vector2(rect.position.x + rect.size.x - 24.0, rect.position.y + 96.0),
			Color(0.42, 0.60, 0.58, 0.35), 1.0)
		draw_string(_font, Vector2(rect.position.x + 100.0, rect.position.y + 118.0),
			"点击或按 Enter 开始", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CREAM if selected else MUTED)
	var back_rect: Rect2 = get_select_back_rect()
	var back_selected: bool = _select_selected == _levels.size()
	draw_style_box(_button_selected_style if back_selected else _back_style, back_rect)
	draw_string(_font, Vector2(back_rect.position.x, back_rect.position.y + 32.0), "返回标题页",
		HORIZONTAL_ALIGNMENT_CENTER, back_rect.size.x, 18, INK if back_selected else CREAM)
	draw_string(_font, Vector2(96.0, 702.0), "方向键 / WASD 切换    Enter / 空格 确认    Esc 返回",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


func _draw_custom_levels() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.012, 0.03, 0.07, 0.10), true)
	draw_style_box(_panel_style, Rect2(64.0, 54.0, 1152.0, 628.0))
	draw_string(_font, Vector2(94.0, 110.0), "自定义关卡", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AMBER)
	draw_string(_font, Vector2(94.0, 138.0), "你另存或导入的关卡，保存在用户目录；不会覆盖主线关卡。",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	if _custom_levels.is_empty():
		draw_string(_font, Vector2(0.0, 318.0), "这里还没有你自己的关卡。",
			HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 24, CREAM)
		draw_string(_font, Vector2(0.0, 362.0), "打开任意关卡按 E 进入编辑器，按 Ctrl+Shift+S 另存为新关卡。",
			HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 16, MUTED)
		draw_string(_font, Vector2(0.0, 392.0), "进入编辑器后按 Ctrl+Shift+V 可粘贴别人分享的关卡文本。",
			HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 16, MUTED)
	else:
		var page_start: int = _custom_page * CUSTOM_PAGE_SIZE
		var visible_count: int = mini(CUSTOM_PAGE_SIZE, _custom_levels.size() - page_start)
		for local_index in range(visible_count):
			var global_index: int = page_start + local_index
			var info: Dictionary = _custom_levels[global_index]
			var rect: Rect2 = get_custom_card_rect(local_index)
			var selected: bool = _custom_selected == global_index
			draw_style_box(_card_selected_style if selected else _card_style, rect)
			draw_string(_font, Vector2(rect.position.x + 22.0, rect.position.y + 40.0),
				"自定 %02d" % (global_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, AMBER if selected else MUTED)
			draw_string(_font, Vector2(rect.position.x + 132.0, rect.position.y + 38.0),
				str(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 330.0, 20, CREAM)
			draw_string(_font, Vector2(rect.position.x + 132.0, rect.position.y + 70.0),
				"用户关卡 · 主题 %d · 点击或 Enter 开始" % int(info.get("theme", 1)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MINT if selected else MUTED)
	var back_rect: Rect2 = get_custom_back_rect()
	var back_selected: bool = _custom_selected == _custom_levels.size()
	draw_style_box(_button_selected_style if back_selected else _back_style, back_rect)
	draw_string(_font, Vector2(back_rect.position.x, back_rect.position.y + 32.0), "返回标题页",
		HORIZONTAL_ALIGNMENT_CENTER, back_rect.size.x, 18, INK if back_selected else CREAM)
	if _custom_levels.size() > CUSTOM_PAGE_SIZE:
		draw_string(_font, Vector2(980.0, 110.0), "第 %d / %d 页" % [_custom_page + 1,
			(_custom_levels.size() + CUSTOM_PAGE_SIZE - 1) / CUSTOM_PAGE_SIZE],
			HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 14, MUTED)
	draw_string(_font, Vector2(96.0, 702.0), "方向键 / WASD 选择    翻页自动切换    Enter / 空格 开始    Esc 返回",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


func _draw_settings() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.012, 0.03, 0.07, 0.16), true)
	draw_style_box(_panel_style, Rect2(244.0, 50.0, 792.0, 610.0))
	draw_string(_font, Vector2(316.0, 108.0), "设置", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AMBER)
	draw_string(_font, Vector2(316.0, 138.0), "调好的音量与窗口模式会记住，下次打开仍然生效。",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	var labels: Array[String] = ["音乐音量", "音效音量", "静音", "显示模式", "返回标题页"]
	for i in range(SETTINGS_ROWS):
		var rect: Rect2 = get_settings_row_rect(i)
		var selected: bool = _settings_selected == i
		draw_style_box(_card_selected_style if selected else _card_style, rect)
		if selected:
			draw_rect(Rect2(rect.position.x + 3.0, rect.position.y + 6.0, 4.0, rect.size.y - 12.0), AMBER, true)
		var fg: Color = CREAM
		draw_string(_font, Vector2(rect.position.x + 22.0, rect.position.y + 31.0), labels[i],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 20, fg)
		if _settings == null:
			continue
		if i == 0 or i == 1:
			var value: float = _settings.music_volume if i == 0 else _settings.sfx_volume
			var bar := Rect2(SETTINGS_SLIDER_X, rect.position.y + 17.0, SETTINGS_SLIDER_WIDTH, 14.0)
			draw_rect(bar.grow(2.0), Color(0.015, 0.035, 0.07, 1.0), true)
			draw_rect(bar, Color(0.18, 0.27, 0.31, 1.0), true)
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * value, bar.size.y)),
				AMBER if selected else MINT, true)
			draw_rect(Rect2(bar.position.x + bar.size.x * value - 3.0, bar.position.y - 4.0, 6.0, 22.0), CREAM, true)
			draw_string(_font, Vector2(944.0, rect.position.y + 31.0), "%d%%" % int(round(value * 100.0)),
				HORIZONTAL_ALIGNMENT_RIGHT, 68.0, 18, AMBER if selected else MUTED)
		elif i == 2:
			draw_string(_font, Vector2(856.0, rect.position.y + 31.0), "开（全部静音）" if _settings.muted else "关",
				HORIZONTAL_ALIGNMENT_RIGHT, 128.0, 18, AMBER if selected else CREAM)
		elif i == 3:
			var mode_text: String = "窗口"
			if _settings.display_mode == "fullscreen":
				mode_text = "全屏"
			elif _settings.display_mode == "borderless":
				mode_text = "无边框窗口"
			draw_string(_font, Vector2(790.0, rect.position.y + 31.0), mode_text,
				HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 18, AMBER if selected else CREAM)
			draw_string(_font, Vector2(rect.position.x + 252.0, rect.position.y + 30.0), "←"
				if selected else "", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
		elif i == 4:
			draw_string(_font, Vector2(rect.position.x + 300.0, rect.position.y + 31.0),
				"Esc", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	draw_string(_font, Vector2(316.0, 604.0), "↑↓ / W S 选择     ←→ / A D 调整     Enter / 空格 切换",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	draw_string(_font, Vector2(0.0, 706.0), "Esc 返回标题页     ·     M 静音     ·     F 切换窗口模式",
		HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 12, MUTED)


func _format_time(seconds: float) -> String:
	if seconds < 0.0:
		return "--:--.-"
	var minutes: int = int(seconds) / 60
	var secs: int = int(seconds) % 60
	var tenths: int = int(seconds * 10.0) % 10
	return "%02d:%02d.%d" % [minutes, secs, tenths]
