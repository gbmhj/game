extends Area2D
class_name TrickEnemy
## Three original-behaviour critters drawn with Kenney's CC0 character frames.
## crawler: ground patrol; hopper: telegraph → jump → land loop;
## flyer: sine-wave sweep with a gentle bob.  Latest rule: a falling player
## whose feet land on the top of a critter stomps it and gets a small bounce.
## Side/bottom contact still emits a hazard.  Reset restores all state.

signal hazard_touched(body: Node2D, reason: String)
signal stomped(kind: String)

@export_enum("crawler", "hopper", "flyer") var kind: String = "crawler"
@export var patrol_distance: float = 56.0
@export var speed: float = 55.0
@export var hop_velocity: float = -420.0
@export var hop_gravity: float = 1450.0
@export_range(0.15, 2.0, 0.05) var hop_interval: float = 0.78
@export var bob_amplitude: float = 8.0
@export var bob_speed: float = 3.0
@export var stomp_bounce: float = -340.0

const FRAME_COUNTS := {"crawler": 2, "hopper": 2, "flyer": 3}

var player: CharacterBody2D = null
var active: bool = true
var dead: bool = false
var base_position: Vector2 = Vector2.ZERO
var elapsed: float = 0.0
var sprite: Sprite2D
var _shape: CollisionShape2D
var _frames: Array[Texture2D] = []
var _airborne: bool = false
var _hop_clock: float = 0.0
var _hop_vy: float = 0.0
var _last_player_foot_y: float = -INF


func setup(cell_center: Vector2, p_kind: String) -> void:
	position = cell_center
	base_position = cell_center
	kind = p_kind
	match kind:
		"crawler":
			patrol_distance = 56.0
			speed = 55.0
		"hopper":
			patrol_distance = 0.0
			hop_interval = 0.78
		"flyer":
			patrol_distance = 58.0
			speed = 62.0
			bob_amplitude = 8.0
			bob_speed = 3.0


func set_player(value: CharacterBody2D) -> void:
	player = value


func set_patrol_distance(value: float) -> void:
	patrol_distance = clampf(value, 0.0, 96.0)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	var rect := RectangleShape2D.new()
	rect.size = Vector2(27.0, 26.0)
	_shape = CollisionShape2D.new()
	_shape.name = "CritterHurtbox"
	_shape.shape = rect
	add_child(_shape)
	sprite = Sprite2D.new()
	sprite.name = "CritterArt"
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 3
	add_child(sprite)
	var count: int = int(FRAME_COUNTS.get(kind, 2))
	for i in range(count):
		var path := "res://assets/art/characters/enemy_%s_%02d.png" % [kind, i]
		if ResourceLoader.exists(path):
			_frames.append(load(path))
	if not _frames.is_empty():
		sprite.texture = _frames[0]
	base_position = position


func _physics_process(delta: float) -> void:
	if not active or not monitoring:
		return
	if dead or player == null:
		_last_player_foot_y = player.global_position.y if player != null else -INF
		return
	elapsed += delta
	_update_motion(delta)
	_update_art()
	_check_player()
	_last_player_foot_y = player.global_position.y


func _update_motion(delta: float) -> void:
	match kind:
		"crawler":
			var radius: float = maxf(patrol_distance, 0.01)
			var phase: float = elapsed * speed / radius
			position.x = base_position.x + sin(phase) * patrol_distance
			sprite.flip_h = cos(phase) < -0.02
			position.y = base_position.y
		"flyer":
			var radius: float = maxf(patrol_distance, 0.01)
			var phase: float = elapsed * speed / radius
			position.x = base_position.x + sin(phase) * patrol_distance
			position.y = base_position.y + sin(elapsed * bob_speed) * bob_amplitude
			sprite.flip_h = cos(phase) < -0.02
		"hopper":
			position.x = base_position.x
			if _airborne:
				_hop_vy += hop_gravity * delta
				position.y += _hop_vy * delta
				if position.y >= base_position.y:
					position.y = base_position.y
					_hop_vy = 0.0
					_airborne = false
					_hop_clock = 0.0
			else:
				_hop_clock += delta
				position.y = base_position.y
				if _hop_clock >= hop_interval:
					_airborne = true
					_hop_vy = hop_velocity
					_hop_clock = 0.0


func _update_art() -> void:
	if _frames.is_empty():
		return
	var index: int = 0
	match kind:
		"crawler":
			index = int(elapsed * 8.0) % _frames.size()
		"flyer":
			index = int(elapsed * 12.0) % _frames.size()
		"hopper":
			# Mostly the round pose; the second pose flashes mid-hop.
			index = 1 if _airborne and _hop_vy < 40.0 else 0
			sprite.scale = Vector2(1.08, 0.90) if (not _airborne and _hop_clock > hop_interval * 0.72) else Vector2.ONE
	sprite.texture = _frames[index]


func _check_player() -> void:
	var dx: float = absf(player.global_position.x - global_position.x)
	var top: float = global_position.y - 15.0
	var foot_y: float = player.global_position.y
	# A stomp requires arriving from above while falling.  The previous foot
	# position prevents a side collision from being mistaken for a stomp.
	if dx <= 24.0 and player.velocity.y >= 0.0 and foot_y >= top - 1.0 \
			and foot_y <= top + 22.0 and _last_player_foot_y <= top + 4.0:
		_stomp()
		return
	for body in get_overlapping_bodies():
		if body == player and body is CharacterBody2D:
			hazard_touched.emit(body, "enemy_" + kind)
			break


func _stomp() -> void:
	dead = true
	visible = false
	# Direct shape changes are safe here: this runs in our own physics tick,
	# not inside an Area2D callback.  The level re-enables it on reset.
	_shape.set_deferred("disabled", true)
	player.bounce(stomp_bounce)
	stomped.emit(kind)


func set_active(value: bool) -> void:
	active = value
	set_deferred("monitoring", value)


func reset() -> void:
	dead = false
	visible = true
	elapsed = 0.0
	_airborne = false
	_hop_clock = 0.0
	_hop_vy = 0.0
	_last_player_foot_y = -INF
	position = base_position
	if sprite != null:
		sprite.flip_h = false
		sprite.scale = Vector2.ONE
		if not _frames.is_empty():
			sprite.texture = _frames[0]
	if _shape != null:
		_shape.set_deferred("disabled", false)
	set_deferred("monitoring", active)
