extends Node2D
## Bola de fogo do chefe: voa na direção do herói e some ao sair da tela.
## A fase confere a colisão com o jogador.

var velocity := Vector2.ZERO
var life := 3.5
var radius := 13.0


func _ready() -> void:
	add_to_group("hazard")


func _physics_process(delta: float) -> void:
	position += velocity * delta
	velocity.y += 50.0 * delta
	life -= delta
	if life <= 0.0 or position.x < -70.0 or position.x > 1350.0 or position.y > 760.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(life * 22.0) * 0.12
	var back := -velocity.normalized() * 18.0
	for i in range(3):
		var t := float(i) / 3.0
		var p := back * (1.0 - t)
		draw_circle(p, radius * (1.1 - t * 0.5), Color(1.0, 0.30, 0.05, 0.18))
	draw_circle(Vector2.ZERO, radius * 2.1 * pulse, Color(1.0, 0.35, 0.1, 0.10))
	draw_circle(Vector2.ZERO, radius * pulse, Color("#ff7a1f"))
	draw_circle(Vector2.ZERO, radius * 0.62 * pulse, Color("#ffd166"))
	draw_circle(Vector2(-2, -2), radius * 0.25 * pulse, Color("#fff3c4"))


func hit_rect() -> Rect2:
	return Rect2(global_position - Vector2(radius, radius), Vector2(radius, radius) * 2.0)
