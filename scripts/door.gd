extends Node2D
## Portão medieval da fase: arco de pedra, porta de madeira com ferragens,
## grades enquanto está trancado e tochas acesas dos dois lados.

var size := Vector2(54, 70)
var locked := false

var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func set_locked(value: bool) -> void:
	locked = value
	queue_redraw()


func _draw() -> void:
	var half := size * 0.5
	var stone := Color("#4c4657")
	var stone_light := Color("#6b6478")
	var wood := Color("#6b4226")
	var wood_dark := Color("#4a2c18")
	var iron := Color("#2c2c36")
	var gold := Color("#e0b23c")

	var face := gold if not locked else wood
	var face_dark := gold.darkened(0.16) if not locked else wood_dark

	# Moldura e arco de pedra.
	draw_rect(Rect2(-half.x - 12, -half.y - 16, size.x + 24, size.y + 16), stone)
	draw_rect(Rect2(-half.x - 12, -half.y - 16, size.x + 24, 5), stone_light)
	draw_circle(Vector2(0, -half.y), half.x + 12, stone)

	# Interior da porta, com topo em arco.
	draw_rect(Rect2(-half.x, -half.y, size.x, size.y), face)
	draw_circle(Vector2(0, -half.y), half.x, face)

	# Tábuas de madeira.
	for i in range(4):
		var x := -half.x + 10.0 + i * 11.0
		draw_line(Vector2(x, -half.y + 4), Vector2(x, half.y), face_dark, 1.2)

	if locked:
		# Cintas de ferro com rebites.
		for band_y: float in [-14.0, 14.0]:
			draw_rect(Rect2(-half.x, band_y, size.x, 6), iron)
			for i in range(5):
				draw_circle(Vector2(-half.x + 6 + i * 11, band_y + 3), 1.4, Color("#7e8794"))

	# Argola.
	draw_arc(Vector2(0, 2), 5.0, 0.0, TAU, 18, gold.darkened(0.3) if not locked else iron, 2.0)

	if locked:
		# Grades do portão.
		for i in range(4):
			var bar_x := -20.0 + i * 13.0
			draw_rect(Rect2(bar_x, -half.y + 2, 5, size.y - 4), iron)
			draw_line(Vector2(bar_x + 1, -half.y + 2), Vector2(bar_x + 1, half.y - 2), Color("#4a4a56"), 1.0)
		draw_rect(Rect2(-half.x + 2, -4, size.x - 4, 5), iron)
	else:
		# Portão aberto: brilho dourado.
		draw_circle(Vector2.ZERO, 42, Color(1.0, 0.85, 0.35, 0.08))
		draw_line(Vector2(-20, -28), Vector2(-4, -10), Color(1.0, 1.0, 0.8, 0.35), 2.0)

	# Tochas dos dois lados.
	for side: float in [-1.0, 1.0]:
		var base := Vector2(side * (half.x + 19.0), 0.0)
		draw_line(base + Vector2(0, 16), base + Vector2(0, 0), Color("#5b3d21"), 5.0)
		draw_rect(Rect2(base + Vector2(-4, -3), Vector2(8, 7)), Color("#3a3a44"))

		var flicker := 1.0 + sin(_time * 9.0 + side) * 0.18
		draw_circle(base + Vector2(0, -13), 12.0 * flicker, Color(1.0, 0.55, 0.15, 0.12))
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-5, -5),
			base + Vector2(-2, -19 * flicker),
			base + Vector2(0, -26 * flicker),
			base + Vector2(2, -19 * flicker),
			base + Vector2(5, -5),
		]), Color("#ff8a1f"))
		draw_colored_polygon(PackedVector2Array([
			base + Vector2(-2, -5),
			base + Vector2(0, -16 * flicker),
			base + Vector2(2, -5),
		]), Color("#ffd166"))
