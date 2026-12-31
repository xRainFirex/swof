class_name DrawBox
extends Control
## One-off custom-drawn block: pass a Callable(ci: Control) that does the drawing.

var painter: Callable


func _init(h: int, p: Callable) -> void:
	custom_minimum_size = Vector2(0, h)
	painter = p
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
