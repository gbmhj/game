extends Node2D
class_name LevelEditor
## Live overlay editor for the text grid.
## LMB places the selected brush, RMB erases, 1-0 selects, Q rotates a spike,
## Shift+Q flips the tool page and Ctrl+S saves. The original ten tools stay
## on page 1; page 2 holds the expansion traps and page 3 holds the inverted
## spike brushes, which now rotate through every ordinary or growing pose.

const TOOL_CODES: Array[String] = [
	".", "#", "=", "^", "P", "G", "S", "?", "B", "M",
	"O", "W", "X", "V", "T", "Y", "L", "C", "J", "F",
	"v", "!",
]
const TOOL_NAMES: Array[String] = [
	"空位",
	"实心地面",
	"单向木板",
	"刺",
	"O 出生点",
	"终点旗",
	"弹出地刺",
	"隐形砖",
	"碎裂地板",
	"移动墙",
	"刺球",
	"机关墙",
	"机关墙开关",
	"放大刺",
	"反向弹板",
	"天花板落锤",
	"脉动光束",
	"爬行小怪",
	"跳跃小怪",
	"飞行小怪",
	"刺",
	"刺",
]

var level: LevelController = null
var active: bool = false
var selected_index: int = 1
var page: int = 0
var selected_by_page: Array[int] = [1, 10, 20]

# Shared with the HUD, which draws the brush dock inside the top bar.  Keeping
# the dock off the bottom rows leaves all ground-level cells visible while
# editing.
var palette_rect: Rect2 = Rect2(686.0, 0.0, 590.0, 80.0)
var palette_start_x: float = 686.0
var palette_item_width: float = 51.0
var palette_next_rect: Rect2 = Rect2(1204.0, 7.0, 68.0, 68.0)
var brush_textures: Array[Texture2D] = []
## Rotation chosen with Q for each rotatable palette brush (index -> degrees).
var selected_rotation_by_slot: Dictionary = {}

enum DragMode { NONE, FILL, SELECT, ERASE }

var _ui_font: Font
var _hover_cell: Vector2i = Vector2i(-9999, -9999)
var _selection_start: Vector2i = Vector2i.ZERO
var _selection_end: Vector2i = Vector2i.ZERO
var _has_selection: bool = false
var _clipboard: Array[String] = []
var _drag_mode: int = DragMode.NONE
var _drag_button: int = 0
var _drag_start: Vector2i = Vector2i.ZERO
var _drag_cell: Vector2i = Vector2i.ZERO
var _last_share_path: String = ""
var help_visible: bool = false

const HELP_LINES: Array[String] = [
	"左键单击/拖拽    放置画笔；按住左键拖出矩形，一次填满整片区域",
	"右键拖拽          擦除矩形；单击擦掉一格（被擦除的 P / G 需要补齐）",
	"Shift + 左键拖拽  框选区域；Ctrl+A 全选，Esc 取消选择",
	"Ctrl+C / X / V    复制、剪切、粘贴选区（粘贴到鼠标所在的格子）",
	"Delete / Backspace 清空选区",
	"Ctrl+Z / Ctrl+Y   撤销 / 重做（Ctrl+Shift+Z 也可以重做）",
	"Ctrl+S            保存当前关卡；Ctrl+Shift+S 另存为独立的自定义关卡",
	"F6                复制关卡分享码到剪贴板",
	"F7                导出一个 .jump.txt 分享文件到 user://exports",
	"Ctrl+Shift+V      从剪贴板导入分享码或 32×18 的纯文本关卡",
	"Q / Shift+Q      旋转 45° / 翻到下一页画笔；数字键选择当前页画笔",
	"1…0、E、Tab      选择画笔、试玩、切换关卡；F1 关闭或打开本帮助",
]


func _ready() -> void:
	z_index = 40
	_ui_font = load("res://assets/fonts/FusionPixel12-zh_hans.otf.woff2")
	for i in range(TOOL_CODES.size()):
		if i == 0:
			brush_textures.append(load("res://assets/art/ui/brush_00_empty.png"))
		else:
			brush_textures.append(load("res://assets/art/ui/brush_%02d.png" % i))


func bind(level_ref: LevelController) -> void:
	level = level_ref


func get_selected_name() -> String:
	return str(TOOL_NAMES[clampi(selected_index, 0, TOOL_NAMES.size() - 1)])


func get_selected_key() -> String:
	return str((selected_index % 10 + 1) % 10)


func get_selected_code() -> String:
	var index: int = clampi(selected_index, 0, TOOL_CODES.size() - 1)
	var base_code: String = TOOL_CODES[index]
	if LevelController.is_rotatable_spike_code(base_code):
		return LevelController.spike_code_for(
			LevelController.is_growing_spike_code(base_code),
			get_selected_rotation_degrees()
		)
	return base_code


func is_selected_rotatable() -> bool:
	return LevelController.is_rotatable_spike_code(str(TOOL_CODES[clampi(selected_index, 0, TOOL_CODES.size() - 1)]))


func get_rotation_degrees_for_slot(index: int) -> float:
	index = clampi(index, 0, TOOL_CODES.size() - 1)
	if not LevelController.is_rotatable_spike_code(str(TOOL_CODES[index])):
		return 0.0
	if not selected_rotation_by_slot.has(index):
		selected_rotation_by_slot[index] = LevelController.spike_rotation_degrees_for(
			str(TOOL_CODES[index])
		)
	return float(selected_rotation_by_slot[index])


func get_preview_texture_for_slot(index: int) -> Texture2D:
	index = clampi(index, 0, TOOL_CODES.size() - 1)
	var base_code: String = TOOL_CODES[index]
	if LevelController.is_growing_spike_code(base_code):
		return brush_textures[TOOL_CODES.find("V")]
	if LevelController.is_ordinary_spike_code(base_code):
		return brush_textures[TOOL_CODES.find("^")]
	return brush_textures[index]


func get_selected_rotation_degrees() -> float:
	return get_rotation_degrees_for_slot(selected_index)


func get_selected_preview_texture() -> Texture2D:
	return get_preview_texture_for_slot(selected_index)


func rotate_selected_brush() -> bool:
	if not is_selected_rotatable():
		return false
	selected_rotation_by_slot[selected_index] = fposmod(get_selected_rotation_degrees() + 45.0, 360.0)
	return true


func rotate_spike_at(cell: Vector2i) -> bool:
	if level == null or not active or not _in_grid(cell):
		return false
	var code: String = str(level.grid[cell.y][cell.x])
	if not LevelController.is_rotatable_spike_code(code):
		return false
	return level.apply_edit(LevelController.rotated_spike_code(code), cell)


func get_page_number() -> int:
	return page + 1


func get_page_count() -> int:
	return int(ceil(float(TOOL_CODES.size()) / 10.0))


func _make_rect(first: Vector2i, second: Vector2i) -> Rect2i:
	var left: int = mini(first.x, second.x)
	var top: int = mini(first.y, second.y)
	var right: int = maxi(first.x, second.x)
	var bottom: int = maxi(first.y, second.y)
	return Rect2i(left, top, right - left + 1, bottom - top + 1)


func get_selection_rect() -> Rect2i:
	return _make_rect(_selection_start, _selection_end)


func has_selection() -> bool:
	return _has_selection


func get_clipboard_size() -> Vector2i:
	if _clipboard.is_empty():
		return Vector2i.ZERO
	var longest: int = 0
	for line in _clipboard:
		longest = maxi(longest, line.length())
	return Vector2i(longest, _clipboard.size())


func get_help_lines() -> Array[String]:
	return HELP_LINES.duplicate()


func toggle_help() -> void:
	help_visible = not help_visible
	queue_redraw()


func clear_selection() -> bool:
	if not _has_selection:
		return false
	_has_selection = false
	queue_redraw()
	return true


func cancel_interaction() -> bool:
	if _drag_mode != DragMode.NONE:
		_drag_mode = DragMode.NONE
		_drag_button = 0
		queue_redraw()
		return true
	if help_visible:
		help_visible = false
		queue_redraw()
		return true
	return clear_selection()


func select_all() -> void:
	_selection_start = Vector2i.ZERO
	_selection_end = Vector2i(LevelController.WIDTH - 1, LevelController.HEIGHT - 1)
	_has_selection = true
	queue_redraw()


func _source_rect_for_copy() -> Rect2i:
	if _has_selection:
		return get_selection_rect()
	if _in_grid(_hover_cell):
		return Rect2i(_hover_cell, Vector2i.ONE)
	return Rect2i(0, 0, 0, 0)


func _rect_lines(rect: Rect2i) -> Array[String]:
	var lines: Array[String] = []
	if level == null or rect.size.x <= 0 or rect.size.y <= 0:
		return lines
	for y in range(rect.position.y, rect.end.y):
		var row: String = ""
		for x in range(rect.position.x, rect.end.x):
			row += str(level.grid[y][x])
		lines.append(row)
	return lines


func copy_selection() -> bool:
	if not active or level == null:
		return false
	var rect: Rect2i = _source_rect_for_copy()
	if rect.size.x <= 0:
		level.notice.emit("请先用 Shift+拖拽 选择要复制的区域。")
		return false
	_clipboard = _rect_lines(rect)
	level.notice.emit("已复制 %d×%d 区域。" % [rect.size.x, rect.size.y])
	queue_redraw()
	return true


func cut_selection() -> bool:
	if not active or level == null:
		return false
	var rect: Rect2i = _source_rect_for_copy()
	if rect.size.x <= 0:
		level.notice.emit("请先用 Shift+拖拽 选择要剪切的区域。")
		return false
	_clipboard = _rect_lines(rect)
	var last: Vector2i = rect.position + rect.size - Vector2i.ONE
	if not level.apply_rectangle(".", rect.position, last):
		return false
	_has_selection = false
	level.notice.emit("已剪切 %d×%d 区域。" % [rect.size.x, rect.size.y])
	queue_redraw()
	return true


func paste_clipboard() -> bool:
	if not active or level == null:
		return false
	if _clipboard.is_empty():
		level.notice.emit("剪贴板是空的。先复制选区或导入分享码。")
		return false
	var origin: Vector2i = _hover_cell if _in_grid(_hover_cell) else get_selection_rect().position
	if not _in_grid(origin):
		level.notice.emit("请把鼠标移到关卡里再粘贴。")
		return false
	var changed: bool = level.apply_pattern(_clipboard, origin)
	if changed:
		level.notice.emit("已粘贴 %d×%d 区域。" % [get_clipboard_size().x, get_clipboard_size().y])
	else:
		level.notice.emit("粘贴没有改变关卡。")
	queue_redraw()
	return true


func delete_selection() -> bool:
	if not active or level == null or not _has_selection:
		return false
	var rect: Rect2i = get_selection_rect()
	var last: Vector2i = rect.position + rect.size - Vector2i.ONE
	var changed: bool = level.apply_rectangle(".", rect.position, last)
	_has_selection = false
	if changed:
		level.notice.emit("已清空选区。")
	queue_redraw()
	return changed


func undo_edit() -> bool:
	if level == null or not level.undo():
		return false
	queue_redraw()
	return true


func redo_edit() -> bool:
	if level == null or not level.redo():
		return false
	queue_redraw()
	return true


func save_as_custom() -> bool:
	if not active or level == null:
		return false
	var result: Dictionary = level.save_as_new_custom()
	if not bool(result.get("ok", false)):
		return false
	_has_selection = false
	queue_redraw()
	return true


func copy_share_code() -> String:
	if not active or level == null:
		return ""
	if not level.is_valid_for_save():
		level.notice.emit("分享前请先各放置一个 P 和一个 G。")
		return ""
	var code: String = JumpLevelLibrary.encode_share(level._grid_lines())
	DisplayServer.clipboard_set(code)
	level.notice.emit("关卡分享码已复制到系统剪贴板。")
	return code


func export_share_file() -> Dictionary:
	if not active or level == null:
		return {"ok": false, "error": "当前不在编辑模式。"}
	if not level.is_valid_for_save():
		level.notice.emit("导出前请先各放置一个 P 和一个 G。")
		return {"ok": false, "error": "关卡缺少 P 或 G。"}
	var result: Dictionary = JumpLevelLibrary.export_share_file(level._grid_lines(), level.current_title)
	if bool(result.get("ok", false)):
		_last_share_path = str(result.get("path", ""))
		level.notice.emit("已导出分享文件：%s" % _last_share_path)
	else:
		level.notice.emit("导出失败：%s" % str(result.get("error", "未知错误。")))
	return result


func import_from_text(text: String) -> bool:
	if not active or level == null:
		return false
	var parsed: Dictionary = JumpLevelLibrary.import_text(text)
	if not bool(parsed.get("ok", false)):
		level.notice.emit("导入失败：%s" % str(parsed.get("error", "格式不正确。")))
		return false
	var changed: bool = level.apply_pattern(parsed["lines"], Vector2i.ZERO)
	_has_selection = false
	help_visible = false
	level.notice.emit("关卡已导入。" if changed else "导入完成；关卡内容没有变化。")
	queue_redraw()
	return true


func import_from_clipboard() -> bool:
	if not active or level == null:
		return false
	var text: String = DisplayServer.clipboard_get()
	if text.strip_edges().is_empty():
		level.notice.emit("系统剪贴板里没有可导入的关卡文本。")
		return false
	return import_from_text(text)


func _select_slot(slot: int) -> void:
	var candidate: int = page * 10 + clampi(slot, 0, 9)
	if candidate < 0 or candidate >= TOOL_CODES.size():
		return
	selected_index = candidate
	selected_by_page[page] = selected_index


func _toggle_page() -> void:
	page = (page + 1) % get_page_count()
	selected_index = selected_by_page[page]


func set_editing(value: bool) -> void:
	if level == null:
		return
	var changed: bool = value != active
	var applied: bool = level.set_edit_mode(value)
	active = level.edit_mode
	if changed or applied:
		_hover_cell = Vector2i(-9999, -9999)
		if not active:
			_drag_mode = DragMode.NONE
			_drag_button = 0
			help_visible = false
			_has_selection = false
		queue_redraw()


func toggle_editing() -> void:
	set_editing(not active)


func _process(_delta: float) -> void:
	if not active or level == null:
		return
	if _drag_mode != DragMode.NONE:
		return
	var hovered: Vector2i = _cell_at_mouse()
	if palette_rect.has_point(get_global_mouse_position()):
		hovered = Vector2i(-9999, -9999)
	if hovered != _hover_cell:
		_hover_cell = hovered
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not active or level == null:
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var key_code: int = key_event.keycode
			if key_code == 0:
				key_code = key_event.physical_keycode
			if key_code == KEY_F1:
				toggle_help()
				get_viewport().set_input_as_handled()
				return
			if key_event.ctrl_pressed:
				match key_code:
					KEY_S:
						if key_event.shift_pressed:
							save_as_custom()
						else:
							level.save_grid()
					KEY_Z:
						if key_event.shift_pressed:
							redo_edit()
						else:
							undo_edit()
					KEY_Y:
						redo_edit()
					KEY_A:
						select_all()
					KEY_C:
						copy_selection()
					KEY_X:
						cut_selection()
					KEY_V:
						if key_event.shift_pressed:
							import_from_clipboard()
						else:
							paste_clipboard()
					_:
						pass
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if key_code == KEY_F6:
				copy_share_code()
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if key_code == KEY_F7:
				export_share_file()
				get_viewport().set_input_as_handled()
				return
			if key_code == KEY_DELETE or key_code == KEY_BACKSPACE:
				delete_selection()
				get_viewport().set_input_as_handled()
				return
			if key_code == KEY_ESCAPE:
				cancel_interaction()
				get_viewport().set_input_as_handled()
				return
			var digit: int = -1
			if key_code >= KEY_1 and key_code <= KEY_9:
				digit = key_code - KEY_1 + 1
			elif key_code == KEY_0:
				digit = 0
			if key_code == KEY_Q:
				if key_event.shift_pressed:
					_toggle_page()
				elif key_event.alt_pressed and _in_grid(_hover_cell) and rotate_spike_at(_hover_cell):
					pass
				elif not rotate_selected_brush():
					_toggle_page()
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if digit >= 0:
				_select_slot(digit - 1 if digit > 0 else 9)
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var hovered: Vector2i = _cell_from_position(motion.position)
		_hover_cell = Vector2i(-9999, -9999) if palette_rect.has_point(motion.position) else hovered
		if _drag_mode != DragMode.NONE:
			_drag_cell = _clamped_cell(_cell_from_position(motion.position))
		queue_redraw()
		return
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		var mouse_pos: Vector2 = mouse_event.position
		if not mouse_event.pressed:
			if _drag_mode != DragMode.NONE and mouse_event.button_index == _drag_button:
				_finish_drag(mouse_pos)
				get_viewport().set_input_as_handled()
			return
		if mouse_event.button_index != MOUSE_BUTTON_LEFT and mouse_event.button_index != MOUSE_BUTTON_RIGHT:
			return
		if palette_rect.has_point(mouse_pos):
			if mouse_event.button_index == MOUSE_BUTTON_LEFT:
				if palette_next_rect.has_point(mouse_pos):
					_toggle_page()
					queue_redraw()
					get_viewport().set_input_as_handled()
					return
				var local_x: float = mouse_pos.x - palette_start_x
				if local_x >= 0.0 and local_x < palette_item_width * 10.0:
					var slot: int = int(local_x / palette_item_width)
					if slot >= 0 and slot < 10:
						_select_slot(slot)
						queue_redraw()
			get_viewport().set_input_as_handled()
			return
		var cell: Vector2i = _cell_from_position(mouse_pos)
		if not _in_grid(cell):
			return
		if _drag_mode != DragMode.NONE:
			return
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.shift_pressed:
			_drag_mode = DragMode.SELECT
		elif mouse_event.button_index == MOUSE_BUTTON_LEFT:
			_drag_mode = DragMode.FILL
			_has_selection = false
		else:
			_drag_mode = DragMode.ERASE
			_has_selection = false
		_drag_button = mouse_event.button_index
		_drag_start = cell
		_drag_cell = cell
		_hover_cell = cell
		help_visible = false
		queue_redraw()
		get_viewport().set_input_as_handled()


func _finish_drag(pointer_pos: Vector2) -> void:
	if not active or level == null:
		_drag_mode = DragMode.NONE
		_drag_button = 0
		return
	var mode: int = _drag_mode
	var start: Vector2i = _drag_start
	var finish: Vector2i = _clamped_cell(_cell_from_position(pointer_pos))
	_drag_mode = DragMode.NONE
	_drag_button = 0
	_drag_cell = finish
	_hover_cell = finish if _in_grid(_cell_from_position(pointer_pos)) else Vector2i(-9999, -9999)
	match mode:
		DragMode.FILL:
			level.apply_rectangle(get_selected_code(), start, finish)
		DragMode.ERASE:
			level.apply_rectangle(".", start, finish)
		DragMode.SELECT:
			_selection_start = start
			_selection_end = finish
			_has_selection = true
	queue_redraw()


func _cell_at_mouse() -> Vector2i:
	return _cell_from_position(get_global_mouse_position())


func _cell_from_position(mouse_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(mouse_pos.x / 40.0)), int(floor(mouse_pos.y / 40.0)))


func _clamped_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(
		clampi(cell.x, 0, LevelController.WIDTH - 1),
		clampi(cell.y, 0, LevelController.HEIGHT - 1)
	)


func _in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < LevelController.WIDTH and cell.y >= 0 and cell.y < LevelController.HEIGHT


func _draw() -> void:
	if not active or level == null or level.grid.is_empty():
		return

	# In edit mode the runtime is unloaded, so paint every non-empty cell here:
	# fixing a design bug must never mean guessing where the ground and planks
	# are.  Ground, planks, spikes, all four traps and both markers are shown.
	for y in range(LevelController.HEIGHT):
		for x in range(LevelController.WIDTH):
			var ch: String = str(level.grid[y][x])
			if ch == "." or not LevelController.ALLOWED_CHARS.contains(ch):
				continue
			var cell_pos := Vector2(x * 40.0, y * 40.0)
			var cell_rect := Rect2(cell_pos, Vector2(40.0, 40.0))
			var accent: Color = Color(0.52, 0.93, 0.75, 1.0)
			if ch == "S" or ch == "M":
				accent = Color(0.98, 0.74, 0.36, 1.0)
			elif ch == "B":
				accent = Color(1.0, 0.56, 0.43, 1.0)
			elif ch == "?":
				accent = Color(0.53, 0.86, 1.0, 1.0)
			elif ch == "G":
				accent = Color(1.0, 0.89, 0.5, 1.0)
			draw_rect(cell_rect.grow(-1.0), Color(accent.r, accent.g, accent.b, 0.12), true)
			draw_rect(cell_rect.grow(-1.5), Color(accent.r, accent.g, accent.b, 0.9), false, 1.5)
			var tile_texture: Texture2D = null
			var tile_angle: float = 0.0
			if LevelController.is_ordinary_spike_code(ch):
				tile_texture = brush_textures[TOOL_CODES.find("^")]
				tile_angle = LevelController.spike_rotation_degrees_for(ch)
			elif LevelController.is_growing_spike_code(ch):
				tile_texture = brush_textures[TOOL_CODES.find("V")]
				tile_angle = LevelController.spike_rotation_degrees_for(ch)
			else:
				var brush_index: int = TOOL_CODES.find(ch)
				if brush_index >= 0:
					tile_texture = brush_textures[brush_index]
			if tile_texture != null:
				if LevelController.is_rotatable_spike_code(ch):
					draw_set_transform(cell_pos + Vector2(20.0, 20.0), deg_to_rad(tile_angle), Vector2.ONE)
					draw_texture_rect(tile_texture, Rect2(-15.0, -15.0, 30.0, 30.0), false, Color(1.0, 1.0, 1.0, 0.96))
					draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				else:
					draw_texture_rect(
						tile_texture,
						Rect2(cell_pos + Vector2(5.0, 5.0), Vector2(30.0, 30.0)),
						false,
						Color(1.0, 1.0, 1.0, 0.96)
					)
			# A compact letter badge removes any ambiguity about which trap is which.
			draw_rect(Rect2(cell_pos + Vector2(1.0, 1.0), Vector2(15.0, 15.0)), Color(0.03, 0.055, 0.11, 0.94), true)
			draw_rect(Rect2(cell_pos + Vector2(1.0, 1.0), Vector2(15.0, 15.0)), Color(accent.r, accent.g, accent.b, 0.9), false, 1.0)
			draw_string(
				_ui_font,
				cell_pos + Vector2(3.5, 13.0),
				ch,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				11,
				accent
			)

	# Selected region stays visible over the paint cells; clipboard operations
	# use this rectangle, while a plain drag previews the area it will fill.
	if _has_selection:
		var selected: Rect2i = get_selection_rect()
		var selected_rect := Rect2(Vector2(selected.position) * 40.0, Vector2(selected.size) * 40.0)
		draw_rect(selected_rect.grow(-2.0), Color(0.40, 0.88, 0.96, 0.16), true)
		draw_rect(selected_rect.grow(-2.0), Color(0.60, 0.95, 1.0, 0.96), false, 2.0)
	if _drag_mode == DragMode.FILL or _drag_mode == DragMode.ERASE or _drag_mode == DragMode.SELECT:
		var drag_rect_i: Rect2i = _make_rect(_drag_start, _drag_cell)
		var drag_rect := Rect2(Vector2(drag_rect_i.position) * 40.0, Vector2(drag_rect_i.size) * 40.0)
		var drag_color: Color = Color(0.60, 0.95, 1.0, 0.92)
		if _drag_mode == DragMode.FILL:
			drag_color = Color(0.98, 0.76, 0.38, 0.92)
		elif _drag_mode == DragMode.ERASE:
			drag_color = Color(1.0, 0.55, 0.43, 0.92)
		draw_rect(drag_rect.grow(-2.0), Color(drag_color.r, drag_color.g, drag_color.b, 0.12), true)
		draw_rect(drag_rect.grow(-2.0), drag_color, false, 2.0)

	# Hover cell and a faint preview of exactly what LMB will place.
	if _in_grid(_hover_cell):
		var hover_rect := Rect2(Vector2(_hover_cell.x * 40.0, _hover_cell.y * 40.0), Vector2(40.0, 40.0))
		draw_rect(hover_rect.grow(-1.0), Color(0.72, 1.0, 0.87, 0.14), true)
		draw_rect(hover_rect.grow(-1.0), Color(0.88, 1.0, 0.93, 0.98), false, 2.0)
		var preview_texture: Texture2D = get_selected_preview_texture()
		if is_selected_rotatable():
			draw_set_transform(
				hover_rect.position + Vector2(20.0, 20.0),
				deg_to_rad(get_selected_rotation_degrees()),
				Vector2.ONE
			)
			draw_texture_rect(preview_texture, Rect2(-16.0, -16.0, 32.0, 32.0), false, Color(1.0, 1.0, 1.0, 0.72))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_rect(
				preview_texture,
				Rect2(hover_rect.position + Vector2(4.0, 4.0), Vector2(32.0, 32.0)),
				false,
				Color(1.0, 1.0, 1.0, 0.72)
			)
