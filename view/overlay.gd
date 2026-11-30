extends Control
## A screen-space layer that lets the world view draw crisp text (names,
## health bars, floating numbers) on top of the zoomed game world.

var painter: Callable


func _draw() -> void:
	if painter.is_valid():
		painter.call(self)
