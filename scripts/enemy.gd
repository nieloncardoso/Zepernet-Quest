extends Area2D
## Inimigo de fase: patrulha um trecho do chão ou de uma plataforma.
##
## Tipos (`kind`): goblin, escorpião (`scorpion`), esqueleto (`skeleton`),
## slime, rato (`rat`) e morcego (`bat`). Pisar na cabeça derrota; encostar
## de lado custa um coração do herói (quem decide é o `main.gd`).

var kind := "goblin"
var min_x := 0.0
var max_x := 100.0
var base_y := 660.0
var speed := 62.0
var dir := 1.0
var flying := false
var dying := false

var _t := 0.0
var _death_t := 0.0
var _sting := 0.0


func _ready() -> void:
	add_to_group("enemy")
	if max_x < min_x:
		var tmp := min_x
		min_x = max_x
		max_x = tmp
	flying = kind == "bat"
	position.y = base_y
	_t = randf() * TAU
	dir = 1.0 if randf() < 0.5 else -1.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	_t += delta

	if dying:
		_death_t += delta
		if _death_t >= 0.34:
			queue_free()
		queue_redraw()
		return

	position.x += dir * speed * delta
	if position.x >= max_x:
		position.x = max_x
		dir = -1.0
	elif position.x <= min_x:
		position.x = min_x
		dir = 1.0

	if flying:
		position.y = base_y - 46.0 + sin(_t * 2.4) * 16.0
	else:
		position.y = base_y
	queue_redraw()


## Caixa usada pelo `main.gd` para o pisão e para o dano.
func hit_rect() -> Rect2:
	if flying:
		return Rect2(global_position - Vector2(20, 36), Vector2(40, 36))
	return Rect2(global_position - Vector2(17, 38), Vector2(34, 38))


## Pisão na cabeça: esmaga e some em um instante.
func stomp() -> void:
	if dying:
		return
	dying = true
	_death_t = 0.0
	queue_redraw()


func _draw() -> void:
	if dying:
		var k := clampf(_death_t / 0.34, 0.0, 1.0)
		draw_set_transform(Vector2(0, 2), 0.0,
			Vector2(dir * (1.0 + k * 0.45), maxf(1.0 - k * 0.85, 0.15)))
		_draw_body()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Sombra no chão (o morcego tem sombra menor e mais fraca).
	if flying:
		draw_circle(Vector2(0, 52), 9, Color(0, 0, 0, 0.14))
	else:
		draw_circle(Vector2(0, 1), 14, Color(0, 0, 0, 0.26))
		draw_circle(Vector2(0, 2), 20, Color(0, 0, 0, 0.10))

	var bob := sin(_t * 9.0) * 1.5
	draw_set_transform(Vector2(0, bob), 0.0, Vector2(dir, 1.0))
	_draw_body()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_body() -> void:
	match kind:
		"scorpion":
			_draw_scorpion()
		"skeleton":
			_draw_skeleton()
		"slime":
			_draw_slime()
		"rat":
			_draw_rat()
		"bat":
			_draw_bat()
		_:
			_draw_goblin()


func _eyes(y: float, gap: float, color: Color = Color("#ffe066")) -> void:
	draw_circle(Vector2(-gap, y), 2.6, color)
	draw_circle(Vector2(gap, y), 2.6, color)
	draw_circle(Vector2(-gap, y), 1.1, Color("#1a1418"))
	draw_circle(Vector2(gap, y), 1.1, Color("#1a1418"))


func _draw_goblin() -> void:
	var step := sin(_t * 11.0) * 3.5
	# Pernas.
	draw_rect(Rect2(-9, -13, 7, 13 + step), Color("#2c4527"))
	draw_rect(Rect2(2, -13, 7, 13 - step), Color("#24391f"))
	# Corpo e cabeça.
	draw_circle(Vector2(0, -21), 12, Color("#3f6b33"))
	draw_circle(Vector2(0, -20), 10, Color("#4c7d3d"))
	draw_circle(Vector2(-1, -30), 9, Color("#568a45"))
	# Orelhas pontudas.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -33), Vector2(-17, -43), Vector2(-5, -38),
	]), Color("#4c7d3d"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(7, -33), Vector2(16, -43), Vector2(4, -38),
	]), Color("#456f37"))
	_eyes(-31, 4.0)
	# Boca com presas.
	draw_line(Vector2(-4, -25), Vector2(4, -25), Color("#20301c"), 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2, -25), Vector2(0, -21), Vector2(2, -25),
	]), Color("#e8e0c8"))
	# Clava de madeira.
	draw_line(Vector2(10, -22), Vector2(22, -34), Color("#5d4126"), 5.0)
	draw_circle(Vector2(23, -35), 5.5, Color("#7c5a34"))
	draw_circle(Vector2(22, -36), 2.0, Color("#9a7444"))


func _draw_scorpion() -> void:
	_sting = sin(_t * 4.0) * 2.0
	# Pernas.
	for side: float in [-1.0, 1.0]:
		for i in range(3):
			var lx := side * (6.0 + i * 4.0)
			draw_line(Vector2(lx, -10), Vector2(lx + side * 8.0, 0),
				Color("#4a2418"), 2.4)
	# Corpo em placas.
	draw_circle(Vector2(0, -14), 13, Color("#7a3a22"))
	draw_circle(Vector2(2, -16), 10, Color("#96482a"))
	draw_line(Vector2(-10, -16), Vector2(12, -16), Color("#5b2a17"), 1.5)
	draw_line(Vector2(-9, -10), Vector2(11, -10), Color("#5b2a17"), 1.5)
	# Cabeça e olhos.
	draw_circle(Vector2(-10, -20), 7, Color("#87402a"))
	draw_circle(Vector2(-13, -22), 2.4, Color("#ffd166"))
	# Pinças.
	for side: float in [-1.0, 1.0]:
		draw_line(Vector2(-14, -22), Vector2(-24, -20 + side * 6.0),
			Color("#6a301c"), 3.0)
		draw_circle(Vector2(-25, -20 + side * 6.0), 4.0, Color("#a3512e"))
	# Cauda curvada com ferrão.
	draw_polyline(PackedVector2Array([
		Vector2(10, -18), Vector2(18, -26), Vector2(20, -38 + _sting),
		Vector2(14, -44 + _sting),
	]), Color("#6a301c"), 3.0)
	draw_circle(Vector2(13, -45 + _sting), 3.4, Color("#e8c14a"))


func _draw_skeleton() -> void:
	var step := sin(_t * 9.0) * 3.0
	# Pernas de osso.
	draw_line(Vector2(-5, -12), Vector2(-7 + step, 0), Color("#d8d2bd"), 3.2)
	draw_line(Vector2(5, -12), Vector2(7 - step, 0), Color("#d8d2bd"), 3.2)
	# Costelas e coluna.
	draw_line(Vector2(0, -27), Vector2(0, -10), Color("#cfc9b4"), 3.0)
	for i in range(3):
		var ry := -24.0 + i * 5.0
		draw_line(Vector2(-8, ry), Vector2(8, ry), Color("#e2dcc7"), 2.4)
	# Braços e espada.
	draw_line(Vector2(-8, -24), Vector2(-14, -14), Color("#d8d2bd"), 2.8)
	draw_line(Vector2(8, -24), Vector2(15, -16), Color("#d8d2bd"), 2.8)
	draw_line(Vector2(15, -16), Vector2(24, -30), Color("#9aa6b8"), 3.0)
	draw_line(Vector2(15, -16), Vector2(21, -19), Color("#d8a53a"), 3.0)
	# Caveira.
	draw_circle(Vector2(0, -34), 9, Color("#e6e0ca"))
	draw_rect(Rect2(-6, -28, 12, 5), Color("#ddd7c1"))
	draw_circle(Vector2(-3.6, -35), 2.6, Color("#22202a"))
	draw_circle(Vector2(3.6, -35), 2.6, Color("#22202a"))
	draw_circle(Vector2(-3.6, -35), 0.9, Color("#ff6b5e"))
	draw_circle(Vector2(3.6, -35), 0.9, Color("#ff6b5e"))
	draw_line(Vector2(-3, -29), Vector2(3, -29), Color("#8a8474"), 1.2)


func _draw_slime() -> void:
	var squash := 0.12 * sin(_t * 5.0)
	var w := 15.0 * (1.0 + squash)
	var h := 15.0 * (1.0 - squash)
	# Poça e corpo.
	draw_circle(Vector2(0, -2), w * 0.9, Color(0.22, 0.42, 0.18, 0.35))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-w, 0), Vector2(-w * 0.92, -h * 0.55),
		Vector2(-w * 0.45, -h * 1.15), Vector2(0, -h * 1.3),
		Vector2(w * 0.5, -h * 1.12), Vector2(w * 0.95, -h * 0.5),
		Vector2(w, 0),
	]), Color("#5d8f3a"))
	draw_circle(Vector2(-2, -h * 0.95), w * 0.42, Color(0.55, 0.78, 0.36, 0.55))
	_eyes(-h * 0.72, 5.0, Color("#f4ffe0"))
	# Bolhas internas.
	draw_circle(Vector2(4, -h * 0.45), 2.4, Color(0.35, 0.55, 0.2, 0.5))
	draw_circle(Vector2(-5, -h * 0.3), 1.8, Color(0.35, 0.55, 0.2, 0.45))


func _draw_rat() -> void:
	var step := sin(_t * 14.0) * 2.5
	# Cauda.
	draw_polyline(PackedVector2Array([
		Vector2(12, -10), Vector2(20, -6 + step * 0.5),
		Vector2(26, -12), Vector2(29, -20),
	]), Color("#8a7f86"), 2.0)
	# Pernas.
	draw_line(Vector2(-7, -6), Vector2(-9 + step, 0), Color("#4a4148"), 2.4)
	draw_line(Vector2(6, -6), Vector2(8 - step, 0), Color("#4a4148"), 2.4)
	# Corpo e cabeça.
	draw_circle(Vector2(0, -12), 12, Color("#6b6068"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, -16), Vector2(-18, -12), Vector2(-8, -6),
	]), Color("#7d7179"))
	draw_circle(Vector2(-14, -11), 5.5, Color("#8a7e86"))
	draw_circle(Vector2(-18, -9), 2.0, Color("#e58fa0"))
	# Orelhas.
	draw_circle(Vector2(-10, -21), 4.4, Color("#8a7e86"))
	draw_circle(Vector2(-10, -21), 2.2, Color("#c98f9c"))
	_eyes(-13, 3.4, Color("#ff9a9a"))
	# Dentes.
	draw_line(Vector2(-17, -6), Vector2(-13, -5), Color("#e8e0c8"), 1.4)


func _draw_bat() -> void:
	var flap := sin(_t * 12.0)
	# Asas.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7, -20), Vector2(-26, -28 - flap * 8.0),
		Vector2(-20, -14), Vector2(-28, -8 + flap * 4.0),
		Vector2(-7, -12),
	]), Color("#4a2f52"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(7, -20), Vector2(26, -28 - flap * 8.0),
		Vector2(20, -14), Vector2(28, -8 + flap * 4.0),
		Vector2(7, -12),
	]), Color("#3d2745"))
	# Corpo.
	draw_circle(Vector2(0, -18), 10, Color("#5a3a63"))
	draw_circle(Vector2(0, -20), 8, Color("#6c4877"))
	# Orelhas.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-6, -27), Vector2(-8, -34), Vector2(-2, -29),
	]), Color("#6c4877"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(6, -27), Vector2(8, -34), Vector2(2, -29),
	]), Color("#6c4877"))
	_eyes(-21, 4.0, Color("#ff6b5e"))
	# Presas.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-3, -14), Vector2(-1.5, -10), Vector2(0, -14),
	]), Color("#efe6d2"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -14), Vector2(1.5, -10), Vector2(3, -14),
	]), Color("#efe6d2"))
