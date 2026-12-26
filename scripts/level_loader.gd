extends Node2D
class_name LevelController
## Parses, builds, simulates and saves one Double-Jump Trickery level.  The plain-text
## grid is the single source of truth for both play and the live editor.

signal cleared
signal player_hit(reason: String)
signal player_jumped(is_double: bool)
signal player_landed
signal notice(text: String)
signal save_finished(ok: bool, message: String)
signal enemy_stomped(kind: String)
signal custom_level_saved(path: String, title: String, theme: int)

const WIDTH: int = 32
const HEIGHT: int = 18
const CELL_SIZE: int = 40
## Ordinary spikes never change size. Their eight orientations use ^, 1-6, v
## in 45-degree steps. The old inverted exclamation mark is kept as an alias
## for the 180-degree ordinary spike. Growing spikes use V and a-g. The extra
## codes keep every Q rotation representable in the same 32x18 text grid.
const ORDINARY_SPIKE_CODES: Array[String] = ["^", "1", "2", "3", "v", "4", "5", "6"]
const GROWING_SPIKE_CODES: Array[String] = ["V", "a", "b", "c", "d", "e", "f", "g"]
const LEGACY_INVERTED_SPIKE_CODE: String = "!"
const ALLOWED_CHARS: String = ".#=^123456!vVabcdefgS?BMPGOWXVTYLCJF"
const EMPTY: String = "."
const INVALID_CELL := Vector2i(-9999, -9999)
const FALL_OUT_Y: float = 765.0
const HISTORY_LIMIT: int = 64


static func is_ordinary_spike_code(code: String) -> bool:
	return ORDINARY_SPIKE_CODES.has(code) or code == LEGACY_INVERTED_SPIKE_CODE


static func is_growing_spike_code(code: String) -> bool:
	return GROWING_SPIKE_CODES.has(code)


static func is_rotatable_spike_code(code: String) -> bool:
	return is_ordinary_spike_code(code) or is_growing_spike_code(code)


static func spike_rotation_degrees_for(code: String) -> float:
	var growing_index: int = GROWING_SPIKE_CODES.find(code)
	if growing_index >= 0:
		return float(growing_index) * 45.0
	var ordinary_index: int = ORDINARY_SPIKE_CODES.find(code)
	if ordinary_index >= 0:
		return float(ordinary_index) * 45.0
	if code == LEGACY_INVERTED_SPIKE_CODE:
		return 180.0
	return 0.0


static func spike_code_for(growing: bool, degrees: float) -> String:
	var index: int = int(roundf(fposmod(degrees, 360.0) / 45.0)) % 8
	if growing:
		return GROWING_SPIKE_CODES[index]
	return ORDINARY_SPIKE_CODES[index]


static func rotated_spike_code(code: String, steps: int = 1) -> String:
	if is_growing_spike_code(code):
		return GROWING_SPIKE_CODES[posmod(GROWING_SPIKE_CODES.find(code) + steps, 8)]
	if is_ordinary_spike_code(code):
		var ordinary_index: int = 4 if code == LEGACY_INVERTED_SPIKE_CODE else ORDINARY_SPIKE_CODES.find(code)
		return ORDINARY_SPIKE_CODES[posmod(ordinary_index + steps, 8)]
	return code

var grid: Array = []
var start_cell: Vector2i = INVALID_CELL
var goal_cell: Vector2i = INVALID_CELL
var current_path: String = ""
var current_index: int = -1
var level_count: int = 1
var current_title: String = ""
var theme_index: int = 1
var last_errors: Array[String] = []
var last_warnings: Array[String] = []

var session_time: float = 0.0
var hits: int = 0
var goal_reached: bool = false
var edit_mode: bool = false
var dirty: bool = false

var player: OopiPlayer = null

var _runtime_root: Node2D = null
var _terrain_root: Node2D = null
var _traps_root: Node2D = null
var _goal_sprite: Sprite2D = null
var _goal_textures: Array[Texture2D] = []
var _goal_anim_time: float = 0.0
var _spikes: Array[RisingSpike] = []
var _breakables: Array[BreakableFloor] = []
var _walls: Array[MovingWall] = []
var _bricks: Array[InvisibleBrick] = []
var _spike_balls: Array[SpikeBall] = []
var _grow_spikes: Array[GrowSpike] = []
var _bounce_pads: Array[BouncePad] = []
var _presses: Array[DropPress] = []
var _beams: Array[PulseBeam] = []
var _switches: Array[WallSwitch] = []
var _enemies: Array[TrickEnemy] = []
var _hit_grace_time: float = 0.0
var _spawn: Vector2 = Vector2.ZERO
var _backgrounds: Dictionary = {}
var _rings: Array[Node2D] = []
var _undo_stack: Array[String] = []
var _redo_stack: Array[String] = []
var _goal_celebrate_time: float = 0.0
var _goal_base_y: float = 0.0


func _ready() -> void:
	_backgrounds = {
		1: [
			load("res://assets/art/background/bg_sky_1.png"),
			load("res://assets/art/background/bg_far_1.png"),
			load("res://assets/art/background/bg_near_1.png"),
		],
		2: [
			load("res://assets/art/background/bg_sky_2.png"),
			load("res://assets/art/background/bg_far_2.png"),
			load("res://assets/art/background/bg_near_2.png"),
		],
	}
	_goal_textures = [
		load("res://assets/art/characters/flag_00.png"),
		load("res://assets/art/characters/flag_01.png"),
		load("res://assets/art/characters/flag_02.png"),
	]


func _draw() -> void:
	var theme_backgrounds: Array = _backgrounds.get(theme_index, _backgrounds.get(1, []))
	if theme_backgrounds.size() == 3:
		draw_texture(theme_backgrounds[0], Vector2(-160.0, 0.0))
		draw_texture(theme_backgrounds[1], Vector2(-160.0, 0.0))
		draw_texture(theme_backgrounds[2], Vector2(-160.0, 0.0))
	else:
		draw_rect(Rect2(0.0, 0.0, 1280.0, 720.0), Color(0.035, 0.063, 0.145, 1.0))


# ---------------------------------------------------------------------------
# Parsing and loading
# ---------------------------------------------------------------------------

func parse_level(path: String) -> Dictionary:
	last_errors.clear()
	last_warnings.clear()
	var errors: Array[String] = []
	var result_ok: bool = false
	var parsed: Array = []
	var p_cells: Array[Vector2i] = []
	var g_cells: Array[Vector2i] = []
	var warnings: Array[String] = []
	if not FileAccess.file_exists(path):
		errors.append("找不到关卡文件：%s" % path)
		last_errors = errors.duplicate()
		return {"ok": false, "errors": errors, "grid": [], "start": INVALID_CELL, "goal": INVALID_CELL}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("无法打开 %s（%s）。" % [path, error_string(FileAccess.get_open_error())])
		last_errors = errors.duplicate()
		return {"ok": false, "errors": errors, "grid": [], "start": INVALID_CELL, "goal": INVALID_CELL}
	var text: String = file.get_as_text()
	file.close()
	text = text.replace("\r\n", "\n").replace("\r", "\n")
	var lines: Array = Array(text.split("\n", true))
	while not lines.is_empty() and str(lines[lines.size() - 1]).strip_edges() == "":
		lines.pop_back()
	if lines.size() != HEIGHT:
		warnings.append("应有 %d 行，实际 %d 行；已自动补齐或裁剪。" % [HEIGHT, lines.size()])
	for y in range(HEIGHT):
		var line: String = str(lines[y]) if y < lines.size() else ""
		if line.length() != WIDTH:
			warnings.append("第 %d 行：应有 %d 列，实际 %d 列；已自动补齐或裁剪。" % [
				y + 1, WIDTH, line.length()
			])
		var row: Array = []
		for x in range(WIDTH):
			var ch: String = line.substr(x, 1) if x < line.length() else EMPTY
			if x >= line.length():
				row.append(EMPTY)
				continue
			if not ALLOWED_CHARS.contains(ch):
				warnings.append("第 %d 行第 %d 列：不支持的字符“%s”已按空格处理。" % [
					y + 1, x + 1, ch
				])
				ch = EMPTY
			if ch == "P":
				p_cells.append(Vector2i(x, y))
			elif ch == "G":
				g_cells.append(Vector2i(x, y))
			row.append(ch)
		parsed.append(row)

	# Be tolerant of hand-edited text: keep the first P/G, blank duplicates,
	# and synthesize a safe default when one is missing.
	var p_pos: Vector2i = INVALID_CELL
	if not p_cells.is_empty():
		p_pos = p_cells[0]
		if p_cells.size() > 1:
			warnings.append("找到多个 P 标记（%d 个）；只保留第一个。" % p_cells.size())
			for i in range(1, p_cells.size()):
				parsed[p_cells[i].y][p_cells[i].x] = EMPTY
	else:
		p_pos = _find_default_cell(parsed, false)
		parsed[p_pos.y][p_pos.x] = "P"
		warnings.append("缺少 P；已在第 %d 列、第 %d 行使用默认出生点。" % [p_pos.x + 1, p_pos.y + 1])

	var g_pos: Vector2i = INVALID_CELL
	if not g_cells.is_empty():
		g_pos = g_cells[0]
		if g_cells.size() > 1:
			warnings.append("找到多个 G 标记（%d 个）；只保留第一个。" % g_cells.size())
			for i in range(1, g_cells.size()):
				parsed[g_cells[i].y][g_cells[i].x] = EMPTY
	if g_pos == INVALID_CELL or g_pos == p_pos:
		if g_pos == p_pos:
			parsed[g_pos.y][g_pos.x] = EMPTY
		g_pos = _find_default_cell(parsed, true)
		parsed[g_pos.y][g_pos.x] = "G"
		warnings.append("缺少可用的 G；已在第 %d 列、第 %d 行使用默认终点。" % [g_pos.x + 1, g_pos.y + 1])

	result_ok = errors.is_empty()
	last_errors = errors.duplicate()
	last_warnings = warnings.duplicate()
	for warning in warnings:
		print("[jump] 关卡警告：%s" % warning)
	return {
		"ok": result_ok,
		"errors": errors,
		"warnings": warnings,
		"grid": parsed,
		"start": p_pos,
		"goal": g_pos,
	}


func _find_default_cell(p_grid: Array, from_right: bool) -> Vector2i:
	# Prefer a clear, supported cell with headroom. Scan the right side first
	# for goals and the left side first for spawns.
	var x_order: Array[int] = []
	for x in range(WIDTH):
		x_order.append(WIDTH - 1 - x if from_right else x)
	for y in range(HEIGHT - 2, 0, -1):
		for x in x_order:
			if str(p_grid[y][x]) != EMPTY:
				continue
			var below: String = str(p_grid[y + 1][x])
			if not ("#=B".contains(below)):
				continue
			if y > 0 and str(p_grid[y - 1][x]) != EMPTY:
				continue
			return Vector2i(x, y)
	# Last-resort fallback for cluttered test grids.
	for x in x_order:
		for y in range(1, HEIGHT - 1):
			if str(p_grid[y][x]) == EMPTY:
				return Vector2i(x, y)
	var fallback := Vector2i(WIDTH - 3 if from_right else 2, 1)
	p_grid[fallback.y][fallback.x] = EMPTY
	return fallback


func load_level(path: String, p_index: int, p_title: String, p_theme: int) -> bool:
	var parsed: Dictionary = parse_level(path)
	if not parsed["ok"]:
		return false
	grid = parsed["grid"]
	start_cell = parsed["start"]
	goal_cell = parsed["goal"]
	current_path = path
	current_index = p_index
	current_title = p_title
	theme_index = clampi(p_theme, 1, 2)
	session_time = 0.0
	hits = 0
	goal_reached = false
	edit_mode = false
	dirty = false
	last_errors.clear()
	_undo_stack.clear()
	_redo_stack.clear()
	_rebuild_runtime()
	queue_redraw()
	return true


# ---------------------------------------------------------------------------
# Runtime construction
# ---------------------------------------------------------------------------

func _clear_runtime() -> void:
	if _runtime_root != null and is_instance_valid(_runtime_root):
		if _runtime_root.get_parent() == self:
			remove_child(_runtime_root)
		_runtime_root.queue_free()
	_runtime_root = null
	_terrain_root = null
	_traps_root = null
	_goal_sprite = null
	player = null
	_spikes.clear()
	_breakables.clear()
	_walls.clear()
	_bricks.clear()
	_spike_balls.clear()
	_grow_spikes.clear()
	_bounce_pads.clear()
	_presses.clear()
	_beams.clear()
	_switches.clear()
	_enemies.clear()
	_rings.clear()
	_hit_grace_time = 0.0


func _rebuild_runtime() -> void:
	_clear_runtime()
	if grid.is_empty():
		return
	_runtime_root = Node2D.new()
	_runtime_root.name = "Runtime"
	add_child(_runtime_root)
	_spawn = Vector2((start_cell.x + 0.5) * CELL_SIZE, (start_cell.y + 1) * CELL_SIZE)

	_create_player()
	_create_terrain()
	_create_traps()
	_create_goal_visual()


func _create_player() -> void:
	# Instantiate the scene (not the bare script) so the exported tuning values
	# and collision shape edited in scenes/player.tscn are what the game uses.
	var player_scene: PackedScene = load("res://scenes/player.tscn")
	player = player_scene.instantiate() as OopiPlayer
	player.name = "O"
	player.position = _spawn
	player.jumped.connect(_on_player_jumped)
	player.landed.connect(_on_player_landed)
	player.fell_out.connect(_on_player_fell_out)
	_runtime_root.add_child(player)
	player.respawn(_spawn)
	player.grant_landing_reset()


func _create_terrain() -> void:
	_terrain_root = Node2D.new()
	_terrain_root.name = "Terrain"
	_runtime_root.add_child(_terrain_root)
	_traps_root = Node2D.new()
	_traps_root.name = "Traps"
	_runtime_root.add_child(_traps_root)

	var solid_body := StaticBody2D.new()
	solid_body.name = "SolidTerrain"
	solid_body.collision_layer = 1
	solid_body.collision_mask = 2
	_terrain_root.add_child(solid_body)
	var solid_shape := RectangleShape2D.new()
	solid_shape.size = Vector2(float(CELL_SIZE), float(CELL_SIZE))
	var top_texture: Texture2D = load("res://assets/art/tiles/tile_ground_top.png")
	var fill_texture: Texture2D = load("res://assets/art/tiles/tile_soil_fill.png")
	var oneway_texture: Texture2D = load("res://assets/art/tiles/platform_oneway.png")
	var spike_texture: Texture2D = load("res://assets/art/tiles/spike.png")

	for y in range(HEIGHT):
		for x in range(WIDTH):
			var ch: String = str(grid[y][x])
			var cell_origin := Vector2(x * CELL_SIZE, y * CELL_SIZE)
			if ch == "#":
				var above: String = EMPTY if y == 0 else str(grid[y - 1][x])
				var tile_sprite := Sprite2D.new()
				tile_sprite.texture = top_texture if above != "#" else fill_texture
				tile_sprite.position = cell_origin + Vector2(20.0, 20.0)
				tile_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_terrain_root.add_child(tile_sprite)
				var col := CollisionShape2D.new()
				col.shape = solid_shape
				col.position = cell_origin + Vector2(20.0, 20.0)
				solid_body.add_child(col)
			elif ch == "=":
				var platform_body := StaticBody2D.new()
				platform_body.name = "OneWay_%d_%d" % [x, y]
				platform_body.collision_layer = 1
				platform_body.collision_mask = 2
				_terrain_root.add_child(platform_body)
				var plank_shape := RectangleShape2D.new()
				plank_shape.size = Vector2(40.0, 10.0)
				var plank_col := CollisionShape2D.new()
				plank_col.shape = plank_shape
				plank_col.position = Vector2(0.0, 5.0)
				plank_col.one_way_collision = true
				plank_col.one_way_collision_margin = 2.0
				platform_body.position = cell_origin
				platform_body.add_child(plank_col)
				var plank_sprite := Sprite2D.new()
				plank_sprite.texture = oneway_texture
				plank_sprite.position = cell_origin + Vector2(20.0, 8.0)
				plank_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_terrain_root.add_child(plank_sprite)
			elif is_ordinary_spike_code(ch):
				var spike_angle: float = spike_rotation_degrees_for(ch)
				var spike_center := cell_origin + Vector2(20.0, 20.0)
				var spike_visual := Sprite2D.new()
				spike_visual.name = "FixedSpikeArt_%d_%d" % [x, y]
				spike_visual.texture = spike_texture
				spike_visual.position = spike_center
				spike_visual.rotation_degrees = spike_angle
				spike_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_terrain_root.add_child(spike_visual)
				var spike_area := Area2D.new()
				if is_zero_approx(spike_angle):
					spike_area.name = "FixedSpike_%d_%d" % [x, y]
				elif is_equal_approx(spike_angle, 180.0):
					spike_area.name = "FixedSpikeInverted_%d_%d" % [x, y]
				else:
					spike_area.name = "FixedSpikeRotated%d_%d_%d" % [int(spike_angle), x, y]
				spike_area.collision_layer = 0
				spike_area.collision_mask = 2
				spike_area.monitoring = true
				spike_area.monitorable = false
				spike_area.position = spike_center
				spike_area.rotation_degrees = spike_angle
				_terrain_root.add_child(spike_area)
				var spike_shape := RectangleShape2D.new()
				spike_shape.size = Vector2(32.0, 22.0)
				var spike_col := CollisionShape2D.new()
				spike_col.shape = spike_shape
				# The area rotates around the cell centre. At 0 degrees this puts
				# the damage rectangle over the lower teeth and at 180 over the
				# upper teeth; every other angle turns the same safe footprint
				# with the ordinary, never-changing spike.
				spike_col.position = Vector2(0.0, 9.0)
				spike_area.add_child(spike_col)
				spike_area.body_entered.connect(_on_static_hazard_body_entered.bind("fixed_spike"))


func _wall_patrol_clearance(cell: Vector2i) -> Vector2:
	# A moving wall is one cell square and starts centred on its M cell.
	# Return how far it may travel left and right without its 40×40 body
	# overlapping a solid cell (including trap blocks) or leaving the map.
	var half_width: float = float(CELL_SIZE) * 0.5
	var center_x: float = (float(cell.x) + 0.5) * float(CELL_SIZE)
	var left_clearance: float = center_x - half_width
	var right_clearance: float = float(WIDTH * CELL_SIZE) - (center_x + half_width)
	var blocking_chars: String = "#=B?MW"
	for step in range(1, WIDTH + 1):
		var left_x: int = cell.x - step
		if left_x < 0:
			break
		if blocking_chars.contains(str(grid[cell.y][left_x])):
			left_clearance = minf(
				left_clearance,
				(center_x - half_width) - float((left_x + 1) * CELL_SIZE)
			)
			break
	for step in range(1, WIDTH + 1):
		var right_x: int = cell.x + step
		if right_x >= WIDTH:
			break
		if blocking_chars.contains(str(grid[cell.y][right_x])):
			right_clearance = minf(
				right_clearance,
				float(right_x * CELL_SIZE) - (center_x + half_width)
			)
			break
	return Vector2(maxf(left_clearance, 0.0), maxf(right_clearance, 0.0))


func _enemy_patrol_radius(cell: Vector2i, desired: float) -> float:
	# Critters are 36px sprites; keep their whole visual body in free space.
	# Only solid lanes matter: map edge and solid cells in their own row.
	var center_x: float = (float(cell.x) + 0.5) * float(CELL_SIZE)
	var left_bound: float = 0.0
	var right_bound: float = float(WIDTH * CELL_SIZE)
	var solid_chars: String = "#=B?MW"
	for step in range(1, WIDTH + 1):
		var lx: int = cell.x - step
		if lx < 0:
			break
		if solid_chars.contains(str(grid[cell.y][lx])):
			left_bound = float((lx + 1) * CELL_SIZE)
			break
	for step in range(1, WIDTH + 1):
		var rx: int = cell.x + step
		if rx >= WIDTH:
			break
		if solid_chars.contains(str(grid[cell.y][rx])):
			right_bound = float(rx * CELL_SIZE)
			break
	var room: float = minf(center_x - left_bound, right_bound - center_x) - 20.0
	return clampf(minf(desired, room), 0.0, 96.0)


func _create_traps() -> void:
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var ch: String = str(grid[y][x])
			var cell_origin := Vector2(x * CELL_SIZE, y * CELL_SIZE)
			match ch:
				"S":
					var spike := RisingSpike.new()
					spike.name = "RisingSpike_%d_%d" % [x, y]
					spike.setup(cell_origin)
					_traps_root.add_child(spike)
					spike.set_player(player)
					spike.hazard_touched.connect(_on_hazard_touched)
					_spikes.append(spike)
				"?":
					var brick := InvisibleBrick.new()
					brick.name = "InvisibleBrick_%d_%d" % [x, y]
					brick.setup(cell_origin)
					_traps_root.add_child(brick)
					brick.set_player(player)
					brick.trap_triggered.connect(_on_trap_triggered)
					_bricks.append(brick)
				"B":
					var breakable := BreakableFloor.new()
					breakable.name = "BreakableFloor_%d_%d" % [x, y]
					breakable.setup(cell_origin)
					_traps_root.add_child(breakable)
					breakable.set_player(player)
					breakable.hazard_touched.connect(_on_hazard_touched)
					breakable.breakable_cracked.connect(_on_breakable_cracked)
					_breakables.append(breakable)
				"M":
					var wall := MovingWall.new()
					wall.name = "MovingWall_%d_%d" % [x, y]
					wall.setup(cell_origin)
					var clearance: Vector2 = _wall_patrol_clearance(Vector2i(x, y))
					wall.set_patrol_clearance(clearance.x, clearance.y)
					_traps_root.add_child(wall)
					wall.set_player(player)
					wall.hazard_touched.connect(_on_hazard_touched)
					_walls.append(wall)
				"W":
					var gate := MovingWall.new()
					gate.name = "SwitchWall_%d_%d" % [x, y]
					gate.switch_controlled = true
					gate.powered = false
					gate.group_id = "A"
					gate.initial_delay = 0.15
					gate.setup(cell_origin)
					var gate_clearance: Vector2 = _wall_patrol_clearance(Vector2i(x, y))
					gate.set_patrol_clearance(gate_clearance.x, gate_clearance.y)
					_traps_root.add_child(gate)
					gate.set_player(player)
					gate.hazard_touched.connect(_on_hazard_touched)
					_walls.append(gate)
				"X":
					var switch := WallSwitch.new()
					switch.name = "WallSwitch_%d_%d" % [x, y]
					switch.trigger_group = "A"
					switch.setup(cell_origin)
					_traps_root.add_child(switch)
					switch.set_player(player)
					switch.switch_pressed.connect(_on_wall_switch_pressed)
					_switches.append(switch)
				"O":
					var ball := SpikeBall.new()
					ball.name = "SpikeBall_%d_%d" % [x, y]
					ball.setup(cell_origin)
					_traps_root.add_child(ball)
					ball.set_player(player)
					ball.hazard_touched.connect(_on_hazard_touched)
					_spike_balls.append(ball)
				"V", "a", "b", "c", "d", "e", "f", "g":
					var grow := GrowSpike.new()
					var grow_angle: float = spike_rotation_degrees_for(ch)
					if is_zero_approx(grow_angle):
						grow.name = "GrowSpike_%d_%d" % [x, y]
					else:
						grow.name = "GrowSpikeRotated%d_%d_%d" % [int(grow_angle), x, y]
					grow.setup(cell_origin, grow_angle)
					_traps_root.add_child(grow)
					grow.set_player(player)
					grow.hazard_touched.connect(_on_hazard_touched)
					grow.trap_triggered.connect(_on_trap_triggered)
					_grow_spikes.append(grow)
				"T":
					var pad := BouncePad.new()
					pad.name = "BouncePad_%d_%d" % [x, y]
					pad.setup(cell_origin)
					_traps_root.add_child(pad)
					pad.set_player(player)
					pad.trap_triggered.connect(_on_trap_triggered)
					_bounce_pads.append(pad)
				"Y":
					var press := DropPress.new()
					press.name = "DropPress_%d_%d" % [x, y]
					press.setup(cell_origin)
					_traps_root.add_child(press)
					press.set_player(player)
					press.hazard_touched.connect(_on_hazard_touched)
					press.trap_triggered.connect(_on_trap_triggered)
					_presses.append(press)
				"L":
					var beam := PulseBeam.new()
					beam.name = "PulseBeam_%d_%d" % [x, y]
					beam.setup(cell_origin)
					_traps_root.add_child(beam)
					beam.set_player(player)
					beam.hazard_touched.connect(_on_hazard_touched)
					_beams.append(beam)
				"C", "J", "F":
					var kind: String = {"C": "crawler", "J": "hopper", "F": "flyer"}[ch]
					var critter := TrickEnemy.new()
					critter.name = "Critter_%s_%d_%d" % [kind, x, y]
					critter.setup(cell_origin + Vector2(20.0, 20.0), kind)
					critter.set_patrol_distance(
						_enemy_patrol_radius(Vector2i(x, y), critter.patrol_distance)
					)
					_traps_root.add_child(critter)
					critter.set_player(player)
					critter.hazard_touched.connect(_on_hazard_touched)
					critter.stomped.connect(_on_enemy_stomped.bind(critter))
					_enemies.append(critter)


func _create_goal_visual() -> void:
	_goal_anim_time = 0.0
	_goal_celebrate_time = 0.0
	if goal_cell == INVALID_CELL:
		return
	_goal_sprite = Sprite2D.new()
	_goal_sprite.name = "GoalFlag"
	_goal_sprite.texture = _goal_textures[0]
	_goal_sprite.position = Vector2((goal_cell.x + 0.5) * CELL_SIZE, (goal_cell.y + 1) * CELL_SIZE - 60.0)
	_goal_base_y = _goal_sprite.position.y
	_goal_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_goal_sprite.z_index = 2
	_runtime_root.add_child(_goal_sprite)


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_animate_goal(delta)
	if edit_mode or goal_reached or player == null:
		return
	session_time += delta
	_hit_grace_time = maxf(0.0, _hit_grace_time - delta)
	_check_goal_reached()


func _animate_goal(delta: float) -> void:
	if _goal_sprite == null or not is_instance_valid(_goal_sprite):
		return
	_goal_anim_time += delta
	if goal_reached:
		# Finish flourish: the flag waves faster and gives two little hops while
		# the result card reveals the scores.
		_goal_celebrate_time += delta
		var hop: float = absf(sin(_goal_celebrate_time * 5.2)) * 16.0 * maxf(0.0, 1.0 - _goal_celebrate_time / 1.40)
		_goal_sprite.position.y = _goal_base_y - hop
		_goal_sprite.scale = Vector2.ONE * (1.0 + 0.10 * maxf(0.0, 1.0 - _goal_celebrate_time / 0.80))
		_goal_sprite.modulate = Color(1.0, 1.0, 0.78).lerp(Color.WHITE, clampf(_goal_celebrate_time / 1.5, 0.0, 1.0))
	var frame_speed: float = 15.0 if goal_reached else 7.0
	var frame_index: int = int(_goal_anim_time * frame_speed) % _goal_textures.size()
	_goal_sprite.texture = _goal_textures[frame_index]


func _check_goal_reached() -> void:
	if goal_reached or edit_mode or player == null:
		return
	var goal_foot := Vector2((goal_cell.x + 0.5) * CELL_SIZE, (goal_cell.y + 1) * CELL_SIZE)
	if absf(player.global_position.x - goal_foot.x) <= 18.0 \
			and absf(player.global_position.y - goal_foot.y) <= 12.0:
		goal_reached = true
		_goal_celebrate_time = 0.0
		player.set_controls_enabled(false)
		cleared.emit()


func _on_player_fell_out(_reason: String) -> void:
	_handle_hit("fall")


func _on_static_hazard_body_entered(body: Node2D, reason: String) -> void:
	if body == player:
		_handle_hit(reason)


func _on_hazard_touched(body: Node2D, reason: String) -> void:
	if body == player:
		_handle_hit(reason)


func _handle_hit(reason: String) -> void:
	if edit_mode or goal_reached or player == null or _hit_grace_time > 0.0:
		return
	hits += 1
	_hit_grace_time = 0.4
	for hazard in _spikes:
		if is_instance_valid(hazard):
			hazard.reset()
	for breakable in _breakables:
		if is_instance_valid(breakable):
			breakable.reset()
	for wall in _walls:
		if is_instance_valid(wall):
			wall.reset()
	for brick in _bricks:
		if is_instance_valid(brick):
			brick.reset()
	for ball in _spike_balls:
		if is_instance_valid(ball):
			ball.reset()
	for grow in _grow_spikes:
		if is_instance_valid(grow):
			grow.reset()
	for pad in _bounce_pads:
		if is_instance_valid(pad):
			pad.reset()
	for press in _presses:
		if is_instance_valid(press):
			press.reset()
	for beam in _beams:
		if is_instance_valid(beam):
			beam.reset()
	for switch in _switches:
		if is_instance_valid(switch):
			switch.reset()
	for enemy in _enemies:
		if is_instance_valid(enemy):
			enemy.reset()
	player.respawn(_spawn)
	player.grant_landing_reset()
	player_hit.emit(reason)


func _on_player_jumped(is_double: bool) -> void:
	player_jumped.emit(is_double)
	if is_double and not edit_mode and player != null:
		_spawn_jump_ring(player.global_position + Vector2(0.0, -4.0))


func _on_player_landed(impact_speed: float) -> void:
	player_landed.emit()


func _on_trap_triggered(kind: String) -> void:
	if edit_mode:
		return
	if kind == "invisible_brick":
		notice.emit("啊哈！是隐形砖！")
	elif kind == "bounce_pad":
		player_jumped.emit(false)


func _on_wall_switch_pressed(group_id: String) -> void:
	if edit_mode:
		return
	for wall in _walls:
		if is_instance_valid(wall) and wall.switch_controlled and wall.group_id == group_id:
			wall.set_powered(true)


func _on_enemy_stomped(kind: String, who: Node2D) -> void:
	if edit_mode:
		return
	if is_instance_valid(who):
		_spawn_stomp_star(who.global_position + Vector2(0.0, -8.0))
	enemy_stomped.emit(kind)


func _spawn_stomp_star(at: Vector2) -> void:
	var star := Sprite2D.new()
	star.texture = load("res://assets/art/fx/stomp_star.png")
	star.position = at
	star.scale = Vector2(0.7, 0.7)
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star.z_index = 5
	_runtime_root.add_child(star)
	_rings.append(star)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(star, "scale", Vector2(1.5, 1.5), 0.24)
	tween.tween_property(star, "position:y", at.y - 18.0, 0.24)
	tween.tween_property(star, "modulate:a", 0.0, 0.24)
	tween.finished.connect(_on_ring_tween_finished.bind(star))


func _on_breakable_cracked() -> void:
	if not edit_mode:
		notice.emit("咔嚓！别停下！")


func _spawn_jump_ring(at: Vector2) -> void:
	var ring := Sprite2D.new()
	ring.texture = load("res://assets/art/fx/jump_ring.png")
	ring.position = at
	ring.scale = Vector2(0.45, 0.45)
	ring.modulate = Color(1.0, 1.0, 1.0, 0.95)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring.z_index = 4
	_runtime_root.add_child(ring)
	_rings.append(ring)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector2(1.45, 1.0), 0.22)
	tween.tween_property(ring, "position:y", at.y - 10.0, 0.22)
	tween.tween_property(ring, "modulate:a", 0.0, 0.22)
	tween.finished.connect(_on_ring_tween_finished.bind(ring))


func _on_ring_tween_finished(ring: Node2D) -> void:
	if is_instance_valid(ring):
		_rings.erase(ring)
		ring.queue_free()


# ---------------------------------------------------------------------------
# Edit mode and persistence
# ---------------------------------------------------------------------------

func set_edit_mode(value: bool) -> bool:
	if value == edit_mode:
		return true
	if value:
		if goal_reached:
			notice.emit("终点旗已经归你了。")
			return false
		edit_mode = true
		_undo_stack.clear()
		_redo_stack.clear()
		_clear_runtime()
		return true

	# Leaving edit mode: refuse to lose an unrecoverable P/G pair.  A dirty,
	# valid level is saved automatically so E never throws work away.
	if start_cell == INVALID_CELL or goal_cell == INVALID_CELL:
		notice.emit("请先各放置一个 P 和一个 G。")
		return false
	if dirty:
		if not _save_grid(true):
			return false
	edit_mode = false
	_rebuild_runtime()
	return true


func is_valid_for_save() -> bool:
	return start_cell != INVALID_CELL and goal_cell != INVALID_CELL


func _save_grid(announce: bool) -> bool:
	if not is_valid_for_save():
		var message: String = "保存失败：请各放置一个 P 和一个 G"
		notice.emit(message)
		save_finished.emit(false, message)
		return false
	var file := FileAccess.open(current_path, FileAccess.WRITE)
	if file == null:
		var message: String = "保存失败：%s" % error_string(FileAccess.get_open_error())
		notice.emit(message)
		save_finished.emit(false, message)
		return false
	for y in range(HEIGHT):
		var line: String = ""
		for x in range(WIDTH):
			line += str(grid[y][x])
		file.store_line(line)
	file.close()
	dirty = false
	var ok_message: String = "已保存：%s" % current_title
	if announce:
		notice.emit(ok_message)
	save_finished.emit(true, ok_message)
	return true


func save_grid() -> bool:
	if not edit_mode:
		return false
	return _save_grid(true)


func apply_edit(code: String, cell: Vector2i) -> bool:
	if not edit_mode or not _in_bounds(cell) or not ALLOWED_CHARS.contains(code):
		return false
	if code.length() != 1:
		return false
	var before: String = _encode_grid()
	if not _apply_edit_raw(code, cell):
		return false
	_remember_undo(before)
	return true


func _apply_edit_raw(code: String, cell: Vector2i) -> bool:
	if not edit_mode or not _in_bounds(cell) or not ALLOWED_CHARS.contains(code):
		return false
	if code.length() != 1:
		return false
	var previous: String = str(grid[cell.y][cell.x])
	if previous == code:
		return false

	if previous == "P" and code != "P":
		start_cell = INVALID_CELL
	elif previous == "G" and code != "G":
		goal_cell = INVALID_CELL

	if code == "P" and start_cell != INVALID_CELL and start_cell != cell:
		grid[start_cell.y][start_cell.x] = EMPTY
	elif code == "G" and goal_cell != INVALID_CELL and goal_cell != cell:
		grid[goal_cell.y][goal_cell.x] = EMPTY

	grid[cell.y][cell.x] = code
	if code == "P":
		start_cell = cell
	elif code == "G":
		goal_cell = cell
	dirty = true
	return true


func _grid_lines() -> Array[String]:
	var lines: Array[String] = []
	for y in range(HEIGHT):
		lines.append(get_grid_line(y))
	return lines


func _encode_grid() -> String:
	return "\n".join(_grid_lines())


func _remember_undo(before: String) -> void:
	if _undo_stack.is_empty() or _undo_stack.back() != before:
		_undo_stack.append(before)
	while _undo_stack.size() > HISTORY_LIMIT:
		_undo_stack.pop_front()
	_redo_stack.clear()


func _refresh_markers_from_grid() -> void:
	start_cell = INVALID_CELL
	goal_cell = INVALID_CELL
	for y in range(HEIGHT):
		for x in range(WIDTH):
			var ch: String = str(grid[y][x])
			if ch == "P" and start_cell == INVALID_CELL:
				start_cell = Vector2i(x, y)
			elif ch == "G" and goal_cell == INVALID_CELL:
				goal_cell = Vector2i(x, y)


func _restore_snapshot(snapshot: String) -> bool:
	var lines: PackedStringArray = snapshot.split("\n", true)
	if lines.size() != HEIGHT:
		return false
	var rebuilt: Array = []
	for line in lines:
		if line.length() != WIDTH:
			return false
		var row: Array = []
		for x in range(WIDTH):
			var ch: String = line.substr(x, 1)
			if not ALLOWED_CHARS.contains(ch):
				return false
			row.append(ch)
		rebuilt.append(row)
	grid = rebuilt
	_refresh_markers_from_grid()
	dirty = true
	return true


func can_undo() -> bool:
	return edit_mode and not _undo_stack.is_empty()


func can_redo() -> bool:
	return edit_mode and not _redo_stack.is_empty()


func undo() -> bool:
	if not edit_mode or _undo_stack.is_empty():
		return false
	var current: String = _encode_grid()
	var snapshot: String = _undo_stack.pop_back()
	if not _restore_snapshot(snapshot):
		_undo_stack.append(snapshot)
		return false
	_redo_stack.append(current)
	notice.emit("已撤销。")
	return true


func redo() -> bool:
	if not edit_mode or _redo_stack.is_empty():
		return false
	var current: String = _encode_grid()
	var snapshot: String = _redo_stack.pop_back()
	if not _restore_snapshot(snapshot):
		_redo_stack.append(snapshot)
		return false
	_undo_stack.append(current)
	notice.emit("已重做。")
	return true


func apply_rectangle(code: String, first: Vector2i, second: Vector2i) -> bool:
	if not edit_mode or code.length() != 1 or not ALLOWED_CHARS.contains(code):
		return false
	var left: int = mini(first.x, second.x)
	var right: int = maxi(first.x, second.x)
	var top: int = mini(first.y, second.y)
	var bottom: int = maxi(first.y, second.y)
	if not _in_bounds(Vector2i(left, top)) or not _in_bounds(Vector2i(right, bottom)):
		return false
	var before: String = _encode_grid()
	var changed: bool = false
	for y in range(top, bottom + 1):
		for x in range(left, right + 1):
			if _apply_edit_raw(code, Vector2i(x, y)):
				changed = true
	if changed:
		# Bulk operations may overwrite an old P/G after a new one was placed.
		# Re-derive the markers from the finished grid instead of trusting the
		# order in which individual cells happened to be visited.
		_refresh_markers_from_grid()
		_remember_undo(before)
	return changed


func apply_pattern(pattern: Array, origin: Vector2i) -> bool:
	if not edit_mode or pattern.is_empty():
		return false
	var before: String = _encode_grid()
	var changed: bool = false
	for row_index in range(pattern.size()):
		var row: String = str(pattern[row_index])
		for column in range(row.length()):
			var ch: String = row.substr(column, 1)
			if ch.length() != 1 or not ALLOWED_CHARS.contains(ch):
				continue
			var dest: Vector2i = origin + Vector2i(column, row_index)
			if not _in_bounds(dest):
				continue
			if _apply_edit_raw(ch, dest):
				changed = true
	if changed:
		_refresh_markers_from_grid()
		_remember_undo(before)
	return changed


func save_as_new_custom() -> Dictionary:
	if not edit_mode or not is_valid_for_save():
		var invalid: String = "另存失败：请各放置一个 P 和一个 G"
		notice.emit(invalid)
		save_finished.emit(false, invalid)
		return {"ok": false, "error": invalid}
	var result: Dictionary = JumpLevelLibrary.save_new_custom(_grid_lines())
	if not bool(result.get("ok", false)):
		var failed: String = "另存失败：%s" % str(result.get("error", "未知错误。"))
		notice.emit(failed)
		save_finished.emit(false, failed)
		return result
	current_path = str(result["path"])
	current_title = str(result["title"])
	current_index = -1
	theme_index = int(result["theme"])
	dirty = false
	var message: String = "已另存到自定义关卡：%s" % current_title
	notice.emit(message)
	save_finished.emit(true, message)
	custom_level_saved.emit(current_path, current_title, theme_index)
	return result


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < WIDTH and cell.y >= 0 and cell.y < HEIGHT


func get_grid_line(y: int) -> String:
	var line: String = ""
	for x in range(WIDTH):
		line += str(grid[y][x])
	return line
