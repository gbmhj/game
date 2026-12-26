extends SceneTree
## End-to-end traversal test: drives all six live levels with real InputEventKey
## presses. No teleports, no position edits and no level shortcuts are used.
##   Godot --headless --path . -s res://tests/test_routes.gd

var main: Node
var level: LevelController
var ticks: int = 0
var phase: int = 0
var jump_release_tick: int = -1
var cooldown: int = 0
var max_jumps_seen: int = 0
var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _key(code: int, pressed: bool) -> InputEventKey:
	var event := InputEventKey.new()
	event.device = 0
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	return event


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var indices: Array[int] = [0, 1, 2, 3, 4, 5]
	if not args.is_empty():
		indices = [int(args[0])]
	for index in indices:
		await _run_one(index)
	print("ROUTE RESULT: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _run_one(index: int) -> void:
	ticks = 0
	phase = 0
	jump_release_tick = -1
	cooldown = 0
	max_jumps_seen = 0
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	level = main._level
	# Bypass the title only for the harness setup; every step after this is a
	# real key event.  (test_play.gd separately drives the title with Enter.)
	main._load_level_index(index)
	for _i in range(8):
		await physics_frame
	var p: OopiPlayer = level.player
	print("ROUTE START level=%d x=%.2f y=%.2f floor=%s" % [index, p.global_position.x, p.global_position.y, str(p.is_on_floor())])
	if index == 0:
		# This edited level starts with a vertical double-jump puzzle.
		Input.action_release("move_right")
	else:
		Input.parse_input_event(_key(KEY_D, true))
	var ticks_limit: int = 1800
	while ticks < ticks_limit and not level.goal_reached and level.hits == 0:
		await physics_frame
		ticks += 1
		p = level.player
		max_jumps_seen = maxi(max_jumps_seen, p.jumps_used)
		if index == 0:
			_l1_controller(p)
		elif index == 1:
			_l2_controller(p)
		elif index == 2:
			_l3_controller(p)
		elif index == 3:
			_l4_controller(p)
		elif index == 4:
			_l5_controller(p)
		elif index == 5:
			_l6_controller(p)
		else:
			_hop_controller(p)
		if OS.get_environment("ROUTE_TRACE") != "" or ticks % 6 == 0 or (ticks >= 50 and ticks <= 80) or level.goal_reached or level.hits > 0:
			print("R t=%d ph=%d x=%.1f y=%.1f vx=%.0f vy=%.0f floor=%s hits=%d wall=%.1f wv=%.1f" % [ticks, phase, p.global_position.x, p.global_position.y, p.velocity.x, p.velocity.y, str(p.is_on_floor()), level.hits, _wall_offset(), (level._walls[0].velocity_x if not level._walls.is_empty() else 0.0)])
	var ok: bool = (
		level.goal_reached
		and level.hits == 0
		and level.session_time < 60.0
		and (index >= 2 or max_jumps_seen >= 2)
	)
	if ok:
		passed += 1
	else:
		failed += 1
	print("ROUTE END level=%d success=%s hits=%d time=%.2f x=%.1f y=%.1f ticks=%d max_jumps=%d => %s" % [index, str(level.goal_reached), level.hits, level.session_time, level.player.global_position.x, level.player.global_position.y, ticks, max_jumps_seen, "PASS" if ok else "FAIL"])
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("jump")
	main.queue_free()
	await process_frame
	await physics_frame
	await create_timer(0.25).timeout


func _wall_offset() -> float:
	if level._walls.is_empty():
		return 0.0
	return level._walls[0].get_wall_offset()


func _l3_controller(p: OopiPlayer) -> void:
	match phase:
		0:
			if p.is_on_floor() and p.global_position.x >= 220.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if p.jumps_used == 1 and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 2
		2:
			if p.is_on_floor():
				print("L3 LAND1 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 3
		3:
			if p.jumps_used == 1 and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 4
		4:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 5
		5:
			if p.jumps_used >= 2 and p.velocity.y > 0.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 6
		6:
			if p.is_on_floor():
				print("L3 LAND2 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				phase = 7


func _l4_controller(p: OopiPlayer) -> void:
	match phase:
		0:
			if p.is_on_floor() and p.global_position.x >= 720.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if p.is_on_floor():
				print("L4 LANDED x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				phase = 2
		2:
			pass


func _l5_controller(p: OopiPlayer) -> void:
	match phase:
		0:
			if p.is_on_floor() and p.global_position.x >= 340.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if not p.is_on_floor():
				phase = 2
		2:
			if p.global_position.x >= 520.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 3
		3:
			if p.is_on_floor():
				print("L5 LAND1 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 4
		4:
			if not p.is_on_floor():
				phase = 5
		5:
			if p.is_on_floor():
				print("L5 LAND2 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				phase = 6
		6:
			Input.parse_input_event(_key(KEY_SPACE, false))
			phase = 7
		7:
			if p.is_on_floor() and absf(p.velocity.x) < 1.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 8
		8:
			if p.jumps_used == 1 and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 9
		9:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 10


func _l6_controller(p: OopiPlayer) -> void:
	match phase:
		0:
			if p.is_on_floor() and p.global_position.x >= 220.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if p.jumps_used == 1 and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 2
		2:
			if p.is_on_floor() and p.global_position.x >= 470.0:
				print("L6 LAND1 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 3
		3:
			if p.jumps_used == 1 and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 4
		4:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 5
		5:
			if p.jumps_used >= 2 and p.velocity.y > 0.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 6
		6:
			if p.is_on_floor():
				print("L6 LAND2 x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				phase = 7


func _hop_controller(p: OopiPlayer) -> void:
	# First pass instrumentation for the expansion levels: a full ground hop
	# at every landing.  Per-level routes will replace this probe.
	match phase:
		0:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if p.velocity.y >= -10.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 2
		2:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1


func _old_l1_controller(p: OopiPlayer) -> void:
	if phase == 0 and p.is_on_floor() and p.global_position.x >= 280.0:
		Input.parse_input_event(_key(KEY_SPACE, true))
		phase = 1
	elif phase == 1 and p.global_position.x >= 410.0:
		Input.parse_input_event(_key(KEY_SPACE, false))
		phase = 2
	elif phase == 2:
		Input.parse_input_event(_key(KEY_SPACE, true))
		phase = 3
	elif phase == 3:
		# Cross the B bridge, then settle on the ground before the piston.
		if p.is_on_floor() and p.jumps_used == 0 and jump_release_tick < 0:
			Input.parse_input_event(_key(KEY_SPACE, false))
			jump_release_tick = ticks
		elif not level._walls.is_empty() and p.is_on_floor() and p.global_position.x >= 780.0:
			Input.action_release("move_right")
			phase = 4
	elif phase == 4:
		# Wait beside the patrol until it reaches its far-right pause, then
		# jump; the block is the launch pad's timing gate, not a hazard to rush.
		var wall: MovingWall = level._walls[0]
		if wall.get_wall_offset() >= 35.0 and p.is_on_floor():
			Input.action_press("move_right")
			Input.parse_input_event(_key(KEY_SPACE, true))
			jump_release_tick = -1
			phase = 5
	elif phase == 5:
		# Full first jump. Release at its apex and immediately spend the air jump.
		if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
			Input.parse_input_event(_key(KEY_SPACE, false))
			phase = 6
	elif phase == 6:
		Input.parse_input_event(_key(KEY_SPACE, true))
		phase = 7
	elif phase == 7:
		# The flying double jump has cleared the piston. Land beyond it, then
		# take a moment to set up a measured run into the last double jump.
		if p.is_on_floor():
			Input.action_release("move_right")
			Input.parse_input_event(_key(KEY_SPACE, false))
			phase = 8
	elif phase == 8 and absf(p.velocity.x) <= 1.0 and p.is_on_floor():
		Input.action_press("move_left")
		phase = 9
	elif phase == 9:
		if p.global_position.x <= 970.0:
			Input.action_release("move_left")
			phase = 10
	elif phase == 10 and absf(p.velocity.x) <= 1.0 and p.is_on_floor():
		Input.action_press("move_right")
		Input.parse_input_event(_key(KEY_SPACE, true))
		phase = 11
	elif phase == 11:
		# Same two-stage apex double jump, launched from the left of the goal.
		if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
			Input.parse_input_event(_key(KEY_SPACE, false))
			phase = 12
	elif phase == 12:
		Input.parse_input_event(_key(KEY_SPACE, true))
		phase = 13


func _l2_controller(p: OopiPlayer) -> void:
	match phase:
		0:
			if p.is_on_floor() and p.global_position.x >= 198.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if not p.is_on_floor():
				phase = 2
		2:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, false))
				cooldown = 3
				phase = 3
		3:
			if cooldown > 0:
				cooldown -= 1
			else:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 4
		4:
			if not p.is_on_floor():
				phase = 5
		5:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, false))
				cooldown = 3
				phase = 6
		6:
			if cooldown > 0:
				cooldown -= 1
			else:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 7
		7:
			if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 8
		8:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 9
		9:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, false))
				cooldown = 3
				phase = 11
		11:
			if cooldown > 0:
				cooldown -= 1
			else:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 12
		12:
			if not p.is_on_floor():
				phase = 13
		13:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 14
		14:
			if p.is_on_floor() and p.global_position.x >= 865.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 15
		15:
			if not p.is_on_floor():
				phase = 16
		16:
			if p.is_on_floor():
				Input.parse_input_event(_key(KEY_SPACE, false))
				# We are on the goal plateau: keep walking right and let the
				# real goal trigger fire.  Jumping again here would overshoot.
				phase = 30
		17:
			if cooldown > 0:
				cooldown -= 1
			else:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 18
		18:
			if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 19
		19:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 20
		20:
			if p.global_position.x >= 1160.0:
				Input.parse_input_event(_key(KEY_D, false))
				phase = 21


func _l1_controller(p: OopiPlayer) -> void:
	# Owner's edited level 01.  A vertical double jump lands on the revealed
	# ? brick at col 5 (top y520), then a jump crosses the spike field to the
	# one-way plank and the suspended breakable-floor gauntlet.
	match phase:
		0:
			if p.is_on_floor() and absf(p.velocity.x) < 1.0:
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 1
		1:
			if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 2
		2:
			Input.parse_input_event(_key(KEY_SPACE, true))
			Input.parse_input_event(_key(KEY_D, true))
			phase = 3
		3:
			# Wait until the air jump has actually been consumed before
			# releasing SPACE; otherwise the jump-cut gravity clips the rise.
			if p.jumps_used >= 2 and p.velocity.y > 0.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 4
		4:
			if p.is_on_floor():
				print("L1 BRICK x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				# Jump right away; keep running on the brick top only as long as
				# needed to clear the col-11 spike and land on the plank.
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 5
		5:
			if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 6
		6:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 7
		7:
			if p.jumps_used >= 2 and p.velocity.y > 0.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 8
		8:
			if p.is_on_floor():
				print("L1 PLATFORM x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				# The breakable floor starts cracking immediately.  Launch at
				# once from its right edge and use the air jump to cross the
				# moving hazards onto the lone breakable block at col 24.
				Input.parse_input_event(_key(KEY_SPACE, true))
				phase = 9
		9:
			if p.jumps_used == 1 and not p.is_on_floor() and p.velocity.y >= -30.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				phase = 10
		10:
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 11
		11:
			if p.jumps_used >= 2 and p.velocity.y > 0.0:
				Input.parse_input_event(_key(KEY_SPACE, false))
				# Coast onto the col-24 block instead of brushing past its edge.
				Input.action_release("move_right")
				phase = 12
		12:
			if p.is_on_floor():
				print("L1 LONGBLOCK x=%.2f y=%.2f" % [p.global_position.x, p.global_position.y])
				phase = 13
		13:
			Input.parse_input_event(_key(KEY_D, true))
			Input.parse_input_event(_key(KEY_SPACE, true))
			phase = 14
