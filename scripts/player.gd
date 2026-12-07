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


func _draw() -> void:
	draw_rect(Rect2(-14, -20, 28, 40), Color("#4fc3f7"))
	draw_rect(Rect2(-14, -20, 28, 6), Color("#81d4fa"))
	draw_rect(Rect2(-14, 8, 28, 12), Color("#2d8ab5"))
	draw_rect(Rect2(-8, -12, 5, 8), Color.WHITE)
	draw_rect(Rect2(3, -12, 5, 8), Color.WHITE)
	var pupil_x := _facing * 1.5
	draw_rect(Rect2(-7 + pupil_x, -10, 3, 5), Color("#111111"))
	draw_rect(Rect2(4 + pupil_x, -10, 3, 5), Color("#111111"))
