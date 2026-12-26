extends CharacterBody2D
class_name OopiPlayer
## Oopi's platforming controller: one ground/coyote jump and exactly one
## airborne double jump.  The player node's origin is the feet.

signal jumped(is_double: bool)
signal landed(impact_speed: float)
signal fell_out(reason: String)
signal footstep

@export_group("Movement")
@export var move_speed: float = 340.0
@export var ground_acceleration: float = 4200.0
@export var air_acceleration: float = 1150.0
@export var ground_friction: float = 5000.0
@export var air_friction: float = 240.0
@export_group("Jump")
@export var jump_velocity: float = -450.0
@export var double_jump_velocity: float = -420.0
@export_range(0, 3, 1) var max_air_jumps: int = 1
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.10
@export_range(0.0, 0.3, 0.01) var jump_buffer_time: float = 0.12
@export_group("Gravity")
@export var rise_gravity: float = 1320.0
@export var fall_gravity: float = 1740.0
@export var jump_cut_extra_gravity: float = 2300.0
@export var max_fall_speed: float = 760.0

@export_group("World")
@export var fall_out_y: float = 765.0

const FRAME_COUNTS := {
	"idle": 8,
	"run": 8,
	"jump": 2,
	"fall": 2,
}
const ANIM_FPS := {
	"idle": 6.0,
	"run": 13.0,
	"jump": 8.0,
	"fall": 8.0,
}

var controls_enabled: bool = true
var editing_locked: bool = false
var jumps_used: int = 0
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var current_anim: String = "idle"
var anim_time: float = 0.0
var last_frame: int = -1
var _was_on_floor: bool = false
var _squash_tween: Tween
var bounce_lock_timer: float = 0.0

var sprite: Sprite2D
var _frames: Dictionary = {}


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 4.0
	floor_stop_on_slope = true
	floor_max_angle = deg_to_rad(46.0)

	sprite = get_node_or_null("OopiSprite") as Sprite2D
	if sprite == null:
		sprite = Sprite2D.new()
		sprite.name = "OopiSprite"
		add_child(sprite)
	sprite.position = Vector2(0.0, -18.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 6
	if get_node_or_null("Collision") == null:
		var body_shape := CollisionShape2D.new()
		body_shape.name = "Collision"
		var rect := RectangleShape2D.new()
		rect.size = Vector2(34.0, 38.0)
		body_shape.shape = rect
		body_shape.position = Vector2(0.0, -19.0)
		add_child(body_shape)

	for anim_name in ["idle", "run", "jump", "fall"]:
		var list: Array[Texture2D] = []
		for i in range(int(FRAME_COUNTS[anim_name])):
			list.append(load("res://assets/art/characters/oopi_%s_%02d.png" % [anim_name, i]))
		_frames[anim_name] = list
	_apply_frame(true)


func set_controls_enabled(value: bool) -> void:
	controls_enabled = value
	if not value:
		jump_buffer_timer = 0.0


func set_editing_locked(value: bool) -> void:
	editing_locked = value
	set_physics_process(not value)
	visible = not value
	if value:
		velocity = Vector2.ZERO
		jump_buffer_timer = 0.0
		coyote_timer = 0.0


func respawn(at: Vector2) -> void:
	global_position = at
	velocity = Vector2.ZERO
	jumps_used = 0
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	bounce_lock_timer = 0.0
	_was_on_floor = false
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	if sprite != null:
		sprite.scale = Vector2.ONE
	current_anim = "idle" if not controls_enabled else "fall"
	anim_time = 0.0
	_apply_frame(true)


func grant_landing_reset() -> void:
	jumps_used = 0
	coyote_timer = coyote_time


func bounce(upward_speed: float) -> void:
	## Gives the player an upward launch from a bounce pad or a stomp.  During
	## the short lock the jump-cut gravity is skipped, so releasing SPACE does
	## not accidentally turn a full bounce into a tiny hop.
	velocity.y = upward_speed
	bounce_lock_timer = 0.40
	jump_buffer_timer = 0.0


func _physics_process(delta: float) -> void:
	var grounded_at_start: bool = is_on_floor()
	var was_grounded: bool = _was_on_floor

	if grounded_at_start:
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)

	var move_input: float = 0.0
	if controls_enabled:
		move_input = Input.get_axis("move_left", "move_right")
		if Input.is_action_just_pressed("jump"):
			jump_buffer_timer = jump_buffer_time
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
	bounce_lock_timer = maxf(0.0, bounce_lock_timer - delta)

	var target_speed: float = move_input * move_speed
	if absf(target_speed) > 0.01:
		var accel: float = ground_acceleration if grounded_at_start else air_acceleration
		velocity.x = move_toward(velocity.x, target_speed, accel * delta)
	else:
		var friction: float = ground_friction if grounded_at_start else air_friction
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)

	# Gravity: rising is lighter than falling, which keeps taps readable.
	var gravity: float = rise_gravity if velocity.y <= 0.0 else fall_gravity
	velocity.y = minf(velocity.y + gravity * delta, max_fall_speed)

	# Releasing jump while rising gives a short hop.  Holding gives the full arc.
	if bounce_lock_timer <= 0.0 and (not controls_enabled or not Input.is_action_pressed("jump")):
		if velocity.y < 0.0:
			velocity.y = minf(velocity.y + jump_cut_extra_gravity * delta, 0.0)

	# A jump buffered just before landing (or while coyote time is live) is
	# consumed as the ground jump, never as a free extra air jump.
	if jump_buffer_timer > 0.0:
		if grounded_at_start or coyote_timer > 0.0:
			velocity.y = jump_velocity
			jumps_used = 1
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			jumped.emit(false)
		else:
			if jumps_used == 0:
				jumps_used = 1
			if jumps_used < 1 + max_air_jumps:
				velocity.y = double_jump_velocity
				jumps_used += 1
				jump_buffer_timer = 0.0
				jumped.emit(true)

	# Walking off a ledge spends the ground jump.  Coyote time still allows a
	# ground jump during its tiny window, followed by one air jump.
	if not grounded_at_start and coyote_timer <= 0.0 and jumps_used == 0:
		jumps_used = 1

	var pre_move_falling_speed: float = velocity.y
	move_and_slide()

	var grounded_after: bool = is_on_floor()
	if grounded_after and not was_grounded:
		jumps_used = 0
		if pre_move_falling_speed > 55.0:
			landed.emit(pre_move_falling_speed)
			_play_landing_squash()

	_was_on_floor = grounded_after
	_update_animation(delta, move_input)

	if global_position.y > fall_out_y:
		fell_out.emit("fall")


func _play_landing_squash() -> void:
	# A quick stretch-and-settle on the real character sprite.  It is purely
	# visual: the collision box never changes and the feet stay planted.
	if sprite == null:
		return
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	sprite.scale = Vector2(1.18, 0.80)
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_BACK)
	_squash_tween.set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(sprite, "scale", Vector2.ONE, 0.16)


func _update_animation(delta: float, move_input: float) -> void:
	var desired: String = current_anim
	if not controls_enabled:
		desired = "idle" if is_on_floor() else "fall"
	elif not is_on_floor() and velocity.y < -35.0:
		desired = "jump"
	elif not is_on_floor():
		desired = "fall"
	elif absf(velocity.x) > 24.0 or absf(move_input) > 0.01:
		desired = "run"
	else:
		desired = "idle"

	if desired != current_anim:
		current_anim = desired
		anim_time = 0.0
		last_frame = -1
	anim_time += delta
	_apply_frame(false)

	if move_input < -0.01:
		sprite.flip_h = true
	elif move_input > 0.01:
		sprite.flip_h = false


func _apply_frame(force: bool) -> void:
	var frames: Array = _frames.get(current_anim, [])
	if frames.is_empty():
		return
	var fps: float = float(ANIM_FPS.get(current_anim, 8.0))
	var frame_index: int = int(anim_time * fps) % frames.size()
	if force or frame_index != last_frame:
		sprite.texture = frames[frame_index]
		last_frame = frame_index
