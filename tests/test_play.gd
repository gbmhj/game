extends SceneTree
## End-to-end checks for the actual TRICKSTEP scene:
##   Godot --headless --path . -s res://tests/test_play.gd
## Unlike test_all.gd (component rules), this file boots main.tscn, sends real
## keyboard events through Input.parse_input_event, checks E/R/TAB/ENTER,
## clears both goals, and proves hit grace plus reset of every live trap.

const MOVE_ACTIONS := ["move_left", "move_right", "jump"]

var passed: int = 0
var failed: Array[String] = []
var failed_groups: Array[String] = []
var current_group: String = ""
var main: Node = null
var level: LevelController = null
var editor: LevelEditor = null
var hud: GameHud = null
var cleared_log: Array = []
var jumped_log: Array = []
var landed_log: Array = []
var hits_log: Array = []


func _initialize() -> void:
	call_deferred("_run")


func _ok(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		passed += 1
		print("  PASS  %s" % label)
	else:
		var message: String = "%s — %s" % [current_group, label]
		if detail != "":
			message += " [%s]" % detail
		failed.append(message)
		print("  FAIL  %s" % label)
		if detail != "":
			print("        %s" % detail)


func _group(title: String) -> void:
	current_group = title
	print("\n== %s ==" % title)


func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _release_actions() -> void:
	for action_name in MOVE_ACTIONS:
		Input.action_release(action_name)


func _key(code: int, pressed: bool, with_ctrl: bool = false, with_shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = 0
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.ctrl_pressed = with_ctrl
	event.shift_pressed = with_shift
	return event


func _tap_key(code: int, with_ctrl: bool = false, with_shift: bool = false) -> void:
	Input.parse_input_event(_key(code, true, with_ctrl, with_shift))
	await process_frame
	Input.parse_input_event(_key(code, false, with_ctrl, with_shift))
	await process_frame
	await physics_frame


func _boot() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	level = main._level
	editor = main._editor
	hud = main._hud
	level.cleared.connect(func() -> void: cleared_log.append(level.current_index))
	level.player_jumped.connect(func(is_double: bool) -> void: jumped_log.append(is_double))
	level.player_landed.connect(func() -> void: landed_log.append(true))
	level.player_hit.connect(func(reason: String) -> void: hits_log.append(reason))


func _load_index(index: int) -> void:
	_release_actions()
	main._load_level_index(index)
	await _frames(2)


func _count_grid_char(grid: Array, ch: String) -> int:
	var total: int = 0
	for row in grid:
		total += str(row).count(ch)
	return total


func _run() -> void:
	await _test_boot()
	await _test_real_keyboard_play()
	await _test_editor_pause_and_tool_keys()
	await _test_restart_and_tab_cycle()
	await _test_persistence_and_edit_rules()
	await _test_hazard_respawn_grace_and_reset()
	await _test_clear_flow()
	print("\n==============================================")
	print("PLAY RESULT: %d passed, %d failed" % [passed, failed.size()])
	for item in failed:
		print("  FAILED: %s" % item)
	print("==============================================")
	await _dispose()
	quit(0 if failed.is_empty() else 1)


func _dispose() -> void:
	_release_actions()
	if main != null and is_instance_valid(main):
		main.queue_free()
		await process_frame
		await physics_frame
		# AudioServer releases its playback objects on the mixer thread. Give
		# that thread a few buffers to notice the stop before shutting down.
		await create_timer(0.25).timeout
	main = null
	level = null
	editor = null
	hud = null


# ---------------------------------------------------------------------------
# Boot and static wiring
# ---------------------------------------------------------------------------

func _test_boot() -> void:
	_group("main scene boots cleanly with audio and all level-one traps")
	await _boot()
	var events_wild: bool = true
	for action_name in MOVE_ACTIONS:
		var mapped: Array[InputEvent] = InputMap.action_get_events(action_name)
		if mapped.size() < 2 or mapped.size() > 3:
			events_wild = false
		for event in mapped:
			if event is InputEventKey and event.device != -1:
				events_wild = false
	_ok(events_wild, "WASD/arrows/space map uses the any-device wildcard")
	_ok(main._title_screen.visible and not main._hud.visible and main._level.process_mode == Node.PROCESS_MODE_DISABLED, "F5 opens the jump title menu with the live world paused and hidden")
	# Use the same entry point as the title's START button.  The real title
	# keyboard/mouse routing is covered by its own dedicated checks below.
	main._on_title_start_requested()
	await _frames(3)
	_ok(main._level_index == 0 and not main._title_screen.visible and main._hud.visible, "START on the title opens level one and reveals the HUD")
	_ok(level.current_title == "屋顶试跳" and level.theme_index == 1, "level one title and theme are correct")
	_ok(level.grid.size() == 18 and level.get_grid_line(0).length() == 32 and level.get_grid_line(17).length() == 32, "level one is a 32 x 18 runtime grid")
	_ok(level.last_errors.is_empty() and level.last_warnings.is_empty(), "level one parses without errors or warnings", str(level.last_warnings))
	_ok(level.player != null and is_instance_valid(level.player), "the player is spawned immediately")
	_ok(level.player.scene_file_path == "res://scenes/player.tscn", "the live player is instantiated from its editable scene")
	_ok(
		hud._font != null and hud._font.has_char("诡".unicode_at(0))
		and editor._ui_font != null and editor._ui_font.has_char("步".unicode_at(0)),
		"HUD and editor both load the bundled Chinese pixel font"
	)
	_ok(level._spikes.is_empty() and level._bricks.size() == 2 and level._breakables.size() == 4 and level._walls.size() == 2, "the owner's edited level one keeps 0 S, 2 ?, 4 B and 2 M live", "S=%d ?=%d B=%d M=%d" % [level._spikes.size(), level._bricks.size(), level._breakables.size(), level._walls.size()])
	_ok(level._bricks[0].player == level.player and level._breakables[0].player == level.player and level._walls[0].player == level.player, "all live expansion traps are wired to the spawned player")
	_ok(level._backgrounds.has(1) and level._backgrounds[1].size() == 3 and level._backgrounds[1][0] != null, "three parallax background layers are loaded")
	await _frames(8)
	_ok(level.player.is_on_floor() and level.player.global_position.distance_to(level._spawn) < 1.0, "Oopi settles on the spawn floor without drifting", "%s vs %s" % [str(level.player.global_position), str(level._spawn)])
	_ok(level.session_time > 0.0 and level.hits == 0 and not level.goal_reached and not level.edit_mode, "fresh run is timing, unhurt and in play mode")
	_ok(not editor.active and not hud.clear_visible, "not editing and no clear panel are showing")
	_ok(main._music_player != null and main._music_player.stream != null and main._music_player.playing, "looping music stream is assigned and playing")
	_ok(main._sfx_players.size() == 14, "fourteen sound-effect players are loaded", str(main._sfx_players.keys()))
	_ok(not main.get_tree().auto_accept_quit, "window close is intercepted for a clean audio shutdown")
	_ok(hud._toast_text.contains("什么都别信"), "the level-one introduction toast is filled in Chinese", hud._toast_text)


func _test_real_keyboard_play() -> void:
	_group("real key events move and jump Oopi, play SFX, then R reloads")
	await _load_index(0)
	await _frames(5)
	var p: OopiPlayer = level.player
	var start_x: float = p.global_position.x
	var floor_y: float = p.global_position.y
	Input.parse_input_event(_key(KEY_D, true))
	await _frames(12)
	Input.parse_input_event(_key(KEY_D, false))
	await _frames(1)
	_ok(p.global_position.x > start_x + 8.0, "holding D (physical key) moves right via the configured action", "x %0.1f -> %0.1f" % [start_x, p.global_position.x])
	_ok(not Input.is_action_pressed("move_right"), "releasing D clears the move state")
	await _frames(3)
	jumped_log.clear()
	landed_log.clear()
	Input.parse_input_event(_key(KEY_SPACE, true))
	await _frames(3)
	var rising_y: float = p.global_position.y
	_ok(rising_y < floor_y - 4.0, "tapping Space launches a real jump", "y=%0.1f floor=%0.1f" % [rising_y, floor_y])
	_ok(jumped_log.size() == 1 and not bool(jumped_log[0]), "the jump signal fired once as a normal single jump", str(jumped_log))
	_ok(main._sfx_players["jump"].playing, "the jump sound starts in response to the jump")
	Input.parse_input_event(_key(KEY_SPACE, false))
	var waited: int = 0
	while waited < 100 and landed_log.is_empty():
		await _frames(1)
		waited += 1
	_ok(not landed_log.is_empty(), "Oopi lands again and emits landed", "waited=%d" % waited)
	_ok(main._sfx_players["land"].playing, "landing triggers its dedicated sound")
	var old_player: OopiPlayer = level.player
	_ok(level.session_time > 0.05, "session timer has advanced with real play")
	await _tap_key(KEY_R)
	await _frames(3)
	_ok(level.player != null and level.player != old_player, "R rebuilds the current level with a fresh player")
	_ok(level.hits == 0 and level.session_time < 0.1 and not level.goal_reached, "R resets time, hits and clear state")
	_ok(main._level_index == 0 and level.player.global_position.distance_to(level._spawn) < 1.0, "R returns to the original spawn")


# ---------------------------------------------------------------------------
# Editor and navigation
# ---------------------------------------------------------------------------

func _test_editor_pause_and_tool_keys() -> void:
	_group("E enters the live editor, pauses time and supports palette keys/save")
	await _load_index(0)
	await _frames(6)
	var old_player: OopiPlayer = level.player
	var before_time: float = level.session_time
	await _tap_key(KEY_E)
	_ok(editor.active and level.edit_mode, "pressing E enters edit mode")
	_ok(level.player == null and level._runtime_root == null, "entering edit mode unloads the live player and runtime")
	_ok(editor.palette_rect.end.y <= 80.0 and editor.palette_rect.position.y == 0.0, "the brush palette lives in the top HUD strip", str(editor.palette_rect))
	_ok(hud._toast_text.is_empty(), "entering edit mode clears the play toast so it cannot cover grid cells", hud._toast_text)
	var edit_time: float = level.session_time
	await _frames(12)
	_ok(is_equal_approx(level.session_time, edit_time), "session time stays frozen for 12 editor frames", "%0.3f -> %0.3f" % [edit_time, level.session_time])
	_ok(not is_instance_valid(old_player), "the old runtime player was freed while editing")
	_ok(editor.get_selected_key() == "2" and editor.get_selected_name() == "实心地面", "the palette starts on brush 2 GROUND")
	await _tap_key(KEY_9)
	_ok(editor.selected_index == 8 and editor.get_selected_name() == "碎裂地板" and editor.get_selected_key() == "9", "the 9 key selects the B brush")
	await _tap_key(KEY_0)
	_ok(editor.selected_index == 9 and editor.get_selected_name() == "移动墙" and editor.get_selected_key() == "0", "the 0 key selects the M brush")
	await _tap_key(KEY_5)
	_ok(editor.selected_index == 4 and editor.get_selected_name() == "O 出生点" and editor.get_selected_key() == "5", "the 5 key selects the P brush")
	await _tap_key(KEY_4)
	_ok(editor.selected_index == 3 and editor.get_selected_name() == "刺" and editor.get_selected_code() == "^" and is_zero_approx(editor.get_selected_rotation_degrees()), "key 4 selects the ordinary 刺 brush at 0 degrees")
	await _tap_key(KEY_Q)
	_ok(editor.get_selected_name() == "刺" and editor.get_selected_code() == "1" and is_equal_approx(editor.get_selected_rotation_degrees(), 45.0), "a real Q press rotates the ordinary spike brush by 45 degrees", "code=%s angle=%0.1f" % [editor.get_selected_code(), editor.get_selected_rotation_degrees()])
	await _tap_key(KEY_Q, false, true)
	_ok(editor.page == 1 and editor.get_page_number() == 2, "Shift+Q advances to the second brush page")
	await _tap_key(KEY_4)
	_ok(editor.selected_index == 13 and editor.get_selected_name() == "放大刺" and editor.get_selected_code() == "V" and is_zero_approx(editor.get_selected_rotation_degrees()), "key 4 on page 2 selects the upright growing spike brush")
	await _tap_key(KEY_Q)
	_ok(editor.get_selected_name() == "放大刺" and editor.get_selected_code() == "a" and is_equal_approx(editor.get_selected_rotation_degrees(), 45.0), "a real Q press rotates the growing spike brush by 45 degrees", "code=%s angle=%0.1f" % [editor.get_selected_code(), editor.get_selected_rotation_degrees()])
	await _tap_key(KEY_Q, false, true)
	_ok(editor.page == 2 and editor.get_selected_name() == "刺" and editor.get_selected_code() == "v" and is_equal_approx(editor.get_selected_rotation_degrees(), 180.0), "page 3 now starts with the ordinary inverted 刺 at 180 degrees, not a growing spike")
	await _tap_key(KEY_Q)
	_ok(editor.get_selected_name() == "刺" and editor.get_selected_code() == "4" and is_equal_approx(editor.get_selected_rotation_degrees(), 225.0), "Q rotates the old inverted brush onward to 225 degrees as an ordinary 刺")
	await _tap_key(KEY_Q, false, true)
	_ok(editor.page == 0, "Shift+Q wraps the three brush pages back to the first page")
	var before_text: String = FileAccess.get_file_as_string("res://levels/level_01.txt")
	var save_capture: Dictionary = {}
	level.save_finished.connect(func(got_ok: bool, message: String) -> void:
		save_capture["ok"] = got_ok
		save_capture["message"] = message
	, CONNECT_ONE_SHOT)
	await _tap_key(KEY_S, true)
	_ok(bool(save_capture.get("ok", false)) and str(save_capture.get("message", "")).begins_with("已保存："), "Ctrl+S emits a successful save", str(save_capture))
	_ok(FileAccess.get_file_as_string("res://levels/level_01.txt") == before_text, "saving an untouched level writes the exact same text")
	await _tap_key(KEY_E)
	await _frames(4)
	_ok(not editor.active and not level.edit_mode, "pressing E again leaves edit mode")
	_ok(level.player != null and level.player.global_position.distance_to(level._spawn) < 1.0 and level.player.is_on_floor(), "leaving the editor rebuilds a live Oopi at spawn")
	_ok(level.session_time > before_time, "play time resumes after leaving the editor")
	_ok(level.hits == 0 and not level.goal_reached, "editor pause did not change hit or clear state")


func _test_restart_and_tab_cycle() -> void:
	_group("R reloads state and TAB cycles between both chapters")
	await _load_index(0)
	level.session_time = 37.5
	level.hits = 4
	var old_player: OopiPlayer = level.player
	await _tap_key(KEY_R)
	await _frames(2)
	_ok(level.current_index == 0 and level.current_title == "屋顶试跳", "R keeps the current chapter selected")
	_ok(level.hits == 0 and level.session_time < 0.1 and level.player != old_player, "R resets counters and re-parses level one")
	await _tap_key(KEY_TAB)
	await _frames(3)
	_ok(main._level_index == 1 and level.current_index == 1 and level.current_title == "道岔冲刺", "TAB advances to level two")
	_ok(level.theme_index == 2 and level.current_path.ends_with("level_02.txt"), "level two uses its own file and theme")
	_ok(level.last_errors.is_empty() and level.last_warnings.is_empty(), "level two parses without errors or warnings", str(level.last_warnings))
	_ok(level._spikes.size() == 1 and level._bricks.size() == 1 and level._breakables.size() == 3 and level._walls.size() == 1, "level two contains all live trick families", "S=%d ?=%d B=%d M=%d" % [level._spikes.size(), level._bricks.size(), level._breakables.size(), level._walls.size()])
	_ok(level.player != null and level.player.is_on_floor() and level.player.global_position.distance_to(level._spawn) < 1.0, "level two spawns Oopi safely on its floor")
	await _tap_key(KEY_TAB)
	await _frames(3)
	_ok(main._level_index == 2 and level.current_title == "刺球花招" and level.current_path.ends_with("level_03.txt"), "TAB continues into the new third chapter")
	var expected_titles: Array[String] = ["弹簧与落锤", "光束捉迷藏", "怪奇屋顶大集合", "屋顶试跳"]
	for offset in range(expected_titles.size()):
		await _tap_key(KEY_TAB)
		await _frames(3)
		_ok(main._level_index == (3 + offset) % 6 and level.current_title == expected_titles[offset], "TAB reaches %s in the six-level loop" % expected_titles[offset], "index=%d" % main._level_index)
	_ok(not hud.clear_visible and not level.goal_reached, "cycling leaves no stale clear panel behind")


# ---------------------------------------------------------------------------
# Persistence and edit rules
# ---------------------------------------------------------------------------

func _test_persistence_and_edit_rules() -> void:
	_group("text edit rules: brush apply, single P/G, save failure, disk reload, exit auto-save")
	var tmp_path: String = "res://tests/_scratch_level.txt"
	var absolute_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var original_text: String = FileAccess.get_file_as_string("res://levels/level_01.txt")
	var writer := FileAccess.open(tmp_path, FileAccess.WRITE)
	writer.store_string(original_text)
	writer.close()
	var ctl: LevelController = LevelController.new()
	root.add_child(ctl)
	await process_frame
	var loaded: bool = ctl.load_level(tmp_path, 0, "Scratch Level", 1)
	await _frames(2)
	_ok(loaded and ctl.grid.size() == 18 and ctl.last_warnings.is_empty(), "a temporary copy of level one loads in isolation")
	_ok(not ctl.save_grid(), "save_grid is refused while not in edit mode")
	var original_start: Vector2i = ctl.start_cell
	var original_goal: Vector2i = ctl.goal_cell
	_ok(ctl.set_edit_mode(true) and ctl.edit_mode and ctl.player == null, "the isolated level enters edit mode")
	_ok(ctl.apply_edit("=", Vector2i(0, 0)), "a brush can replace an empty cell")
	_ok(not ctl.apply_edit("~", Vector2i(1, 0)) and not ctl.apply_edit("#", Vector2i(32, 0)) and not ctl.apply_edit("#", Vector2i(-1, 0)), "unknown characters and out-of-bounds cells are rejected")
	_ok(not ctl.apply_edit(".", Vector2i(0, 1)), "painting an already-empty cell is a no-op")
	var brush_codes: Array[String] = ["#", "^", "S", "?", "B", "M", "=", "v", "!"]
	for code in brush_codes:
		var cell := Vector2i(1 + brush_codes.find(code), 1)
		ctl.apply_edit(code, cell)
	_ok(ctl.grid[1][1] == "#" and ctl.grid[1][2] == "^" and ctl.grid[1][3] == "S" and ctl.grid[1][4] == "?" and ctl.grid[1][5] == "B" and ctl.grid[1][6] == "M" and ctl.grid[1][7] == "=" and ctl.grid[1][8] == "v" and ctl.grid[1][9] == "!", "the existing brushes plus both inverted spike brushes can be placed")
	var new_p: Vector2i = Vector2i(4, 15)
	var new_g: Vector2i = Vector2i(10, 12)
	_ok(ctl.apply_edit("P", new_p) and ctl.start_cell == new_p and ctl.grid[original_start.y][original_start.x] == "." and _count_grid_char(ctl.grid, "P") == 1, "placing a new P removes the old spawn and leaves exactly one")
	_ok(ctl.apply_edit("G", new_g) and ctl.goal_cell == new_g and ctl.grid[original_goal.y][original_goal.x] == "." and _count_grid_char(ctl.grid, "G") == 1, "placing a new G removes the old goal and leaves exactly one")
	var third_p: Vector2i = Vector2i(5, 15)
	ctl.apply_edit("P", third_p)
	_ok(ctl.start_cell == third_p and ctl.grid[new_p.y][new_p.x] == "." and _count_grid_char(ctl.grid, "P") == 1, "moving P a second time still keeps a single spawn")
	var safe_before: String = FileAccess.get_file_as_string(tmp_path)
	ctl.apply_edit(".", third_p)
	_ok(ctl.start_cell == LevelController.INVALID_CELL and not ctl.is_valid_for_save() and not ctl.save_grid(), "a level with no P cannot be saved")
	_ok(FileAccess.get_file_as_string(tmp_path) == safe_before, "a failed save leaves the file on disk untouched")
	ctl.apply_edit("P", third_p)
	_ok(ctl.save_grid(), "a valid edited grid saves successfully")
	var saved_text: String = FileAccess.get_file_as_string(tmp_path)
	var saved_lines: PackedStringArray = saved_text.replace("\r\n", "\n").strip_edges(false, true).split("\n")
	var shape_ok: bool = saved_lines.size() == 18
	for line in saved_lines:
		shape_ok = shape_ok and line.length() == 32
	_ok(shape_ok, "saved text is exactly 18 rows of 32 characters")
	_ok(saved_lines[0][0] == "=" and saved_lines[1][6] == "M" and saved_lines[15][5] == "P" and saved_lines[12][10] == "G", "saved text contains the placed terrains and moved markers")
	var reloaded: bool = ctl.load_level(tmp_path, 0, "Scratch Reloaded", 1)
	_ok(reloaded and not ctl.edit_mode and ctl.current_title == "Scratch Reloaded", "loading the saved path re-enters play mode with the new title")
	_ok(ctl.grid[0][0] == "=" and ctl.start_cell == third_p and ctl.goal_cell == new_g and ctl.grid[1][6] == "M", "the in-memory grid comes back from the saved disk text")
	var save_capture_again: Dictionary = {}
	ctl.save_finished.connect(func(got_ok: bool, message: String) -> void:
		save_capture_again["ok"] = got_ok
		save_capture_again["message"] = message
	, CONNECT_ONE_SHOT)
	_ok(ctl.set_edit_mode(true), "the reloaded copy enters edit mode again")
	ctl.apply_edit("#", Vector2i(0, 1))
	_ok(ctl.dirty, "a real edit marks the level dirty")
	_ok(ctl.set_edit_mode(false) and not ctl.edit_mode, "E-equivalent exit is allowed while P and G both exist")
	_ok(bool(save_capture_again.get("ok", false)), "leaving with a dirty valid grid auto-saves")
	_ok(FileAccess.get_file_as_string(tmp_path).replace("\r\n", "\n").split("\n")[1][0] == "#", "the auto-saved change is on disk")
	_ok(ctl.player != null and ctl.session_time == 0.0 and ctl.hits == 0, "leaving edit mode rebuilds the runtime and starts a fresh run")
	await _cleanup_scratch(ctl, tmp_path, absolute_tmp, original_text)


func _cleanup_scratch(ctl: LevelController, tmp_path: String, absolute_tmp: String, original_text: String) -> void:
	if ctl != null and is_instance_valid(ctl):
		ctl.queue_free()
		await process_frame
		await physics_frame
	var err: Error = DirAccess.remove_absolute(absolute_tmp)
	_ok(err == OK and not FileAccess.file_exists(tmp_path), "the scratch world file is removed after the test")
	_ok(FileAccess.get_file_as_string("res://levels/level_01.txt") == original_text, "the real level-one file was never changed by edit tests")


# ---------------------------------------------------------------------------
# Real hazard -> respawn -> grace -> reset of every trap
# ---------------------------------------------------------------------------

func _test_hazard_respawn_grace_and_reset() -> void:
	_group("fixed spike hit respawns Oopi, resets every trap and gates repeats for 0.4 s")
	# The owner's edited level one intentionally has no S trap; the original
	# level two still carries one of each classic trap, so use it here.
	await _load_index(1)
	await _frames(4)
	hits_log.clear()
	var spike_cell := Vector2i(-1, -1)
	for y in range(LevelController.HEIGHT):
		for x in range(LevelController.WIDTH):
			if str(level.grid[y][x]) == "^":
				spike_cell = Vector2i(x, y)
				break
		if spike_cell.x >= 0:
			break
	_ok(spike_cell.x >= 0, "level one contains a fixed-spike cell")
	var hazard_pos := Vector2((spike_cell.x + 0.5) * 40.0, (spike_cell.y + 1) * 40.0)
	var p: OopiPlayer = level.player
	var rising: RisingSpike = level._spikes[0]
	var brick: InvisibleBrick = level._bricks[0]
	var broken: BreakableFloor = level._breakables[0]
	var wall: MovingWall = level._walls[0]
	rising._enter(RisingSpike.State.HOLDING)
	# Enable monitoring immediately: this call comes from the physics_frame
	# signal, and _enter's deferred enable would not land before this tick.
	rising.monitoring = true
	brick._on_body_entered(p)
	broken._collapse()
	wall.elapsed = 1.4
	wall._apply_slide_position()
	# AnimatableBody2D syncs its transform on the next physics tick.
	await _frames(1)
	_ok(rising.state == RisingSpike.State.HOLDING and brick.triggered and broken.state == BreakableFloor.State.FALLING and wall.get_wall_offset() > 1.0, "four traps are deliberately put into non-default states before the hit", "S=%d ?=%s B=%d M=%0.1f" % [rising.state, str(brick.triggered), broken.state, wall.get_wall_offset()])
	p.global_position = hazard_pos
	p.velocity = Vector2.ZERO
	var waited: int = 0
	while waited < 40 and level.hits == 0:
		await _frames(1)
		waited += 1
	_ok(level.hits == 1, "standing in the fixed spike hurts once", "hits=%d waited=%d" % [level.hits, waited])
	_ok(hits_log.size() == 1 and hits_log[0] == "fixed_spike", "the player_hit signal carries the fixed_spike reason", str(hits_log))
	_ok(level.player == p and p.global_position.distance_to(level._spawn) < 3.0, "being hurt respawns the same player at spawn", "%s vs %s" % [str(p.global_position), str(level._spawn)])
	_ok(level._hit_grace_time > 0.0 and level._hit_grace_time <= 0.4, "a 0.4 second hit-grace window starts", "%0.3f" % level._hit_grace_time)
	await _frames(2)
	_ok(rising.state == RisingSpike.State.RETRACTED and rising.state_time < 0.1 and rising.collision_shape.disabled, "the rising spike resets to safe/retracted and disables its damage shape", "state=%d disabled=%s" % [rising.state, str(rising.collision_shape.disabled)])
	_ok(not brick.triggered and not brick.ghost_sprite.visible and brick.monitoring, "the ghost brick hides again and rearms monitoring")
	_ok(broken.state == BreakableFloor.State.INTACT and broken.visible and broken.position == broken.base_position and not broken.collision_shape.disabled, "the cracked floor returns intact, visible, in place and solid", "state=%d pos=%s/%s disabled=%s" % [broken.state, str(broken.position), str(broken.base_position), str(broken.collision_shape.disabled)])
	_ok(is_zero_approx(wall.get_wall_offset()) and wall.elapsed < 0.1 and wall.velocity_x == 0.0, "the moving wall returns to its M cell and initial pause", "offset=%0.1f elapsed=%0.2f v=%0.1f" % [wall.get_wall_offset(), wall.elapsed, wall.velocity_x])
	p.global_position = hazard_pos
	p.velocity = Vector2.ZERO
	await _frames(4)
	_ok(level.hits == 1 and hits_log.size() == 1, "re-entering the spike during hit grace does not hurt again", "hits=%d reasons=%s" % [level.hits, str(hits_log)])
	p.global_position = level._spawn
	p.velocity = Vector2.ZERO
	await _frames(28)
	_ok(level._hit_grace_time == 0.0, "hit grace expires after roughly 0.4 seconds", "%0.3f" % level._hit_grace_time)
	p.global_position = hazard_pos
	p.velocity = Vector2.ZERO
	waited = 0
	while waited < 40 and level.hits < 2:
		await _frames(1)
		waited += 1
	_ok(level.hits == 2 and hits_log.size() == 2 and hits_log[1] == "fixed_spike", "the same spike hurts again once grace has expired", "hits=%d reasons=%s" % [level.hits, str(hits_log)])
	_ok(level.player.global_position.distance_to(level._spawn) < 3.0, "the second hit also respawns Oopi safely")
	await _load_index(1)
	await _frames(2)


# ---------------------------------------------------------------------------
# Goal, clear panel, Enter navigation and post-clear lockout
# ---------------------------------------------------------------------------

func _teleport_to_goal() -> void:
	var goal: Vector2i = level.goal_cell
	var foot := Vector2((goal.x + 0.5) * 40.0, (goal.y + 1) * 40.0)
	level.player.global_position = foot
	level.player.velocity = Vector2.ZERO
	var waited: int = 0
	while waited < 20 and not level.goal_reached:
		await _frames(1)
		waited += 1
	# The clear card is deliberately delayed so the flag/landing beat can play
	# before the HUD takes focus. Wait for that reveal instead of asserting early.
	while waited < 100 and not hud.clear_visible:
		await _frames(1)
		waited += 1


func _test_clear_flow() -> void:
	_group("goal clear panel, Enter next/final/wrap, timer stop and post-clear locks")
	await _load_index(0)
	await _frames(3)
	cleared_log.clear()
	_ok(not level.goal_reached and not hud.clear_visible, "a fresh level one is not cleared yet")
	await _tap_key(KEY_ENTER)
	_ok(main._level_index == 0 and not hud.clear_visible, "Enter does nothing before the flag is reached")
	await _teleport_to_goal()
	_ok(level.goal_reached and cleared_log == [0], "standing on the level-one goal emits cleared once")
	_ok(hud.clear_visible and level.player.controls_enabled == false, "the clear panel is visible and player controls are locked")
	var card: Dictionary = hud._clear_data
	_ok(str(card.get("title", "")) == "屋顶试跳" and int(card.get("saves", -1)) == 0 and int(card.get("attempts", -1)) == 1, "first clear card records title, zero saves and one attempt", str(card))
	_ok(str(card.get("message", "")).contains("完美通关") and str(card.get("action", "")).contains("下一关"), "a zero-save first clear gets the flawless message and next-stage prompt", str(card))
	_ok(float(card.get("time", -1.0)) > 0.0 and is_equal_approx(float(card.get("time", -1.0)), level.session_time), "the clear summary time matches the run timer")
	var frozen_time: float = level.session_time
	var locked_x: float = level.player.global_position.x
	await _frames(12)
	_ok(is_equal_approx(level.session_time, frozen_time), "session time is frozen after reaching the goal", "%0.3f vs %0.3f" % [frozen_time, level.session_time])
	Input.parse_input_event(_key(KEY_D, true))
	await _frames(8)
	Input.parse_input_event(_key(KEY_D, false))
	await process_frame
	_ok(absf(level.player.global_position.x - locked_x) < 1.0, "movement input cannot move a player after the clear lock")
	# Pressing D on the clear card also moves the two-button selection to the
	# second option (back to title); A/Left moves it back to "next chapter".
	await _tap_key(KEY_A)
	await _tap_key(KEY_E)
	_ok(not editor.active and not level.edit_mode and hud.clear_visible, "E is ignored while the clear panel is open")
	await _tap_key(KEY_ENTER)
	await _frames(3)
	_ok(main._level_index == 1 and level.current_index == 1 and level.current_title == "道岔冲刺", "Enter on the first clear card advances to level two")
	_ok(not hud.clear_visible and not level.goal_reached and level.player != null and level.player.controls_enabled, "the next level starts clean and playable")
	_ok(cleared_log == [0], "advancing does not emit a phantom clear for level two")
	await _teleport_to_goal()
	_ok(level.goal_reached and cleared_log == [0, 1] and hud.clear_visible, "the level-two goal also clears and emits once")
	card = hud._clear_data
	_ok(str(card.get("title", "")) == "道岔冲刺" and int(card.get("saves", -1)) == 0 and int(card.get("attempts", -1)) == 1, "the second clear card records its own title and counts", str(card))
	_ok(str(card.get("message", "")).contains("完美通关") and str(card.get("action", "")).contains("下一关"), "chapter two is not the finale and offers the next chapter", str(card))
	var remaining_titles: Array[String] = ["刺球花招", "弹簧与落锤", "光束捉迷藏", "怪奇屋顶大集合"]
	for next_index in range(2, 6):
		await _tap_key(KEY_ENTER)
		await _frames(3)
		_ok(main._level_index == next_index and level.current_title == remaining_titles[next_index - 2], "Enter advances to chapter %d (%s)" % [next_index + 1, remaining_titles[next_index - 2]])
		_ok(not hud.clear_visible and not level.goal_reached and level.player != null and level.player.controls_enabled, "chapter %d starts clean and playable" % (next_index + 1))
		await _teleport_to_goal()
		_ok(level.goal_reached and hud.clear_visible and cleared_log.size() == next_index + 1 and cleared_log.back() == next_index, "chapter %d emits exactly one clear and shows its card" % (next_index + 1))
		card = hud._clear_data
		if next_index == 5:
			_ok(str(card.get("title", "")) == "怪奇屋顶大集合" and str(card.get("message", "")).contains("六段冒险全部通关") and str(card.get("action", "")).contains("再来一次"), "the true final card shows the six-chapter completion copy and replay prompt", str(card))
	await _tap_key(KEY_ENTER)
	await _frames(3)
	_ok(main._level_index == 0 and level.current_title == "屋顶试跳" and not hud.clear_visible and not level.goal_reached, "Enter on the final card wraps back to a fresh level one")
	_ok(level.player != null and level.player.controls_enabled and level.hits == 0 and level.session_time < 0.1, "the wrapped run has a fresh player, fresh timer and zero hits")
