extends CharacterBody2D
## Personagem da Quest: corre, pula com altura variável e avisa a fase
## quando cai no buraco (a fase decide se é game over).

signal fell

const SPEED := 320.0
const ACCEL := 2400.0
const GRAVITY := 2000.0
const JUMP_VELOCITY := -800.0
const JUMP_CUT := -220.0
const COYOTE_TIME := 0.1
const JUMP_BUFFER := 0.12
const FALL_LIMIT := 900.0

var can_move := true

var _fell := false
var _coyote := 0.0
var _buffer := 0.0
var _facing := 1.0
var _hurt_time := 0.0


func _ready() -> void:
	add_to_group("player")


func _process(delta: float) -> void:
	if _hurt_time > 0.0:
		_hurt_time = maxf(_hurt_time - delta, 0.0)
		modulate.a = 0.35 if int(_hurt_time * 16.0) % 2 == 0 else 1.0
	elif modulate.a != 1.0:
		modulate.a = 1.0


func _physics_process(delta: float) -> void:
	if _fell:
		return

	if global_position.y > FALL_LIMIT:
		_fell = true
		velocity = Vector2.ZERO
		fell.emit()
		return

	# Gravidade e tempo de "coyote" (pular logo depois de sair da borda).
	if not is_on_floor():
		velocity.y += GRAVITY * delta
		_coyote = maxf(_coyote - delta, 0.0)
	else:
		_coyote = COYOTE_TIME

	# Buffer de pulo: apertar um pouco antes de encostar no chão ainda vale.
	if Input.is_action_just_pressed(&"jump"):
		_buffer = JUMP_BUFFER
	else:
		_buffer = maxf(_buffer - delta, 0.0)

	if _buffer > 0.0 and _coyote > 0.0 and can_move:
		velocity.y = JUMP_VELOCITY
		_buffer = 0.0
		_coyote = 0.0
		Audio.sfx("jump")

	# Soltar o botão no meio da subida dá um pulo mais curto.
	if Input.is_action_just_released(&"jump") and velocity.y < JUMP_CUT:
		velocity.y = JUMP_CUT

	var direction := Input.get_axis(&"move_left", &"move_right") if can_move else 0.0
	velocity.x = move_toward(velocity.x, direction * SPEED, ACCEL * delta)

	if direction != 0.0:
		var new_facing := signf(direction)
		if new_facing != _facing:
			_facing = new_facing
			queue_redraw()

	move_and_slide()


func stop() -> void:
	can_move = false
	velocity = Vector2.ZERO


## Impulso para cima ao pisar na cabeça do chefe.
func bounce() -> void:
	velocity.y = -430.0


## Empurrão ao levar dano, com piscada curta.
func hurt(from_x: float) -> void:
	var dir := signf(global_position.x - from_x)
	if dir == 0.0:
		dir = 1.0
	velocity = Vector2(dir * 310.0, -390.0)
	_hurt_time = 1.1


func _draw() -> void:
	# Vira o desenho inteiro para o lado em que o herói está andando.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, 1.0))

	# Capa do cavaleiro.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6, -11), Vector2(-14, 3), Vector2(-12, 19), Vector2(-2, 16),
	]), Color("#8e2330"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(6, -11), Vector2(12, 3), Vector2(10, 19), Vector2(2, 16),
	]), Color("#7a1c28"))

	# Espada erguida atrás do corpo.
	draw_line(Vector2(-11, -2), Vector2(-16, -24), Color("#c7d0dc"), 3.0)
	draw_line(Vector2(-11, -2), Vector2(-16, -24), Color("#8e9bb0"), 1.0)
	draw_line(Vector2(-16, -2), Vector2(-7, -2), Color("#d8a53a"), 3.0)
	draw_line(Vector2(-11, -2), Vector2(-11, 5), Color("#5b3d21"), 3.0)

	# Pernas e botas.
	draw_rect(Rect2(-9, 8, 8, 12), Color("#49525f"))
	draw_rect(Rect2(1, 8, 8, 12), Color("#3f4854"))

	# Peitoral e cinto.
	draw_rect(Rect2(-10, -8, 20, 18), Color("#7d8ba1"))
	draw_rect(Rect2(-8, -6, 16, 10), Color("#a6b4c8"))
	draw_rect(Rect2(-10, 4, 20, 4), Color("#d8a53a"))
	draw_rect(Rect2(-2, 3, 4, 6), Color("#b8860b"))

	# Elmo com fenda e pluma.
	draw_rect(Rect2(-9, -20, 18, 14), Color("#8e9bb0"))
	draw_rect(Rect2(-9, -20, 18, 4), Color("#aab6c8"))
	draw_rect(Rect2(-7, -13, 14, 3), Color("#1b1f27"))
	draw_rect(Rect2(-3, -12.5, 3, 2.5), Color("#7fe7ff"))
	draw_rect(Rect2(2, -12.5, 3, 2.5), Color("#7fe7ff"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -20), Vector2(-2, -28), Vector2(6, -24),
		Vector2(10, -30), Vector2(9, -21), Vector2(3, -19),
	]), Color("#d9483b"))

	# Escudo na frente, com cruz dourada.
	draw_colored_polygon(PackedVector2Array([
		Vector2(4, -6), Vector2(13, -8), Vector2(15, 2),
		Vector2(9, 10), Vector2(4, 2),
	]), Color("#2f5d8a"))
	draw_polyline(PackedVector2Array([
		Vector2(4, -6), Vector2(13, -8), Vector2(15, 2),
		Vector2(9, 10), Vector2(4, 2), Vector2(4, -6),
	]), Color("#d8a53a"), 1.5)
	draw_line(Vector2(9, -8), Vector2(9, 10), Color("#d8a53a"), 1.2)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
