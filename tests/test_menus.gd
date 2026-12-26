extends SceneTree
## Real-input menu checks: title keyboard/mouse, level select, pause/resume,
## clear buttons and the title's Quit button. No test teleports are used here.
##   Godot --headless --path . -s res://tests/test_menus.gd

const LEVEL_TITLES: Array[String] = ["屋顶试跳", "道岔冲刺", "刺球花招", "弹簧与落锤", "光束捉迷藏", "怪奇屋顶大集合"]

var passed: int = 0
var failed: Array[String] = []
var group: String = ""
var game: Node


func _initialize() -> void:
	call_deferred("_run")


func _ok(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		passed += 1
		print("  PASS  %s" % label)
	else:
		var message: String = "%s — %s" % [group, label]
		if detail != "":
			message += " [%s]" % detail
		failed.append(message)
		print("  FAIL  %s" % label)
		if detail != "":
			print("        %s" % detail)


func _group(title: String) -> void:
	group = title
	print("\n== %s ==" % title)


func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = 0
	event.keycode = code
	event.physical_keycode = code
	return event


func _tap(code: Key) -> void:
	var down: InputEventKey = _key(code)
	down.pressed = true
	Input.parse_input_event(down)
	await process_frame
	var up: InputEventKey = _key(code)
	Input.parse_input_event(up)
	await process_frame
	await physics_frame


func _mouse_move(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.device = 0
	motion.position = pos
	motion.global_position = pos
	motion.relative = Vector2.ZERO
	# Headless has no hardware pointer, but the root Window is a real Viewport:
	# push_input runs the same GUI/_input/_unhandled_input route as OS mouse input.
	root.push_input(motion, true)
	await process_frame


func _click(pos: Vector2) -> void:
	await _mouse_move(pos)
	var down := InputEventMouseButton.new()
	down.device = 0
	down.position = pos
	down.global_position = pos
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	root.push_input(down, true)
	await process_frame
	var up := InputEventMouseButton.new()
	up.device = 0
	up.position = pos
	up.global_position = pos
	up.button_index = MOUSE_BUTTON_LEFT
	up.button_mask = 0
	up.pressed = false
	root.push_input(up, true)
	await process_frame
	await physics_frame


func _run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	await physics_frame
	await _test_title_keyboard()
	await _test_pause_and_resume_keyboard()
	await _test_title_mouse_and_level_select()
	await _test_clear_mouse_buttons()
	print("\n==============================================")
	print("MENU RESULT: %d passed, %d failed" % [passed, failed.size()])
	for item in failed:
		print("  FAILED: %s" % item)
	print("==============================================")
	if not failed.is_empty():
		game.queue_free()
		quit(1)
		return
	# Quitting is the last check: a real click must close the process without
	# ever reaching this timer's fallback failure branch.
	await _test_quit_button()
	await create_timer(0.8).timeout
	_ok(false, "the Quit button really closes the game")
	print("MENU RESULT: %d passed, %d failed" % [passed, failed.size()])
	quit(1)


func _test_title_keyboard() -> void:
	_group("title menu responds to real keyboard input")
	var title: JumpTitleScreen = game._title_screen
	_ok(title.visible and game._hud.visible == false and game._level.process_mode == Node.PROCESS_MODE_DISABLED,
		"the title is shown first and no world simulation runs behind it")
	_ok(title._menu_selected == 0 and title._levels.size() == 6, "the title selects Start and lists six chapters",
		"selected=%d levels=%d" % [title._menu_selected, title._levels.size()])
	_ok(not title._has_run, "a fresh launch starts with Continue disabled")
	var remembered_titles: Array[String] = []
	for info in title._levels:
		remembered_titles.append(str(info.get("title", "")))
	_ok(remembered_titles == LEVEL_TITLES, "the six level cards carry the six correct names", str(remembered_titles))
	await _tap(KEY_DOWN)
	_ok(title._menu_selected == 2, "Down skips the disabled Continue entry and highlights Level Select",
		"selected=%d" % title._menu_selected)
	await _tap(KEY_ENTER)
	_ok(title.visible and title.is_selecting() and title._select_selected == 0,
		"Enter opens the six-card level select with the first card highlighted")
	_ok(game._level.process_mode == Node.PROCESS_MODE_DISABLED and not game._hud.visible,
		"opening level select still keeps the world frozen and HUD hidden")
	await _tap(KEY_RIGHT)
	await _tap(KEY_DOWN)
	_ok(title._select_selected == 2, "Right/Down move the amber card selection", "selected=%d" % title._select_selected)
	await _tap(KEY_UP)
	_ok(title._select_selected == 1, "Up moves the selected card back to chapter 2")
	await _tap(KEY_ENTER)
	await _frames(2)
	_ok(not title.visible and game._hud.visible and game._level.process_mode == Node.PROCESS_MODE_INHERIT,
		"Enter on card 2 starts chapter 2 and stops showing the title")
	_ok(game._level_index == 1 and game._level.current_title == "道岔冲刺" and game._level.player != null,
		"keyboard level select loaded the requested level")
	_ok(game._has_run and not game._resumable, "starting a new level marks progress and clears old resume state")


func _test_pause_and_resume_keyboard() -> void:
	_group("Escape pause, arrow selection, resume and continue")
	var level: LevelController = game._level
	var player_before: OopiPlayer = level.player
	var pos_before: Vector2 = player_before.global_position
	await _tap(KEY_ESCAPE)
	_ok(game._is_paused and game._hud.pause_visible and game._hud.pause_choice == 0,
		"Escape opens the pause menu with Continue selected")
	_ok(level.process_mode == Node.PROCESS_MODE_DISABLED and not player_before.controls_enabled,
		"pause freezes the level and disables player controls")
	var time_before: float = level.session_time
	await _frames(6)
	_ok(is_equal_approx(level.session_time, time_before) and player_before.global_position.distance_to(pos_before) < 0.01,
		"time and player position do not advance while paused",
		"dt=%.4f moved=%.4f" % [level.session_time - time_before, player_before.global_position.distance_to(pos_before)])
	await _tap(KEY_DOWN)
	_ok(game._hud.pause_choice == 1, "Down highlights Return to Title")
	await _tap(KEY_ENTER)
	_ok(game._title_screen.visible and not game._hud.visible and not game._is_paused,
		"Return to Title shows the main menu and closes the pause overlay")
	_ok(game._resumable and game._continue_index == 1 and level.process_mode == Node.PROCESS_MODE_DISABLED,
		"Return to Title keeps the live chapter frozen for Continue")
	_ok(game._title_screen._menu_selected == 1, "Continue is the highlighted menu entry when a run is suspended")
	await _tap(KEY_ENTER)
	await _frames(3)
	_ok(not game._title_screen.visible and game._hud.visible and level.process_mode == Node.PROCESS_MODE_INHERIT,
		"Enter on Continue closes the title and resumes the live level")
	_ok(game._level_index == 1 and level.player == player_before and level.player.controls_enabled and not game._is_paused,
		"Continue keeps the same player object and level index instead of restarting")
	_ok(level.session_time > time_before, "the game clock runs again after continuing",
		"%.4f -> %.4f" % [time_before, level.session_time])
	await _tap(KEY_P)
	_ok(game._is_paused and game._hud.pause_visible, "P also opens the same pause menu")
	await _tap(KEY_UP)
	_ok(game._hud.pause_choice == 2, "Up wraps to Quit Game")
	await _tap(KEY_ESCAPE)
	_ok(not game._is_paused and not game._hud.pause_visible and level.process_mode == Node.PROCESS_MODE_INHERIT,
		"Escape while paused closes the menu and resumes instead of leaving")


func _test_title_mouse_and_level_select() -> void:
	_group("mouse hover and click work on title and level cards")
	var title: JumpTitleScreen = game._title_screen
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_ok(title.visible and game._resumable, "Return to Title puts the title back in front")
	await _mouse_move(title.get_main_button_rect(2).get_center())
	_ok(title._menu_selected == 2, "hovering Level Select moves the highlighted main entry",
		"selected=%d" % title._menu_selected)
	await _click(title.get_main_button_rect(2).get_center())
	_ok(title.visible and title.is_selecting() and title._select_selected == 0,
		"clicking Level Select opens the six-card page")
	await _mouse_move(title.get_select_card_rect(4).get_center())
	_ok(title._select_selected == 4, "hovering the fifth card highlights it", "selected=%d" % title._select_selected)
	await _click(title.get_select_card_rect(4).get_center())
	await _frames(2)
	_ok(not title.visible and game._level_index == 4 and game._level.current_title == "光束捉迷藏",
		"clicking the fifth level card starts chapter 5 (光束捉迷藏)")
	_ok(game._hud.visible and game._level.player != null and game._level.process_mode == Node.PROCESS_MODE_INHERIT,
		"mouse-selected chapter enters normal play")
	await _tap(KEY_ESCAPE)
	_ok(game._is_paused and game._hud.pause_visible, "Escape opens pause before testing its mouse controls")
	var pause_pos: Vector2 = game._hud.get_pause_button_rect(1).get_center()
	await _mouse_move(pause_pos)
	_ok(game._hud.pause_choice == 1, "hovering pause option 2 highlights Return to Title", "choice=%d" % game._hud.pause_choice)
	await _click(pause_pos)
	_ok(title.visible and not game._hud.visible and game._resumable and game._continue_index == 4,
		"clicking pause option 2 returns to the title while remembering chapter 5")
	await _mouse_move(title.get_main_button_rect(0).get_center())
	_ok(title._menu_selected == 0, "hovering Start on the title makes it the highlighted entry")
	await _click(title.get_main_button_rect(0).get_center())
	await _frames(2)
	_ok(not title.visible and game._level_index == 0 and game._hud.visible,
		"clicking Start begins a fresh run from chapter 1")


func _test_clear_mouse_buttons() -> void:
	_group("clear card offers Next Stage and Return to Title by keyboard and mouse")
	var level: LevelController = game._level
	var hud: GameHud = game._hud
	# Simulate a genuine no-save clear on the live level, then use real input.
	level.session_time = 12.34
	game._on_level_cleared()
	var reveal_wait: int = 0
	while reveal_wait < 80 and not hud.clear_visible:
		await _frames(1)
		reveal_wait += 1
	_ok(hud.clear_visible and hud.clear_choice == 0 and game._resumable == false,
		"the clear card appears with Next Stage preselected and resume cleared")
	_ok(hud.get_clear_button_rect(0).size.x > 100.0 and hud.get_clear_button_rect(1).size.x > 100.0,
		"both the Next Stage and Return to Title buttons have clickable areas")
	await _mouse_move(hud.get_clear_button_rect(1).get_center())
	_ok(hud.clear_choice == 1, "hovering the second clear button highlights Return to Title")
	await _click(hud.get_clear_button_rect(1).get_center())
	_ok(game._title_screen.visible and not hud.clear_visible and not game._resumable,
		"clicking Return to Title on the clear card returns to the title")
	await _click(game._title_screen.get_main_button_rect(0).get_center())
	await _frames(2)
	_ok(game._level_index == 0 and game._hud.visible and not game._title_screen.visible,
		"Start still launches chapter 1 after the clear round-trip")
	game._level.session_time = 8.5
	game._on_level_cleared()
	reveal_wait = 0
	while reveal_wait < 80 and not hud.clear_visible:
		await _frames(1)
		reveal_wait += 1
	await _tap(KEY_RIGHT)
	_ok(game._hud.clear_choice == 1, "Right toggles the clear selection to Return to Title")
	await _tap(KEY_LEFT)
	_ok(game._hud.clear_choice == 0, "Left moves the clear selection back to Next Stage")
	await _tap(KEY_ENTER)
	await _frames(2)
	_ok(game._level_index == 1 and game._level.current_title == "道岔冲刺" and not game._hud.clear_visible,
		"Enter on Next Stage advances to chapter 2")


func _test_quit_button() -> void:
	_group("the Quit Game button really closes the process")
	var title: JumpTitleScreen = game._title_screen
	# The clear test above returned to normal play on chapter 2. Return to Title
	# via a real Escape/Down/Enter sequence so the title main menu is visible.
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_DOWN)
	_ok(game._hud.pause_choice == 2, "two Downs from Continue highlight Quit Game")
	await _tap(KEY_ESCAPE)
	# Use Return to Title instead so Quit Game on the title can be clicked.
	await _tap(KEY_ESCAPE)
	await _tap(KEY_DOWN)
	await _tap(KEY_ENTER)
	_ok(title.visible and not game._hud.visible, "pause menu returns to title for the final Quit click")
	await _mouse_move(title.get_main_button_rect(5).get_center())
	_ok(title._menu_selected == 5, "hovering the sixth main entry highlights Quit Game")
	await _click(title.get_main_button_rect(5).get_center())
	_ok(game._closing and game._music_player.stream == null,
		"clicking Quit Game starts the graceful shutdown and releases music")
	var all_stopped: bool = true
	for sfx in game._sfx_players.values():
		if sfx != null and sfx.stream != null:
			all_stopped = false
	_ok(all_stopped, "all SFX streams are released by the Quit button")
	print("  WAIT  the 0.25 s audio-release timer should now terminate the whole process...")
