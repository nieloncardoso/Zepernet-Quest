extends Area2D
## Chefe da última fase: patrulha o trono e perde vida quando o herói cai
## em cima da cabeça dele. Três golpes vencem a luta.

signal defeated

const SIZE := Vector2(90, 90)
const BASE_SPEED := 100.0
const HIT_COOLDOWN := 0.7

var hp := 3
var max_hp := 3
var min_x := 200.0
var max_x := 1080.0

var _dir := 1.0
var _invulnerable := 0.0
var _flash := 0.0
var _time := 0.0


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)


func _process(delta: float) -> void:
	_time += delta
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)

	# Fica mais rápido conforme perde vida.
	var rage := 1.0 + float(max_hp - hp) * 0.35
	position.x += _dir * BASE_SPEED * rage * delta
	if position.x >= max_x:
		position.x = max_x
		_dir = -1.0
	elif position.x <= min_x:
		position.x = min_x
		_dir = 1.0

	queue_redraw()


## Devolve `true` se o golpe tirou vida (fica imune por um instante).
func hit() -> bool:
	if _invulnerable > 0.0:
		return false
	hp -= 1
	_invulnerable = HIT_COOLDOWN
	_flash = 0.2
	if hp <= 0:
		defeated.emit()
		queue_free()
	return true


func _draw() -> void:
	var bob := sin(_time * 3.0) * 3.0

	# Corpo e peitoral.
	draw_rect(Rect2(-45, -43 + bob, 90, 86), Color("#2a1622"))
	draw_rect(Rect2(-38, -35 + bob, 76, 18), Color("#431f33"))

	# Chifres dourados.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-34, -40 + bob), Vector2(-52, -62 + bob), Vector2(-24, -48 + bob),
	]), Color("#c9a227"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(34, -40 + bob), Vector2(52, -62 + bob), Vector2(24, -48 + bob),
	]), Color("#c9a227"))

	# Olhos e boca.
	var eye := Color("#ff5252") if _invulnerable <= 0.0 else Color.WHITE
	draw_circle(Vector2(-15, -18 + bob), 6.0, eye)
	draw_circle(Vector2(15, -18 + bob), 6.0, eye)
	draw_rect(Rect2(-20, 6 + bob, 40, 6), Color("#12080c"))

	# Espada.
	draw_line(Vector2(46, -20 + bob), Vector2(66, 40 + bob), Color("#9aa5b1"), 6.0)
	draw_line(Vector2(37, 30 + bob), Vector2(55, 30 + bob), Color("#6b4f2a"), 7.0)

	if _flash > 0.0:
		draw_rect(
			Rect2(-45, -45 + bob, 90, 90),
			Color(1, 1, 1, minf(_flash * 3.0, 0.6))
		)
