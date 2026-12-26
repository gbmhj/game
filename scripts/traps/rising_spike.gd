extends Area2D
class_name RisingSpike
## S — a telegraphed, reusable floor spike.
##
## RETRACTED -> WARNING -> RISING -> HOLDING -> RETRACTING -> REARMING.
## Only HOLDING has a live damage area.  The full cycle repeats until reset.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

enum State { RETRACTED, WARNING, RISING, HOLDING, RETRACTING, REARMING }

@export var trigger_distance: float = 72.0
@export var vertical_window: float = 56.0
@export var warning_time: float = 0.11
@export var rise_time: float = 0.11
@export var hold_time: float = 0.85
@export var retract_time: float = 0.16
@export var rearm_time: float = 0.20
@export_range(0.01, 0.5) var retract_scale: float = 0.15

var state: int = State.RETRACTED
var state_time: float = 0.0
var active: bool = true
var player: Node2D = null

var visual: Node2D
var sprite: Sprite2D
var alert_sprite: Sprite2D
var collision_shape: CollisionShape2D


func setup(cell_origin: Vector2) -> void:
	# Local origin sits at the bottom centre of the 40x40 cell.
	position = cell_origin + Vector2(20.0, 40.0)


func set_player(value: Node2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = false
	monitorable = false

	visual = Node2D.new()
	visual.name = "Visual"
	add_child(visual)
	visual.scale = Vector2(1.0, retract_scale)

	sprite = Sprite2D.new()
	sprite.name = "Spike"
	sprite.texture = load("res://assets/art/tiles/spike.png")
	sprite.position = Vector2(0.0, -20.0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visual.add_child(sprite)

	alert_sprite = Sprite2D.new()
	alert_sprite.name = "WarningAlert"
	alert_sprite.texture = load("res://assets/art/ui/alert.png")
	alert_sprite.position = Vector2(0.0, -52.0)
	alert_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	alert_sprite.visible = false
	add_child(alert_sprite)

	var shape := RectangleShape2D.new()
	shape.size = Vector2(30.0, 32.0)
	collision_shape = CollisionShape2D.new()
	collision_shape.name = "DamageShape"
	collision_shape.shape = shape
	collision_shape.position = Vector2(0.0, -18.0)
	collision_shape.disabled = true
	add_child(collision_shape)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if not active:
		return

	state_time += delta
	match state:
		State.RETRACTED:
			alert_sprite.visible = false
			_set_height(retract_scale)
			if _player_within_trigger():
				_enter(State.WARNING)
				trap_triggered.emit("rising_spike")
		State.WARNING:
			var u: float = clampf(state_time / warning_time, 0.0, 1.0)
			_set_height(lerpf(retract_scale, 0.32, u))
			alert_sprite.visible = true
			alert_sprite.modulate = Color(1.0, 1.0, 1.0, 0.62 + 0.38 * absf(sin(state_time * 38.0)))
			if state_time >= warning_time:
				_enter(State.RISING)
		State.RISING:
			var u: float = clampf(state_time / rise_time, 0.0, 1.0)
			_set_height(lerpf(0.32, 1.0, u))
			alert_sprite.visible = true
			alert_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0 - 0.35 * u)
			if state_time >= rise_time:
				_enter(State.HOLDING)
		State.HOLDING:
			alert_sprite.visible = false
			_set_height(1.0)
			_check_overlapping_bodies()
			if state_time >= hold_time:
				_enter(State.RETRACTING)
		State.RETRACTING:
			var u: float = clampf(state_time / retract_time, 0.0, 1.0)
			_set_height(lerpf(1.0, retract_scale, u))
			if state_time >= retract_time:
				_enter(State.REARMING)
		State.REARMING:
			_set_height(retract_scale)
			if state_time >= rearm_time:
				_enter(State.RETRACTED)


func _set_height(value: float) -> void:
	visual.scale = Vector2(1.0, value)


func _player_within_trigger() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	var foot: Vector2 = player.global_position
	return absf(foot.x - global_position.x) <= trigger_distance \
		and absf(foot.y - global_position.y) <= vertical_window


func _enter(new_state: int) -> void:
	if state == State.HOLDING and new_state != State.HOLDING:
		_disable_damage()
	state = new_state
	state_time = 0.0
	match new_state:
		State.RETRACTED:
			alert_sprite.visible = false
			_set_height(retract_scale)
		State.WARNING:
			alert_sprite.visible = true
			alert_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
		State.RISING:
			alert_sprite.visible = true
		State.HOLDING:
			alert_sprite.visible = false
			_set_height(1.0)
			collision_shape.disabled = false
			set_deferred("monitoring", true)
		State.RETRACTING:
			alert_sprite.visible = false
		State.REARMING:
			alert_sprite.visible = false


func _disable_damage() -> void:
	if collision_shape != null:
		# Reset can be requested from another hazard's body_entered callback.
		# Shape changes are deferred so they never run while physics flushes.
		collision_shape.set_deferred("disabled", true)
	set_deferred("monitoring", false)


func _check_overlapping_bodies() -> void:
	if not monitoring or player == null or not is_instance_valid(player):
		return
	for body in get_overlapping_bodies():
		if body == player:
			hazard_touched.emit(body, "rising_spike")
			return


func _on_body_entered(body: Node2D) -> void:
	if active and state == State.HOLDING and body == player:
		hazard_touched.emit(body, "rising_spike")


func set_active(value: bool) -> void:
	active = value
	if not active:
		if alert_sprite != null:
			alert_sprite.visible = false
		_disable_damage()
	elif state == State.HOLDING and collision_shape != null:
		# Continue exactly where the edit pause interrupted the cycle.
		collision_shape.set_deferred("disabled", false)
		set_deferred("monitoring", true)


func reset() -> void:
	state = State.RETRACTED
	state_time = 0.0
	if alert_sprite != null:
		alert_sprite.visible = false
	if visual != null:
		_set_height(retract_scale)
	if collision_shape != null:
		_disable_damage()
