extends Area2D
class_name SpikeBall
## O — a fixed, slowly spinning spiked ball.  It is never solid: brushing it
## from any direction is a hazard, and it cannot be stood on or pushed.

signal hazard_touched(body: Node2D, reason: String)
signal trap_triggered(kind: String)

@export var radius: float = 15.0
@export var spin_speed: float = 0.9

var player: CharacterBody2D = null
var active: bool = true
var sprite: Sprite2D
var _shape: CollisionShape2D


func setup(cell_origin: Vector2) -> void:
	position = cell_origin + Vector2(20.0, 20.0)


func set_player(value: CharacterBody2D) -> void:
	player = value


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var circle := CircleShape2D.new()
	circle.radius = radius
	_shape = CollisionShape2D.new()
	_shape.name = "SpikeCircle"
	_shape.shape = circle
	add_child(_shape)
	sprite = Sprite2D.new()
	sprite.name = "SpikeBallArt"
	sprite.texture = load("res://assets/art/tiles/spike_ball.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 3
	add_child(sprite)


func _physics_process(delta: float) -> void:
	if not active or not monitoring:
		return
	sprite.rotation += spin_speed * delta
	for body in get_overlapping_bodies():
		if body == player and body is CharacterBody2D:
			hazard_touched.emit(body, "spike_ball")
			break


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	# The ball never moves or changes state; the level resets the player.
	pass
