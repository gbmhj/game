extends SceneTree
## Checks for the authoring/settings/audio presentation pass.
##   Godot --headless --path . -s res://tests/test_polish.gd
## Uses a throwaway settings file and removes every user:// file it creates.

var passed: int = 0
var failed: Array[String] = []
var current_group: String = ""
var game: Node = null
var level: LevelController = null
var editor: LevelEditor = null
var hud: GameHud = null
var _temp_settings: String = ""
var _created_custom: String = ""
var _exported_share: String = ""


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


func _key(code: int, pressed: bool = true, ctrl: bool = false, shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = 0
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	return event


func _tap_key(code: int, ctrl: bool = false, shift: bool = false) -> void:
	Input.parse_input_event(_key(code, true, ctrl, shift))
	await process_frame
	Input.parse_input_event(_key(code, false, ctrl, shift))
	await process_frame
	await physics_frame


func _mouse_click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	root.push_input(motion, true)
	await process_frame
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await physics_frame


func _drag_in_editor(start_cell: Vector2i, end_cell: Vector2i, with_shift: bool = false) -> void:
	var start_pos := Vector2(start_cell.x * 40.0 + 20.0, start_cell.y * 40.0 + 20.0)
	var end_pos := Vector2(end_cell.x * 40.0 + 20.0, end_cell.y * 40.0 + 20.0)
	var down := InputEventMouseButton.new()
	down.position = start_pos
	down.global_position = start_pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	down.shift_pressed = with_shift
	editor._unhandled_input(down)
	var motion := InputEventMouseMotion.new()
	motion.position = end_pos
	motion.global_position = end_pos
	motion.shift_pressed = with_shift
	editor._unhandled_input(motion)
	var up := InputEventMouseButton.new()
	up.position = end_pos
	up.global_position = end_pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.button_mask = 0
	up.pressed = false
	up.shift_pressed = with_shift
	editor._unhandled_input(up)


func _remove_user_file(path: String) -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _boot() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	await physics_frame
	level = game._level
	editor = game._editor
	hud = game._hud
	_temp_settings = "user://jump_test_settings_%d.cfg" % OS.get_process_id()
	_remove_user_file(_temp_settings)
	# Redirect every later save to the throwaway file so the player's real
	# configuration is never touched.
	game._settings.storage_path = _temp_settings
	game._settings.music_volume = JumpSettingsStore.DEFAULT_MUSIC_VOLUME
	game._settings.sfx_volume = JumpSettingsStore.DEFAULT_SFX_VOLUME
	game._settings.muted = false
	game._settings.display_mode = "windowed"


func _run() -> void:
	await _boot()
	await _test_settings()
	await _test_audio_and_reveal()
	await _test_library()
	await _test_editor_authoring()
	print("\n==============================================")
	print("POLISH RESULT: %d passed, %d failed" % [passed, failed.size()])
	for item in failed:
		print("  FAILED: %s" % item)
	print("==============================================")
	await _dispose()
	quit(0 if failed.is_empty() else 1)


func _dispose() -> void:
	if game != null and is_instance_valid(game):
		game.queue_free()
		await process_frame
		await physics_frame
		await create_timer(0.25).timeout
	game = null
	_remove_user_file(_temp_settings)
	_remove_user_file(_created_custom)
	_remove_user_file(_exported_share)


# ---------------------------------------------------------------------------
# Persistent settings and the title's settings page
# ---------------------------------------------------------------------------

func _test_settings() -> void:
	_group("settings persist and the title page edits them with keyboard and mouse")
	var store: JumpSettingsStore = JumpSettingsStore.new(_temp_settings)
	_ok(is_equal_approx(store.music_volume, 0.55) and is_equal_approx(store.sfx_volume, 0.80)
		and not store.muted and store.display_mode == "windowed",
		"a missing settings file starts with documented safe defaults")
	_ok(store.set_value("music_volume", 0.37) and store.set_value("sfx_volume", 0.64)
		and store.set_value("muted", true) and store.set_value("display_mode", "fullscreen"),
		"all four settings accept valid values")
	_ok(store.save_settings(), "settings can be written to the throwaway config")
	var loaded: JumpSettingsStore = JumpSettingsStore.new(_temp_settings)
	_ok(is_equal_approx(loaded.music_volume, 0.37) and is_equal_approx(loaded.sfx_volume, 0.64)
		and loaded.muted and loaded.display_mode == "fullscreen",
		"a second store reloads the saved values")
	_ok(not loaded.set_value("display_mode", "cinema") and not loaded.set_value("unknown", 1),
		"unknown option values are rejected")
	_ok(loaded.set_value("music_volume", 3.0) and is_equal_approx(loaded.music_volume, 1.0),
		"out-of-range volume is clamped")

	var title: JumpTitleScreen = game._title_screen
	_ok(title.visible and title.get_page_mode() == "main" and title._menu_selected == 0,
		"fresh boot is on the title's main page")
	# Start -> Level Select -> Custom -> Settings. Continue is disabled and is skipped.
	await _tap_key(KEY_DOWN)
	await _tap_key(KEY_DOWN)
	await _tap_key(KEY_DOWN)
	_ok(title._menu_selected == 4, "three Downs skip Continue and highlight 设置", "selected=%d" % title._menu_selected)
	await _tap_key(KEY_ENTER)
	_ok(title._page_mode == "settings", "Enter opens the settings page")
	if title._page_mode != "settings":
		title.show_settings_page()
	# Deterministic starting point for the actual input checks.
	game._settings.set_value("music_volume", 0.55)
	game._settings.set_value("sfx_volume", 0.80)
	game._settings.set_value("muted", false)
	game._settings.set_value("display_mode", "windowed")
	title._settings_selected = 0
	await _tap_key(KEY_RIGHT)
	_ok(is_equal_approx(game._settings.music_volume, 0.60), "Right raises music volume by 0.05",
		str(game._settings.music_volume))
	var expected_music_db: float = game.MUSIC_BASE_DB + float(game.MUSIC_TRACKS["title"]["volume_db"]) + linear_to_db(0.60)
	_ok(is_equal_approx(game._music_player.volume_db, expected_music_db),
		"music player gain follows the volume setting", "%0.3f vs %0.3f" % [game._music_player.volume_db, expected_music_db])
	_ok(is_equal_approx(JumpSettingsStore.new(_temp_settings).music_volume, 0.60),
		"the keyboard change is saved immediately")
	await _tap_key(KEY_DOWN)
	_ok(title._settings_selected == 1, "Down selects 音效音量")
	await _tap_key(KEY_RIGHT)
	_ok(is_equal_approx(game._settings.sfx_volume, 0.85), "Right raises sound-effect volume")
	var jump_db: float = float(game.SFX["jump"]["volume_db"]) + linear_to_db(0.85)
	_ok(is_equal_approx(game._sfx_players["jump"].volume_db, jump_db),
		"every sound player receives the adjusted gain")
	title._settings_selected = 2
	await _tap_key(KEY_M)
	_ok(game._settings.muted and is_equal_approx(game._music_player.volume_db, game.SILENCE_DB)
		and is_equal_approx(game._sfx_players["jump"].volume_db, game.SILENCE_DB),
		"M / 静音 silences both music and all effects")
	await _tap_key(KEY_M)
	_ok(not game._settings.muted and game._music_player.volume_db > game.SILENCE_DB,
		"pressing M again restores audible gain")
	title._settings_selected = 3
	var before_mode: String = game._settings.display_mode
	await _tap_key(KEY_RIGHT)
	_ok(game._settings.display_mode == "fullscreen" and JumpSettingsStore.new(_temp_settings).display_mode == "fullscreen",
		"Right cycles the display mode and saves it", "%s -> %s" % [before_mode, game._settings.display_mode])
	await _tap_key(KEY_RIGHT)
	await _tap_key(KEY_RIGHT)
	_ok(game._settings.display_mode == "windowed", "repeated Right wraps windowed/fullscreen/borderless")

	# Real mouse event through the root viewport, hitting the middle of the
	# music slider. Its track runs from x=628 to x=920; the middle is 50%.
	title._settings_selected = 0
	var click_pos := Vector2(title.SETTINGS_SLIDER_X + title.SETTINGS_SLIDER_WIDTH * 0.5,
		title.get_settings_row_rect(0).get_center().y)
	await _mouse_click(click_pos)
	_ok(is_equal_approx(game._settings.music_volume, 0.50), "clicking the middle of the music slider sets it to 0.50",
		str(game._settings.music_volume))
	_ok(is_equal_approx(JumpSettingsStore.new(_temp_settings).music_volume, 0.50),
		"the mouse change is also saved")

	game._settings.set_value("music_volume", 0.55)
	game._settings.set_value("sfx_volume", 0.80)
	game._settings.set_value("muted", false)
	game._settings.set_value("display_mode", "windowed")
	game._settings.save_settings()
	game._apply_audio_settings()
	await _tap_key(KEY_ESCAPE)
	_ok(title.get_page_mode() == "main", "Escape returns from settings to the title menu")
	await _frames(2)


# ---------------------------------------------------------------------------
# Audio banks and the delayed clear reveal
# ---------------------------------------------------------------------------

func _test_audio_and_reveal() -> void:
	_group("four looping tracks, distinct effects, and the clear-reveal beat")
	var tracks: Dictionary = game.MUSIC_TRACKS
	_ok(tracks.size() == 4 and tracks.has("title") and tracks.has("theme1")
		and tracks.has("theme2") and tracks.has("results"),
		"music has title, two stage themes and a results cue")
	var track_paths: Array[String] = []
	for key in tracks.keys():
		var path: String = str(tracks[key]["path"])
		var stream: AudioStream = load(path) as AudioStream
		track_paths.append(path)
		_ok(stream != null and stream.get_length() > 1.0 and not track_paths.slice(0, track_paths.size() - 1).has(path),
			"track %s loads as distinct non-empty audio" % str(key))
	_ok(game._music_key == "title" and game._music_player.playing
		and game._music_player.stream.resource_path == str(tracks["title"]["path"]),
		"the title screen starts the dedicated title track")

	_ok(game.SFX.size() == 14 and game._sfx_players.size() == 14, "fourteen sound effects are declared and loaded")
	var sfx_paths: Array[String] = []
	var sfx_all_loaded: bool = true
	for key in game.SFX.keys():
		var player: AudioStreamPlayer = game._sfx_players.get(key) as AudioStreamPlayer
		if player == null or player.stream == null:
			sfx_all_loaded = false
			continue
		var path: String = player.stream.resource_path
		if path != str(game.SFX[key]["path"]) or sfx_paths.has(path):
			sfx_all_loaded = false
		sfx_paths.append(path)
	_ok(sfx_all_loaded and sfx_paths.size() == 14, "every effect has its own loaded stream")

	var expected_map: Dictionary = {
		"fixed_spike": "spike_hit",
		"rising_spike": "spike_hit",
		"fall": "fall",
		"moving_wall": "wall_clamp",
		"spike_ball": "spike_ball",
		"grow_spike": "spike_pop",
		"drop_press": "drop_smash",
		"pulse_beam": "beam_zap",
		"enemy_crawler": "enemy_bump",
		"enemy_hopper": "enemy_bump",
		"enemy_flyer": "enemy_bump",
		"something_else": "hurt",
	}
	var map_ok: bool = true
	var map_detail: String = ""
	for reason in expected_map.keys():
		if game._hit_sfx_for(str(reason)) != str(expected_map[reason]):
			map_ok = false
			map_detail += "%s->%s " % [str(reason), game._hit_sfx_for(str(reason))]
	_ok(map_ok, "each hazard reason maps to its intended effect", map_detail)

	for key in game._sfx_players.keys():
		(game._sfx_players[key] as AudioStreamPlayer).stop()
	game._on_enemy_stomped("crawler")
	_ok(game._sfx_players["stomp"].playing, "a stomp event plays the stomp sound")
	(game._sfx_players["stomp"] as AudioStreamPlayer).stop()
	game._play_sfx("wall_clamp")
	_ok(game._sfx_players["wall_clamp"].playing, "the sound bank can play its new trap cues")
	(game._sfx_players["wall_clamp"] as AudioStreamPlayer).stop()

	_ok(game._load_level_index(0), "level one loads for the theme and clear checks")
	await _frames(2)
	_ok(game._music_key == "theme1" and game._music_player.stream.resource_path == str(tracks["theme1"]["path"]),
		"stage one switches to the rooftop theme")
	_ok(game._load_level_index(1), "level two loads for a theme-switch check")
	await _frames(2)
	_ok(game._music_key == "theme2" and game._music_player.stream.resource_path == str(tracks["theme2"]["path"]),
		"stage two switches to the switchyard theme")
	_ok(game._load_level_index(0), "level one is reloaded for the clear test")
	await _frames(3)

	_ok(not hud.clear_visible and not game._clear_pending, "a fresh level has no clear card or pending result")
	var goal: Vector2i = level.goal_cell
	var goal_foot := Vector2((goal.x + 0.5) * 40.0, (goal.y + 1) * 40.0)
	level.player.global_position = goal_foot
	level.player.velocity = Vector2.ZERO
	await _frames(1)
	_ok(level.goal_reached and game._clear_pending, "touching the flag queues the result card")
	_ok(not hud.clear_visible, "the card does not cut in on the same frame as the flag")
	var frozen_time: float = level.session_time
	await _frames(12)
	_ok(game._clear_pending and not hud.clear_visible,
		"the result stays hidden during the flag-celebration beat")
	_ok(is_equal_approx(level.session_time, frozen_time), "the run timer is already frozen while the card waits")
	_ok(game._music_key == "theme1", "stage music still plays before the result is revealed")
	_ok(level._goal_celebrate_time > 0.05 and level._goal_sprite.scale.x > 1.0,
		"the flag animates faster and hops while the card is pending")

	var waited: int = 0
	while not hud.clear_visible and waited < 90:
		await _frames(1)
		waited += 1
	_ok(hud.clear_visible and waited >= 12, "the card appears after the staged delay, not immediately",
		"measured %d physics frames after early check" % waited)
	_ok(not game._clear_pending and game._pending_clear.is_empty(),
		"the pending summary is consumed exactly when the card is revealed")
	_ok(str(hud._clear_data.get("title", "")) == "屋顶试跳"
		and str(hud._clear_data.get("message", "")).contains("完美通关"),
		"the delayed card carries the correct level and message", str(hud._clear_data))
	_ok(waited < 80, "the reveal happens promptly once its delay elapses")
	_ok(game._music_key == "results" and game._music_player.stream.resource_path == str(tracks["results"]["path"]),
		"the results track takes over as the card is revealed")
	var reveal_before: float = hud._clear_elapsed
	await _frames(6)
	_ok(hud.clear_visible and hud._clear_elapsed > reveal_before,
		"HUD keeps animating the reveal after it becomes interactive")


# ---------------------------------------------------------------------------
# Pure share-code / validator rules
# ---------------------------------------------------------------------------

func _test_library() -> void:
	_group("level text validation and share codes are lossless")
	var lines: Array[String] = level._grid_lines()
	var normalized: Dictionary = JumpLevelLibrary.normalize_grid_text("\n".join(lines) + "\n\n")
	_ok(bool(normalized.get("ok", false)) and normalized["lines"] == lines,
		"a valid 32x18 grid passes validation with trailing blank lines ignored")
	var bad_chars: Array[String] = lines.duplicate()
	bad_chars[0] = "&" + bad_chars[0].substr(1)
	var bad_result: Dictionary = JumpLevelLibrary.normalize_grid_text("\n".join(bad_chars))
	_ok(not bool(bad_result.get("ok", true)) and str(bad_result.get("error", "")).contains("不支持"),
		"unknown symbols are rejected with a readable error")
	var short_lines: Array = lines.duplicate()
	short_lines.pop_back()
	_ok(not bool(JumpLevelLibrary.normalize_grid_text("\n".join(short_lines)).get("ok", true)),
		"a wrong number of rows is rejected")
	var no_goal: Array[String] = lines.duplicate()
	no_goal[12] = no_goal[12].replace("G", ".")
	_ok(not bool(JumpLevelLibrary.normalize_grid_text("\n".join(no_goal)).get("ok", true)),
		"a grid without G is rejected")
	var text: String = JumpLevelLibrary.encode_share(lines)
	_ok(text.begins_with(JumpLevelLibrary.SHARE_PREFIX), "a share code has its JUMP1 prefix")
	var decoded: Dictionary = JumpLevelLibrary.import_text(text)
	_ok(bool(decoded.get("ok", false)) and decoded["lines"] == lines,
		"encoding and decoding a share code round-trips every cell")
	var plain: Dictionary = JumpLevelLibrary.import_text("\n".join(lines))
	_ok(bool(plain.get("ok", false)) and plain["lines"] == lines, "plain text can also be imported")
	_ok(not bool(JumpLevelLibrary.import_text("not a level").get("ok", true)),
		"garbage text is rejected instead of partially loading")


# ---------------------------------------------------------------------------
# Editor authoring tools (operate only in memory; res:// levels are untouched)
# ---------------------------------------------------------------------------

func _test_editor_authoring() -> void:
	_group("editor rectangle drag, selection, clipboard, undo and share files")
	_ok(game._load_level_index(0), "a clean level one is loaded for editor checks")
	await _frames(2)
	var before: String = level._encode_grid()
	editor.set_editing(true)
	await _frames(2)
	_ok(editor.active and level.edit_mode, "E-style editing opens the live grid editor")
	editor.page = 0
	editor._select_slot(1)
	_ok(editor.get_selected_code() == "#", "slot 2 on page one selects the ground brush")
	_drag_in_editor(Vector2i(1, 0), Vector2i(3, 1))
	_ok(level.get_grid_line(0).substr(1, 3) == "###" and level.get_grid_line(1).substr(1, 3) == "###"
		and level.get_grid_line(0).substr(4, 3) == "...",
		"a left-button drag fills the whole 3x2 rectangle with #",
		"%s / %s" % [level.get_grid_line(0), level.get_grid_line(1)])
	await _tap_key(KEY_Z, true)
	_ok(level.get_grid_line(0).substr(1, 3) == "...", "Ctrl+Z undoes the rectangle as one edit")
	await _tap_key(KEY_Y, true)
	_ok(level.get_grid_line(0).substr(1, 3) == "###", "Ctrl+Y redoes the rectangle")

	_drag_in_editor(Vector2i(1, 0), Vector2i(3, 1), true)
	_ok(editor.has_selection() and editor.get_selection_rect() == Rect2i(1, 0, 3, 2),
		"Shift-drag selects the 3x2 source rectangle", str(editor.get_selection_rect()))
	await _tap_key(KEY_C, true)
	_ok(editor.get_clipboard_size() == Vector2i(3, 2),
		"Ctrl+C copies the selection into the editor clipboard", str(editor.get_clipboard_size()))
	editor._hover_cell = Vector2i(6, 3)
	_ok(editor.paste_clipboard(), "pasting the clipboard into a new location succeeds")
	_ok(level.get_grid_line(3).substr(6, 3) == "###" and level.get_grid_line(4).substr(6, 3) == "###",
		"the pasted pattern covers the target 3x2 area")
	await _tap_key(KEY_Z, true)
	_ok(level.get_grid_line(3).substr(6, 3) == "...", "one undo removes the whole pasted pattern")
	await _tap_key(KEY_Y, true)
	_ok(level.get_grid_line(3).substr(6, 3) == "###", "redo restores the pasted pattern")

	_drag_in_editor(Vector2i(1, 0), Vector2i(3, 1), true)
	_ok(editor.cut_selection(), "cut accepts the selected source rectangle")
	_ok(level.get_grid_line(0).substr(1, 3) == "..." and editor.get_clipboard_size() == Vector2i(3, 2),
		"cut clears the source yet keeps the copied 3x2 bitmap")
	await _tap_key(KEY_Z, true)
	_ok(level.get_grid_line(0).substr(1, 3) == "###", "undo restores the cut cells")

	_drag_in_editor(Vector2i(1, 0), Vector2i(3, 1), true)
	await _tap_key(KEY_DELETE)
	_ok(level.get_grid_line(0).substr(1, 3) == "..." and not editor.has_selection(),
		"Delete clears the selected cells and drops the selection")
	await _tap_key(KEY_Z, true)
	_ok(level.get_grid_line(0).substr(1, 3) == "###", "undo restores deleted cells")

	editor.select_all()
	_ok(editor.has_selection() and editor.get_selection_rect() == Rect2i(0, 0, 32, 18),
		"select-all covers the complete 32x18 grid")
	_ok(editor.clear_selection() and not editor.has_selection(), "clear-selection drops the highlight")
	editor.toggle_help()
	_ok(editor.help_visible and editor.get_help_lines().size() == 12,
		"F1 help content lists twelve short-cut lines")
	_ok(editor.cancel_interaction() and not editor.help_visible, "Escape-style cancel closes help first")
	editor.toggle_help()
	_ok(editor.cancel_interaction() and not editor.help_visible, "cancel closes help before touching selection")

	# Share-code import: add one # at the top-left then round-trip the whole grid.
	var import_lines: Array = level._grid_lines()
	import_lines[0] = "#" + str(import_lines[0]).substr(1)
	var share_code: String = JumpLevelLibrary.encode_share(import_lines)
	_ok(editor.import_from_text(share_code), "a JUMP1 share code imports through the editor")
	_ok(level._grid_lines() == import_lines, "imported grid matches the shared 32x18 map exactly")
	_ok(not editor.import_from_text("not a valid grid"), "malformed import text is rejected without changing the grid")
	_ok(level._grid_lines() == import_lines, "a rejected import leaves the grid untouched")
	_ok(editor.get_selected_code() == "#", "editor remains usable after import")
	_ok(not editor.import_from_text("not a valid grid") and level._grid_lines() == import_lines,
		"a second rejected import still preserves the grid")

	var export_result: Dictionary = editor.export_share_file()
	_exported_share = str(export_result.get("path", ""))
	_ok(bool(export_result.get("ok", false)) and FileAccess.file_exists(_exported_share)
		and _exported_share.begins_with("user://exports/"),
		"export writes a .jump.txt share file below user://exports", str(export_result))
	var exported_text: String = FileAccess.get_file_as_string(_exported_share)
	var export_round: Dictionary = JumpLevelLibrary.import_text(exported_text)
	_ok(bool(export_round.get("ok", false)) and export_round["lines"] == level._grid_lines(),
		"the exported file can be decoded back into the same grid")

	_ok(editor.save_as_custom(), "Ctrl+Shift+S-style Save As creates a custom copy")
	_created_custom = str(level.current_path)
	_ok(_created_custom.begins_with(JumpLevelLibrary.CUSTOM_DIR) and FileAccess.file_exists(_created_custom),
		"save-as writes below user://custom_levels and leaves the original untouched", _created_custom)
	_ok(level.current_title.begins_with(JumpLevelLibrary.CUSTOM_PREFIX),
		"the saved copy gets its own 自定义关卡 name", level.current_title)
	var listed: Array[Dictionary] = JumpLevelLibrary.list_custom_levels()
	var found_listed: bool = false
	for info in listed:
		if str(info.get("path", "")) == _created_custom:
			found_listed = true
	_ok(found_listed, "the custom library lists the newly saved level")
	var custom_index: int = -1
	for i in range(game._custom_levels.size()):
		if str(game._custom_levels[i].get("path", "")) == _created_custom:
			custom_index = i
	_ok(custom_index >= 0, "the running game also sees the new custom entry")
	# Close the editor (the saved copy is clean, so no write is needed), return
	# to the title and open the custom-entry page through its real activation.
	editor.set_editing(false)
	await _frames(2)
	_ok(not editor.active and level.current_path == _created_custom,
		"closing the editor rebuilds the playable saved copy, not the built-in level")
	game._return_to_title(false)
	await _frames(2)
	var title: JumpTitleScreen = game._title_screen
	title.show_custom_page()
	await _frames(1)
	var title_has_custom: bool = false
	for info in title._custom_levels:
		if str(info.get("path", "")) == _created_custom:
			title_has_custom = true
	_ok(title._page_mode == "custom" and title_has_custom,
		"the title's 自定义关卡 page lists the saved custom level")
	title._custom_selected = custom_index
	title._sync_custom_page()
	title._activate_custom()
	await _frames(3)
	_ok(not title.visible and game._level_index == 6 + custom_index
		and level.current_path == _created_custom and level.current_index == game._level_index,
		"selecting that custom card loads the independent custom level",
		"index=%d path=%s" % [game._level_index, level.current_path])
	_ok(level.current_title.begins_with(JumpLevelLibrary.CUSTOM_PREFIX)
		and title._custom_levels.size() == game._custom_levels.size(),
		"the loaded custom title and library count stay consistent")

	# The untouched in-memory level before editing was level one. Its source
	# path must still be the built-in path because Save As never overwrites it.
	_ok(before == FileAccess.get_file_as_string("res://levels/level_01.txt").strip_edges().replace("\r", ""),
		"the on-disk built-in level stayed identical during authoring checks")
