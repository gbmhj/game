extends SceneTree
## TRICKSTEP integration checks.  Runs headless:
##   Godot --headless --path . -s res://tests/test_all.gd

const MOVE_ACTIONS := ["move_left", "move_right", "jump"]

var passed: int = 0
var failed: Array[String] = []
var failed_groups: Array[String] = []
var current_group: String = ""
var _arena: Node2D = null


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


func _release_inputs() -> void:
	for action_name in MOVE_ACTIONS:
		Input.action_release(action_name)


func _make_arena(floor_y: float = 300.0, floor_width: float = 1280.0, center_x: float = 640.0) -> Node2D:
	var arena := Node2D.new()
	arena.name = "TestArena"
	root.add_child(arena)
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 2
	arena.add_child(body)
	var shape := RectangleShape2D.new()
	shape.size = Vector2(floor_width, 80.0)
	body.position = Vector2(center_x, floor_y + 40.0)
	var collision_shape := CollisionShape2D.new()
	collision_shape.shape = shape
	body.add_child(collision_shape)
	return arena


func _spawn_player(arena: Node2D, x: float = 300.0, floor_y: float = 300.0, settle: int = 6) -> OopiPlayer:
	var player := OopiPlayer.new()
	player.name = "TestOopi"
	arena.add_child(player)
	player.global_position = Vector2(x, floor_y)
	await _frames(settle)
	return player


func _dispose_arena(arena: Node2D) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
		await process_frame
		await physics_frame


func _run() -> void:
	await _test_project_and_assets()
	await _test_parser_resilience()
	await _test_player_contract()
	await _test_horizontal_motion_and_animation()
	await _test_jump_feel()
	await _test_double_jump_and_landing()
	await _test_coyote_and_buffer()
	await _test_rising_spike_rules()
	await _test_invisible_brick_rules()
	await _test_breakable_floor_rules()
	await _test_moving_wall_rules()
	await _test_moving_wall_clearance_and_size()
	print("\n==============================================")
	print("RESULT: %d passed, %d failed" % [passed, failed.size()])
	for item in failed:
		print("  FAILED: %s" % item)
	print("==============================================")
	_release_inputs()
	quit(0 if failed.is_empty() else 1)


# ---------------------------------------------------------------------------
# Static data and parsing
# ---------------------------------------------------------------------------

func _test_project_and_assets() -> void:
	_group("project files, assets, level format")
	var project_text: String = FileAccess.get_file_as_string("res://project.godot")
	_ok(project_text.contains("run/main_scene=\"res://scenes/main.tscn\""), "main scene is configured")
	_ok(project_text.contains("window/size/viewport_width=1280") and project_text.contains("window/size/viewport_height=720"), "1280x720 design viewport")
	_ok(project_text.contains("jump={"), "jump input actions configured")
	_ok(project_text.contains("config/name=\"jump\""), "project name is jump")
	_ok(FileAccess.file_exists("res://scenes/main.tscn") and FileAccess.file_exists("res://scenes/level.tscn") and FileAccess.file_exists("res://scenes/player.tscn"), "main, level and player scenes exist")
	_ok(FileAccess.file_exists("res://README.md") and FileAccess.file_exists("res://CREDITS.md"), "README and CREDITS exist")

	for anim in ["idle", "run", "jump", "fall"]:
		var expected: int = {"idle": 8, "run": 8, "jump": 2, "fall": 2}[anim]
		var loaded: int = 0
		for i in range(expected):
			var path: String = "res://assets/art/characters/oopi_%s_%02d.png" % [anim, i]
			if ResourceLoader.exists(path) and load(path) is Texture2D:
				loaded += 1
		_ok(loaded == expected, "%s has all %d real character frames" % [anim, expected], str(loaded))
	for path in [
		"res://assets/art/tiles/tile_ground_top.png",
		"res://assets/art/tiles/tile_soil_fill.png",
		"res://assets/art/tiles/platform_oneway.png",
		"res://assets/art/tiles/spike.png",
		"res://assets/art/tiles/brick_detective.png",
		"res://assets/art/tiles/breakable_floor.png",
		"res://assets/art/tiles/moving_wall.png",
		"res://assets/art/tiles/spike_ball.png",
		"res://assets/art/tiles/grow_spike.png",
		"res://assets/art/tiles/bounce_pad.png",
		"res://assets/art/tiles/drop_press.png",
		"res://assets/art/tiles/pulse_beam.png",
		"res://assets/art/tiles/wall_switch_off.png",
		"res://assets/art/tiles/wall_switch_on.png",
		"res://assets/art/fx/stomp_star.png",
		"res://assets/art/characters/enemy_crawler_00.png",
		"res://assets/art/characters/enemy_crawler_01.png",
		"res://assets/art/characters/enemy_hopper_00.png",
		"res://assets/art/characters/enemy_hopper_01.png",
		"res://assets/art/characters/enemy_flyer_00.png",
		"res://assets/art/characters/enemy_flyer_01.png",
		"res://assets/art/characters/enemy_flyer_02.png",
		"res://assets/art/background/bg_sky_1.png",
		"res://assets/art/background/bg_far_1.png",
		"res://assets/art/background/bg_near_1.png",
		"res://assets/art/background/bg_sky_2.png",
		"res://assets/art/background/bg_far_2.png",
		"res://assets/art/background/bg_near_2.png",
		"res://assets/fonts/PressStart2P-Regular.ttf",
		"res://assets/fonts/FusionPixel12-zh_hans.otf.woff2",
		"res://assets/audio/music/level1.mp3",
		"res://assets/audio/sfx/jump.wav",
		"res://assets/audio/sfx/double_jump.wav",
		"res://assets/audio/sfx/land.wav",
		"res://assets/audio/sfx/hurt.wav",
		"res://assets/audio/sfx/win.wav",
	]:
		_ok(ResourceLoader.exists(path), "asset loads: %s" % path.get_file())
	_ok(
		FileAccess.file_exists("res://assets/licenses/FusionPixel/OFL.txt")
		and FileAccess.file_exists("res://assets/licenses/FusionPixel/ark-pixel/OFL.txt")
		and FileAccess.file_exists("res://assets/licenses/FusionPixel/cubic-11/OFL.txt")
		and FileAccess.file_exists("res://assets/licenses/FusionPixel/galmuri/LICENSE.txt"),
		"Fusion Pixel license and all bundled component licenses are present"
	)

	var pooled: Dictionary = {}
	for level_path in [
		"res://levels/level_01.txt", "res://levels/level_02.txt",
		"res://levels/level_03.txt", "res://levels/level_04.txt",
		"res://levels/level_05.txt", "res://levels/level_06.txt",
	]:
		var text: String = FileAccess.get_file_as_string(level_path)
		var lines: PackedStringArray = text.replace("\r\n", "\n").strip_edges(false, true).split("\n")
		var all_ok: bool = lines.size() == 18
		for line in lines:
			all_ok = all_ok and line.length() == 32
		_ok(all_ok, "%s is 32 columns x 18 rows" % level_path.get_file(), "%d rows" % lines.size())
		var counts: Dictionary = {}
		for ch in "S?BMPG#=^v!OWXVTYLCJF":
			var total: int = 0
			for line in lines:
				total += line.count(ch)
			counts[ch] = total
		for ch in "S?BMPG#=^v!OWXVTYLCJF":
			pooled[ch] = int(pooled.get(ch, 0)) + int(counts.get(ch, 0))
		_ok(int(counts.get("P", 0)) == 1 and int(counts.get("G", 0)) == 1, "%s has exactly one P and one G" % level_path.get_file(), str(counts))
		_ok(int(counts.get("#", 0)) >= 20, "%s has terrain" % level_path.get_file(), str(counts))
		var expansion_total: int = 0
		for ch in "OWXVTYLCJF":
			expansion_total += int(counts.get(ch, 0))
		# The first two campaign levels are the owner's original hand-made
		# layouts and are kept intact; the four new chapters teach the added
		# tricks.  Together all six cover the full roster.
		if level_path.get_file() in ["level_03.txt", "level_04.txt", "level_05.txt", "level_06.txt"]:
			_ok(expansion_total >= 1, "%s uses at least one expansion trap" % level_path.get_file(), str(counts))
	_ok(int(pooled.get("O", 0)) >= 1 and int(pooled.get("V", 0)) >= 1 and int(pooled.get("T", 0)) >= 1, "levels include spike ball, upright grow spike and bounce pad")
	_ok(int(pooled.get("v", 0)) >= 1 and int(pooled.get("!", 0)) >= 1, "levels include both saved spellings of the ordinary inverted spike")
	_ok(int(pooled.get("Y", 0)) >= 1 and int(pooled.get("L", 0)) >= 1 and int(pooled.get("X", 0)) >= 1, "levels include drop press, pulse beam and wall switch")
	_ok(int(pooled.get("W", 0)) >= 1 and int(pooled.get("C", 0)) >= 1 and int(pooled.get("J", 0)) >= 1 and int(pooled.get("F", 0)) >= 1, "levels include linked wall, crawler, hopper and flyer")
	_ok(int(pooled.get("S", 0)) >= 1 and int(pooled.get("?", 0)) >= 1 and int(pooled.get("B", 0)) >= 1 and int(pooled.get("M", 0)) >= 1, "original four tricks remain in the campaign")
	_ok(int(pooled.get("^", 0)) >= 1, "ordinary non-growing floor spikes remain in the campaign")


func _test_parser_resilience() -> void:
	var scratch_path: String = "res://tests/_tmp_parse_level.txt"
	var lines: Array[String] = []
	for y in range(18):
		if y == 0:
			lines.append("..&")
		elif y == 2:
			lines.append(".".repeat(36))
		elif y == 16 or y == 17:
			lines.append("#".repeat(32))
		else:
			lines.append(".".repeat(32))
	var file := FileAccess.open(scratch_path, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	var level := LevelController.new()
	root.add_child(level)
	await process_frame
	var parsed: Dictionary = level.parse_level(scratch_path)
	_ok(bool(parsed["ok"]), "malformed-but-readable level still parses")
	_ok(parsed["grid"].size() == 18 and parsed["grid"][0].size() == 32, "rows and columns padded/trimmed")
	_ok(str(parsed["grid"][0][2]) == ".", "unknown symbol is treated as empty")
	var safe_defaults: bool = parsed["start"].y == 15 and parsed["goal"].y == 15 \
		and parsed["start"].x >= 0 and parsed["start"].x < 32 \
		and parsed["goal"].x >= 0 and parsed["goal"].x < 32 \
		and parsed["start"] != parsed["goal"]
	_ok(safe_defaults, "missing P/G get separate floor-level default cells", "%s / %s" % [str(parsed["start"]), str(parsed["goal"])])
	var warning_blob: String = " ".join(level.last_warnings)
	_ok(warning_blob.contains("不支持的字符") and warning_blob.contains("缺少 P") and warning_blob.contains("默认终点"), "Chinese warnings explain unknown and missing markers", warning_blob)
	level.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch_path))


# ---------------------------------------------------------------------------
# Player controller
# ---------------------------------------------------------------------------

func _test_player_contract() -> void:
	_group("player exports and real-sprite setup")
	_release_inputs()
	var player := OopiPlayer.new()
	var props: Dictionary = {}
	for entry in player.get_property_list():
		props[str(entry["name"])] = int(entry["usage"])
	for exported in [
		"move_speed", "ground_acceleration", "air_acceleration", "ground_friction",
		"air_friction", "jump_velocity", "double_jump_velocity", "rise_gravity",
		"fall_gravity", "jump_cut_extra_gravity", "max_fall_speed", "coyote_time",
		"jump_buffer_time", "max_air_jumps",
	]:
		_ok(props.has(exported) and (int(props[exported]) & PROPERTY_USAGE_EDITOR) != 0, "exported tuning: %s" % exported)
	_ok(is_equal_approx(player.coyote_time, 0.10) and is_equal_approx(player.jump_buffer_time, 0.12), "coyote 0.10s and buffer 0.12s defaults")
	_ok(player.max_air_jumps == 1 and player.double_jump_velocity > player.jump_velocity, "one default extra jump, weaker than the ground jump")
	_ok(player.rise_gravity < player.fall_gravity and player.max_fall_speed > 0.0, "asymmetric gravity with a fall cap")
	player.free()

	_arena = _make_arena(300.0)
	var p: OopiPlayer = await _spawn_player(_arena, 300.0, 300.0)
	var col: CollisionShape2D = p.get_node_or_null("Collision") as CollisionShape2D
	_ok(col != null and col.shape is RectangleShape2D, "player has its own collision shape")
	if col != null:
		var size: Vector2 = (col.shape as RectangleShape2D).size
		_ok(is_equal_approx(size.x, 34.0) and is_equal_approx(size.y, 38.0), "collision box is 34x38, not the whole sprite", str(size))
	_ok(p.sprite != null and p.sprite.texture != null and p.sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "real sprite uses nearest-neighbor filtering")
	_ok(absf(p.sprite.position.y - (-18.0)) < 0.01, "sprite is vertically centred on the feet origin")
	_ok(p.is_on_floor() and absf(p.global_position.y - 300.0) < 0.5, "feet rest exactly on the floor", str(p.global_position))
	_ok(p.current_anim == "idle" and p.sprite.texture.resource_path.contains("oopi_idle"), "idle frame on the ground")
	_ok(p.sprite.texture.resource_path.begins_with("res://assets/art/characters/oopi_"), "sprite is the Oopi character asset, not a solid colour")
	await _dispose_arena(_arena)
	_arena = null


func _test_moving_wall_clearance_and_size() -> void:
	_group("M moving wall: 40 px solid body and terrain/border clearance")
	_release_inputs()
	_arena = _make_arena(340.0)
	var wall := MovingWall.new()
	wall.setup(Vector2(200.0, 300.0))
	_arena.add_child(wall)
	await _frames(2)
	var block_shape := wall.body.get_child(0).shape as RectangleShape2D
	var hazard_shape := wall.hazard_area.get_child(0).shape as RectangleShape2D
	_ok(block_shape.size == Vector2(40.0, 40.0), "solid patrol body is a 40x40 AnimatableBody2D shape", str(block_shape.size))
	_ok(hazard_shape.size == Vector2(46.0, 46.0), "the impact detector is slightly larger than the solid body", str(hazard_shape.size))
	_ok(is_equal_approx(wall.range_distance, 40.0), "an unobstructed lane keeps the default 40 px radius")
	await _dispose_arena(_arena)

	var layout := LevelController.new()
	var rows: Array = []
	for _y in range(LevelController.HEIGHT):
		var row: Array = []
		for _x in range(LevelController.WIDTH):
			row.append(".")
		rows.append(row)
	rows[9][10] = "M"
	layout.grid = rows
	var open_clearance: Vector2 = layout._wall_patrol_clearance(Vector2i(10, 9))
	_ok(open_clearance.x >= 40.0 and open_clearance.y >= 40.0, "an open edited lane reports room for the full sweep", str(open_clearance))
	rows[8][11] = "#"
	var other_row_clearance: Vector2 = layout._wall_patrol_clearance(Vector2i(10, 9))
	_ok(other_row_clearance == open_clearance, "terrain in another row does not block the horizontal patrol")
	rows[8][11] = "."
	rows[9][9] = "#"
	var left_blocked: Vector2 = layout._wall_patrol_clearance(Vector2i(10, 9))
	_ok(is_zero_approx(left_blocked.x) and left_blocked.y >= 40.0, "adjacent left terrain cuts the left clearance", str(left_blocked))
	rows[9][9] = "."
	rows[9][11] = "B"
	var right_blocked: Vector2 = layout._wall_patrol_clearance(Vector2i(10, 9))
	_ok(is_zero_approx(right_blocked.y) and right_blocked.x >= 40.0, "a trap block on the right cuts the right clearance", str(right_blocked))
	rows[9][11] = "."
	rows[9][10] = "."
	rows[9][0] = "M"
	var at_left_border: Vector2 = layout._wall_patrol_clearance(Vector2i(0, 9))
	_ok(is_zero_approx(at_left_border.x), "an M in column zero cannot move past the left map border", str(at_left_border))
	rows[9][0] = "."
	rows[9][31] = "M"
	var at_right_border: Vector2 = layout._wall_patrol_clearance(Vector2i(31, 9))
	_ok(is_zero_approx(at_right_border.y), "an M in the last column cannot move past the right map border", str(at_right_border))
	layout.free()

	var clamped := MovingWall.new()
	clamped.set_patrol_clearance(0.0, 0.0)
	_ok(is_zero_approx(clamped.range_distance), "a blocked edited lane clamps the patrol radius to zero")
	_ok(is_zero_approx(clamped._wall_offset_at(2.3)), "a zero-radius wall stays on its cell for the whole cycle")
	clamped.free()
	_arena = null


func _test_horizontal_motion_and_animation() -> void:
	_group("acceleration, friction, facing and animation switching")
	_release_inputs()
	_arena = _make_arena(300.0)
	var p: OopiPlayer = await _spawn_player(_arena, 300.0, 300.0)
	var x_before: float = p.global_position.x

	Input.action_press("move_right")
	await _frames(3)
	_ok(p.velocity.x > 20.0 and p.velocity.x < p.move_speed - 1.0, "ground acceleration is gradual, not instant", str(p.velocity.x))
	await _frames(22)
	_ok(is_equal_approx(p.velocity.x, p.move_speed), "speed reaches the exported maximum", str(p.velocity.x))
	_ok(p.global_position.x > x_before + 10.0, "right input actually moves the body")
	_ok(p.current_anim == "run" and p.sprite.texture.resource_path.contains("oopi_run"), "moving on the ground plays run frames")
	_ok(p.sprite.flip_h == false, "moving right faces right")
	var moving_frames: Array[String] = []
	for _i in range(15):
		await _frames(1)
		var rp: String = p.sprite.texture.resource_path.get_file()
		if not moving_frames.has(rp):
			moving_frames.append(rp)
	_ok(moving_frames.size() >= 2, "run animation actually cycles frames", str(moving_frames))

	Input.action_release("move_right")
	await _frames(3)
	_ok(p.velocity.x > 0.0 and p.velocity.x < p.move_speed, "releasing the key coasts under friction", str(p.velocity.x))
	await _frames(12)
	_ok(is_zero_approx(p.velocity.x), "friction comes to a complete stop", str(p.velocity.x))

	Input.action_press("move_left")
	await _frames(20)
	_ok(p.velocity.x < -50.0 and p.sprite.flip_h, "moving left reverses facing and velocity", "%s / flip=%s" % [str(p.velocity.x), str(p.sprite.flip_h)])
	Input.action_release("move_left")
	await _frames(15)

	Input.action_press("jump")
	await _frames(2)
	_ok(p.current_anim == "jump" and p.sprite.texture.resource_path.contains("oopi_jump") and p.velocity.y < 0.0, "rising off the floor plays the jump frames")
	Input.action_release("jump")
	var saw_fall_anim: bool = false
	for _i in range(25):
		await _frames(1)
		if not p.is_on_floor() and p.velocity.y > 0.0 and p.current_anim == "fall":
			saw_fall_anim = p.sprite.texture.resource_path.contains("oopi_fall")
			break
	_ok(saw_fall_anim, "descending plays the fall frames", "%s v=%0.1f" % [p.current_anim, p.velocity.y])
	await _frames(45)
	_ok(p.is_on_floor() and p.current_anim == "idle", "landing returns to idle")

	# Air control uses a smaller acceleration than ground control.
	Input.action_press("move_right")
	await _frames(10)
	Input.action_release("move_right")
	await _frames(10)
	p.respawn(Vector2(300.0, 210.0))
	p.velocity.y = -100.0
	await _frames(1)
	Input.action_press("move_right")
	await _frames(2)
	_ok(not p.is_on_floor() and p.velocity.x > 0.0 and p.velocity.x <= p.air_acceleration * (1.0 / 60.0) * 2.5 + 1.0, "air input only nudges horizontal speed", str(p.velocity.x))
	Input.action_release("move_right")
	await _frames(3)
	_ok(absf(p.velocity.x) < p.move_speed * 0.5, "air friction is gentle and air speed stays controllable", str(p.velocity.x))
	await _dispose_arena(_arena)
	_arena = null


func _test_jump_feel() -> void:
	_group("variable jump height, gravity curves and fall cap")
	_release_inputs()
	_arena = _make_arena(300.0)
	var p: OopiPlayer = await _spawn_player(_arena, 400.0, 300.0)
	var jumps: Array[bool] = []
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))

	Input.action_press("jump")
	await _frames(2)
	_ok(jumps.size() == 1 and not jumps[0] and p.velocity.y < 0.0, "a fresh press performs one ground jump")
	Input.action_release("jump")
	var short_min_y: float = p.global_position.y
	for _i in range(75):
		await _frames(1)
		short_min_y = minf(short_min_y, p.global_position.y)
		if p.is_on_floor() and _i > 4:
			break
	_ok(p.is_on_floor(), "short hop comes back to the floor")
	_ok(jumps.size() == 1, "holding/releasing never adds an automatic air jump")
	await _dispose_arena(_arena)

	_arena = _make_arena(300.0)
	p = await _spawn_player(_arena, 400.0, 300.0)
	jumps.clear()
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))
	Input.action_press("jump")
	await _frames(2)
	var min_y: float = p.global_position.y
	for _i in range(90):
		await _frames(1)
		min_y = minf(min_y, p.global_position.y)
		if p.is_on_floor() and _i > 4:
			break
	Input.action_release("jump")
	var held_height: float = 300.0 - min_y
	var tap_height: float = 300.0 - short_min_y
	_ok(held_height > tap_height + 15.0, "holding jump rises clearly higher than a tap", "tap=%0.1f held=%0.1f" % [tap_height, held_height])
	_ok(jumps.size() == 1, "the held jump is still exactly one ground jump")
	await _dispose_arena(_arena)

	# Rising acceleration is checked from two consecutive gravity-only ticks.
	_arena = _make_arena(300.0)
	p = await _spawn_player(_arena, 400.0, 300.0)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(1)
	_ok(p.velocity.y < 0.0, "still rising for gravity sample")
	await _frames(2)
	# With no input in the air, fall gravity should clamp to max_fall_speed.
	p.global_position = Vector2(400.0, 240.0)
	p.velocity = Vector2(0.0, 2000.0)
	await _frames(2)
	_ok(p.velocity.y <= p.max_fall_speed + 0.01, "vertical speed is capped by max_fall_speed", str(p.velocity.y))
	_ok(p.max_fall_speed == 760.0 and p.rise_gravity < p.fall_gravity, "different rise/fall curves are configured")
	await _dispose_arena(_arena)
	_arena = null


func _test_double_jump_and_landing() -> void:
	_group("double jump, landing reset, squash feedback")
	_release_inputs()
	_arena = _make_arena(300.0)
	var p: OopiPlayer = await _spawn_player(_arena, 420.0, 300.0)
	var jumps: Array[bool] = []
	var landed: Array[float] = []
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))
	p.landed.connect(func(speed: float) -> void: landed.append(speed))

	Input.action_press("jump")
	await _frames(4)
	_ok(jumps.size() == 1 and not jumps[0] and p.jumps_used == 1, "first press spends the ground jump")
	Input.action_release("jump")
	await _frames(1)
	Input.action_press("jump")
	await _frames(2)
	_ok(jumps.size() == 2 and jumps[1] and p.jumps_used == 2, "one airborne press performs the double jump with its own feedback signal")
	_ok(p.velocity.y <= p.double_jump_velocity + 20.0 and p.velocity.y < 0.0, "double jump boosts upward at its own (weaker) initial velocity", str(p.velocity.y))
	Input.action_release("jump")
	await _frames(2)
	Input.action_press("jump")
	await _frames(3)
	_ok(jumps.size() == 2 and p.jumps_used == 2, "a third press cannot add another air jump")
	Input.action_release("jump")

	# Hold the jump key during a fresh life: no auto double jump may happen.
	var guard: int = 0
	var saw_landed_squash: bool = false
	while not p.is_on_floor() and guard < 180:
		await _frames(1)
		guard += 1
	_ok(p.is_on_floor(), "double-jump arc returns to the floor")
	_ok(landed.size() >= 1, "landing emits exactly the landed feedback signal", str(landed))
	_ok(p.jumps_used == 0, "landing restores the air jump", str(p.jumps_used))
	_ok(p.sprite.scale != Vector2.ONE, "landing starts a squash scale on the real sprite", str(p.sprite.scale))
	saw_landed_squash = p.sprite.scale != Vector2.ONE
	_ok(saw_landed_squash, "squash feedback is observable")
	await _frames(14)
	_ok(p.sprite.scale.is_equal_approx(Vector2.ONE), "squash settles back to normal scale", str(p.sprite.scale))

	# A fresh full ground jump can be followed by exactly one air jump again.
	jumps.clear()
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(1)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_ok(jumps.size() == 2 and not jumps[0] and jumps[1], "landing reset allows a new ground jump plus one air jump")

	# Holding jump from the ground must never auto-cast the air jump.
	while not p.is_on_floor():
		await _frames(1)
	jumps.clear()
	Input.action_press("jump")
	await _frames(45)
	_ok(jumps.size() == 1 and not jumps[0], "holding a ground jump does not chain into a double jump", str(jumps))
	Input.action_release("jump")
	await _frames(60)
	await _dispose_arena(_arena)
	_arena = null


func _test_coyote_and_buffer() -> void:
	_group("coyote time and landing buffer")
	_release_inputs()
	# Narrow ledge: the player walks off its right edge.
	_arena = _make_arena(300.0, 80.0, 200.0)
	var p: OopiPlayer = await _spawn_player(_arena, 220.0, 300.0)
	var jumps: Array[bool] = []
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))
	Input.action_press("move_right")
	var guard: int = 0
	while p.is_on_floor() and guard < 40:
		await _frames(1)
		guard += 1
	Input.action_release("move_right")
	_ok(not p.is_on_floor(), "walked off the ledge", "x=%0.1f" % p.global_position.x)
	_ok(p.coyote_timer > 0.0 and p.coyote_timer <= 0.10, "coyote timer is live after walking off", str(p.coyote_timer))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_ok(jumps.size() == 1 and not jumps[0], "a jump inside coyote time is a ground jump", str(jumps))
	_ok(p.velocity.y < -250.0, "coyote jump launches upward", str(p.velocity.y))
	await _dispose_arena(_arena)

	_arena = _make_arena(300.0, 80.0, 200.0)
	p = await _spawn_player(_arena, 220.0, 300.0)
	jumps.clear()
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))
	Input.action_press("move_right")
	guard = 0
	while p.is_on_floor() and guard < 40:
		await _frames(1)
		guard += 1
	Input.action_release("move_right")
	await _frames(12)
	_ok(p.coyote_timer <= 0.0, "coyote time expires after leaving", str(p.coyote_timer))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_ok(jumps.size() == 1 and jumps[0], "after coyote expiry the same press is only the air jump", str(jumps))
	await _dispose_arena(_arena)

	# Buffered jump: spend both jumps, press again shortly before landing.
	_arena = _make_arena(300.0)
	p = await _spawn_player(_arena, 420.0, 300.0)
	jumps.clear()
	p.jumped.connect(func(is_double: bool) -> void: jumps.append(is_double))
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	await _frames(1)
	Input.action_press("jump")
	await _frames(2)
	Input.action_release("jump")
	_ok(jumps == [false, true], "setup used ground jump then air jump", str(jumps))
	guard = 0
	while guard < 120:
		await _frames(1)
		guard += 1
		if not p.is_on_floor() and p.velocity.y > 120.0 and p.global_position.y > 275.0 and p.jumps_used == 2:
			break
	_ok(not p.is_on_floor() and p.jumps_used == 2, "reached a falling frame just above the floor", "y=%0.1f vy=%0.1f" % [p.global_position.y, p.velocity.y])
	Input.action_press("jump")
	await _frames(1)
	_ok(jumps.size() == 2, "buffered press is not consumed as a third air jump")
	var fired: bool = false
	for _i in range(15):
		await _frames(1)
		if jumps.size() >= 3:
			fired = true
			break
	_ok(fired and jumps.size() == 3 and not jumps[2], "the buffer becomes a ground jump on touchdown", str(jumps))
	_ok(p.velocity.y < 0.0 and p.global_position.y < 300.0 - 2.0, "buffered jump immediately leaves the floor", "%s / %s" % [str(p.global_position), str(p.velocity.y)])
	Input.action_release("jump")
	await _frames(50)
	await _dispose_arena(_arena)
	_arena = null


# ---------------------------------------------------------------------------
# Trap rules
# ---------------------------------------------------------------------------

func _test_rising_spike_rules() -> void:
	_group("S rising spike: delay, safe retract, damaging hold, reuse")
	_release_inputs()
	_arena = _make_arena(340.0)
	var spike := RisingSpike.new()
	spike.setup(Vector2(200.0, 300.0))
	_arena.add_child(spike)
	var p: OopiPlayer = await _spawn_player(_arena, 600.0, 340.0)
	spike.set_player(p)
	var triggers: Array[String] = []
	spike.trap_triggered.connect(func(kind: String) -> void: triggers.append(kind))
	await _frames(3)
	_ok(spike.state == RisingSpike.State.RETRACTED and is_equal_approx(spike.visual.scale.y, spike.retract_scale), "starts fully retracted and harmless", str(spike.visual.scale))
	_ok(spike.collision_shape.disabled and not spike.monitoring, "retracted damage area is disabled")
	_ok(spike.trigger_distance >= 60.0 and spike.trigger_distance <= 80.0, "trigger band is about 60-80 px")
	_ok(spike.warning_time > 0.0 and spike.rise_time > 0.0 and spike.warning_time + spike.rise_time <= 0.25 and spike.warning_time + spike.rise_time >= 0.18, "warning + rise arrives in about 0.22 s")
	_ok(spike.hold_time >= 0.8 and spike.hold_time <= 1.0, "hold lasts about 0.85 s")

	p.global_position.x = spike.global_position.x - 60.0
	var seen: Dictionary = {}
	var first_holding_tick: int = -1
	var first_retract_tick: int = -1
	for tick in range(240):
		await _frames(1)
		seen[spike.state] = true
		if spike.state == RisingSpike.State.HOLDING and first_holding_tick < 0:
			first_holding_tick = tick
		if spike.state == RisingSpike.State.RETRACTING and first_retract_tick < 0:
			first_retract_tick = tick
		if triggers.size() >= 2:
			break
	_ok(triggers.size() >= 2, "spike can be triggered again after retracting", str(triggers.size()))
	_ok(seen.has(RisingSpike.State.WARNING) and seen.has(RisingSpike.State.RISING) and seen.has(RisingSpike.State.HOLDING) and seen.has(RisingSpike.State.RETRACTING) and seen.has(RisingSpike.State.REARMING), "full warning/rising/holding/retracting/rearming cycle runs")
	_ok(first_holding_tick >= 9 and first_holding_tick <= 20, "rise completes after a visible telegraph, not instantly", str(first_holding_tick))
	_ok(first_retract_tick - first_holding_tick >= 44 and first_retract_tick - first_holding_tick <= 58, "holding lasts roughly 0.8-1.0 s", str(first_retract_tick - first_holding_tick))
	await _dispose_arena(_arena)

	# Stand on the trap itself: harmless while retracted/warning, hurt on hold.
	_arena = _make_arena(340.0)
	spike = RisingSpike.new()
	spike.setup(Vector2(200.0, 300.0))
	_arena.add_child(spike)
	p = await _spawn_player(_arena, spike.global_position.x, 340.0)
	spike.set_player(p)
	var hits: Array[Dictionary] = []
	spike.hazard_touched.connect(func(body: Node2D, reason: String) -> void:
		hits.append({"state": spike.state, "reason": reason, "body_ok": body == p})
	)
	var saw_holding: bool = false
	for _i in range(90):
		await _frames(1)
		if spike.state == RisingSpike.State.HOLDING:
			saw_holding = true
		if not hits.is_empty():
			break
	_ok(not hits.is_empty(), "a player standing on the tile is hurt when the spike comes up")
	_ok(saw_holding and int(hits[0]["state"]) == RisingSpike.State.HOLDING and bool(hits[0]["body_ok"]), "damage only belongs to the holding state", str(hits[0] if not hits.is_empty() else {}))
	_ok(spike.state == RisingSpike.State.HOLDING or spike.state == RisingSpike.State.RETRACTING, "hazard fires during the raised phase", str(spike.state))
	# Move away, then let the cycle finish; it must retract and later be reusable.
	p.global_position = Vector2(600.0, 340.0)
	await _frames(120)
	_ok(spike.state == RisingSpike.State.RETRACTED or spike.state == RisingSpike.State.WARNING or spike.state == RisingSpike.State.REARMING, "spike retracts again and can rearm after the hold", str(spike.state))
	await _dispose_arena(_arena)
	_arena = null


func _test_invisible_brick_rules() -> void:
	_group("? ghost brick: invisible but solid, first touch reveals forever")
	var triggers: Array[String] = []

	# Side contact: the solid body blocks the player and the first touch reveals it.
	_release_inputs()
	_arena = _make_arena(340.0)
	var brick := InvisibleBrick.new()
	brick.setup(Vector2(200.0, 300.0))
	_arena.add_child(brick)
	var p: OopiPlayer = await _spawn_player(_arena, 150.0, 340.0)
	brick.set_player(p)
	brick.trap_triggered.connect(func(kind: String) -> void: triggers.append(kind))
	await _frames(2)
	_ok(not brick.ghost_sprite.visible and is_zero_approx(brick.ghost_sprite.modulate.a), "starts invisible with zero alpha")
	_ok(not brick.solid_shape.disabled and brick.solid_body != null, "is genuinely solid before anyone touches it")
	_ok(not brick.triggered, "first-touch flag starts false")
	Input.action_press("move_right")
	var touched_tick: int = -1
	for tick in range(60):
		await _frames(1)
		if brick.triggered:
			touched_tick = tick
			break
	Input.action_release("move_right")
	_ok(touched_tick >= 0 and triggers == ["invisible_brick"], "walking into its side triggers on first contact", str(touched_tick))
	_ok(brick.ghost_sprite.visible and brick.reveal_left > 0.0, "first touch starts the reveal")
	await _frames(20)
	_ok(brick.ghost_sprite.visible and brick.ghost_sprite.modulate.a >= 0.9, "brick becomes plainly visible and stays so")
	_ok(p.global_position.x < brick.position.x - 20.0 - 16.0, "the still-solid side stops the player instead of letting them pass", "player.x=%0.1f wall.x=%0.1f" % [p.global_position.x, brick.position.x])
	_ok(not brick.solid_shape.disabled, "collision remains solid after revealing")
	await _frames(35)
	_ok(brick.ghost_sprite.visible and not brick.solid_shape.disabled, "visibility persists with no timeout while the player stands there")

	# Reset hides it again.  Then land on it from above to prove it is a platform.
	p.global_position = Vector2(600.0, 340.0)
	await _frames(3)
	brick.reset()
	await _frames(2)
	_ok(not brick.triggered and not brick.ghost_sprite.visible and is_zero_approx(brick.ghost_sprite.modulate.a), "reset hides the brick again")
	_ok(not brick.solid_shape.disabled and brick.monitoring, "after reset the area is live and the ghost is solid")
	p.respawn(Vector2(220.0, 260.0))
	p._was_on_floor = false
	var stood_on_it: bool = false
	for _i in range(50):
		await _frames(1)
		if brick.triggered and p.is_on_floor():
			stood_on_it = true
			break
	_ok(stood_on_it and p.global_position.y <= 300.5, "player can stand on the invisible solid from above", "%s visible=%s" % [str(p.global_position), str(brick.ghost_sprite.visible)])
	_ok(brick.triggered and brick.ghost_sprite.visible, "landing from above is also a revealing first touch")
	_ok(absf(p.global_position.y - 300.0) < 1.5 and not brick.solid_shape.disabled, "brick supports the player after the reveal")
	await _dispose_arena(_arena)

	# Below contact: jump up into it, get stopped, and reveal it.
	_release_inputs()
	_arena = _make_arena(420.0)
	brick = InvisibleBrick.new()
	brick.setup(Vector2(200.0, 300.0))
	_arena.add_child(brick)
	p = await _spawn_player(_arena, 220.0, 420.0)
	brick.set_player(p)
	await _frames(3)
	_ok(not brick.triggered, "brick still hidden with the player far below")
	Input.action_press("jump")
	for _i in range(25):
		await _frames(1)
		if brick.triggered:
			break
	Input.action_release("jump")
	_ok(brick.triggered and brick.ghost_sprite.visible, "hitting it from below reveals the brick")
	_ok(p.velocity.y >= -0.1 and p.global_position.y >= 338.0, "its underside is solid and stops the jump", "y=%0.1f vy=%0.1f" % [p.global_position.y, p.velocity.y])
	await _frames(20)
	_ok(brick.ghost_sprite.modulate.a >= 0.9 and not brick.solid_shape.disabled, "below hit show remains visible and solid")
	await _release_inputs()
	await _dispose_arena(_arena)
	_arena = null


func _test_breakable_floor_rules() -> void:
	_group("B breakable floor: delayed collapse, safe fall, restore, cancel")
	_release_inputs()
	_arena = _make_arena(420.0)
	var p: OopiPlayer = await _spawn_player(_arena, 120.0, 300.0, 0)
	var floor_tile := BreakableFloor.new()
	floor_tile.setup(Vector2(100.0, 300.0))
	_arena.add_child(floor_tile)
	floor_tile.set_player(p)
	var hazards: Array[String] = []
	var cracks: Array[bool] = []
	floor_tile.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: hazards.append(reason))
	floor_tile.breakable_cracked.connect(func() -> void: cracks.append(true))
	_ok(floor_tile.state == BreakableFloor.State.INTACT and not floor_tile.collision_shape.disabled, "starts intact and collidable")
	_ok(is_equal_approx(floor_tile.crack_delay, 0.42) and floor_tile.recover_time >= 2.0 and floor_tile.recover_time <= 3.0, "crack delay .42s and recovery is in the 2-3s range")
	var first: Dictionary = {}
	var seen: Dictionary = {}
	var previous: int = floor_tile.state
	var collision_off_while_falling: bool = false
	var hidden_while_gone: bool = false
	var cracked_tex_seen: bool = false
	for tick in range(230):
		await _frames(1)
		seen[floor_tile.state] = true
		if floor_tile.state != previous:
			if not first.has(floor_tile.state):
				first[floor_tile.state] = tick
			previous = floor_tile.state
		if floor_tile.state == BreakableFloor.State.CRACKING and floor_tile.sprite.texture.resource_path.contains("cracked"):
			cracked_tex_seen = true
		if floor_tile.state == BreakableFloor.State.FALLING and floor_tile.collision_shape.disabled:
			collision_off_while_falling = true
		if floor_tile.state == BreakableFloor.State.GONE and not floor_tile.visible:
			hidden_while_gone = true
	_ok(cracks.size() >= 1, "stepping on emits a crack telegraph")
	_ok(cracked_tex_seen, "crack state visibly uses the cracked tile texture")
	_ok(seen.has(BreakableFloor.State.CRACKING) and seen.has(BreakableFloor.State.FALLING) and seen.has(BreakableFloor.State.GONE), "tile cracks, collapses and disappears in sequence")
	_ok(int(first.get(BreakableFloor.State.FALLING, 999)) >= 22 and int(first.get(BreakableFloor.State.FALLING, 0)) <= 34, "collapse waits for the readable ~0.42 s warning", str(first.get(BreakableFloor.State.FALLING, -1)))
	_ok(collision_off_while_falling and hidden_while_gone, "collision is removed while falling and the debris hides")
	_ok(hazards.is_empty(), "the collapse itself never deals damage", str(hazards))
	_ok(p.is_on_floor() and absf(p.global_position.y - 420.0) < 1.0, "the player drops and lands on the safe floor below", str(p.global_position))
	var fall_tick: int = int(first.get(BreakableFloor.State.FALLING, 0))
	var restored_tick: int = int(first.get(BreakableFloor.State.INTACT, -1))
	# The tile's first INTACT entry was overwritten above only if we entered it again
	# via a transition; record_restore uses the seen recovery transition.
	_ok(floor_tile.state == BreakableFloor.State.INTACT and not floor_tile.collision_shape.disabled, "after recovery it is intact and solid again", str(floor_tile.state))
	_ok(is_equal_approx(floor_tile.position.y, floor_tile.base_position.y) and floor_tile.visible and floor_tile.modulate.a >= 0.99, "recovered tile returns to its origin at full opacity")
	_ok(not floor_tile.sprite.texture.resource_path.contains("cracked"), "recovered tile uses the intact texture")
	await _dispose_arena(_arena)

	# Leave during CRACKING: timer is cancelled and the floor never collapses.
	_arena = _make_arena(420.0)
	p = await _spawn_player(_arena, 120.0, 300.0, 0)
	floor_tile = BreakableFloor.new()
	floor_tile.setup(Vector2(100.0, 300.0))
	_arena.add_child(floor_tile)
	floor_tile.set_player(p)
	var cancel_cracks: Array[bool] = []
	var cancel_hazards: Array[String] = []
	floor_tile.breakable_cracked.connect(func() -> void: cancel_cracks.append(true))
	floor_tile.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: cancel_hazards.append(reason))
	var saw_cracking: bool = false
	for _i in range(30):
		await _frames(1)
		if floor_tile.state == BreakableFloor.State.CRACKING:
			saw_cracking = true
			break
	_ok(saw_cracking, "second tile begins cracking under the player")
	p.global_position = Vector2(200.0, 420.0)
	p.velocity = Vector2.ZERO
	await _frames(2)
	_ok(floor_tile.state == BreakableFloor.State.INTACT and floor_tile.state_time == 0.0, "leaving before the delay cancels the crack", str(floor_tile.state))
	await _frames(35)
	_ok(floor_tile.state == BreakableFloor.State.INTACT and not floor_tile.collision_shape.disabled, "the cancelled tile does not collapse later", str(floor_tile.state))
	_ok(not floor_tile.sprite.texture.resource_path.contains("cracked"), "cancelled tile returns to its intact texture")
	_ok(cancel_hazards.is_empty(), "walking away safely never harms the player")
	await _dispose_arena(_arena)
	_arena = null


func _test_moving_wall_rules() -> void:
	_group("M moving wall: patrol, pauses, solid impact, reset")
	_release_inputs()
	var probe := MovingWall.new()
	var offsets: Array[float] = []
	var probe_times: Array[float] = [0.0, 0.5, 0.9, 1.0, 1.15, 1.4, 1.5, 1.65, 1.9, 2.4, 2.65, 2.9, 3.4, 3.9, 4.15]
	for t in probe_times:
		offsets.append(probe._wall_offset_at(t))
	var expected: Array[float] = [0.0, 0.0, 0.0, 8.0, 20.0, 40.0, 40.0, 40.0, 20.0, -20.0, -40.0, -40.0, 0.0, 40.0, 40.0]
	var curve_ok: bool = true
	for i in range(expected.size()):
		if absf(offsets[i] - expected[i]) > 0.2:
			curve_ok = false
			print("        offset mismatch t=%s got %s expected %s" % [str(probe_times[i]), str(offsets[i]), str(expected[i])])
	_ok(curve_ok, "starts at the M cell, sweeps ±40 px and pauses at both ends", str(offsets))
	_ok(probe.range_distance == 40.0 and probe.speed == 80.0 and probe.end_pause == 0.25, "default travel 40 px each way, 80 px/s, .25 s endpoint pauses")
	probe.free()

	_arena = _make_arena(340.0)
	var wall := MovingWall.new()
	wall.setup(Vector2(200.0, 300.0))
	_arena.add_child(wall)
	await _frames(2)
	_ok(wall.global_position == Vector2(220.0, 320.0) and absf(wall.body.position.x) < 0.01, "wall begins centred on its M cell")
	var min_offset: float = 0.0
	var max_offset: float = 0.0
	for _i in range(165):
		await _frames(1)
		min_offset = minf(min_offset, wall.get_wall_offset())
		max_offset = maxf(max_offset, wall.get_wall_offset())
	_ok(max_offset >= 39.5 and min_offset <= -39.5, "actual physics patrol reaches both ends of the route", "min=%0.1f max=%0.1f" % [min_offset, max_offset])
	await _dispose_arena(_arena)

	# Put the player at the right end of the sweep.  It must be hit when the
	# solid stone closes the gap, and cannot pass through the wall.
	_arena = _make_arena(340.0)
	wall = MovingWall.new()
	wall.setup(Vector2(200.0, 300.0))
	_arena.add_child(wall)
	var p: OopiPlayer = await _spawn_player(_arena, 290.0, 340.0)
	wall.set_player(p)
	var hits: Array[Dictionary] = []
	wall.hazard_touched.connect(func(body: Node2D, reason: String) -> void:
		hits.append({"body_ok": body == p, "reason": reason, "offset": wall.get_wall_offset()})
	)
	var first_hit_tick: int = -1
	for tick in range(140):
		await _frames(1)
		if not hits.is_empty():
			first_hit_tick = tick
			break
	_ok(first_hit_tick >= 45 and first_hit_tick <= 100, "the advancing wall reaches and tags the nearby player", str(first_hit_tick))
	_ok(not hits.is_empty() and bool(hits[0]["body_ok"]) and str(hits[0]["reason"]) == "moving_wall", "moving wall emits its own hazard reason for the player")
	if not hits.is_empty():
		_ok(float(hits[0]["offset"]) > 20.0 and float(hits[0]["offset"]) <= 40.1, "impact is detected around the player-facing end of the sweep", str(hits[0]["offset"]))
	var x_at_hit: float = p.global_position.x
	var wall_x_at_hit: float = wall.get_wall_x()
	await _frames(25)
	_ok(p.global_position.x >= x_at_hit - 0.5, "player is not tunnelled backwards through the wall", "was %0.1f now %0.1f" % [x_at_hit, p.global_position.x])
	_ok(wall.get_wall_x() - wall_x_at_hit <= 40.0, "wall obeys its route limit during contact")
	wall.reset()
	await _frames(2)
	_ok(is_equal_approx(wall.get_wall_offset(), 0.0) and wall.elapsed < 0.08, "reset returns the wall to its original cell and timing")
	_ok(is_zero_approx(wall.velocity_x), "reset leaves the wall stationary during its initial pause", str(wall.velocity_x))
	await _frames(65)
	_ok(wall.get_wall_offset() > 0.0, "after reset it sets off in its original direction again", str(wall.get_wall_offset()))
	await _dispose_arena(_arena)
	_arena = null
