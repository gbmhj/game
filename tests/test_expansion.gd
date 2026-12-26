extends SceneTree
## Expansion rule tests: six new traps + three critters + title-screen text.
##   Godot --headless --path . -s res://tests/test_expansion.gd

const MOVE_ACTIONS := ["move_left", "move_right", "jump"]

var passed: int = 0
var failed: Array[String] = []
var current_group: String = ""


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
	arena.name = "ExpansionArena"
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


func _spawn_player(arena: Node2D, x: float = 600.0, floor_y: float = 300.0, settle: int = 6) -> OopiPlayer:
	var player := OopiPlayer.new()
	player.name = "TestO"
	arena.add_child(player)
	player.global_position = Vector2(x, floor_y)
	player.velocity = Vector2.ZERO
	await _frames(settle)
	return player


func _dispose_arena(arena: Node2D) -> void:
	if arena != null and is_instance_valid(arena):
		arena.queue_free()
		await process_frame
		await physics_frame


func _run() -> void:
	_release_inputs()
	await _test_exports()
	await _test_grow_spike()
	await _test_spike_tools_and_rotation()
	await _test_spike_ball()
	await _test_bounce_pad()
	await _test_drop_press()
	await _test_pulse_beam()
	await _test_switch_and_wall()
	await _test_enemies()
	await _test_links_in_authored_level()
	print("\n==============================================")
	print("EXPANSION RESULT: %d passed, %d failed" % [passed, failed.size()])
	for item in failed:
		print("  FAILED: %s" % item)
	print("==============================================")
	_release_inputs()
	quit(0 if failed.is_empty() else 1)


func _test_exports() -> void:
	_group("expansion objects expose their tuning")
	var probes: Dictionary = {
		"GrowSpike": [GrowSpike.new(), ["trigger_radius", "release_radius", "warning_time", "expand_time", "retract_time", "small_scale", "expanded_scale", "hit_radius", "angle_degrees"]],
		"BouncePad": [BouncePad.new(), ["bounce_velocity", "cooldown"]],
		"DropPress": [DropPress.new(), ["drop_distance", "warning_time", "slam_time", "hold_time", "return_time", "idle_cooldown", "horizontal_reach"]],
		"PulseBeam": [PulseBeam.new(), ["off_time", "warning_time", "on_time", "phase_offset"]],
		"SpikeBall": [SpikeBall.new(), ["radius", "spin_speed"]],
		"WallSwitch": [WallSwitch.new(), ["switch_offset", "trigger_group", "trigger_half_width", "trigger_height"]],
		"TrickEnemy": [TrickEnemy.new(), ["kind", "patrol_distance", "speed", "hop_velocity", "hop_gravity", "hop_interval", "bob_amplitude", "bob_speed", "stomp_bounce"]],
	}
	for key in probes:
		var node: Node = probes[key][0]
		var usage: Dictionary = {}
		for entry in node.get_property_list():
			usage[str(entry["name"])] = int(entry["usage"])
		var all_exported: bool = true
		for prop in probes[key][1]:
			if not usage.has(prop) or (int(usage[prop]) & PROPERTY_USAGE_EDITOR) == 0:
				all_exported = false
		_ok(all_exported, "%s tuning fields are exported for the Inspector" % key)
		node.free()
	var enemy := TrickEnemy.new()
	_ok(enemy.kind == "crawler" and enemy.stomp_bounce < 0.0, "critters default to the crawler archetype and have a stomp bounce")
	enemy.free()


func _test_grow_spike() -> void:
	_group("V growing spike: normal -> warning -> giant -> hazard -> retract")
	var arena := _make_arena(340.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 340.0)
	var spike := GrowSpike.new()
	spike.setup(Vector2(200.0, 300.0))
	spike.set_player(p)
	var hazards: Array[Dictionary] = []
	spike.hazard_touched.connect(func(_body: Node2D, reason: String) -> void:
		hazards.append({"reason": reason, "state": spike.state})
	)
	var triggers: Array[String] = []
	spike.trap_triggered.connect(func(kind: String) -> void: triggers.append(kind))
	arena.add_child(spike)
	await _frames(2)
	var normal_size: float = spike.sprite.texture.get_width() * spike.small_scale
	var giant_size: float = normal_size * spike.expanded_scale
	_ok(is_equal_approx(spike.small_scale, 1.0) and is_equal_approx(spike.expanded_scale, 10.0), "the new normal is the old expanded size and grows to ten times that size", "normal=%0.1fpx giant=%0.1fpx" % [normal_size, giant_size])
	_ok(is_equal_approx(normal_size, 40.0) and is_equal_approx(giant_size, 400.0), "the 40px sprite becomes a 400px giant", "normal=%0.1f giant=%0.1f" % [normal_size, giant_size])
	_ok(spike.state == GrowSpike.State.SMALL and is_equal_approx(spike.sprite.scale.x, 1.0) and is_equal_approx(spike._circle.radius, 17.0), "starts at normal size and remains harmless", "state=%d scale=%0.2f radius=%0.1f" % [spike.state, spike.sprite.scale.x, spike._circle.radius])
	p.global_position = Vector2(470.0, 340.0)
	p.velocity = Vector2.ZERO
	await _frames(8)
	_ok(spike.state == GrowSpike.State.SMALL and triggers.is_empty(), "staying outside trigger_radius does not arm it")
	p.global_position = Vector2(380.0, 340.0)
	p.velocity = Vector2.ZERO
	var saw_warning: bool = false
	var saw_expanding: bool = false
	var saw_giant: bool = false
	var warning_tick: int = 0
	var tick: int = 0
	while tick < 90 and hazards.is_empty():
		await physics_frame
		tick += 1
		saw_warning = saw_warning or spike.state == GrowSpike.State.WARNING
		saw_expanding = saw_expanding or spike.state == GrowSpike.State.EXPANDING
		if spike.state == GrowSpike.State.EXPANDED:
			saw_giant = saw_giant or (is_equal_approx(spike.sprite.scale.x, 10.0) and is_equal_approx(spike._circle.radius, 170.0))
		if saw_warning and warning_tick == 0:
			warning_tick = tick
	_ok(triggers.size() >= 1 and triggers[0] == "grow_spike", "approaching the trigger radius raises a grow_spike warning", str(triggers))
	_ok(saw_warning and saw_expanding, "the warning telegraph and expanding state are both observed")
	_ok(saw_giant, "the expanded danger circle and artwork are ten times the normal size", "scale=%0.2f radius=%0.1f" % [spike.sprite.scale.x, spike._circle.radius])
	_ok(not hazards.is_empty() and hazards[0]["reason"] == "grow_spike" and int(hazards[0]["state"]) == GrowSpike.State.EXPANDED, "only the fully expanded circle hurts", str(hazards))
	_ok(tick >= 15 and tick <= 42, "the delay to the dangerous state matches warning_time + expand_time", "hit frame=%d about %0.2fs" % [tick, tick / 60.0])
	_ok(warning_tick > 0 and tick - warning_tick >= 8, "damage does not arrive during the warning telegraph", "warning_tick=%d hit_tick=%d" % [warning_tick, tick])
	p.global_position = Vector2(600.0, 340.0)
	p.velocity = Vector2.ZERO
	var waited: int = 0
	while waited < 50 and spike.state != GrowSpike.State.SMALL:
		await _frames(1)
		waited += 1
	_ok(spike.state == GrowSpike.State.SMALL and is_equal_approx(spike.sprite.scale.x, 1.0) and is_equal_approx(spike._circle.radius, 17.0) and is_zero_approx(spike.sprite.rotation), "leaving release_radius retracts it back to the normal harmless pose", "state=%d waited=%d" % [spike.state, waited])
	hazards.clear()
	p.global_position = Vector2(380.0, 340.0)
	p.velocity = Vector2.ZERO
	waited = 0
	while waited < 60 and hazards.is_empty():
		await _frames(1)
		waited += 1
	_ok(not hazards.is_empty() and spike.state == GrowSpike.State.EXPANDED, "a retracted spike can arm and repeat without a new node")
	spike.reset()
	_ok(spike.state == GrowSpike.State.SMALL and is_zero_approx(spike.state_time) and is_equal_approx(spike.sprite.scale.x, 1.0) and is_equal_approx(spike._circle.radius, 17.0), "reset restores the initial normal state, small circle and timer")
	await _dispose_arena(arena)


func _test_spike_tools_and_rotation() -> void:
	_group("ordinary and growing spikes: stable names, Q rotation, saved orientations")
	var editor := LevelEditor.new()
	root.add_child(editor)
	await process_frame
	var static_index: int = LevelEditor.TOOL_CODES.find("^")
	var grow_index: int = LevelEditor.TOOL_CODES.find("V")
	_ok(static_index >= 0 and grow_index >= 0 and LevelEditor.TOOL_NAMES[static_index] == "刺" and LevelEditor.TOOL_NAMES[grow_index] == "放大刺", "the ordinary spike is named 刺 and the growing spike has a different name 放大刺")
	var legacy_index: int = LevelEditor.TOOL_CODES.find("!")
	_ok(legacy_index >= 0 and LevelEditor.TOOL_NAMES[legacy_index] == "刺", "the old inverted growing brush is now another ordinary 刺 brush", "name=%s" % (LevelEditor.TOOL_NAMES[legacy_index] if legacy_index >= 0 else "missing"))
	_ok(LevelController.is_ordinary_spike_code("!") and not LevelController.is_growing_spike_code("!") and is_equal_approx(LevelController.spike_rotation_degrees_for("!"), 180.0), "! is retained as the 180-degree ordinary-spike alias and is never a grower")
	_ok(editor.get_page_count() == 3 and editor.brush_textures.size() == 22, "the editor keeps three palette pages and 22 brush thumbnails", "pages=%d brushes=%d" % [editor.get_page_count(), editor.brush_textures.size()])

	# Page 1, slot 4: the ordinary spike. Q steps its own brush through all 8 poses.
	editor._select_slot(3)
	_ok(editor.get_selected_name() == "刺" and editor.get_selected_code() == "^" and is_zero_approx(editor.get_selected_rotation_degrees()), "the ordinary brush starts as 刺 at 0 degrees")
	editor.rotate_selected_brush()
	_ok(editor.get_selected_code() == "1" and is_equal_approx(editor.get_selected_rotation_degrees(), 45.0), "one Q step turns the ordinary spike by exactly 45 degrees", "code=%s angle=%0.1f" % [editor.get_selected_code(), editor.get_selected_rotation_degrees()])
	var static_codes: Array[String] = []
	for _i in range(8):
		editor.rotate_selected_brush()
		static_codes.append(editor.get_selected_code())
	_ok(static_codes == ["2", "3", "v", "4", "5", "6", "^", "1"], "ordinary Q rotation cycles through every 45-degree pose and has no growing pose", str(static_codes))

	# Page 3 keeps both old inverted slots, but both are now plain 刺.
	editor._toggle_page()
	editor._toggle_page()
	_ok(editor.page == 2 and editor.get_selected_name() == "刺" and editor.get_selected_code() == "v" and is_equal_approx(editor.get_selected_rotation_degrees(), 180.0), "page 3 slot 1 is an ordinary upside-down 刺 at 180 degrees")
	editor.rotate_selected_brush()
	_ok(editor.get_selected_code() == "4" and is_equal_approx(editor.get_selected_rotation_degrees(), 225.0), "the upside-down ordinary brush also rotates in 45-degree steps", "code=%s angle=%0.1f" % [editor.get_selected_code(), editor.get_selected_rotation_degrees()])
	editor._select_slot(1)
	_ok(editor.get_selected_name() == "刺" and editor.get_selected_code() == "v" and is_equal_approx(editor.get_selected_rotation_degrees(), 180.0) and editor.get_selected_key() == "2", "page 3 slot 2 is also an ordinary 刺 and is never a growing spike")
	for _i in range(8):
		editor.rotate_selected_brush()
	_ok(editor.get_selected_code() == "v" and is_equal_approx(editor.get_selected_rotation_degrees(), 180.0), "eight ordinary rotations return to the original inverted pose")

	# Page 2, slot 4: the growing spike uses the same Q rule, with its own name/codes.
	editor._toggle_page()
	editor._toggle_page()
	editor._select_slot(3)
	_ok(editor.page == 1 and editor.get_selected_name() == "放大刺" and editor.get_selected_code() == "V" and is_zero_approx(editor.get_selected_rotation_degrees()), "the growing brush on page 2 starts as 放大刺 at 0 degrees")
	var grown_codes: Array[String] = []
	for _i in range(8):
		editor.rotate_selected_brush()
		grown_codes.append(editor.get_selected_code())
	_ok(grown_codes == ["a", "b", "c", "d", "e", "f", "g", "V"], "growing Q rotation cycles through V plus a-g in 45-degree steps", str(grown_codes))
	_ok(editor.get_selected_name() == "放大刺", "the growing spike keeps its distinct name in every orientation")

	var ctl := LevelController.new()
	root.add_child(ctl)
	await process_frame
	var original_level_text: String = FileAccess.get_file_as_string("res://levels/level_03.txt")
	var loaded: bool = ctl.load_level("res://levels/level_03.txt", 2, "刺球花招", 1)
	await _frames(3)
	_ok(loaded and ctl.last_warnings.is_empty(), "level 3 loads the new spike characters without parser warnings", str(ctl.last_warnings))
	var upright: GrowSpike = ctl.find_child("GrowSpike_3_6", true, false) as GrowSpike
	var hanging_ordinary := ctl.find_child("FixedSpikeInverted_3_8", true, false) as Area2D
	var fixed_v := ctl.find_child("FixedSpikeInverted_2_8", true, false) as Area2D
	var hanging_grow := ctl.find_child("GrowSpikeInverted_3_8", true, false)
	_ok(upright != null and is_zero_approx(upright.angle_degrees) and is_equal_approx(upright.sprite.scale.x, 1.0) and absf(upright.global_position.y - 260.0) < 0.01, "the upright growing spike still rests at 40px on its brick ledge")
	_ok(hanging_grow == null and hanging_ordinary != null and hanging_ordinary.get_script() == null and fixed_v != null and fixed_v.get_script() == null and ctl._grow_spikes.size() == 1, "the old hanging GrowSpike is gone; both v and ! under the bricks are plain fixed hazards", "grow_count=%d hang=%s" % [ctl._grow_spikes.size(), str(hanging_grow)])
	var inverted_art := ctl.find_child("FixedSpikeArt_3_8", true, false) as Sprite2D
	_ok(hanging_ordinary != null and is_equal_approx(hanging_ordinary.rotation_degrees, 180.0) and inverted_art != null and is_equal_approx(inverted_art.rotation_degrees, 180.0), "the ordinary hanging spike's art and damage area both point straight down")
	if hanging_ordinary != null and hanging_ordinary.get_child_count() == 1:
		var fixed_col := hanging_ordinary.get_child(0) as CollisionShape2D
		var fixed_rect := fixed_col.shape as RectangleShape2D
		_ok(fixed_col != null and fixed_rect != null and fixed_rect.size == Vector2(32.0, 22.0) and fixed_col.position.distance_to(Vector2(0.0, 9.0)) < 0.01 and fixed_col.global_position.distance_to(Vector2(140.0, 331.0)) < 0.05, "the rotated ordinary hitbox fits under the brick, from y320 to y342", "global=%s local=%s size=%s" % [str(fixed_col.global_position), str(fixed_col.position), str(fixed_rect.size)])
	if ctl.player != null and upright != null:
		var hit_reasons: Array[String] = []
		ctl.player_hit.connect(func(reason: String) -> void: hit_reasons.append(reason))
		upright.set_active(false)
		await _frames(2)
		ctl.player.global_position = Vector2(140.0, 360.0)
		ctl.player.velocity = Vector2.ZERO
		var hit_tick: int = 0
		while hit_tick < 20 and hit_reasons.is_empty():
			await _frames(1)
			hit_tick += 1
		_ok(not hit_reasons.is_empty() and hit_reasons[0] == "fixed_spike" and ctl.hits == 1, "touching the old ! pose now kills immediately as an ordinary fixed_spike", str(hit_reasons))
		await _frames(12)
		upright.set_active(false)
		_ok(ctl._grow_spikes.size() == 1 and not upright.active, "no growing node exists at the hanging ! cell and no delayed giant can appear there")

	# Rotated forms written to a scratch level: load, inspect transforms, test hazards, rotate and save.
	var scratch_path: String = "res://tests/_spike_rotation_scratch.txt"
	var absolute_scratch: String = ProjectSettings.globalize_path(scratch_path)
	var rows: PackedStringArray = original_level_text.replace("\r\n", "\n").split("\n", false)
	_ok(rows.size() == 18, "the rotation scratch source has 18 rows", "rows=%d" % rows.size())
	var original_row_10: String = rows[10]
	rows[10] = original_row_10.substr(0, 8) + "1" + original_row_10.substr(9)
	rows[10] = rows[10].substr(0, 12) + "b" + rows[10].substr(13)
	var writer := FileAccess.open(scratch_path, FileAccess.WRITE)
	if writer != null:
		writer.store_string("\n".join(rows) + "\n")
		writer.close()
	var rotated_ctl := LevelController.new()
	root.add_child(rotated_ctl)
	await process_frame
	loaded = rotated_ctl.load_level(scratch_path, 2, "Rotation Scratch", 1)
	await _frames(3)
	_ok(loaded and rotated_ctl.last_warnings.is_empty(), "rotated ordinary and growing spike codes load without warnings", str(rotated_ctl.last_warnings))
	var rotated_static := rotated_ctl.find_child("FixedSpikeRotated45_8_10", true, false) as Area2D
	var rotated_art := rotated_ctl.find_child("FixedSpikeArt_8_10", true, false) as Sprite2D
	var rotated_grow := rotated_ctl.find_child("GrowSpikeRotated90_12_10", true, false) as GrowSpike
	_ok(rotated_static != null and is_equal_approx(rotated_static.rotation_degrees, 45.0) and rotated_art != null and is_equal_approx(rotated_art.rotation_degrees, 45.0), "a 45-degree ordinary spike creates matching rotated art and damage area")
	_ok(rotated_grow != null and is_equal_approx(rotated_grow.angle_degrees, 90.0) and is_equal_approx(rotated_grow.rotation_degrees, 90.0) and is_equal_approx(rotated_grow.sprite.scale.x, 1.0) and is_equal_approx(rotated_grow._circle.radius, 17.0), "a 90-degree growing spike loads at its normal 40px size with its angle exported")
	if rotated_static != null and rotated_static.get_child_count() == 1:
		var rotated_col := rotated_static.get_child(0) as CollisionShape2D
		var expected_col_center: Vector2 = rotated_static.global_position + Vector2(-9.0 * sqrt(0.5), 9.0 * sqrt(0.5))
		_ok(rotated_col.global_position.distance_to(expected_col_center) < 0.08, "the ordinary spike's rectangular hitbox rotates about the cell centre, not the room origin", "got=%s expected=%s" % [str(rotated_col.global_position), str(expected_col_center)])
		if rotated_ctl.player != null and rotated_grow != null:
			rotated_grow.set_active(false)
			await _frames(2)
			var rotated_hits: Array[String] = []
			rotated_ctl.player_hit.connect(func(reason: String) -> void: rotated_hits.append(reason))
			rotated_ctl.player.global_position = rotated_col.global_position + Vector2(0.0, 16.0)
			rotated_ctl.player.velocity = Vector2.ZERO
			var rotated_tick: int = 0
			while rotated_tick < 20 and rotated_hits.is_empty():
				await _frames(1)
				rotated_tick += 1
			_ok(not rotated_hits.is_empty() and rotated_hits[0] == "fixed_spike" and rotated_ctl.hits == 1, "the rotated ordinary spike's tilted hitbox actually hurts on contact", str(rotated_hits))
			# Reactivate the 90-degree growing spike and hold O near its centre until it expands.
			rotated_grow.set_active(true)
			await _frames(2)
			var grow_hits: Array[String] = []
			rotated_grow.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: grow_hits.append(reason))
			rotated_ctl.player.global_position = rotated_grow.global_position + Vector2(0.0, 45.0)
			rotated_ctl.player.velocity = Vector2.ZERO
			var grow_tick: int = 0
			var saw_rotated_giant: bool = false
			while grow_tick < 80 and grow_hits.is_empty():
				await _frames(1)
				grow_tick += 1
				rotated_ctl.player.global_position = rotated_grow.global_position + Vector2(0.0, 45.0)
				rotated_ctl.player.velocity = Vector2.ZERO
				saw_rotated_giant = saw_rotated_giant or (rotated_grow.state == GrowSpike.State.EXPANDED and is_equal_approx(rotated_grow.sprite.scale.x, 10.0) and is_equal_approx(rotated_grow._circle.radius, 170.0) and is_equal_approx(rotated_grow.global_rotation_degrees, 90.0))
			_ok(not grow_hits.is_empty() and grow_hits[0] == "grow_spike" and saw_rotated_giant and rotated_ctl.hits == 2, "the rotated growing spike keeps its 90-degree pose while expanding to a 170px danger circle", "hits=%s tick=%d saw_giant=%s hits_total=%d" % [str(grow_hits), grow_tick, str(saw_rotated_giant), rotated_ctl.hits])

			# Clicking Q on a placed spike turns its persisted cell by 45 degrees.
			editor.bind(rotated_ctl)
			editor.set_editing(true)
			_ok(rotated_ctl.edit_mode and editor.rotate_spike_at(Vector2i(8, 10)) and str(rotated_ctl.grid[10][8]) == "2", "Q on the placed 45-degree ordinary spike turns its grid cell to 90 degrees")
			_ok(rotated_ctl.save_grid(), "the rotated grid saves to its text file")
			var saved_row: String = FileAccess.get_file_as_string(scratch_path).replace("\r\n", "\n").split("\n", false)[10]
			_ok(saved_row.substr(8, 1) == "2" and saved_row.substr(12, 1) == "b", "the saved text keeps both the next ordinary angle and the rotated growing spike", saved_row)
	await _frames(2)
	editor.queue_free()
	ctl.queue_free()
	rotated_ctl.queue_free()
	await process_frame
	await physics_frame
	var removed: Error = DirAccess.remove_absolute(absolute_scratch)
	_ok(removed == OK and not FileAccess.file_exists(scratch_path), "the spike rotation scratch file is removed after the test")
	_ok(FileAccess.get_file_as_string("res://levels/level_03.txt") == original_level_text, "the real level-three file was never changed by the spike test")


func _test_spike_ball() -> void:
	_group("O spinning spike ball: non-solid, always dangerous, resettable")
	var arena := _make_arena(340.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 340.0)
	var ball := SpikeBall.new()
	ball.setup(Vector2(200.0, 300.0))
	ball.set_player(p)
	var hazards: Array[String] = []
	ball.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: hazards.append(reason))
	arena.add_child(ball)
	await _frames(2)
	var old_rotation: float = ball.sprite.rotation
	_ok(ball.position.distance_to(Vector2(220.0, 320.0)) < 0.05, "the ball is centered in its cell")
	p.global_position = Vector2(220.0, 340.0)
	p.velocity = Vector2.ZERO
	await _frames(4)
	_ok(not hazards.is_empty() and hazards[0] == "spike_ball", "touching the ball by its normal standing route deals damage immediately", str(hazards))
	_ok(ball.sprite.rotation > old_rotation + 0.03, "the spike ball spins while active", "%0.2f -> %0.2f" % [old_rotation, ball.sprite.rotation])
	_ok(ball is Area2D and ball.get_node_or_null("SpikeCircle") != null and ball._shape.shape is CircleShape2D, "its hit area is a circle rather than a solid floor body")
	ball.set_active(false)
	await _frames(2)
	var before: float = ball.sprite.rotation
	hazards.clear()
	await _frames(6)
	_ok(is_equal_approx(before, ball.sprite.rotation), "inactive freezing stops the spin")
	ball.set_active(true)
	ball.reset()
	await _frames(2)
	_ok(ball.active and ball.monitoring and ball.sprite.rotation > before, "reactivation and reset are safe and reusable")
	p.global_position = Vector2(600.0, 340.0)
	await _dispose_arena(arena)


func _test_bounce_pad() -> void:
	_group("T reverse-spring pad: launches only the grounded player, no damage")
	var arena := _make_arena(340.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 340.0)
	var pad := BouncePad.new()
	pad.setup(Vector2(200.0, 300.0))
	pad.set_player(p)
	var triggers: Array[String] = []
	pad.trap_triggered.connect(func(kind: String) -> void: triggers.append(kind))
	arena.add_child(pad)
	await _frames(2)
	_ok(triggers.is_empty(), "not triggered by a player standing elsewhere")
	p.global_position = Vector2(220.0, 340.0)
	p.velocity = Vector2.ZERO
	await _frames(3)
	_ok(triggers == ["bounce_pad"], "landing on the pad emits its trigger once", str(triggers))
	_ok(p.velocity.y < -400.0 and p.bounce_lock_timer > 0.0, "the pad sets a strong upward velocity with the jump-cut lock", "vy=%0.1f lock=%0.2f" % [p.velocity.y, p.bounce_lock_timer])
	var peak_y: float = p.global_position.y
	for _i in range(45):
		await _frames(1)
		peak_y = minf(peak_y, p.global_position.y)
		if p.velocity.y >= 0.0:
			break
	_ok(p.global_position.y < 260.0 and peak_y < 260.0, "the launch visibly clears well over a normal jump", "rise to y=%0.1f" % peak_y)
	_ok(triggers.size() == 1, "one landing produces just one launch (cooldown prevents duplicates)", str(triggers))
	p.global_position = Vector2(600.0, 340.0)
	p.velocity = Vector2.ZERO
	pad.reset()
	await _frames(1)
	_ok(is_zero_approx(pad.cooldown_left) and is_equal_approx(pad.sprite.scale.x, 1.0), "reset restores the pad cooldown and squash animation")
	await _dispose_arena(arena)


func _test_drop_press() -> void:
	_group("Y ceiling drop-press: telegraph, slam, hazard, return and reset")
	var arena := _make_arena(420.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 420.0)
	var press := DropPress.new()
	press.setup(Vector2(200.0, 300.0))
	press.set_player(p)
	var hazards: Array[Dictionary] = []
	press.hazard_touched.connect(func(_body: Node2D, reason: String) -> void:
		hazards.append({"reason": reason, "state": press.state})
	)
	arena.add_child(press)
	await _frames(2)
	_ok(press.state == DropPress.State.IDLE and is_equal_approx(press.position.y, press.home_y - press.drop_distance), "the press starts tucked at the ceiling of its cell")
	_ok(is_equal_approx(press.position.y, 320.0) and is_equal_approx(press.home_y, 400.0), "its rest and ground heights are 320 and 400")
	p.global_position = Vector2(220.0, 420.0)
	p.velocity = Vector2.ZERO
	var saw_warning: bool = false
	var saw_slamming: bool = false
	var tick: int = 0
	var waited: int = 0
	while tick < 90 and hazards.is_empty():
		await _frames(1)
		tick += 1
		saw_warning = saw_warning or press.state == DropPress.State.WARNING
		saw_slamming = saw_slamming or press.state == DropPress.State.SLAMMING
	_ok(saw_warning and saw_slamming, "standing below the press raises a warning before it drops")
	_ok(tick >= 18 and tick <= 38, "the slam arrives after the configured telegraph", "hit at tick=%d" % tick)
	_ok(not hazards.is_empty() and hazards[0]["reason"] == "drop_press" and int(hazards[0]["state"]) in [DropPress.State.SLAMMING, DropPress.State.EXTENDED], "the descending or extended press deals drop_press damage", str(hazards))
	waited = 0
	while waited < 30 and press.state != DropPress.State.EXTENDED:
		await _frames(1)
		waited += 1
	_ok(press.state == DropPress.State.EXTENDED and is_equal_approx(press.position.y, press.home_y), "the press reaches its full ground height while dangerous", "state=%d y=%0.1f" % [press.state, press.position.y])
	p.global_position = Vector2(600.0, 420.0)
	p.velocity = Vector2.ZERO
	waited = 0
	while waited < 160 and press.state != DropPress.State.IDLE:
		await _frames(1)
		waited += 1
	_ok(press.state == DropPress.State.IDLE and waited < 160, "it returns and enters cooldown automatically, then rearms", "waited=%d state=%d" % [waited, press.state])
	_ok(is_equal_approx(press.position.y, press.home_y - press.drop_distance), "after the cycle it is back at its ceiling rest height")
	press.reset()
	_ok(press.state == DropPress.State.IDLE and is_zero_approx(press.state_time) and is_zero_approx(press.sprite.position.x), "reset clears its state, timer and wobble")
	await _dispose_arena(arena)


func _test_pulse_beam() -> void:
	_group("L pulse beam: off / warning are safe, bright phase hurts and cycles")
	var arena := _make_arena(340.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 340.0)
	var beam := PulseBeam.new()
	beam.off_time = 0.20
	beam.warning_time = 0.10
	beam.on_time = 0.20
	beam.setup(Vector2(200.0, 300.0))
	beam.set_player(p)
	var hazards: Array[String] = []
	beam.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: hazards.append(reason))
	arena.add_child(beam)
	await _frames(2)
	_ok(not beam.is_dangerous(), "it starts in the non-dangerous off phase")
	p.global_position = Vector2(220.0, 340.0)
	p.velocity = Vector2.ZERO
	var tick: int = 0
	var peak_alpha_safe: float = 1.0
	while tick < 60 and hazards.is_empty():
		await _frames(1)
		tick += 1
		if not beam.is_dangerous():
			peak_alpha_safe = minf(peak_alpha_safe, beam.sprite.modulate.a)
	_ok(tick >= 14 and tick <= 28, "standing inside it is safe through off and warning, then the on phase arrives on schedule", "hit tick=%d" % tick)
	_ok(peak_alpha_safe < 0.9, "the harmless phases are visibly dimmer/translucent", "min alpha=%0.2f" % peak_alpha_safe)
	_ok(not hazards.is_empty() and hazards[0] == "pulse_beam" and beam.is_dangerous(), "the bright phase alone emits pulse_beam damage", str(hazards))
	_ok(is_equal_approx(beam.sprite.modulate.a, 1.0), "the dangerous phase is rendered at full alpha")
	p.global_position = Vector2(600.0, 340.0)
	p.velocity = Vector2.ZERO
	beam.reset()
	_ok(is_zero_approx(beam.elapsed) and not beam.is_dangerous(), "reset restarts the safe off phase")
	await _frames(25)
	_ok(beam.is_dangerous(), "it automatically runs through the cycle again after reset")
	await _dispose_arena(arena)


func _test_switch_and_wall() -> void:
	_group("X switch + W linked moving wall: only activated by its group, reverses, resets")
	var arena := _make_arena(340.0)
	var p: OopiPlayer = await _spawn_player(arena, 600.0, 340.0)
	var wall := MovingWall.new()
	wall.switch_controlled = true
	wall.powered = false
	wall.group_id = "A"
	wall.setup(Vector2(200.0, 300.0))
	wall.set_player(p)
	arena.add_child(wall)
	var switch := WallSwitch.new()
	switch.trigger_group = "A"
	switch.setup(Vector2(100.0, 300.0))
	switch.set_player(p)
	var groups: Array[String] = []
	switch.switch_pressed.connect(func(group_id: String) -> void: groups.append(group_id))
	arena.add_child(switch)
	await _frames(2)
	await _frames(60)
	_ok(groups.is_empty() and not switch.pressed and is_zero_approx(wall.get_wall_offset()), "X is idle and its switch-controlled W stays parked until input")
	_ok(wall.switch_controlled and not wall.powered, "a switch wall starts unpowered")
	p.global_position = Vector2(120.0, 340.0)
	p.velocity = Vector2.ZERO
	var waited: int = 0
	while waited < 30 and groups.is_empty():
		await _frames(1)
		waited += 1
	_ok(groups == ["A"] and switch.pressed, "the sensor detects contact and sends its group id once", str(groups))
	_ok(switch.sprite.texture != null and switch.sprite.texture.resource_path.ends_with("wall_switch_on.png"), "the switch painted texture changes on contact")
	for group_id in groups:
		if group_id == wall.group_id:
			wall.set_powered(true)
	await _frames(2)
	_ok(wall.powered, "a listener for group A activates only the matching wall")
	var moved: bool = false
	waited = 0
	while waited < 110 and not moved:
		await _frames(1)
		waited += 1
		moved = wall.get_wall_offset() > 3.0
	_ok(moved, "once powered, the wall leaves its M-cell after its initial delay", "offset=%0.1f elapsed=%0.2f" % [wall.get_wall_offset(), wall.elapsed])
	p.global_position = Vector2(600.0, 340.0)
	p.velocity = Vector2.ZERO
	wall.reset()
	await _frames(2)
	_ok(not wall.powered and is_zero_approx(wall.get_wall_offset()) and wall.elapsed < 0.08, "reset returns the switch wall to parked and unpowered", "offset=%0.1f elapsed=%0.2f powered=%s" % [wall.get_wall_offset(), wall.elapsed, str(wall.powered)])
	switch.reset()
	await _frames(1)
	_ok(not switch.pressed and switch.sprite.texture.resource_path.ends_with("wall_switch_off.png"), "switch reset restores the unpressed art")
	wall.set_powered(true)
	await _frames(10)
	wall.set_active(false)
	var frozen: float = wall.elapsed
	await _frames(15)
	_ok(is_equal_approx(frozen, wall.elapsed), "pausing a trap freezes a linked wall's timer")
	await _dispose_arena(arena)


func _spawn_enemy(arena: Node2D, p: OopiPlayer, kind: String, hazards: Array[String], stomps: Array[String]) -> TrickEnemy:
	var enemy := TrickEnemy.new()
	enemy.setup(Vector2(300.0, 280.0), kind)
	enemy.set_player(p)
	enemy.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: hazards.append(reason))
	enemy.stomped.connect(func(which: String) -> void: stomps.append(which))
	arena.add_child(enemy)
	await _frames(2)
	return enemy


func _test_enemies() -> void:
	_group("C / J / F critters: stomping kills them, sides and underside still hurt")
	for kind in ["crawler", "hopper", "flyer"]:
		var arena := _make_arena(300.0)
		var p: OopiPlayer = await _spawn_player(arena, 600.0, 300.0)
		var hazards: Array[String] = []
		var stomps: Array[String] = []
		var enemy: TrickEnemy = await _spawn_enemy(arena, p, kind, hazards, stomps)
		_release_inputs()
		# Fall from well above the critter.  Its own top is center.y - 15.
		p.global_position = Vector2(enemy.global_position.x, 160.0)
		p.velocity = Vector2.ZERO
		var tick: int = 0
		while tick < 80 and stomps.is_empty() and hazards.is_empty():
			await _frames(1)
			tick += 1
		_ok(stomps == [kind] and hazards.is_empty() and enemy.dead and not enemy.visible, "%s can be stomped dead from above without taking damage" % kind, "stomps=%s hazards=%s dead=%s visible=%s" % [str(stomps), str(hazards), str(enemy.dead), str(enemy.visible)])
		_ok(p.velocity.y < -100.0 and p.bounce_lock_timer > 0.0, "%s stomp bounces the player instead of respawning them" % kind, "vy=%0.1f" % p.velocity.y)
		await _frames(2)
		_ok(enemy._shape.disabled, "the dead critter's hurtbox is disabled while it stays gone")
		enemy.reset()
		await _frames(2)
		_ok(not enemy.dead and enemy.visible and not enemy._shape.disabled and enemy.monitoring, "reset brings the stomped critter back alive")
		await _dispose_arena(arena)

	# Side contact (not a stomp) still hurts — exercise a grounded crawler.
	var arena2 := _make_arena(380.0)
	var p2: OopiPlayer = await _spawn_player(arena2, 600.0, 380.0)
	var hazards2: Array[String] = []
	var stomps2: Array[String] = []
	var crawler := TrickEnemy.new()
	crawler.setup(Vector2(300.0, 335.0), "crawler")
	crawler.set_player(p2)
	crawler.hazard_touched.connect(func(_body: Node2D, reason: String) -> void: hazards2.append(reason))
	crawler.stomped.connect(func(which: String) -> void: stomps2.append(which))
	arena2.add_child(crawler)
	await _frames(2)
	p2.global_position = Vector2(crawler.global_position.x, 380.0)
	p2.velocity = Vector2.ZERO
	var tick2: int = 0
	while tick2 < 30 and hazards2.is_empty():
		await _frames(1)
		tick2 += 1
	_ok(not hazards2.is_empty() and hazards2[0] == "enemy_crawler" and not crawler.dead and stomps2.is_empty(), "side/below contact with a live crawler emits enemy_crawler (no stomp)", "hazards=%s dead=%s" % [str(hazards2), str(crawler.dead)])
	await _dispose_arena(arena2)


func _test_links_in_authored_level() -> void:
	_group("authored level wiring: level 5 switch powers its wall, level 6 has all critters, hit resets them")
	var ctl := LevelController.new()
	root.add_child(ctl)
	await process_frame
	var loaded: bool = ctl.load_level("res://levels/level_05.txt", 4, "光束捉迷藏", 1)
	await _frames(3)
	_ok(loaded and ctl._switches.size() == 1 and ctl._walls.size() == 1 and ctl._presses.is_empty(), "level 5 has one wall switch, one switch-controlled wall and no unrelated press")
	var player: OopiPlayer = ctl.player
	_ok(player != null and ctl._walls[0].switch_controlled and not ctl._walls[0].powered, "level 5's W starts unpowered")
	if player != null and ctl._switches.size() == 1 and ctl._walls.size() == 1:
		player.global_position = Vector2(7.5 * 40.0, 16.0 * 40.0)
		player.velocity = Vector2.ZERO
		var t: int = 0
		while t < 50 and not ctl._walls[0].powered:
			await _frames(1)
			t += 1
		_ok(ctl._switches[0].pressed and ctl._walls[0].powered, "stepping on X in the actual level powers its W", "pressed=%s powered=%s t=%d" % [str(ctl._switches[0].pressed), str(ctl._walls[0].powered), t])
		var old_size: int = ctl._walls.size()
		ctl._handle_hit("test_probe")
		await _frames(2)
		_ok(ctl.hits == 1 and ctl._walls.size() == old_size and not ctl._walls[0].powered and not ctl._switches[0].pressed and is_zero_approx(ctl._walls[0].get_wall_offset()), "a hit resets the pressed switch and parks the linked wall again", "hits=%d powered=%s pressed=%s offset=%0.1f elapsed=%0.2f grace=%0.2f player=%s" % [ctl.hits, str(ctl._walls[0].powered), str(ctl._switches[0].pressed), ctl._walls[0].get_wall_offset(), ctl._walls[0].elapsed, ctl._hit_grace_time, str(player.global_position)])
	ctl.queue_free()
	await process_frame
	await physics_frame
	await _frames(2)
	ctl = LevelController.new()
	root.add_child(ctl)
	await process_frame
	loaded = ctl.load_level("res://levels/level_06.txt", 5, "怪奇屋顶大集合", 2)
	await _frames(4)
	_ok(loaded and ctl._enemies.size() == 3 and ctl.last_warnings.is_empty(), "level 6 instantiates three critters cleanly")
	if loaded and ctl._enemies.size() == 3 and ctl.player != null:
		var kinds: Array[String] = []
		for enemy in ctl._enemies:
			kinds.append(str(enemy.kind))
		_ok(kinds.has("crawler") and kinds.has("hopper") and kinds.has("flyer"), "level 6 includes all three critter archetypes", str(kinds))
		# Find the crawler and fall onto its actual current position.
		var crawler: TrickEnemy = null
		for enemy in ctl._enemies:
			if enemy.kind == "crawler":
				crawler = enemy
				break
		if crawler != null:
			var p2: OopiPlayer = ctl.player
			p2.global_position = Vector2(crawler.global_position.x, crawler.global_position.y - 95.0)
			p2.velocity = Vector2.ZERO
			var stomped: bool = false
			var t2: int = 0
			while t2 < 90 and not stomped:
				await _frames(1)
				t2 += 1
				stomped = crawler.dead
			_ok(stomped and not crawler.visible and ctl.hits == 0, "stomping the level-6 crawler kills only the critter and does not count as a hit", "stomped=%s hits=%d" % [str(stomped), ctl.hits])
			_ok(p2.velocity.y < 0.0 or not p2.is_on_floor(), "the stomp returned the live player upward")
			ctl._handle_hit("test_reset")
			await _frames(2)
			_ok(not crawler.dead and crawler.visible and crawler.position.distance_to(crawler.base_position) < 5.0, "a respawn/hit restores a stomped critter to its home position")
	ctl.queue_free()
	await process_frame
	await physics_frame
