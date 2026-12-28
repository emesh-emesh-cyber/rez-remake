extends Node3D

@export var peek_distance: float = 1.8
@export var telegraph_time: float = 0.7
@export var active_time: float = 2.5
var _base_pos: Vector3
var _timer: float = 0.0
var _state: int = 0 # 0=hidden, 1=telegraph, 2=exposed

func _ready() -> void:
	_base_pos = position
	_timer = randf_range(0.5, 3.0)

func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	match _state:
		0:
			_state = 1
			_timer = telegraph_time
			position = _base_pos + Vector3(0, peek_distance * 0.4, 0)
		1:
			_state = 2
			_timer = active_time
			position = _base_pos + Vector3(0, peek_distance, 0)
		2:
			_state = 0
			_timer = randf_range(2.5, 6.0)
			position = _base_pos
