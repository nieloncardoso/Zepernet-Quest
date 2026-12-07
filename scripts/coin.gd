extends Area2D
## Moeda da fase: pulsa e, ao ser tocada pelo personagem, avisa a fase
## e desaparece.

signal collected

var _time := 0.0
var _taken := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_time = randf() * TAU


func _process(delta: float) -> void:
	_time += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(_time) * 0.08
	draw_circle(Vector2.ZERO, 16.0 * pulse, Color("#f6c344"))
	draw_circle(Vector2.ZERO, 11.0 * pulse, Color("#ffe082"))
	draw_arc(Vector2.ZERO, 6.0 * pulse, 0.0, TAU, 20, Color("#b8860b"), 1.5)

	# Coroa gravada no centro da moeda.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6, 3) * pulse, Vector2(-6, -3) * pulse, Vector2(-3, 0) * pulse,
		Vector2(0, -4) * pulse, Vector2(3, 0) * pulse, Vector2(6, -3) * pulse,
		Vector2(6, 3) * pulse,
	]), Color("#b8860b"))


func _on_body_entered(body: Node2D) -> void:
	if _taken or not body is CharacterBody2D:
		return
	_taken = true
	Audio.sfx("coin")
	collected.emit()
	queue_free()
