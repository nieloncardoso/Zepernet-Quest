extends Node2D
## Explosão curta desenhada por código, usada nos golpes e na queda do chefe.

var color := Color("#ffb347")
var radius := 22.0
var duration := 0.45

var _t := 0.0
var _sparks: Array = []


func _ready() -> void:
	for i in range(10):
		var angle := randf() * TAU
		var speed := randf_range(70.0, 190.0)
		_sparks.append([Vector2.ZERO, Vector2(cos(angle), sin(angle)) * speed])


func _process(delta: float) -> void:
	_t += delta
	if _t >= duration:
		queue_free()
		return
	for spark: Array in _sparks:
		spark[0] += spark[1] * delta
		spark[1] *= 0.90
	queue_redraw()


func _draw() -> void:
	var k := clampf(_t / duration, 0.0, 1.0)
	draw_circle(Vector2.ZERO, radius * (0.4 + k * 1.3),
		Color(color.r, color.g, color.b, (1.0 - k) * 0.30))
	draw_circle(Vector2.ZERO, radius * (0.25 + k * 0.5),
		Color(1.0, 0.93, 0.7, (1.0 - k) * 0.75))
	for spark: Array in _sparks:
		draw_circle(spark[0], 3.0 * (1.0 - k),
			Color(1.0, 0.85, 0.45, 1.0 - k))
