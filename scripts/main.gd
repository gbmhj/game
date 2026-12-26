extends Node2D
## 游戏外壳：标题页、六关流程、暂停菜单、键盘/鼠标菜单、音频反馈。
## 没有存档文件；“继续游戏”在本次运行中保留进度和从暂停返回时的当前局面。

const LEVELS: Array = [
	{
		"path": "res://levels/level_01.txt",
		"title": "屋顶试跳",
		"theme": 1,
	},
	{
		"path": "res://levels/level_02.txt",
		"title": "道岔冲刺",
		"theme": 2,
	},
	{
		"path": "res://levels/level_03.txt",
		"title": "刺球花招",
		"theme": 1,
	},
	{
		"path": "res://levels/level_04.txt",
		"title": "弹簧与落锤",
		"theme": 2,
	},
	{
		"path": "res://levels/level_05.txt",
		"title": "光束捉迷藏",
		"theme": 1,
	},
	{
		"path": "res://levels/level_06.txt",
		"title": "怪奇屋顶大集合",
		"theme": 2,
	},
]
const MUSIC_PATH: String = "res://assets/audio/music/level1.mp3"
const MUSIC_BASE_DB: float = -4.0
const MUSIC_TRACKS: Dictionary = {
	"title": {"path": "res://assets/audio/music/title.wav", "volume_db": 0.0},
	"theme1": {"path": "res://assets/audio/music/theme_rooftop.wav", "volume_db": -1.0},
	"theme2": {"path": "res://assets/audio/music/theme_switchyard.wav", "volume_db": -1.0},
	"results": {"path": "res://assets/audio/music/results.wav", "volume_db": -1.0},
}
const SFX: Dictionary = {
	"jump": {"path": "res://assets/audio/sfx/jump.wav", "volume_db": -8.0},
	"double_jump": {"path": "res://assets/audio/sfx/double_jump.wav", "volume_db": -7.0},
	"land": {"path": "res://assets/audio/sfx/land.wav", "volume_db": -12.0},
	"hurt": {"path": "res://assets/audio/sfx/hurt.wav", "volume_db": -5.0},
	"win": {"path": "res://assets/audio/sfx/win.wav", "volume_db": -4.0},
	"stomp": {"path": "res://assets/audio/sfx/stomp.wav", "volume_db": -5.0},
	"wall_clamp": {"path": "res://assets/audio/sfx/wall_clamp.wav", "volume_db": -4.0},
	"spike_ball": {"path": "res://assets/audio/sfx/spike_ball.wav", "volume_db": -5.0},
	"spike_pop": {"path": "res://assets/audio/sfx/spike_pop.wav", "volume_db": -4.0},
	"drop_smash": {"path": "res://assets/audio/sfx/drop_smash.wav", "volume_db": -3.0},
	"beam_zap": {"path": "res://assets/audio/sfx/beam_zap.wav", "volume_db": -5.0},
	"spike_hit": {"path": "res://assets/audio/sfx/spike_hit.wav", "volume_db": -4.0},
	"enemy_bump": {"path": "res://assets/audio/sfx/enemy_bump.wav", "volume_db": -5.0},
	"fall": {"path": "res://assets/audio/sfx/fall.wav", "volume_db": -7.0},
}
const CLEAR_REVEAL_DELAY: float = 0.62
const SILENCE_DB: float = -80.0

var _level: LevelController
var _editor: LevelEditor
var _hud: GameHud
var _title_screen: JumpTitleScreen
var _level_index: int = 0
var _has_run: bool = false
var _resumable: bool = false
var _continue_index: int = 0
var _best_times: Array[float] = []
var _cleared_flags: Array[bool] = []
var _is_paused: bool = false
var _music_player: AudioStreamPlayer
var _sfx_players: Dictionary = {}
var _music_key: String = ""
var _settings: JumpSettingsStore
var _custom_levels: Array[Dictionary] = []
var _clear_pending: bool = false
var _clear_pending_time: float = 0.0
var _pending_clear: Dictionary = {}
var _started: bool = false
var _closing: bool = false


func _ready() -> void:
	# Closing the window waits for the mixer to release silent streams; this
	# keeps a normal quit free of "resources still in use" diagnostics.
	get_tree().auto_accept_quit = false
	_level = get_node_or_null("Level") as LevelController
	_editor = get_node_or_null("Editor") as LevelEditor
	_hud = get_node_or_null("HUD") as GameHud
	_title_screen = get_node_or_null("TitleScreen") as JumpTitleScreen
	if _level == null or _editor == null or _hud == null or _title_screen == null:
		push_error("jump 主场景缺少 Level、Editor、HUD 或 TitleScreen 节点。")
		return
	for i in range(LEVELS.size()):
		_best_times.append(-1.0)
		_cleared_flags.append(false)
	_settings = JumpSettingsStore.new()
	_refresh_custom_levels()
	_level.level_count = _entry_count()
	_editor.bind(_level)
	_hud.bind(_level, _editor)
	_level.cleared.connect(_on_level_cleared)
	_level.player_hit.connect(_on_player_hit)
	_level.player_jumped.connect(_on_player_jumped)
	_level.player_landed.connect(_on_player_landed)
	_level.enemy_stomped.connect(_on_enemy_stomped)
	_level.notice.connect(_on_notice)
	_level.save_finished.connect(_on_save_finished)
	_level.custom_level_saved.connect(_on_custom_level_saved)
	_title_screen.start_requested.connect(_on_title_start_requested)
	_title_screen.continue_requested.connect(_on_title_continue_requested)
	_title_screen.level_requested.connect(_on_title_level_requested)
	_title_screen.custom_level_requested.connect(_on_title_custom_requested)
	_title_screen.settings_changed.connect(_on_settings_changed)
	_title_screen.back_requested.connect(_on_title_back_requested)
	_title_screen.quit_requested.connect(_request_quit)
	_setup_audio()
	_apply_audio_settings()
	_apply_display_mode()
	_show_title_screen()
	_started = true


func _setup_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Music"
	add_child(_music_player)

	for key in SFX:
		var info: Dictionary = SFX[key]
		var stream: AudioStream = _load_audio_stream(str(info["path"]))
		if stream == null:
			continue
		var player := AudioStreamPlayer.new()
		player.name = "Sfx_%s" % str(key)
		player.stream = stream
		player.volume_db = float(info["volume_db"])
		add_child(player)
		_sfx_players[key] = player


func _gain_db(volume: float) -> float:
	return linear_to_db(maxf(volume, 0.0001))


func _apply_audio_settings() -> void:
	if _settings == null:
		return
	if _music_player != null:
		var track_info: Dictionary = MUSIC_TRACKS.get(_music_key, {})
		var base_db: float = MUSIC_BASE_DB + float(track_info.get("volume_db", 0.0))
		_music_player.volume_db = SILENCE_DB if _settings.muted else base_db + _gain_db(_settings.music_volume)
	if _sfx_players.is_empty():
		return
	for key in SFX:
		var player: AudioStreamPlayer = _sfx_players.get(key) as AudioStreamPlayer
		if player == null:
			continue
		player.volume_db = SILENCE_DB if _settings.muted else float(SFX[key]["volume_db"]) + _gain_db(_settings.sfx_volume)


func _apply_display_mode() -> void:
	if _settings == null or DisplayServer.get_name() == "headless":
		return
	var mode: String = _settings.display_mode
	if mode == "fullscreen":
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif mode == "borderless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	else:
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _on_settings_changed(key: String, value: Variant) -> void:
	if _settings == null:
		_settings = JumpSettingsStore.new()
	if not _settings.set_value(key, value):
		return
	_settings.save_settings()
	_apply_audio_settings()
	if key == "display_mode":
		_apply_display_mode()


func _play_music(key: String) -> void:
	if _music_player == null or not MUSIC_TRACKS.has(key):
		return
	if _music_key == key and _music_player.stream != null and _music_player.playing:
		return
	var info: Dictionary = MUSIC_TRACKS[key]
	var stream: AudioStream = _load_audio_stream(str(info["path"]))
	if stream == null:
		return
	if stream is AudioStreamWAV:
		var wav_stream := stream as AudioStreamWAV
		wav_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav_stream.loop_begin = 0
		wav_stream.loop_end = int(round(wav_stream.get_length() * float(wav_stream.mix_rate)))
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_music_player.stream = stream
	_music_key = key
	_apply_audio_settings()
	_music_player.play()


func _exit_tree() -> void:
	_stop_audio()


func _stop_audio() -> void:
	# Release playbacks explicitly so quitting never leaves audio resources behind.
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	_music_key = ""
	for player in _sfx_players.values():
		if player != null:
			player.stop()
			player.stream = null


func _request_quit() -> void:
	if _closing:
		return
	_closing = true
	_stop_audio()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _closing:
		_request_quit()


func _load_audio_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var resource: Resource = load(path)
	if resource is AudioStream:
		return resource as AudioStream
	return null


func _play_sfx(key: String) -> void:
	var player: AudioStreamPlayer = _sfx_players.get(key) as AudioStreamPlayer
	if player != null and player.stream != null:
		player.play()


func _refresh_custom_levels() -> void:
	_custom_levels = JumpLevelLibrary.list_custom_levels()
	var total: int = _entry_count()
	while _best_times.size() < total:
		_best_times.append(-1.0)
	while _cleared_flags.size() < total:
		_cleared_flags.append(false)


func _entry_count() -> int:
	return LEVELS.size() + _custom_levels.size()


func _entry_info(index: int) -> Dictionary:
	if index >= 0 and index < LEVELS.size():
		return LEVELS[index]
	var custom_index: int = index - LEVELS.size()
	if custom_index >= 0 and custom_index < _custom_levels.size():
		return _custom_levels[custom_index]
	return {}


func _theme_track_for_index(index: int) -> String:
	var info: Dictionary = _entry_info(index)
	return "theme2" if int(info.get("theme", 1)) == 2 else "theme1"


func _title_level_info() -> Array[Dictionary]:
	var info: Array[Dictionary] = []
	for i in range(LEVELS.size()):
		info.append({
			"title": str(LEVELS[i]["title"]),
			"cleared": _cleared_flags[i],
			"best": _best_times[i],
		})
	return info


func _show_title_screen() -> void:
	_is_paused = false
	_clear_pending = false
	_clear_pending_time = 0.0
	_pending_clear.clear()
	_refresh_custom_levels()
	if _hud != null:
		_hud.hide_pause()
		_hud.hide_clear()
		_hud.clear_toast()
		_hud.visible = false
	if _level != null:
		_level.process_mode = Node.PROCESS_MODE_DISABLED
		if _level.player != null:
			_level.player.set_controls_enabled(false)
	_title_screen.bind_settings(_settings)
	_title_screen.show_main(_has_run, _title_level_info(), _custom_levels)
	_play_music("title")


func _on_title_start_requested() -> void:
	_has_run = true
	_resumable = false
	_continue_index = 0
	_start_level(0, "抵达终点旗。什么都别信。")


func _on_title_continue_requested() -> void:
	if not _has_run:
		return
	if _resumable and _level.player != null and _hud.clear_visible == false:
		_resume_suspended_game()
	else:
		_start_level(wrapi(_continue_index, 0, _entry_count()), "")


func _on_title_level_requested(index: int) -> void:
	if index < 0 or index >= LEVELS.size():
		return
	_has_run = true
	_resumable = false
	_continue_index = index
	_start_level(index, "")


func _on_title_custom_requested(custom_index: int) -> void:
	if custom_index < 0 or custom_index >= _custom_levels.size():
		return
	_has_run = true
	_resumable = false
	var global_index: int = LEVELS.size() + custom_index
	_continue_index = global_index
	_start_level(global_index, "")


func _on_title_back_requested() -> void:
	_refresh_custom_levels()
	_title_screen.show_main(_has_run, _title_level_info(), _custom_levels)


func _resume_suspended_game() -> void:
	_title_screen.hide_title()
	_hud.visible = true
	_level.process_mode = Node.PROCESS_MODE_INHERIT
	if _level.player != null:
		_level.player.set_controls_enabled(true)
	_is_paused = false
	_hud.clear_toast()
	_play_music(_theme_track_for_index(_level_index))


func _start_level(index: int, intro_text: String) -> void:
	if _editor != null and _editor.active:
		_editor.set_editing(false)
		if _editor.active:
			_title_screen.show_main(_has_run, _title_level_info())
			return
	_resumable = false
	if _load_level_index(index):
		_continue_index = _level_index
		if not intro_text.is_empty():
			_hud.toast(intro_text, 3.6)


func _load_level_index(index: int) -> bool:
	if _entry_count() == 0:
		return false
	var target: int = wrapi(index, 0, _entry_count())
	if _editor != null and _editor.active:
		_editor.set_editing(false)
		if _editor.active:
			return false
	if _title_screen != null:
		_title_screen.hide_title()
	_clear_pending = false
	_clear_pending_time = 0.0
	_pending_clear.clear()
	_hud.visible = true
	_hud.hide_pause()
	_is_paused = false
	if _level.process_mode == Node.PROCESS_MODE_DISABLED:
		_level.process_mode = Node.PROCESS_MODE_INHERIT
	var info: Dictionary = _entry_info(target)
	_level.level_count = _entry_count()
	var ok: bool = _level.load_level(
		str(info["path"]),
		target,
		str(info["title"]),
		int(info["theme"])
	)
	if not ok:
		_report_load_failure()
		return false
	_level_index = target
	_has_run = true
	_play_music(_theme_track_for_index(target))
	_hud.hide_clear()
	_hud.clear_toast()
	if not _level.last_warnings.is_empty():
		_hud.toast("关卡已载入，但有 %d 条警告，请查看控制台。" % _level.last_warnings.size(), 3.0)
	return true


func _report_load_failure() -> void:
	if _level.last_errors.is_empty():
		_hud.toast("关卡载入失败，请检查文本文件。", 3.6)
	else:
		_hud.toast("关卡载入失败：%s" % _level.last_errors[0], 4.2)


func _restart_current() -> void:
	if _editor.active or _title_screen.visible:
		return
	if _level_index < 0 or _level_index >= _entry_count():
		return
	# R 始终重新读取纯文本，所以手改后不必重启游戏。
	if _load_level_index(_level_index):
		_hud.toast("已从文本文件重新载入关卡。", 2.0)


func _cycle_level() -> void:
	if _entry_count() == 0:
		return
	if _level_index < LEVELS.size():
		_load_level_index((_level_index + 1) % LEVELS.size())
	elif not _custom_levels.is_empty():
		var custom_index: int = _level_index - LEVELS.size()
		_load_level_index(LEVELS.size() + (custom_index + 1) % _custom_levels.size())


func _toggle_edit_mode() -> void:
	if _title_screen.visible or _hud.clear_visible or _is_paused or _clear_pending:
		return
	if _editor.active:
		_editor.set_editing(false)
		if not _editor.active:
			_hud.clear_toast()
	else:
		_editor.set_editing(true)
		if _editor.active:
			_hud.clear_toast()


func _open_pause_menu() -> void:
	if _title_screen.visible or _is_paused or _hud.clear_visible or _editor.active or _clear_pending:
		return
	_is_paused = true
	_level.process_mode = Node.PROCESS_MODE_DISABLED
	if _level.player != null:
		_level.player.set_controls_enabled(false)
	_hud.show_pause()


func _close_pause_menu() -> void:
	if not _is_paused:
		return
	_is_paused = false
	_hud.hide_pause()
	_level.process_mode = Node.PROCESS_MODE_INHERIT
	if _level.player != null and not _level.goal_reached:
		_level.player.set_controls_enabled(true)


func _activate_pause_choice() -> void:
	match _hud.pause_choice:
		0:
			_close_pause_menu()
		1:
			_return_to_title(true)
		2:
			_request_quit()


func _return_to_title(keep_resume: bool) -> void:
	# Pausing keeps the live level intact; “继续游戏” then resumes exactly there.
	_resumable = keep_resume and _level.player != null and not _level.goal_reached
	if _resumable:
		_continue_index = _level_index
	_has_run = true
	_show_title_screen()


func _activate_clear_choice() -> void:
	if not _hud.clear_visible:
		return
	if _hud.clear_choice == 1:
		_return_to_title(false)
	else:
		_advance_after_clear()


func _advance_after_clear() -> void:
	if not _hud.clear_visible:
		return
	if _level_index < LEVELS.size() - 1:
		_start_level(_level_index + 1, "")
	elif _level_index >= LEVELS.size() and _custom_levels.size() > 0:
		var custom_index: int = _level_index - LEVELS.size()
		if custom_index + 1 < _custom_levels.size():
			_start_level(_level_index + 1, "")
		else:
			_start_level(0, "")
	else:
		_start_level(0, "")


func _pause_choice_at(pos: Vector2) -> int:
	for i in range(3):
		if _hud.get_pause_button_rect(i).has_point(pos):
			return i
	return -1


func _clear_choice_at(pos: Vector2) -> int:
	for i in range(2):
		if _hud.get_clear_button_rect(i).has_point(pos):
			return i
	return -1


func _input(event: InputEvent) -> void:
	if _title_screen != null and _title_screen.visible:
		return
	if _clear_pending:
		return
	if _editor != null and _editor.active and event is InputEventKey:
		var editor_key := event as InputEventKey
		var editor_code: int = editor_key.keycode if editor_key.keycode != 0 else editor_key.physical_keycode
		if editor_key.pressed and not editor_key.echo and editor_code == KEY_ESCAPE:
			_editor.cancel_interaction()
			get_viewport().set_input_as_handled()
			return
	if _is_paused:
		if event is InputEventKey:
			var pause_key := event as InputEventKey
			if not pause_key.pressed or pause_key.echo:
				return
			match pause_key.keycode:
				KEY_UP, KEY_W:
					_hud.set_pause_choice(wrapi(_hud.pause_choice - 1, 0, 3))
					get_viewport().set_input_as_handled()
				KEY_DOWN, KEY_S:
					_hud.set_pause_choice(wrapi(_hud.pause_choice + 1, 0, 3))
					get_viewport().set_input_as_handled()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_activate_pause_choice()
					get_viewport().set_input_as_handled()
				KEY_ESCAPE, KEY_P:
					_close_pause_menu()
					get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			var pause_motion := event as InputEventMouseMotion
			var hover: int = _pause_choice_at(pause_motion.position)
			if hover >= 0:
				_hud.set_pause_choice(hover)
		elif event is InputEventMouseButton:
			var pause_click := event as InputEventMouseButton
			if pause_click.pressed and pause_click.button_index == MOUSE_BUTTON_LEFT:
				var clicked: int = _pause_choice_at(pause_click.position)
				if clicked >= 0:
					_hud.set_pause_choice(clicked)
					_activate_pause_choice()
					get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		if _hud.clear_visible:
			var clear_motion := event as InputEventMouseMotion
			for i in range(2):
				if _hud.get_clear_button_rect(i).has_point(clear_motion.position):
					_hud.set_clear_choice(i)
		return
	if event is InputEventMouseButton:
		if _hud.clear_visible:
			var clear_click := event as InputEventMouseButton
			if clear_click.pressed and clear_click.button_index == MOUSE_BUTTON_LEFT:
				var selected: int = _clear_choice_at(clear_click.position)
				if selected >= 0:
					_hud.set_clear_choice(selected)
					_activate_clear_choice()
					get_viewport().set_input_as_handled()
		return

	if _hud.clear_visible:
		if event is InputEventKey:
			var clear_key := event as InputEventKey
			if not clear_key.pressed or clear_key.echo:
				return
			if clear_key.ctrl_pressed or clear_key.alt_pressed or clear_key.meta_pressed:
				return
			match clear_key.keycode:
				KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
					_hud.set_clear_choice(1 - _hud.clear_choice)
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					_activate_clear_choice()
				KEY_ESCAPE:
					_hud.set_clear_choice(1)
					_activate_clear_choice()
				KEY_R:
					_restart_current()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		if key_event.ctrl_pressed or key_event.alt_pressed or key_event.meta_pressed:
			return
		match key_event.keycode:
			KEY_ESCAPE, KEY_P:
				_open_pause_menu()
				get_viewport().set_input_as_handled()
			KEY_E:
				_toggle_edit_mode()
				get_viewport().set_input_as_handled()
			KEY_R:
				_restart_current()
				get_viewport().set_input_as_handled()
			KEY_TAB:
				_cycle_level()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _clear_pending:
		_clear_pending_time -= delta
		if _clear_pending_time <= 0.0:
			_reveal_clear_result()


func _on_level_cleared() -> void:
	if _hud.clear_visible or _clear_pending:
		return
	_cleared_flags[_level_index] = true
	var best: float = _best_times[_level_index]
	if best < 0.0 or _level.session_time < best:
		_best_times[_level_index] = _level.session_time
	_resumable = false
	var is_custom: bool = _level_index >= LEVELS.size()
	var is_final: bool = _level_index == LEVELS.size() - 1
	if is_custom:
		var custom_index: int = _level_index - LEVELS.size()
		_continue_index = (LEVELS.size() + (custom_index + 1) % _custom_levels.size()) if not _custom_levels.is_empty() else 0
	else:
		_continue_index = (_level_index + 1) % LEVELS.size()
	var saves: int = _level.hits
	var attempts: int = saves + 1
	var message: String = "O 踉跄过关！"
	if is_custom:
		message = "自定义关卡完成！O 一次都没重来。" if saves == 0 else "自定义关卡完成！O 的手艺不错。"
	elif is_final:
		message = "六段冒险全部通关——O 势不可挡！"
	elif saves == 0:
		message = "完美通关！O 一次都没重来。"
	_pending_clear = {
		"time": _level.session_time,
		"attempts": attempts,
		"saves": saves,
		"title": _level.current_title,
		"message": message,
		"action": "Enter 再来一次" if is_final else "Enter 下一关",
		"primary_label": "再玩一轮" if is_final else "下一关",
	}
	_clear_pending = true
	_clear_pending_time = CLEAR_REVEAL_DELAY
	_play_sfx("win")


func _reveal_clear_result() -> void:
	if not _clear_pending or _pending_clear.is_empty():
		return
	_clear_pending = false
	_clear_pending_time = 0.0
	_hud.show_clear(_pending_clear.duplicate())
	_pending_clear.clear()
	_play_music("results")


func _on_player_hit(reason: String) -> void:
	_play_sfx(_hit_sfx_for(reason))
	_hud.flash_damage()
	if reason == "fall":
		_hud.toast("O 掉出世界了！", 1.5)


func _hit_sfx_for(reason: String) -> String:
	match reason:
		"fall":
			return "fall"
		"moving_wall":
			return "wall_clamp"
		"spike_ball":
			return "spike_ball"
		"grow_spike":
			return "spike_pop"
		"fixed_spike", "rising_spike":
			return "spike_hit"
		"drop_press":
			return "drop_smash"
		"pulse_beam":
			return "beam_zap"
		_:
			if reason.begins_with("enemy_"):
				return "enemy_bump"
			return "hurt"


func _on_player_jumped(is_double: bool) -> void:
	_play_sfx("double_jump" if is_double else "jump")


func _on_player_landed() -> void:
	_play_sfx("land")


func _on_enemy_stomped(_kind: String) -> void:
	_play_sfx("stomp")


func _on_notice(text: String) -> void:
	_hud.toast(text)


func _on_save_finished(ok: bool, message: String) -> void:
	_hud.toast(message, 2.2 if ok else 3.4)


func _on_custom_level_saved(path: String, title: String, theme: int) -> void:
	_refresh_custom_levels()
	for i in range(_custom_levels.size()):
		if str(_custom_levels[i].get("path", "")) == path:
			_level_index = LEVELS.size() + i
			_continue_index = _level_index
			_level.level_count = _entry_count()
			_level.current_index = _level_index
			return
	# The loader already announced the save; keep a friendly fallback just in case
	# the custom directory changed between writing and refreshing the library.
	_hud.toast("已保存自定义关卡：%s" % title, 2.2)
