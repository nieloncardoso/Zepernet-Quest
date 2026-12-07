extends Area2D
## Chefe final: o Senhor das Trevas.
##
## Tem três fases (6 pontos de vida) e ataca de formas diferentes:
##   fase 1 — investida;
##   fase 2 — investida e salto que gera ondas de choque no chão;
##   fase 3 — mais rápido, salta e dispara três bolas de fogo.
##
## Só um pisão na cabeça tira vida. Encostar de lado machuca o herói, que tem
## três corações nesta fase. Ao cair, o chefe explode e a porta do trono abre.

signal defeated
signal phase_changed(phase: int)
signal slammed(origin: Vector2)
signal blasted(origin: Vector2)

const SIZE := Vector2(120, 120)
const GRAVITY := 1900.0
const HIT_COOLDOWN := 0.95
const ORB := preload("res://scripts/orb.gd")

var hp := 6
var max_hp := 6
var min_x := 240.0
var max_x := 1040.0
var floor_y := 600.0
var dying := false

var _phase := 1
var _state := "patrol"
var _state_time := 0.0
var _cooldown := 1.4
var _last_attack := ""
var _dir := 1.0
var _vx := 0.0
var _vy := 0.0
var _target_dir := 1.0
var _invulnerable := 0.0
var _flash := 0.0
var _time := 0.0
var _death_tick := 0.0
var _pace := 0.0


func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)
	_pace = randf() * TAU


func _physics_process(delta: float) -> void:
	_time += delta
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)

	if dying:
		_death_tick -= delta
		if _death_tick <= 0.0:
			_death_tick = 0.22
			blasted.emit(position + Vector2(
				randf_range(-54.0, 54.0), randf_range(-66.0, 44.0)
			))
		_state_time += delta
		if _state_time >= 1.7:
			defeated.emit()
			queue_free()
		queue_redraw()
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D

	match _state:
		"patrol":
			var speed := 88.0 + _phase * 30.0
			position.x += _dir * speed * delta
			if position.x >= max_x:
				position.x = max_x
				_dir = -1.0
			elif position.x <= min_x:
				position.x = min_x
				_dir = 1.0
			_cooldown -= delta
			if _cooldown <= 0.0:
				_begin_attack(player)

		"windup_charge":
			_state_time -= delta
			if _state_time <= 0.0:
				_state = "charge"
				_state_time = 1.1
				_vx = _target_dir * (470.0 + _phase * 45.0)
				Audio.sfx("roar")

		"charge":
			position.x += _vx * delta
			_state_time -= delta
			if position.x <= min_x or position.x >= max_x or _state_time <= 0.0:
				position.x = clampf(position.x, min_x, max_x)
				_vx = 0.0
				_end_attack(0.65)

		"windup_leap":
			_state_time -= delta
			if _state_time <= 0.0:
				_state = "leap"
				_vy = -790.0
				if player != null:
					_vx = clampf((player.global_position.x - position.x) / 0.72, -430.0, 430.0)

		"leap":
			position.x += _vx * delta
			position.y += _vy * delta
			_vy += GRAVITY * delta
			position.x = clampf(position.x, min_x - 30.0, max_x + 30.0)
			if position.y >= floor_y:
				position.y = floor_y
				_vy = 0.0
				_vx = 0.0
				slammed.emit(global_position)
				Audio.sfx("slam")
				_end_attack(0.55)

		"windup_shoot":
			_state_time -= delta
			if _state_time <= 0.0:
				_shoot(player)
				_end_attack(0.45)

		"recover":
			_state_time -= delta
			if _state_time <= 0.0:
				_state = "patrol"
				_cooldown = maxf(0.55, 2.1 - _phase * 0.28) + randf_range(0.0, 0.35)

	if _state != "charge" and _state != "leap":
		position.y = floor_y

	queue_redraw()


func _begin_attack(player: Node2D) -> void:
	var pool: Array[String] = []
	if _phase == 1:
		pool = ["charge"]
	elif _phase == 2:
		pool = ["charge", "leap"]
	else:
		pool = ["leap", "shoot", "charge"]

	var pick: String = pool[randi() % pool.size()]
	if pool.size() > 1 and pick == _last_attack:
		pick = pool[(pool.find(pick) + 1) % pool.size()]
	_last_attack = pick

	match pick:
		"charge":
			_state = "windup_charge"
			_state_time = 0.42
			if player != null:
				_target_dir = signf(player.global_position.x - position.x)
			if _target_dir == 0.0:
				_target_dir = _dir
			_dir = _target_dir
		"leap":
			_state = "windup_leap"
			_state_time = 0.36
		"shoot":
			_state = "windup_shoot"
			_state_time = 0.5


func _end_attack(recover_time: float) -> void:
	_state = "recover"
	_state_time = recover_time


func _shoot(player: Node2D) -> void:
	var origin := position + Vector2(0, -30)
	var aim := Vector2(_dir, 0.15)
	if player != null:
		aim = (player.global_position - origin).normalized()
	for angle: float in [-0.3, 0.0, 0.3]:
		var orb := ORB.new()
		orb.position = origin
		orb.velocity = aim.rotated(angle) * (300.0 + _phase * 30.0)
		get_parent().add_child(orb)
	Audio.sfx("fireball")


## Devolve `true` se o golpe tirou vida. Fica imune por um instante.
func hit() -> bool:
	if dying or _invulnerable > 0.0:
		return false

	hp -= 1
	_invulnerable = HIT_COOLDOWN
	_flash = 0.22
	Audio.sfx("boss_hit")

	if hp <= 0:
		_start_dying()
		return true

	_vx = 0.0
	_vy = 0.0
	_state = "recover"
	_state_time = 0.55

	var new_phase := _phase_for_hp()
	if new_phase > _phase:
		_phase = new_phase
		_invulnerable = 0.8
		phase_changed.emit(_phase)
		Audio.sfx("roar")

	return true


func _phase_for_hp() -> int:
	if hp <= max_hp / 3:
		return 3
	if hp <= max_hp * 2 / 3:
		return 2
	return 1


func _start_dying() -> void:
	dying = true
	_state = "dying"
	_state_time = 0.0
	_death_tick = 0.0
	_vx = 0.0
	_vy = 0.0
	Audio.sfx("roar")


func _draw() -> void:
	var bob := sin(_time * 2.6 + _pace) * 3.0
	var shake := Vector2.ZERO
	if _state == "windup_charge" or _state == "windup_leap" or _state == "windup_shoot":
		shake = Vector2(randf_range(-3.0, 3.0), randf_range(-2.0, 2.0))
	var lean := 0.0
	if _state == "charge":
		lean = _target_dir * 10.0
	elif _state == "leap":
		lean = clampf(_vx / 55.0, -8.0, 8.0)

	var crouch := 0.92 if _state == "windup_leap" else 1.0
	draw_set_transform(Vector2(shake.x + lean, bob + shake.y), 0.0,
		Vector2(1.0, crouch))

	var armor := Color("#3a1f2e")
	var armor_light := Color("#5b3350")
	var armor_dark := Color("#22101b")
	var metal := Color("#6b5b76")
	var metal_light := Color("#9a8aa6")
	var gold := Color("#d8b24a")
	var glow := Color("#ff4d5e") if _phase < 3 else Color("#ff7a2e")

	# Sombra no chão.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-52, 58), Vector2(-32, 50), Vector2(0, 47),
		Vector2(32, 50), Vector2(52, 58), Vector2(34, 66),
		Vector2(0, 68), Vector2(-34, 66),
	]), Color(0, 0, 0, 0.32))

	# Aura de fúria.
	if _phase >= 2:
		var aura := Color(1.0, 0.25, 0.25, 0.05 + 0.03 * sin(_time * 5.0))
		draw_circle(Vector2(0, 4), 94.0, aura)
	if _phase >= 3:
		for i in range(8):
			var a := _time * 2.4 + i * TAU / 8.0
			var r := 66.0 + sin(_time * 6.0 + i) * 9.0
			draw_circle(Vector2(cos(a) * r, sin(a) * r * 0.65), 5.0,
				Color(1.0, 0.45, 0.15, 0.5))

	# Capa esfarrapada.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-44, -40), Vector2(-72, 8), Vector2(-64, 56),
		Vector2(-38, 46), Vector2(-26, 64), Vector2(-10, 20),
	]), Color("#180a13"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(44, -40), Vector2(72, 8), Vector2(64, 56),
		Vector2(38, 46), Vector2(26, 64), Vector2(10, 20),
	]), Color("#210d1a"))

	# Pernas e botas.
	draw_rect(Rect2(-32, 24, 24, 32), armor_dark)
	draw_rect(Rect2(8, 24, 24, 32), armor_dark)
	draw_rect(Rect2(-35, 50, 30, 10), metal.darkened(0.45))
	draw_rect(Rect2(5, 50, 30, 10), metal.darkened(0.45))
	draw_rect(Rect2(-32, 24, 7, 32), armor_light.darkened(0.2))

	# Tronco: formato de armadura larga.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-42, -36), Vector2(42, -36), Vector2(34, 32), Vector2(-34, 32),
	]), armor)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-34, -32), Vector2(34, -32), Vector2(28, -12), Vector2(-28, -12),
	]), armor_light)
	draw_rect(Rect2(-34, 4, 68, 9), armor_dark)
	draw_rect(Rect2(-30, 20, 60, 8), armor_light.darkened(0.25))

	# Cinto com caveira.
	draw_rect(Rect2(-38, 10, 76, 9), gold.darkened(0.4))
	draw_circle(Vector2(0, 14), 9.0, Color("#d8cdb8"))
	draw_circle(Vector2(-3.5, 13), 2.2, armor_dark)
	draw_circle(Vector2(3.5, 13), 2.2, armor_dark)
	draw_rect(Rect2(-2.5, 18, 5, 2), armor_dark)

	# Runa no peito.
	var rune := Color(1.0, 0.24, 0.3, 0.55 + 0.3 * sin(_time * 4.0))
	draw_line(Vector2(0, -22), Vector2(0, -2), rune, 4.0)
	draw_line(Vector2(-10, -13), Vector2(10, -13), rune, 3.0)
	draw_circle(Vector2(0, -18), 13.0, Color(rune.r, rune.g, rune.b, 0.10))
	draw_circle(Vector2(0, -18), 5.0, Color(rune.r, rune.g, rune.b, 0.55))

	# Ombros com espinhos.
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 36, -38), Vector2(side * 62, -48),
			Vector2(side * 58, -16), Vector2(side * 38, -12),
		]), metal.darkened(0.25))
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 52, -44), Vector2(side * 70, -72),
			Vector2(side * 60, -32),
		]), gold)
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 42, -36), Vector2(side * 54, -52),
			Vector2(side * 50, -30),
		]), gold.darkened(0.15))

	# Braço esquerdo com garra.
	draw_rect(Rect2(-66, -24, 16, 40), armor_dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-66, 16), Vector2(-58, 16), Vector2(-60, 28),
		Vector2(-66, 34), Vector2(-72, 26),
	]), metal.darkened(0.35))

	# Cabeça: elmo, chifres, olhos e presas.
	draw_rect(Rect2(-25, -64, 50, 32), armor_dark)
	draw_rect(Rect2(-19, -60, 38, 15), Color("#0e060a"))
	draw_rect(Rect2(-25, -64, 50, 5), metal)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 18, -62), Vector2(side * 26, -96),
			Vector2(side * 34, -60),
		]), gold)
		draw_colored_polygon(PackedVector2Array([
			Vector2(side * 24, -64), Vector2(side * 50, -84),
			Vector2(side * 34, -56),
		]), gold.darkened(0.2))
		draw_circle(Vector2(side * 9, -50), 7.0, Color(glow.r, glow.g, glow.b, 0.22))
		draw_circle(Vector2(side * 9, -50), 4.5, glow)
		draw_circle(Vector2(side * 9, -50), 1.8, Color.WHITE)
	for i in range(5):
		var tx := -16.0 + i * 8.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx, -40), Vector2(tx + 3.5, -33), Vector2(tx + 7, -40),
		]), Color("#d6ccb8"))

	# Espada grande na mão direita.
	draw_line(Vector2(48, -2), Vector2(58, 46), Color("#3a3040"), 12.0)
	draw_line(Vector2(52, -20), Vector2(92, 42), Color("#2b2230"), 17.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(50, -24), Vector2(60, -22), Vector2(98, 40),
		Vector2(94, 50), Vector2(86, 48), Vector2(44, -12),
	]), Color("#8c97ad"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(54, -22), Vector2(58, -20), Vector2(96, 42),
		Vector2(92, 46),
	]), Color("#c7d2e4"))
	draw_line(Vector2(34, -10), Vector2(58, -28), Color("#6b4f2a"), 8.0)
	draw_circle(Vector2(34, -10), 7.0, gold)
	draw_line(Vector2(42, -25), Vector2(64, -6), gold.darkened(0.1), 5.0)

	# Brilho de carregar o ataque.
	if _state == "windup_shoot":
		draw_circle(Vector2(-42, -20), 22.0, Color(1.0, 0.4, 0.1, 0.22))
		draw_circle(Vector2(-42, -20), 11.0, Color(1.0, 0.7, 0.25, 0.85))
		draw_circle(Vector2(-42, -20), 5.0, Color("#fff3c4"))
	if _state == "windup_charge" or _state == "windup_leap":
		draw_circle(Vector2(0, 0), 78.0, Color(1.0, 0.2, 0.2, 0.10))

	if _flash > 0.0:
		draw_rect(Rect2(-58, -68, 116, 132),
			Color(1, 1, 1, minf(_flash * 3.2, 0.65)))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
