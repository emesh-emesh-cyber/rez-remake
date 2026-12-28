extends CharacterBody3D

@export var speed: float = 5.5
@export var wait_time_range: Vector2 = Vector2(1.0, 3.0)
var _points: Array[Vector3] = []
var _target: Vector3
var _wait_timer: float = 0.0

func _ready() -> void:
	var parent := get_parent()
	if parent and parent.has_node("DogWanderPoints"):
		for c in parent.get_node("DogWanderPoints").get_children():
			if c is Marker3D:
				_points.append(c.global_position)
	if _points.is_empty():
		_points.append(global_position)
	_pick_next()

func _physics_process(delta: float) -> void:
	if _wait_timer > 0.0:
		_wait_timer -= delta
		return
	var to_target := _target - global_position
	to_target.y = 0.0
	if to_target.length() < 1.0:
		_wait_timer = randf_range(wait_time_range.x, wait_time_range.y)
		_pick_next()
		return
	velocity = to_target.normalized() * speed
	move_and_slide()

func _pick_next() -> void:
	_target = _points[randi() % _points.size()]
