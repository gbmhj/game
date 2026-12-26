extends Area2D
class_name PulseBeam
## L — a horizontal rhythm beam.  Its cycle is OFF → WARNING → ON; only the
## bright ON phase hurts.  Off-phase beams are harmless and dim, so the player
## can read the pulse without trial and error.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

@export_range(0.2, 2.0, 0.05) var off_time: float = 0.85
@export_range(0.05, 0.8, 0.01) var warning_time: float = 0.30
@export_range(0.2, 2.0, 0.05) var on_time: float = 0.65
@export_range(0.0, 5.0, 0.05) var phase_offset: float = 0.0

var player: CharacterBody2D = null
var active: bool = true
var elapsed: float = 0.0
var sprite: Sprite2D
var _was_on: bool = false


func setup(cell_origin: Vector2) -> void:
	position = cell_origin + Vector2(20.0, 20.0)


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36.0, 14.0)
	var shape := CollisionShape2D.new()
	shape.name = "BeamHazard"
	shape.shape = rect
	add_child(shape)
	sprite = Sprite2D.new()
	sprite.name = "BeamArt"
	sprite.texture = load("res://assets/art/tiles/pulse_beam.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 3
	add_child(sprite)


func _cycle_time() -> float:
	return off_time + warning_time + on_time


func _phase() -> float:
	return fposmod(elapsed + phase_offset, _cycle_time())


func is_dangerous() -> bool:
	if not active:
		return false
	var p: float = _phase()
	return p >= off_time + warning_time


func _physics_process(delta: float) -> void:
	if not active or not monitoring:
		return
	elapsed += delta
	var p: float = _phase()
	var danger: bool = p >= off_time + warning_time
	if p < off_time:
		sprite.modulate = Color(0.38, 0.63, 0.78, 0.34)
	elif p < off_time + warning_time:
		var flash: float = 0.45 + 0.4 * (0.5 + 0.5 * sin(elapsed * 55.0))
		sprite.modulate = Color(1.0, 0.85, 0.58, flash)
	else:
		sprite.modulate = Color.WHITE
	if danger:
		for body in get_overlapping_bodies():
			if body == player and body is CharacterBody2D:
				hazard_touched.emit(body, "pulse_beam")
				break
	_was_on = danger


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	elapsed = 0.0
	_was_on = false
	if sprite != null:
		sprite.modulate = Color(0.38, 0.63, 0.78, 0.34)
	set_deferred("monitoring", active)
