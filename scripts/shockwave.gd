extends Node2D
## Onda de choque do salto do chefe: corre pelo chão e precisa ser pulada.

var direction := 1.0
var speed := 370.0
var life := 2.6

var _t := 0.0


func _ready() -> void:
	add_to_group("hazard")


func _physics_process(delta: float) -> void:
	position.x += direction * speed * delta
	_t += delta
	if _t > life or position.x < -80.0 or position.x > 1360.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var wobble := sin(_t * 26.0) * 4.0
	var h := 66.0 + wobble
	# Parede de terra e fogo.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-34, 0), Vector2(-22, -h * 0.5), Vector2(-12, -h * 0.24),
		Vector2(-2, -h), Vector2(8, -h * 0.3), Vector2(20, -h * 0.72),
		Vector2(34, 0),
	]), Color(0.75, 0.16, 0.10, 0.92))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20, 0), Vector2(-8, -h * 0.45), Vector2(0, -h * 0.68),
		Vector2(10, -h * 0.34), Vector2(20, 0),
	]), Color(1.0, 0.6, 0.18, 0.95))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, 0), Vector2(2, -h * 0.32), Vector2(10, 0),
	]), Color(1.0, 0.9, 0.55, 0.9))
	# Poeira na base.
	draw_line(Vector2(-42, 3), Vector2(42, 3), Color(1.0, 0.7, 0.3, 0.55), 5.0)
	for i in range(5):
		var px := -28.0 + i * 14.0
		draw_circle(Vector2(px, -8.0 - fmod(px * 7.0 + _t * 60.0, 22.0)), 2.5,
			Color(1.0, 0.85, 0.4, 0.6))
	for i in range(3):
		draw_circle(Vector2(-26.0 + i * 26.0, -h - 6.0 - i * 4.0), 3.0,
			Color(0.55, 0.12, 0.08, 0.35))


func hit_rect() -> Rect2:
	return Rect2(global_position + Vector2(-30, -64), Vector2(60, 64))
