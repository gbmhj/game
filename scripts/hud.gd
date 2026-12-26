extends Control
class_name GameHud
## 屏幕空间界面：顶栏、编辑画笔栏、提示、通关与暂停菜单全部本地自绘。
## 鼠标按键由 main.gd 处理；HUD 本身保持 MOUSE_FILTER_IGNORE，以免拦住编辑器。

const VIEW_SIZE: Vector2 = Vector2(1280.0, 720.0)
const CREAM: Color = Color(0.965, 0.965, 0.83, 1.0)
const MINT: Color = Color(0.49, 0.86, 0.74, 1.0)
const AMBER: Color = Color(0.98, 0.76, 0.38, 1.0)
const MUTED: Color = Color(0.62, 0.72, 0.73, 1.0)
const INK: Color = Color(0.055, 0.12, 0.22, 1.0)
const HOT: Color = Color(1.0, 0.55, 0.43, 1.0)
const GAME_TITLE: String = "jump"
const GAME_SUBTITLE: String = "O与机关城"

var level: LevelController = null
var editor: LevelEditor = null

var clear_visible: bool = false
var clear_choice: int = 0
var _clear_data: Dictionary = {}
var _clear_elapsed: float = 0.0
const CLEAR_BUTTON_REVEAL: float = 0.66
const CLEAR_REVEAL_END: float = 0.96
var pause_visible: bool = false
var pause_choice: int = 0

var _font: Font
var _bar_texture: Texture2D
var _clear_texture: Texture2D
var _toast_texture: Texture2D
var _dock_style: StyleBoxFlat
var _edit_dock_style: StyleBoxFlat
var _key_style: StyleBoxFlat
var _tag_style: StyleBoxFlat
var _card_style: StyleBoxFlat
var _cta_style: StyleBoxFlat
var _option_style: StyleBoxFlat
var _toast_style: StyleBoxTexture
var _toast_text: String = ""
var _toast_left: float = 0.0
var _damage_flash: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 200
	size = VIEW_SIZE
	position = Vector2.ZERO
	_font = load("res://assets/fonts/FusionPixel12-zh_hans.otf.woff2")
	_bar_texture = load("res://assets/art/ui/hud_bar.png")
	_clear_texture = load("res://assets/art/ui/clear_panel.png")
	_toast_texture = load("res://assets/art/ui/toast_panel.png")

	_dock_style = StyleBoxFlat.new()
	_dock_style.bg_color = Color(0.027, 0.058, 0.118, 0.95)
	_dock_style.border_color = Color(0.24, 0.48, 0.48, 0.9)
	_dock_style.border_width_top = 2

	_edit_dock_style = _dock_style.duplicate()
	for corner in ["corner_radius_top_left", "corner_radius_top_right",
			"corner_radius_bottom_left", "corner_radius_bottom_right"]:
		_edit_dock_style.set(corner, 7)
	_edit_dock_style.border_width_left = 2
	_edit_dock_style.border_width_right = 2
	_edit_dock_style.border_width_bottom = 2

	_key_style = _make_style(Color(0.095, 0.19, 0.27, 1.0), Color(0.40, 0.70, 0.64, 0.95), 2, 4)
	_tag_style = _make_style(Color(0.22, 0.15, 0.08, 0.97), AMBER, 2, 5)
	_card_style = _make_style(Color(0.052, 0.10, 0.18, 0.98), Color(0.28, 0.50, 0.49, 0.95), 2, 6)
	_cta_style = _make_style(AMBER, CREAM, 2, 7)
	_option_style = _make_style(Color(0.065, 0.13, 0.22, 0.98), Color(0.37, 0.62, 0.56, 0.95), 2, 7)

	_toast_style = StyleBoxTexture.new()
	_toast_style.texture = _toast_texture
	_toast_style.texture_margin_left = 26.0
	_toast_style.texture_margin_right = 26.0
	_toast_style.texture_margin_top = 16.0
	_toast_style.texture_margin_bottom = 16.0


func _make_style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


func bind(level_ref: LevelController, editor_ref: LevelEditor) -> void:
	level = level_ref
	editor = editor_ref


func toast(text: String, duration: float = 2.6) -> void:
	if text.strip_edges().is_empty():
		return
	_toast_text = text
	_toast_left = maxf(duration, 0.4)
	queue_redraw()


func clear_toast() -> void:
	_toast_text = ""
	_toast_left = 0.0
	queue_redraw()


func flash_damage() -> void:
	_damage_flash = 1.0


func show_clear(summary: Dictionary) -> void:
	_clear_data = summary
	_clear_elapsed = 0.0
	clear_visible = true
	clear_choice = 0
	pause_visible = false
	_toast_left = 0.0
	queue_redraw()


func hide_clear() -> void:
	clear_visible = false
	_clear_elapsed = 0.0
	_clear_data.clear()
	queue_redraw()


func show_pause() -> void:
	pause_visible = true
	pause_choice = 0
	clear_toast()
	queue_redraw()


func hide_pause() -> void:
	pause_visible = false
	queue_redraw()


func set_clear_choice(index: int) -> void:
	clear_choice = clampi(index, 0, 1)
	queue_redraw()


func set_pause_choice(index: int) -> void:
	pause_choice = clampi(index, 0, 2)
	queue_redraw()


func get_clear_button_rect(index: int) -> Rect2:
	var x: float = 300.0 + 50.0 + index * 300.0
	return Rect2(x, 192.0 + 215.0, 280.0, 38.0)


func get_pause_button_rect(index: int) -> Rect2:
	return Rect2(430.0, 312.0 + index * 58.0, 420.0, 46.0)


func _process(delta: float) -> void:
	if clear_visible:
		_clear_elapsed += delta
	if _toast_left > 0.0:
		_toast_left -= delta
	if _damage_flash > 0.0:
		_damage_flash = maxf(0.0, _damage_flash - delta * 3.6)
	queue_redraw()


func _draw() -> void:
	_draw_top_bar()
	if _damage_flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(1.0, 0.25, 0.2, _damage_flash * 0.22), true)
	if editor != null and editor.active and editor.help_visible:
		_draw_editor_help_overlay()
	elif pause_visible:
		_draw_pause_overlay()
	elif clear_visible:
		_draw_clear_overlay()
	elif _toast_left > 0.0:
		_draw_toast()


func _draw_top_bar() -> void:
	if _bar_texture != null:
		draw_texture(_bar_texture, Vector2.ZERO)
	else:
		draw_rect(Rect2(0.0, 0.0, 1280.0, 96.0), Color(0.035, 0.07, 0.14, 0.96), true)
	draw_rect(Rect2(0.0, 80.0, 1280.0, 16.0), Color(0.027, 0.058, 0.118, 0.97), true)
	draw_line(Vector2(0.0, 80.0), Vector2(1280.0, 80.0), Color(0.24, 0.48, 0.48, 0.35), 1.0)

	draw_string(_font, Vector2(26.0, 42.0), GAME_TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 32, CREAM)
	draw_string(_font, Vector2(28.0, 65.0), GAME_SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MINT)

	var title: String = GAME_TITLE
	var number: int = 1
	if level != null:
		title = level.current_title.to_upper()
		number = level.current_index + 1

	if editor != null and editor.active:
		draw_string(_font, Vector2(325.0, 28.0),
			"编辑模式   第 %02d / %02d 关" % [number, maxi(level.level_count, 1)],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
		draw_string(_font, Vector2(325.0, 55.0), title,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, CREAM)
		var brush_label: String = "画笔 [%d/%d] %s：%s" % [
			editor.get_page_number(), editor.get_page_count(), editor.get_selected_key(), editor.get_selected_name()
		]
		if editor.is_selected_rotatable():
			brush_label += "  旋转 %d 度" % int(editor.get_selected_rotation_degrees())
		draw_string(_font, Vector2(325.0, 76.0), brush_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MINT)
		_draw_editor_palette()
		draw_string(_font, Vector2(26.0, 93.0),
			"左键拖拽填充 右键擦除 Shift拖选 Q旋转/翻页 F1快捷键 Ctrl+S保存 E试玩 Tab换关",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CREAM)
	else:
		var label: String = "第 %02d / %02d 关" % [number, maxi(level.level_count if level != null else 1, 1)]
		draw_string(_font, Vector2(325.0, 28.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
		draw_string(_font, Vector2(325.0, 56.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CREAM)
		var elapsed: float = level.session_time if level != null else 0.0
		var saves: int = level.hits if level != null else 0
		_draw_stat(Vector2(762.0, 22.0), "用时", _format_time(elapsed), AMBER)
		_draw_stat(Vector2(934.0, 22.0), "尝试", "%02d" % (saves + 1), CREAM)
		_draw_stat(Vector2(1108.0, 22.0), "受击", "%02d" % saves, MINT)
		draw_string(_font, Vector2(26.0, 93.0),
			"A/D 移动   空格 跳跃   再按空格 二段跳",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
		draw_string(_font, Vector2(770.0, 93.0),
			"Esc 暂停  E 编辑  R 重载  Tab 换关",
			HORIZONTAL_ALIGNMENT_RIGHT, 484.0, 12, MUTED)


func _draw_stat(pos: Vector2, label: String, value: String, value_color: Color) -> void:
	draw_string(_font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)
	draw_string(_font, pos + Vector2(0.0, 32.0), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, value_color)


func _draw_editor_palette() -> void:
	if editor == null:
		return
	var palette: Rect2 = Rect2(editor.palette_rect.position, Vector2(editor.palette_rect.size.x, 78.0))
	draw_style_box(_edit_dock_style, palette)
	var first_index: int = editor.page * 10
	for slot in range(10):
		var index: int = first_index + slot
		if index >= editor.brush_textures.size():
			break
		var item_left: float = editor.palette_start_x + slot * editor.palette_item_width
		var item_rect := Rect2(item_left + 1.0, 4.0, editor.palette_item_width - 3.0, 64.0)
		if index == editor.selected_index:
			draw_style_box(_tag_style, item_rect)
		else:
			draw_style_box(_key_style, item_rect)
		var brush_code: String = str(LevelEditor.TOOL_CODES[index])
		var brush_texture: Texture2D = editor.brush_textures[index]
		if LevelController.is_rotatable_spike_code(brush_code):
			brush_texture = editor.get_preview_texture_for_slot(index)
			draw_set_transform(
				Vector2(item_left + editor.palette_item_width * 0.5, 24.0),
				deg_to_rad(editor.get_rotation_degrees_for_slot(index)),
				Vector2.ONE
			)
			draw_texture_rect(brush_texture, Rect2(-16.0, -16.0, 32.0, 32.0), false, Color.WHITE)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(
				brush_texture,
				Rect2(item_left + (editor.palette_item_width - 32.0) * 0.5, 8.0, 32.0, 32.0),
				false,
				Color(1.0, 1.0, 1.0, 1.0)
			)
		var selected: bool = index == editor.selected_index
		draw_string(_font, Vector2(item_left, 67.0), str((slot + 1) % 10),
			HORIZONTAL_ALIGNMENT_CENTER, editor.palette_item_width, 12,
			AMBER if selected else CREAM)
	# Page flip tab is clickable in editor.gd; the HUD only paints it.
	draw_style_box(_key_style, editor.palette_next_rect)
	draw_string(_font, Vector2(editor.palette_next_rect.position.x, 34.0), "Shift+Q",
		HORIZONTAL_ALIGNMENT_CENTER, editor.palette_next_rect.size.x, 12, CREAM)
	draw_string(_font, Vector2(editor.palette_next_rect.position.x, 59.0),
		"%d / %d 页" % [editor.get_page_number(), editor.get_page_count()],
		HORIZONTAL_ALIGNMENT_CENTER, editor.palette_next_rect.size.x, 12, AMBER)


func _draw_toast() -> void:
	var text_width: float = _text_width(_toast_text, 12)
	var width: float = clampf(text_width + 78.0, 620.0, 1230.0)
	var x: float = (VIEW_SIZE.x - width) * 0.5
	var y: float = 112.0
	draw_style_box(_toast_style, Rect2(x, y, width, 52.0))
	draw_string(_font, Vector2(x + 30.0, y + 32.0), _toast_text,
		HORIZONTAL_ALIGNMENT_LEFT, width - 54.0, 12, CREAM)


func _draw_editor_help_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.018, 0.036, 0.078, 0.62), true)
	var panel := Rect2(188.0, 112.0, 904.0, 538.0)
	draw_style_box(_card_style, panel)
	draw_rect(Rect2(panel.position.x + 16.0, panel.position.y + 14.0,
		panel.size.x - 32.0, panel.size.y - 28.0), Color(0.32, 0.62, 0.57, 0.20), false, 1.0)
	draw_string(_font, Vector2(panel.position.x, panel.position.y + 48.0), "编辑器快捷键",
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 24, AMBER)
	var lines: Array[String] = editor.get_help_lines()
	var line_y: float = panel.position.y + 86.0
	for line in lines:
		draw_string(_font, Vector2(panel.position.x + 38.0, line_y), line,
			HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 76.0, 12, CREAM)
		line_y += 33.0
	draw_string(_font, Vector2(panel.position.x, panel.end.y - 26.0),
		"F1 / Esc 关闭帮助", HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 12, MUTED)


func _draw_menu_button(rect: Rect2, label: String, selected: bool, font_size: int = 18) -> void:
	draw_style_box(_cta_style if selected else _option_style, rect)
	draw_string(_font, Vector2(rect.position.x, rect.position.y + rect.size.y * 0.5 + font_size * 0.38),
		label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, INK if selected else CREAM)


func _draw_clear_overlay() -> void:
	var fade: float = clampf(_clear_elapsed / 0.18, 0.0, 1.0)
	var panel_in: float = clampf((_clear_elapsed - 0.02) / 0.28, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.018, 0.036, 0.078, 0.82 * fade), true)
	var panel_pos := Vector2(300.0, 192.0 + (1.0 - panel_in) * 16.0)
	var panel_alpha: float = fade * panel_in
	if _clear_texture != null:
		draw_texture(_clear_texture, panel_pos, Color(1.0, 1.0, 1.0, panel_alpha))
	else:
		draw_rect(Rect2(panel_pos, Vector2(680.0, 330.0)), Color(0.04, 0.08, 0.16, panel_alpha), true)
	draw_string(_font, Vector2(panel_pos.x, panel_pos.y + 52.0), "通关成功！",
		HORIZONTAL_ALIGNMENT_CENTER, 680.0, 36, Color(AMBER, panel_alpha))
	var title: String = str(_clear_data.get("title", GAME_TITLE))
	draw_string(_font, Vector2(panel_pos.x, panel_pos.y + 82.0), title,
		HORIZONTAL_ALIGNMENT_CENTER, 680.0, 12, Color(MINT, panel_alpha))

	var cards_top: float = panel_pos.y + 94.0
	var values: Array[String] = [
		_format_time(float(_clear_data.get("time", 0.0))),
		"%02d" % int(_clear_data.get("attempts", 1)),
		"%02d" % int(_clear_data.get("saves", 0)),
	]
	var labels: Array[String] = ["用时", "尝试", "受击"]
	var colors: Array[Color] = [AMBER, CREAM, MINT]
	for i in range(3):
		# The three scores reveal one after another instead of popping in all at once.
		var card_t: float = clampf((_clear_elapsed - 0.10 - i * 0.14) / 0.20, 0.0, 1.0)
		if card_t <= 0.0:
			continue
		var card_x: float = panel_pos.x + 40.0 + i * 202.0
		var card_y: float = cards_top + (1.0 - card_t) * 8.0
		draw_style_box(_card_style, Rect2(card_x, card_y, 184.0, 74.0))
		draw_string(_font, Vector2(card_x, cards_top + 22.0), labels[i],
			HORIZONTAL_ALIGNMENT_CENTER, 184.0, 12, Color(MUTED, card_t))
		var value_scale: float = 1.0 + (1.0 - card_t) * 0.35
		draw_string(_font, Vector2(card_x, card_y + 56.0), values[i],
			HORIZONTAL_ALIGNMENT_CENTER, 184.0, int(round(24.0 * value_scale)), Color(colors[i], card_t))

	var message: String = str(_clear_data.get("message", "O 又稳住了！"))
	var message_t: float = clampf((_clear_elapsed - 0.56) / 0.20, 0.0, 1.0)
	draw_string(_font, Vector2(panel_pos.x, panel_pos.y + 197.0), message,
		HORIZONTAL_ALIGNMENT_CENTER, 680.0, 12, Color(CREAM, message_t))

	var buttons_t: float = clampf((_clear_elapsed - CLEAR_BUTTON_REVEAL) / 0.16, 0.0, 1.0)
	if buttons_t > 0.0:
		var primary_label: String = str(_clear_data.get("primary_label", "下一关"))
		_draw_menu_button(get_clear_button_rect(0), primary_label, clear_choice == 0, int(round(18.0 * (0.8 + 0.2 * buttons_t))))
		_draw_menu_button(get_clear_button_rect(1), "返回主页面", clear_choice == 1, int(round(18.0 * (0.8 + 0.2 * buttons_t))))
	draw_string(_font, Vector2(panel_pos.x, panel_pos.y + 298.0),
		"← → 选择   Enter / 空格 确认   R 重新开始",
		HORIZONTAL_ALIGNMENT_CENTER, 680.0, 12, Color(MUTED, buttons_t))


func _draw_pause_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, VIEW_SIZE), Color(0.018, 0.036, 0.078, 0.84), true)
	var panel := Rect2(340.0, 190.0, 600.0, 390.0)
	draw_style_box(_card_style, panel)
	draw_rect(Rect2(panel.position.x + 22.0, panel.position.y + 20.0,
		panel.size.x - 44.0, panel.size.y - 40.0), Color(0.32, 0.62, 0.57, 0.17), false, 1.0)
	draw_string(_font, Vector2(panel.position.x, panel.position.y + 58.0), "暂 停",
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 36, AMBER)
	var subtitle: String = GAME_TITLE + " · " + GAME_SUBTITLE
	if level != null:
		subtitle = "第 %02d 关 · %s" % [level.current_index + 1, level.current_title]
	draw_string(_font, Vector2(panel.position.x, panel.position.y + 88.0), subtitle,
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 12, MINT)
	var labels: Array[String] = ["继续游戏", "返回主页面", "退出游戏"]
	for i in range(3):
		_draw_menu_button(get_pause_button_rect(i), labels[i], pause_choice == i, 18)
	draw_string(_font, Vector2(panel.position.x, panel.position.y + 358.0),
		"↑↓ / W S 选择   Enter / 空格 确认   Esc 继续",
		HORIZONTAL_ALIGNMENT_CENTER, panel.size.x, 12, MUTED)


func _format_time(seconds: float) -> String:
	var safe_seconds: float = maxf(seconds, 0.0)
	var minutes: int = int(safe_seconds) / 60
	var secs: int = int(safe_seconds) % 60
	var tenths: int = int(safe_seconds * 10.0) % 10
	return "%02d:%02d.%d" % [minutes, secs, tenths]


func _text_width(text: String, font_size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
