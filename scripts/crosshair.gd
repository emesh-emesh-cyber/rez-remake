extends Control

@export var crosshair_color: Color = Color(0.9, 0.95, 1.0, 0.9)
@export var gap: float = 7.0
@export var length: float = 5.0
@export var thickness: float = 2.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	draw_line(center + Vector2(-gap - length, 0), center + Vector2(-gap, 0), crosshair_color, thickness)
	draw_line(center + Vector2(gap, 0), center + Vector2(gap + length, 0), crosshair_color, thickness)
	draw_line(center + Vector2(0, -gap - length), center + Vector2(0, -gap), crosshair_color, thickness)
	draw_line(center + Vector2(0, gap), center + Vector2(0, gap + length), crosshair_color, thickness)
