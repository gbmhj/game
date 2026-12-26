extends Area2D
class_name GrowSpike
## V and the a-g rotation codes — a spike that starts at its normal size, warns, then transforms
## into a giant ten-times-larger form. The default resting sprite is the
## 40 px blade that older builds used as the expanded form; the new giant
## form is ten of those blades across (400 px). Both upright floor spikes
## and rotated ceiling stalactites use the same timing and reset rules. The
## root Area2D carries the orientation, so the warning wobble stays relative
## to the blade and the circular danger area turns with it.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

enum State { SMALL, WARNING, EXPANDING, EXPANDED, RETRACTING }

@export var trigger_radius: float = 240.0
@export var release_radius: float = 280.0
@export_range(0.05, 0.8, 0.01) var warning_time: float = 0.26
@export_range(0.03, 0.3, 0.01) var expand_time: float = 0.10
@export_range(0.05, 0.8, 0.01) var retract_time: float = 0.24
## Resting size relative to the 40 px art. 1.0 is now the normal-size blade.
@export_range(0.2, 2.0, 0.05) var small_scale: float = 1.0
## Size when fully transformed, relative to the same 40 px art. At the
## defaults this is 10.0 -> 400 px, exactly ten times the 40 px resting size.
@export_range(1.0, 20.0, 0.5) var expanded_scale: float = 10.0
## Damage radius at the 40 px resting size. It grows/shrinks with the art so
## the 400 px giant has a 170 px radius (ten times the normal 17 px).
@export var hit_radius: float = 17.0
## Orientation of the whole spike, in 45-degree steps. 180 degrees makes it
## hang upside down like a stalactite; it can also be set to any other step.
@export_range(0.0, 315.0, 45.0) var angle_degrees: float = 0.0

var player: CharacterBody2D = null
var state: int = State.SMALL
var state_time: float = 0.0
var active: bool = true
var sprite: Sprite2D
var _shape: CollisionShape2D
var _circle: CircleShape2D


func setup(cell_origin: Vector2, p_angle_degrees: float = 0.0) -> void:
	position = cell_origin + Vector2(20.0, 20.0)
	angle_degrees = fposmod(roundf(p_angle_degrees / 45.0) * 45.0, 360.0)
	rotation_degrees = angle_degrees


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_circle = CircleShape2D.new()
	_shape = CollisionShape2D.new()
	_shape.name = "GrowHitCircle"
	_shape.shape = _circle
	add_child(_shape)
	sprite = Sprite2D.new()
	sprite.name = "GrowSpikeArt"
	sprite.texture = load("res://assets/art/tiles/grow_spike.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 3
	add_child(sprite)
	_apply_scale(small_scale)


func _apply_scale(value: float) -> void:
	if sprite != null:
		sprite.scale = Vector2.ONE * value
	if _circle != null:
		# A single circle mirrors the round danger footprint at every size.
		_circle.radius = hit_radius * value / maxf(small_scale, 0.001)


func _distance_to_feet() -> float:
	if player == null:
		return INF
	return player.global_position.distance_to(global_position)


func _physics_process(delta: float) -> void:
	if not active or player == null or not monitoring:
		return
	state_time += delta
	match state:
		State.SMALL:
			sprite.modulate = Color.WHITE
			if _distance_to_feet() <= trigger_radius:
				_enter(State.WARNING)
		State.WARNING:
			# A visible telegraph: the normal-size blade flashes amber and wobbles.
			var pulse: float = 0.5 + 0.5 * sin(state_time * 42.0)
			sprite.modulate = Color(1.0, 0.66 + 0.3 * pulse, 0.48 + 0.3 * pulse)
			sprite.rotation = sin(state_time * 55.0) * 0.11
			if state_time >= warning_time:
				_enter(State.EXPANDING)
		State.EXPANDING:
			var t: float = clampf(state_time / expand_time, 0.0, 1.0)
			_apply_scale(lerpf(small_scale, expanded_scale, t))
			sprite.rotation = 0.0
			sprite.modulate = Color.WHITE
			if t >= 1.0:
				_enter(State.EXPANDED)
		State.EXPANDED:
			_apply_scale(expanded_scale)
			sprite.modulate = Color.WHITE
			for body in get_overlapping_bodies():
				if body == player and body is CharacterBody2D:
					hazard_touched.emit(body, "grow_spike")
					break
			if _distance_to_feet() > release_radius:
				_enter(State.RETRACTING)
		State.RETRACTING:
			var t: float = clampf(state_time / retract_time, 0.0, 1.0)
			_apply_scale(lerpf(expanded_scale, small_scale, t))
			if t >= 1.0:
				_enter(State.SMALL)


func _enter(next_state: int) -> void:
	state = next_state
	state_time = 0.0
	if next_state == State.WARNING:
		trap_triggered.emit("grow_spike")


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	state = State.SMALL
	state_time = 0.0
	if sprite != null:
		_apply_scale(small_scale)
		sprite.rotation = 0.0
		sprite.modulate = Color.WHITE
	set_deferred("monitoring", active)
