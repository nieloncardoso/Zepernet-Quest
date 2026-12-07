extends Node2D
## Fase atual: monta cenário, moedas, chefe e HUD a partir de `levels.gd`,
## e controla vitória, game over e a passagem para a próxima fase.

const PlayerScene := preload("res://scenes/player.tscn")
const CoinScene := preload("res://scenes/coin.tscn")
const BossScene := preload("res://scenes/boss.tscn")
const EnemyScene := preload("res://scenes/enemy.tscn")
const Levels := preload("res://scripts/levels.gd")
const Brick := preload("res://scripts/brick.gd")
const Door := preload("res://scripts/door.gd")
const Shockwave := preload("res://scripts/shockwave.gd")
const Burst := preload("res://scripts/burst.gd")

## Paredes invisíveis nas bordas, para o personagem não sair da tela.
const WALLS: Array = [
	Rect2(-40, 0, 40, 720),
	Rect2(1280, 0, 40, 720),
]

const STARS: Array = [
	Vector2(120, 90), Vector2(260, 150), Vector2(420, 60), Vector2(560, 120),
	Vector2(700, 70), Vector2(860, 140), Vector2(980, 60), Vector2(340, 220),
]

var _level: Dictionary = {}
var _level_index := 0
var _level_count := 0

var _player: CharacterBody2D
var _score_label: Label
var _record_label: Label
var _level_label: Label
var _boss_label: Label
var _message_label: Label
var _hint_label: Label
var _message_timer: Timer
var _overlay: Control
var _overlay_score: Label
var _overlay_reason: Label
var _door = null

var _boss = null
var _boss_max_hp := 0
var _boss_defeated := false
var _stomp_cooldown := 0.0

var _max_hearts := 3
var _hearts := 3
var _player_invuln := 0.0

var _camera: Camera2D
var _shake_time := 0.0
var _shake_strength := 0.0
var _shake_duration := 0.3

var _coins := 0
var _total_coins := 0
var _elapsed := 0.0
var _started := false
var _finished := false
var _dead := false
var _transitioning := false


func _ready() -> void:
	_level_count = Levels.count()
	_level_index = clampi(Game.current_level, 0, _level_count - 1)
	_level = Levels.get_level(_level_index)

	if _level_index == 0 and not Game.run_active:
		Game.start_run()

	RenderingServer.set_default_clear_color(_level["sky"])
	_build_camera()
	_build_level()
	_build_player()
	_build_goal()
	if bool(_level.get("boss", false)):
		_build_boss()
	_build_hud()
	_build_game_over()
	_hearts = _max_hearts
	Audio.play_music("boss" if bool(_level.get("boss", false)) else "stage")
	if not Audio.mute_changed.is_connected(_on_mute_changed):
		Audio.mute_changed.connect(_on_mute_changed)
	_show_message(
		"Fase %d/%d — %s" % [_level_index + 1, _level_count, _level["name"]],
		2.2
	)


func _process(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(_shake_time - delta, 0.0)
		var s := _shake_strength * clampf(_shake_time / maxf(_shake_duration, 0.001), 0.0, 1.0)
		_camera.offset = Vector2(randf_range(-s, s), randf_range(-s, s))
	else:
		_camera.offset = Vector2.ZERO

	if _transitioning:
		return

	if Input.is_action_just_pressed(&"restart"):
		if _finished and _level_index >= _level_count - 1:
			Game.start_run()
			Game.current_level = 0
		get_tree().reload_current_scene()
		return

	if not _started and (Input.get_axis(&"move_left", &"move_right") != 0.0 or Input.is_action_just_pressed(&"jump")):
		_started = true
	if _started and not _finished and not _dead:
		_elapsed += delta


## Atalho de teste: teclas 1 a 8 pulam direto para a fase.
func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var code := key.keycode
	if code == 0:
		code = key.physical_keycode
	if code == KEY_ESCAPE:
		_transitioning = true
		Game.run_active = false
		Audio.stop_music()
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	var index := int(code) - int(KEY_1)
	if index >= 0 and index < _level_count:
		Game.start_run()
		Game.current_level = index
		_transitioning = true
		get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	_stomp_cooldown = maxf(_stomp_cooldown - delta, 0.0)
	_player_invuln = maxf(_player_invuln - delta, 0.0)

	if _dead or _finished:
		return

	_check_hazards()
	_check_enemies()

	if _boss == null or not is_instance_valid(_boss) or _boss.dying:
		return
	if _stomp_cooldown > 0.0:
		return

	var player_rect := Rect2(_player.global_position - Vector2(14, 20), Vector2(28, 40))
	var boss_rect := Rect2(_boss.global_position - Vector2(60, 60), Vector2(120, 120))
	if not player_rect.intersects(boss_rect):
		return

	var player_bottom := player_rect.position.y + player_rect.size.y
	if _player.velocity.y > 0.0 and player_bottom <= boss_rect.position.y + 42.0:
		_stomp_cooldown = 0.55
		_player.bounce()
		if _boss.hit():
			_spawn_burst(_boss.global_position + Vector2(0, -44), Color("#ffd166"), 24.0)
			_shake(8.0, 0.28)
			_show_message("Golpe! O chefe perdeu vida.", 0.9)
		else:
			Audio.sfx("stomp")
		_update_boss_hp()
	else:
		_hurt_player(_boss.global_position.x)


## Confere bolas de fogo e ondas de choque contra o herói.
func _check_hazards() -> void:
	if _player == null:
		return
	var player_rect := Rect2(_player.global_position - Vector2(14, 20), Vector2(28, 40))
	for hazard: Node in get_tree().get_nodes_in_group("hazard"):
		if not is_instance_valid(hazard):
			continue
		if not hazard.has_method("hit_rect"):
			continue
		var rect: Rect2 = hazard.hit_rect()
		if player_rect.intersects(rect):
			_spawn_burst(hazard.global_position, Color("#ff9a3d"), 18.0)
			hazard.queue_free()
			_hurt_player(hazard.global_position.x)


## Inimigos de fase: pisar na cabeça derrota; encostar de lado machuca.
func _check_enemies() -> void:
	if _player == null:
		return
	var player_rect := Rect2(_player.global_position - Vector2(14, 20), Vector2(28, 40))
	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if not is_instance_valid(enemy) or enemy.dying:
			continue
		if not enemy.has_method("hit_rect"):
			continue
		var rect: Rect2 = enemy.hit_rect()
		if not player_rect.intersects(rect):
			continue
		var bottom := player_rect.position.y + player_rect.size.y
		if _player.velocity.y > 0.0 and _stomp_cooldown <= 0.0 and bottom <= rect.position.y + 20.0:
			_stomp_cooldown = 0.35
			_player.bounce()
			enemy.stomp()
			Audio.sfx("stomp")
			_spawn_burst(enemy.global_position + Vector2(0, -18), Color("#ffd166"), 20.0)
			_shake(4.0, 0.16)
		else:
			_hurt_player(enemy.global_position.x)


func _hurt_player(from_x: float) -> void:
	if _dead or _finished or _player_invuln > 0.0:
		return
	_player_invuln = 1.15
	_hearts -= 1
	_player.hurt(from_x)
	_shake(10.0, 0.32)
	Audio.sfx("hurt")
	queue_redraw()
	if _hearts <= 0:
		if bool(_level.get("boss", false)):
			_game_over("O Senhor das Trevas venceu.")
		else:
			_game_over("Você ficou sem corações.")
	else:
		_show_message("Cuidado! Restam %d coração(ões)." % _hearts, 1.3)


func _shake(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = duration
	_shake_time = maxf(_shake_time, duration)


func _spawn_burst(pos: Vector2, color: Color = Color("#ffb347"), radius: float = 22.0) -> void:
	var burst := Burst.new()
	burst.position = pos
	burst.color = color
	burst.radius = radius
	add_child(burst)


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), _level["sky"])

	match String(_level.get("theme", "forest")):
		"cave":
			_draw_cave()
		"desert":
			_draw_desert()
		"crystal":
			_draw_crystal()
		"castle":
			_draw_castle_hall()
		"swamp":
			_draw_swamp()
		"dungeon":
			_draw_dungeon()
		"throne":
			_draw_throne_room()
		_:
			_draw_forest()

	_draw_boss_bar()
	_draw_hearts()

	# Faixas escuras que deixam o texto do HUD legível.
	draw_rect(Rect2(0, 0, 1280, 44), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(0, 668, 1280, 52), Color(0, 0, 0, 0.22))


## Barra de vida do chefe, dividida em seis golpes.
func _draw_boss_bar() -> void:
	if not bool(_level.get("boss", false)) or _boss_defeated:
		return
	if not is_instance_valid(_boss):
		return
	var w := 520.0
	var x := (1280.0 - w) * 0.5
	var y := 68.0
	draw_rect(Rect2(x - 5, y - 5, w + 10, 26), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(x, y, w, 16), Color(0.12, 0.04, 0.08, 0.92))
	var frac := clampf(float(_boss.hp) / float(maxi(_boss_max_hp, 1)), 0.0, 1.0)
	var fill := Color("#e33b4e")
	if _boss.hp <= _boss_max_hp / 3:
		fill = Color("#ff7a2e")
	draw_rect(Rect2(x, y, w * frac, 16), fill)
	draw_rect(Rect2(x, y, w * frac, 5), fill.lightened(0.25))
	for i in range(1, _boss_max_hp):
		var tx := x + w * float(i) / float(_boss_max_hp)
		draw_line(Vector2(tx, y), Vector2(tx, y + 16), Color(0, 0, 0, 0.55), 1.5)
	draw_rect(Rect2(x, y, w, 16), Color(1, 1, 1, 0.25), false, 1.5)


## Corações do herói na luta contra o chefe.
func _draw_hearts() -> void:
	for i in range(_max_hearts):
		var filled := i < _hearts
		var color := Color("#ef4d63") if filled else Color(0.22, 0.14, 0.19, 0.95)
		_draw_heart(Vector2(38 + i * 34, 122), 11.0, color)


func _draw_heart(center: Vector2, r: float, color: Color) -> void:
	draw_circle(center + Vector2(-r * 0.48, -r * 0.32), r * 0.55, color)
	draw_circle(center + Vector2(r * 0.48, -r * 0.32), r * 0.55, color)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-r * 0.98, -r * 0.16),
		center + Vector2(r * 0.98, -r * 0.16),
		center + Vector2(0, r * 0.98),
	]), color)
	draw_circle(center + Vector2(-r * 0.34, -r * 0.42), r * 0.18,
		Color(1, 1, 1, 0.45))


func _draw_stars() -> void:
	for star: Vector2 in STARS:
		draw_circle(star, 1.6, Color(1, 1, 1, 0.5))


func _draw_sky_body() -> void:
	var body_color: Color = _level.get("sky_body", Color.TRANSPARENT)
	if body_color.a <= 0.0:
		return
	draw_circle(Vector2(1090, 120), 62, body_color)
	if bool(_level.get("crescent", false)):
		draw_circle(Vector2(1112, 104), 62, _level["sky"])


func _draw_hills() -> void:
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, 520), Vector2(220, 380), Vector2(430, 520),
			Vector2(640, 360), Vector2(900, 540), Vector2(1280, 420),
			Vector2(1280, 720), Vector2(0, 720),
		]),
		_level["hill_far"]
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, 640), Vector2(300, 500), Vector2(560, 640),
			Vector2(880, 520), Vector2(1280, 610),
			Vector2(1280, 720), Vector2(0, 720),
		]),
		_level["hill_near"]
	)


## Floresta: castelo ao longe, colinas, árvores e vaga-lumes.
func _draw_forest() -> void:
	_draw_stars()
	_draw_sky_body()
	_draw_castle_far()
	_draw_hills()

	for tree: Vector3 in [
		Vector3(150, 615, 1.0), Vector3(330, 600, 0.8),
		Vector3(950, 610, 0.9), Vector3(1150, 600, 0.75),
	]:
		_draw_tree(tree.x, tree.y, tree.z)

	for firefly: Vector2 in [
		Vector2(420, 470), Vector2(505, 560), Vector2(760, 430), Vector2(920, 520),
		Vector2(1080, 470), Vector2(250, 520), Vector2(640, 600),
	]:
		draw_circle(firefly, 5.0, Color(1.0, 0.9, 0.4, 0.10))
		draw_circle(firefly, 2.0, Color(1.0, 0.94, 0.55, 0.85))


func _draw_tree(x: float, base_y: float, scale: float) -> void:
	draw_rect(Rect2(x - 6 * scale, base_y - 64 * scale, 12 * scale, 64 * scale), Color("#241a12"))
	draw_circle(Vector2(x, base_y - 82 * scale), 34 * scale, Color("#1b3021"))
	draw_circle(Vector2(x - 24 * scale, base_y - 64 * scale), 24 * scale, Color("#223b28"))
	draw_circle(Vector2(x + 24 * scale, base_y - 64 * scale), 24 * scale, Color("#223b28"))
	draw_circle(Vector2(x, base_y - 100 * scale), 20 * scale, Color("#28452e"))


## Caverna: teto de pedra, estalactites, paredes e cogumelos brilhantes.
func _draw_cave() -> void:
	var deep := Color("#150f17")
	var rock := Color("#241a26")
	var rock_light := Color("#342637")

	draw_rect(Rect2(0, 0, 1280, 720), deep)

	# Parede de fundo, com veios de rocha.
	draw_rect(Rect2(0, 100, 1280, 620), Color("#1c1420"))
	for i in range(10):
		var wy := 230.0 + i * 44.0
		draw_line(Vector2(0, wy), Vector2(1280, wy - 16.0), Color(0, 0, 0, 0.16), 2.0)

	draw_rect(Rect2(0, 0, 1280, 280), rock)

	# Teto irregular.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 95),
		Vector2(1175, 150), Vector2(1085, 100), Vector2(975, 175),
		Vector2(860, 120), Vector2(735, 190), Vector2(620, 130),
		Vector2(500, 195), Vector2(375, 135), Vector2(255, 180),
		Vector2(145, 120), Vector2(55, 165), Vector2(0, 105),
	]), rock_light)

	# Estalactites.
	for spike: Vector3 in [
		Vector3(90, 255, 17), Vector3(230, 230, 13), Vector3(355, 275, 20),
		Vector3(520, 235, 15), Vector3(655, 265, 19), Vector3(805, 225, 13),
		Vector3(950, 280, 22), Vector3(1095, 240, 15), Vector3(1210, 260, 17),
	]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(spike.x - spike.z, 115),
			Vector2(spike.x + spike.z, 115),
			Vector2(spike.x, spike.y),
		]), rock_light)
		draw_line(Vector2(spike.x - spike.z * 0.4, 118), Vector2(spike.x, spike.y),
			Color(1, 1, 1, 0.05), 2.0)

	# Paredes laterais.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(120, 0), Vector2(92, 210), Vector2(140, 400),
		Vector2(72, 570), Vector2(0, 720),
	]), rock)
	draw_colored_polygon(PackedVector2Array([
		Vector2(1280, 0), Vector2(1160, 0), Vector2(1188, 200), Vector2(1142, 390),
		Vector2(1208, 565), Vector2(1280, 720),
	]), rock)

	# Estalagmites vindas do chão.
	for spike: Vector3 in [
		Vector3(210, 560, 26), Vector3(430, 585, 18),
		Vector3(1010, 565, 24), Vector3(1140, 590, 16),
	]:
		draw_colored_polygon(PackedVector2Array([
			Vector2(spike.x - spike.z, 662), Vector2(spike.x + spike.z, 662),
			Vector2(spike.x, spike.y),
		]), Color("#2b1f2d"))

	# Pilares de rocha ao fundo, para dar profundidade à caverna.
	for pillar: Vector3 in [
		Vector3(455, 520, 42), Vector3(825, 500, 52), Vector3(640, 470, 26),
	]:
		var px := pillar.x
		var top := pillar.y
		var w := pillar.z
		draw_colored_polygon(PackedVector2Array([
			Vector2(px - w, 680), Vector2(px - w * 0.6, top),
			Vector2(px + w * 0.4, top - 18), Vector2(px + w, 680),
		]), Color("#332634"))
		draw_line(Vector2(px - w * 0.6, top), Vector2(px - w, 680), Color(1, 1, 1, 0.04), 2.0)

	# Brilho de água no fundo e cogumelos.
	draw_circle(Vector2(640, 620), 190, Color(0.10, 0.35, 0.45, 0.12))
	draw_circle(Vector2(640, 610), 150, Color(0.15, 0.55, 0.7, 0.08))
	for x: float in [185.0, 760.0, 1075.0]:
		_draw_mushroom(x, 656.0, 1.0 if x < 500.0 else 0.8)


func _draw_mushroom(x: float, base_y: float, scale: float) -> void:
	draw_circle(Vector2(x, base_y - 16 * scale), 18 * scale, Color(0.4, 0.9, 0.85, 0.07))
	draw_line(Vector2(x, base_y), Vector2(x, base_y - 14 * scale), Color("#3a3040"), 3.0 * scale)
	draw_circle(Vector2(x, base_y - 16 * scale), 7 * scale, Color("#59c9bd"))
	draw_circle(Vector2(x, base_y - 18 * scale), 4 * scale, Color("#b6fff2"))


## Deserto: dunas, colunas quebradas e um arco em ruínas.
func _draw_desert() -> void:
	_draw_stars()
	_draw_sky_body()

	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 545), Vector2(170, 470), Vector2(350, 520), Vector2(530, 450),
		Vector2(710, 510), Vector2(900, 440), Vector2(1100, 500), Vector2(1280, 455),
		Vector2(1280, 720), Vector2(0, 720),
	]), _level["hill_far"])
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 640), Vector2(240, 550), Vector2(470, 635), Vector2(700, 560),
		Vector2(950, 640), Vector2(1280, 580), Vector2(1280, 720), Vector2(0, 720),
	]), _level["hill_near"])

	_draw_column(170.0, 610.0, 150.0, true)
	_draw_column(365.0, 600.0, 95.0, true)
	_draw_column(1015.0, 605.0, 120.0, true)
	_draw_ruin_arch(640.0, 590.0)

	# Coluna caída.
	draw_rect(Rect2(760, 642, 120, 16), Color("#9c794d"))
	for i in range(3):
		draw_line(Vector2(766 + i * 38, 643), Vector2(766 + i * 38, 657), Color("#7c5c36"), 1.2)


func _draw_column(x: float, base_y: float, height: float, broken: bool) -> void:
	var stone := Color("#b08a5a")
	var dark := stone.darkened(0.32)
	var light := stone.lightened(0.22)

	draw_rect(Rect2(x - 19, base_y - 16, 38, 16), dark)
	draw_rect(Rect2(x - 12, base_y - height, 24, height - 16), stone)
	draw_rect(Rect2(x - 12, base_y - height, 8, height - 16), light)
	for i in range(3):
		draw_line(Vector2(x - 6 + i * 6, base_y - height + 6), Vector2(x - 6 + i * 6, base_y - 18), dark, 1.0)
	for i in range(3):
		var drum_y := base_y - height + 22.0 + i * 28.0
		if drum_y < base_y - 20.0:
			draw_line(Vector2(x - 12, drum_y), Vector2(x + 12, drum_y), dark, 1.0)

	if broken:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 12, base_y - height),
			Vector2(x - 6, base_y - height - 10),
			Vector2(x + 2, base_y - height + 1),
			Vector2(x + 12, base_y - height - 7),
			Vector2(x + 12, base_y - height + 6),
			Vector2(x - 12, base_y - height + 6),
		]), stone)
	else:
		draw_rect(Rect2(x - 17, base_y - height - 10, 34, 11), light)
		draw_rect(Rect2(x - 17, base_y - height - 10, 34, 3), dark)


func _draw_ruin_arch(cx: float, base_y: float) -> void:
	var stone := Color("#a37e4f")
	_draw_column(cx - 95, base_y, 155.0, false)
	_draw_column(cx + 95, base_y, 155.0, false)
	# Verga quebrada: um lado caiu.
	draw_rect(Rect2(cx - 115, base_y - 170, 132, 15), stone)
	draw_rect(Rect2(cx - 115, base_y - 170, 132, 4), stone.lightened(0.2))
	draw_rect(Rect2(cx + 33, base_y - 176, 82, 15), stone.darkened(0.12))


## Bosque de cristal: aurora, estrelas e grandes cristais brilhantes.
func _draw_crystal() -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 150), Vector2(320, 95), Vector2(640, 155), Vector2(960, 85),
		Vector2(1280, 125), Vector2(1280, 250), Vector2(960, 205), Vector2(640, 265),
		Vector2(320, 205), Vector2(0, 265),
	]), Color(0.2, 0.8, 0.85, 0.07))

	_draw_stars()
	_draw_sky_body()

	_draw_shard(95.0, 645.0, 205.0, 40.0)
	_draw_shard(245.0, 645.0, 135.0, 27.0)
	_draw_shard(1035.0, 645.0, 225.0, 46.0)
	_draw_shard(1185.0, 645.0, 155.0, 30.0)
	_draw_shard(170.0, 650.0, 72.0, 18.0)
	_draw_shard(905.0, 650.0, 62.0, 16.0)

	for sparkle: Vector2 in [
		Vector2(470, 300), Vector2(760, 260), Vector2(880, 380),
		Vector2(560, 430), Vector2(1100, 320), Vector2(180, 380),
	]:
		draw_circle(sparkle, 2.4, Color(0.75, 1.0, 1.0, 0.85))


func _draw_shard(x: float, base_y: float, height: float, width: float) -> void:
	var main := Color("#49b9c9").lerp(_level["hill_near"], 0.15)
	main.a = 0.92
	var light := main.lightened(0.35)
	var dark := main.darkened(0.35)
	var tip := Vector2(x, base_y - height)
	var left := Vector2(x - width, base_y - height * 0.28)
	var right := Vector2(x + width, base_y - height * 0.28)
	var bottom_l := Vector2(x - width * 0.8, base_y)
	var bottom_r := Vector2(x + width * 0.8, base_y)

	draw_circle(Vector2(x, base_y - height * 0.5), width * 1.6, Color(main.r, main.g, main.b, 0.07))
	draw_colored_polygon(PackedVector2Array([left, tip, right, bottom_r, bottom_l]), main)
	draw_colored_polygon(PackedVector2Array([left, tip, Vector2(x, base_y)]), light)
	draw_colored_polygon(PackedVector2Array([tip, right, Vector2(x, base_y)]), dark)


## Salão do castelo: paredes de pedra, janelas em arco, colunas e bandeiras.
func _draw_castle_hall() -> void:
	var wall := Color("#2a2230")
	var wall_dark := Color("#1d1722")
	var stone := Color("#453a52")
	var stone_light := Color("#5c4f6b")

	draw_rect(Rect2(0, 0, 1280, 720), wall_dark)
	draw_rect(Rect2(0, 0, 1280, 600), wall)

	# Juntas dos blocos de pedra.
	var y := 60.0
	var row := 0
	while y <= 600.0:
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0, 0, 0, 0.18), 1.5)
		var x := 0.0 if row % 2 == 0 else 45.0
		while x < 1280.0:
			draw_line(Vector2(x, y - 60.0), Vector2(x, y), Color(0, 0, 0, 0.12), 1.0)
			x += 90.0
		y += 60.0
		row += 1

	# Janelas em arco com a noite lá fora.
	for wx: float in [300.0, 640.0, 980.0]:
		draw_circle(Vector2(wx, 190), 64, Color("#0d1220"))
		draw_rect(Rect2(wx - 64, 190, 128, 150), Color("#0d1220"))
		draw_arc(Vector2(wx, 190), 64, PI, TAU, 28, stone_light, 6.0)
		draw_line(Vector2(wx - 64, 190), Vector2(wx - 64, 340), stone_light, 6.0)
		draw_line(Vector2(wx + 64, 190), Vector2(wx + 64, 340), stone_light, 6.0)
		draw_line(Vector2(wx, 126), Vector2(wx, 340), Color("#2c3448"), 3.0)
		draw_line(Vector2(wx - 64, 250), Vector2(wx + 64, 250), Color("#2c3448"), 3.0)
		for star: Vector2 in [Vector2(wx - 30, 170), Vector2(wx + 24, 150), Vector2(wx + 40, 205)]:
			draw_circle(star, 1.5, Color(1, 1, 1, 0.6))
	draw_circle(Vector2(640, 175), 22, Color("#f2e6c8"))
	draw_circle(Vector2(650, 168), 22, Color("#0d1220"))

	# Colunas.
	for cx: float in [120.0, 480.0, 800.0, 1160.0]:
		draw_rect(Rect2(cx - 20, 78, 40, 522), stone)
		draw_rect(Rect2(cx - 20, 78, 12, 522), stone_light)
		draw_rect(Rect2(cx - 28, 78, 56, 14), stone_light)
		draw_rect(Rect2(cx - 26, 586, 52, 14), stone_light)
		draw_rect(Rect2(cx - 26, 586, 52, 4), stone)

	# Bandeiras do reino.
	for bx: float in [200.0, 1080.0]:
		draw_rect(Rect2(bx - 17, 150, 34, 100), Color("#8e2330"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 17, 250), Vector2(bx + 17, 250), Vector2(bx, 272),
		]), Color("#8e2330"))
		draw_rect(Rect2(bx - 17, 150, 34, 6), Color("#e0b23c"))
		draw_circle(Vector2(bx, 196), 7, Color("#e0b23c"))

	# Tochas nas colunas.
	for tx: float in [120.0, 1160.0]:
		draw_rect(Rect2(tx - 3, 300, 6, 26), Color("#4a2f1c"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx - 8, 300), Vector2(tx, 272), Vector2(tx + 8, 300),
		]), Color("#ff9a2e"))
		draw_circle(Vector2(tx, 292), 22, Color(1.0, 0.6, 0.2, 0.08))

	# Rodapé de pedra entre a parede e o chão.
	draw_rect(Rect2(0, 600, 1280, 120), Color("#1a1520"))


## Pântano: árvores mortas, névoa em camadas, poças e vaga-lumes.
func _draw_swamp() -> void:
	var mist := Color(0.55, 0.72, 0.66, 0.10)
	draw_rect(Rect2(0, 0, 1280, 720), Color("#16221f"))

	# Lua esverdeada atrás da névoa.
	draw_circle(Vector2(920, 150), 96, Color(0.62, 0.78, 0.68, 0.16))
	draw_circle(Vector2(920, 150), 58, Color(0.78, 0.90, 0.78, 0.22))

	# Árvores retorcidas ao fundo.
	for tree: Array in [
		[90.0, 0.9], [300.0, 0.7], [560.0, 1.0],
		[820.0, 0.8], [1080.0, 1.1], [1240.0, 0.7],
	]:
		var tx: float = tree[0]
		var s: float = tree[1]
		draw_rect(Rect2(tx - 13 * s, 300, 26 * s, 360), Color("#1c2a22"))
		draw_rect(Rect2(tx - 13 * s, 300, 9 * s, 360), Color("#24352a"))
		for side: float in [-1.0, 1.0]:
			draw_line(
				Vector2(tx, 400), Vector2(tx + side * 90 * s, 300),
				Color("#1c2a22"), 9.0 * s
			)
			draw_line(
				Vector2(tx + side * 40 * s, 360),
				Vector2(tx + side * 110 * s, 250),
				Color("#1c2a22"), 6.0 * s
			)
		# Musgo pendurado.
		for i in range(4):
			var mx := tx - 30 * s + i * 20 * s
			draw_line(
				Vector2(mx, 300), Vector2(mx + 4, 300 + 70 * s + i * 12),
				Color(0.32, 0.48, 0.30, 0.55), 3.0
			)

	# Camadas de névoa.
	draw_rect(Rect2(0, 250, 1280, 120), mist)
	draw_rect(Rect2(0, 420, 1280, 90), Color(0.55, 0.72, 0.66, 0.07))

	# Poças da frente.
	for puddle: Array in [[150.0, 120.0], [520.0, 90.0], [890.0, 140.0], [1180.0, 100.0]]:
		var px: float = puddle[0]
		var pw: float = puddle[1]
		draw_rect(Rect2(px - pw * 0.5, 648, pw, 12), Color(0.18, 0.29, 0.30, 0.55))
		draw_line(
			Vector2(px - pw * 0.4, 650), Vector2(px + pw * 0.3, 650),
			Color(0.62, 0.82, 0.78, 0.35), 2.0
		)

	# Vaga-lumes.
	for i in range(14):
		var fx := fmod(i * 97.0 + 43.0, 1280.0)
		var fy := 300.0 + fmod(i * 61.0, 330.0)
		var pulse := 0.35 + 0.35 * sin(i * 1.7)
		draw_circle(Vector2(fx, fy), 3.0, Color(0.85, 1.0, 0.55, pulse))
		draw_circle(Vector2(fx, fy), 8.0, Color(0.85, 1.0, 0.55, pulse * 0.2))

	# Juncos.
	for i in range(18):
		var rx := fmod(i * 71.0 + 15.0, 1280.0)
		var rh := 26.0 + fmod(i * 13.0, 26.0)
		draw_line(Vector2(rx, 662), Vector2(rx - 4.0, 662 - rh), Color(0.28, 0.40, 0.25), 2.0)
		draw_circle(Vector2(rx - 4.0, 662 - rh), 3.0, Color(0.36, 0.30, 0.18))


## Masmorra: parede de pedra, celas com grades, correntes e tochas.
func _draw_dungeon() -> void:
	var stone := Color("#2b2c38")
	var stone_dark := Color("#1c1d26")
	var stone_light := Color("#3c3e4e")
	draw_rect(Rect2(0, 0, 1280, 720), stone_dark)

	# Parede de blocos.
	var y := 0.0
	var row := 0
	while y < 620.0:
		var x := 0.0 if row % 2 == 0 else 40.0
		while x < 1280.0:
			draw_rect(Rect2(x + 2, y + 2, 76, 56), stone)
			draw_line(Vector2(x + 2, y + 2), Vector2(x + 78, y + 2), stone_light, 1.5)
			x += 80.0
		y += 60.0
		row += 1

	# Celas com grades.
	for cx: float in [180.0, 640.0, 1100.0]:
		draw_rect(Rect2(cx - 96, 140, 192, 300), Color("#0d0e14"))
		draw_rect(Rect2(cx - 96, 140, 192, 300), Color(0.05, 0.05, 0.08, 0.85))
		for bar in range(7):
			var bx := cx - 88.0 + bar * 29.0
			draw_line(Vector2(bx, 140), Vector2(bx, 440), Color("#4a4c5e"), 6.0)
			draw_line(Vector2(bx, 140), Vector2(bx, 440), Color("#5d6075"), 2.0)
		draw_line(Vector2(cx - 100, 160), Vector2(cx + 100, 160), Color("#4a4c5e"), 8.0)
		draw_line(Vector2(cx - 100, 412), Vector2(cx + 100, 412), Color("#4a4c5e"), 8.0)
		# Ossos no fundo da cela.
		draw_line(Vector2(cx - 40, 430), Vector2(cx + 30, 420), Color("#c9c3ad"), 3.0)
		draw_circle(Vector2(cx - 42, 430), 6.0, Color("#d6d0ba"))
		draw_circle(Vector2(cx + 32, 418), 5.0, Color("#d6d0ba"))

	# Correntes penduradas entre as celas.
	for chain_x: float in [370.0, 900.0]:
		var ly := 120.0
		while ly < 260.0:
			draw_arc(Vector2(chain_x, ly), 7.0, 0.0, TAU, 10, Color("#5a5c6c"), 2.5)
			ly += 12.0
		draw_arc(Vector2(chain_x, 268), 12.0, PI * 0.15, PI * 0.85, 12, Color("#6a6c7e"), 4.0)

	# Tochas nas pilastras.
	for tx: float in [420.0, 860.0]:
		draw_rect(Rect2(tx - 20, 80, 40, 540), Color("#24252f"))
		draw_rect(Rect2(tx - 20, 80, 10, 540), Color("#31323e"))
		draw_rect(Rect2(tx - 4, 300, 8, 26), Color("#4a2f1c"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx - 10, 300), Vector2(tx, 268), Vector2(tx + 10, 300),
		]), Color("#ff9a2e"))
		draw_circle(Vector2(tx, 292), 26, Color(1.0, 0.6, 0.2, 0.09))

	# Água suja no chão.
	draw_rect(Rect2(0, 640, 1280, 26), Color(0.14, 0.16, 0.20, 0.6))
	draw_line(Vector2(0, 642), Vector2(1280, 642), Color(0.35, 0.40, 0.46, 0.4), 2.0)


## Sala do trono: arco vermelho, trono no estrado, tapete, colunas e braseiros.
func _draw_throne_room() -> void:
	var wall := Color("#1b0f16")
	var wall_light := Color("#2a1620")
	draw_rect(Rect2(0, 0, 1280, 720), wall)

	# Arco e janela da lua de sangue.
	draw_circle(Vector2(640, 250), 210, wall_light)
	draw_rect(Rect2(430, 250, 420, 350), wall_light)
	draw_circle(Vector2(640, 220), 158, Color("#12070c"))
	draw_rect(Rect2(482, 220, 316, 260), Color("#12070c"))
	draw_arc(Vector2(640, 220), 158, PI, TAU, 36, Color("#3a1a24"), 8.0)
	draw_line(Vector2(482, 220), Vector2(482, 480), Color("#3a1a24"), 8.0)
	draw_line(Vector2(798, 220), Vector2(798, 480), Color("#3a1a24"), 8.0)
	draw_circle(Vector2(640, 220), 112, Color("#5c1420"))
	draw_circle(Vector2(640, 220), 86, Color("#7a1a28"))
	draw_circle(Vector2(668, 204), 74, Color("#5c1420"))

	# Bandeiras vermelhas ao lado da janela.
	for bx: float in [440.0, 840.0]:
		draw_rect(Rect2(bx - 19, 120, 38, 120), Color("#6e1626"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 19, 240), Vector2(bx + 19, 240), Vector2(bx, 265),
		]), Color("#6e1626"))
		draw_rect(Rect2(bx - 19, 120, 38, 6), Color("#c9963a"))

	# Colunas laterais.
	for cx: float in [110.0, 1170.0]:
		draw_rect(Rect2(cx - 22, 60, 44, 600), Color("#2b1a24"))
		draw_rect(Rect2(cx - 22, 60, 13, 600), Color("#3a2530"))
		draw_rect(Rect2(cx - 30, 60, 60, 14), Color("#3a2530"))
		draw_rect(Rect2(cx - 30, 646, 60, 14), Color("#3a2530"))

	# Estrado e tapete.
	draw_rect(Rect2(500, 600, 280, 60), Color("#2f1b26"))
	draw_rect(Rect2(535, 572, 210, 30), Color("#38202c"))
	draw_rect(Rect2(565, 548, 150, 26), Color("#412633"))
	draw_rect(Rect2(585, 548, 110, 112), Color("#8e1c2b"))
	draw_rect(Rect2(585, 548, 6, 112), Color("#c9963a"))
	draw_rect(Rect2(689, 548, 6, 112), Color("#c9963a"))

	# Trono.
	draw_rect(Rect2(600, 356, 80, 192), Color("#2a1a22"))
	draw_rect(Rect2(606, 368, 68, 140), Color("#431f2c"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(600, 356), Vector2(592, 322), Vector2(614, 348),
	]), Color("#6e1626"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(680, 356), Vector2(688, 322), Vector2(666, 348),
	]), Color("#6e1626"))
	draw_rect(Rect2(590, 470, 100, 42), Color("#8e1c2b"))
	draw_rect(Rect2(590, 470, 100, 6), Color("#c9963a"))
	draw_rect(Rect2(584, 512, 16, 36), Color("#24161d"))
	draw_rect(Rect2(680, 512, 16, 36), Color("#24161d"))
	# Caveira no encosto.
	draw_circle(Vector2(640, 402), 15, Color("#d8cdb8"))
	draw_rect(Rect2(632, 402, 16, 12), Color("#d8cdb8"))
	draw_circle(Vector2(634, 400), 4, Color("#1b0f16"))
	draw_circle(Vector2(646, 400), 4, Color("#1b0f16"))
	draw_rect(Rect2(636, 408, 8, 3), Color("#1b0f16"))

	# Braseiros.
	for bx: float in [165.0, 1115.0]:
		draw_line(Vector2(bx - 14, 656), Vector2(bx, 606), Color("#3a2530"), 6.0)
		draw_line(Vector2(bx + 14, 656), Vector2(bx, 606), Color("#3a2530"), 6.0)
		draw_rect(Rect2(bx - 20, 596, 40, 12), Color("#2b1a24"))
		draw_circle(Vector2(bx, 588), 30, Color(1.0, 0.45, 0.15, 0.10))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 13, 596), Vector2(bx - 4, 560), Vector2(bx, 544),
			Vector2(bx + 4, 560), Vector2(bx + 13, 596),
		]), Color("#ff7a1f"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx - 5, 596), Vector2(bx, 566), Vector2(bx + 5, 596),
		]), Color("#ffd166"))

	# Correntes penduradas.
	for cx: float in [380.0, 900.0]:
		draw_line(Vector2(cx, 0), Vector2(cx, 90), Color("#4a3a44"), 2.5)
		for i in range(4):
			draw_arc(Vector2(cx, 96 + i * 14), 5.0, 0.0, TAU, 12, Color("#4a3a44"), 2.0)


## Castelo visto de longe, usado na fase da floresta.
func _draw_castle_far() -> void:
	var stone: Color = Color("#3b3550").lerp(_level["hill_near"], 0.25)
	stone.a = 0.96
	var stone_dark: Color = stone.darkened(0.28)
	var roof := Color("#5c2233")
	roof.a = 0.95
	var glow := Color(1.0, 0.76, 0.36, 0.85)

	# Torres laterais com telhado pontudo.
	for tower_x: float in [452.0, 764.0]:
		draw_rect(Rect2(tower_x, 232, 64, 330), stone)
		draw_rect(Rect2(tower_x + 52, 232, 12, 330), stone_dark)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tower_x - 8, 234), Vector2(tower_x + 32, 158),
			Vector2(tower_x + 72, 234),
		]), roof)

	# Muralha central com ameias.
	draw_rect(Rect2(516, 262, 248, 300), stone)
	for i in range(7):
		draw_rect(Rect2(516 + i * 40, 238, 24, 26), stone)

	# Janelas acesas nas torres e na muralha.
	for window: Vector2 in [
		Vector2(474, 300), Vector2(786, 300), Vector2(556, 296), Vector2(696, 296),
	]:
		draw_rect(Rect2(window, Vector2(10, 18)), glow)
		draw_rect(Rect2(window + Vector2(-2, -4), Vector2(14, 2)), stone_dark)

	# Bandeiras do reino.
	for banner_x: float in [596.0, 662.0]:
		draw_rect(Rect2(banner_x, 286, 24, 68), Color("#8e2330"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(banner_x, 354), Vector2(banner_x + 24, 354),
			Vector2(banner_x + 12, 370),
		]), Color("#8e2330"))
		draw_rect(Rect2(banner_x + 9, 306, 6, 6), Color("#e0b23c"))


func _build_level() -> void:
	var ground: Array = _level["ground"]
	var platforms: Array = _level["platforms"]
	var coin_spots: Array = _level["coins"]
	var ground_style: String = _level.get("ground_style", "stone")
	var platform_style: String = _level.get("platform_style", "stone")

	for rect: Rect2 in ground:
		_create_body(rect, _level["ground_color"], _level["ground_top"], true, ground_style)
	for rect: Rect2 in WALLS:
		_create_body(rect, Color.TRANSPARENT, Color.TRANSPARENT, false)
	for rect: Rect2 in platforms:
		_create_body(rect, _level["platform_color"], _level["platform_top"], true, platform_style)

	for spot: Vector2 in coin_spots:
		var coin := CoinScene.instantiate()
		coin.position = spot
		coin.collected.connect(_on_coin_collected)
		add_child(coin)
		_total_coins += 1

	for data: Dictionary in _level.get("enemies", []):
		var enemy := EnemyScene.instantiate()
		enemy.kind = String(data.get("kind", "goblin"))
		enemy.min_x = float(data.get("min_x", 0.0))
		enemy.max_x = float(data.get("max_x", 100.0))
		enemy.base_y = float(data.get("y", 660.0))
		enemy.speed = float(data.get("speed", 62.0))
		enemy.position = Vector2(float(data.get("x", 100.0)), enemy.base_y)
		add_child(enemy)


func _create_body(
	rect: Rect2,
	color: Color,
	top_color: Color,
	draw_visual: bool = true,
	tex_style: String = "stone"
) -> void:
	var body := StaticBody2D.new()
	body.position = rect.get_center()

	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)

	if not draw_visual:
		add_child(body)
		return

	var half := rect.size * 0.5
	var polygon := Polygon2D.new()
	polygon.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
	])
	polygon.color = color
	body.add_child(polygon)

	var top := Polygon2D.new()
	top.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, -half.y + 6), Vector2(-half.x, -half.y + 6),
	])
	top.color = top_color
	body.add_child(top)

	# Textura do chão conforme o tema da fase.
	var bricks := Brick.new()
	bricks.size = rect.size
	bricks.brick_size = Vector2(46, 18) if rect.size.y >= 30.0 else Vector2(38, 14)
	bricks.style = tex_style
	bricks.tuft_color = top_color.lightened(0.12)
	match tex_style:
		"wood":
			bricks.line_color = Color(0.10, 0.06, 0.03, 0.5)
		"sand":
			bricks.line_color = Color(0.18, 0.12, 0.06, 0.18)
			bricks.light_color = Color(1, 1, 1, 0.10)
		"grass":
			bricks.line_color = Color(0, 0, 0, 0.18)
		"crystal":
			bricks.line_color = Color(0.6, 0.95, 1.0, 0.22)
			bricks.light_color = Color(1, 1, 1, 0.12)
		"rock":
			bricks.line_color = Color(0, 0, 0, 0.28)
		_:
			bricks.line_color = Color(0, 0, 0, 0.22)
	body.add_child(bricks)

	add_child(body)


func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.position = Vector2(640, 360)
	add_child(_camera)
	_camera.make_current()


func _build_player() -> void:
	_player = PlayerScene.instantiate()
	_player.position = _level["spawn"]
	_player.fell.connect(_on_player_fell)
	add_child(_player)


func _build_goal() -> void:
	var rect: Rect2 = _level["door"]
	_door = Door.new()
	_door.size = rect.size
	_door.position = rect.get_center()
	_door.locked = bool(_level.get("boss", false))
	add_child(_door)

	var area := Area2D.new()
	area.position = rect.get_center()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	area.body_entered.connect(_on_goal_entered)


func _build_boss() -> void:
	_boss = BossScene.instantiate()
	_boss.position = _level["boss_pos"]
	_boss.floor_y = _level["boss_pos"].y
	_boss.min_x = _level["boss_min_x"]
	_boss.max_x = _level["boss_max_x"]
	_boss.max_hp = 6
	_boss.hp = 6
	_boss_max_hp = 6
	_boss.defeated.connect(_on_boss_defeated)
	_boss.slammed.connect(_on_boss_slam)
	_boss.blasted.connect(_on_boss_blast)
	_boss.phase_changed.connect(_on_boss_phase)
	add_child(_boss)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_level_label = Label.new()
	_level_label.position = Vector2(0, 14)
	_level_label.size = Vector2(1280, 28)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override("font_size", 20)
	_level_label.modulate = Color(1, 1, 1, 0.9)
	layer.add_child(_level_label)

	_score_label = Label.new()
	_score_label.position = Vector2(24, 48)
	_score_label.add_theme_font_size_override("font_size", 24)
	layer.add_child(_score_label)

	_record_label = Label.new()
	_record_label.position = Vector2(24, 82)
	_record_label.add_theme_font_size_override("font_size", 15)
	_record_label.modulate = Color(1, 1, 1, 0.7)
	layer.add_child(_record_label)

	_boss_label = Label.new()
	_boss_label.position = Vector2(390, 42)
	_boss_label.size = Vector2(500, 24)
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_label.add_theme_font_size_override("font_size", 17)
	_boss_label.add_theme_color_override("font_color", Color("#ff8a80"))
	layer.add_child(_boss_label)

	_message_label = Label.new()
	_message_label.position = Vector2(0, 250)
	_message_label.size = Vector2(1280, 60)
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.add_theme_font_size_override("font_size", 36)
	layer.add_child(_message_label)

	_message_timer = Timer.new()
	_message_timer.one_shot = true
	_message_timer.timeout.connect(_clear_message)
	add_child(_message_timer)

	_hint_label = Label.new()
	_hint_label.position = Vector2(0, 676)
	_hint_label.size = Vector2(1280, 28)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 15)
	_hint_label.modulate = Color(1, 1, 1, 0.6)
	layer.add_child(_hint_label)

	_level_label.text = "Fase %d/%d — %s" % [_level_index + 1, _level_count, _level["name"]]
	_update_score()
	_update_record()
	_update_boss_hp()
	_hint_label.text = "A/D ou setas para andar · Espaço para pular · R para reiniciar · M para som · Esc menu"


func _build_game_over() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)

	_overlay = Control.new()
	_overlay.visible = false
	layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	_overlay.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.05, 0.72)

	var title := Label.new()
	title.text = "GAME OVER"
	title.position = Vector2(0, 250)
	title.size = Vector2(1280, 80)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color("#ff6b6b"))
	_overlay.add_child(title)

	_overlay_reason = Label.new()
	_overlay_reason.position = Vector2(0, 340)
	_overlay_reason.size = Vector2(1280, 30)
	_overlay_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_reason.add_theme_font_size_override("font_size", 22)
	_overlay.add_child(_overlay_reason)

	_overlay_score = Label.new()
	_overlay_score.position = Vector2(0, 390)
	_overlay_score.size = Vector2(1280, 30)
	_overlay_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_score.add_theme_font_size_override("font_size", 22)
	_overlay.add_child(_overlay_score)

	var retry := Label.new()
	retry.text = "Pressione R para reiniciar a fase"
	retry.position = Vector2(0, 450)
	retry.size = Vector2(1280, 30)
	retry.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	retry.add_theme_font_size_override("font_size", 20)
	retry.modulate = Color(1, 1, 1, 0.85)
	_overlay.add_child(retry)


func _update_score() -> void:
	_score_label.text = "Moedas: %d / %d" % [_coins, _total_coins]
	if _overlay_score != null:
		_overlay_score.text = _score_label.text


func _update_record() -> void:
	if Game.best_score > 0:
		_record_label.text = "Recorde: %d moedas em %.1f s" % [Game.best_score, Game.best_time]
	else:
		_record_label.text = "Sem recorde ainda"


func _update_boss_hp() -> void:
	if _boss_label == null:
		return
	if not bool(_level.get("boss", false)):
		_boss_label.text = ""
		queue_redraw()
		return
	if _boss_defeated:
		_boss_label.text = "SENHOR DAS TREVAS DERROTADO"
	elif is_instance_valid(_boss):
		var phase: int = 1
		if _boss.max_hp > 0:
			if _boss.hp <= _boss.max_hp / 3:
				phase = 3
			elif _boss.hp <= _boss.max_hp * 2 / 3:
				phase = 2
		_boss_label.text = "SENHOR DAS TREVAS — FASE %d/3" % phase
	else:
		_boss_label.text = ""
	queue_redraw()


func _on_mute_changed(muted: bool) -> void:
	if muted:
		_show_message("Som desligado. Pressione M para ligar.", 1.6)
	else:
		_show_message("Som ligado.", 1.2)


func _on_coin_collected() -> void:
	_coins += 1
	_update_score()
	if _coins >= _total_coins and not _finished:
		if bool(_level.get("boss", false)) and not _boss_defeated:
			_show_message("Moedas coletadas! Agora derrote o chefe.", 1.8)
		else:
			_show_message("Tudo coletado! Vá até a porta dourada.", 1.8)


func _on_player_fell() -> void:
	_game_over("Você caiu no abismo.")


func _game_over(reason: String) -> void:
	if _dead or _finished:
		return
	_dead = true
	_player.stop()
	_message_timer.stop()
	_message_label.text = ""
	_hint_label.text = "R para reiniciar a fase · Esc para o menu"
	_overlay_reason.text = reason
	Audio.stop_music()
	Audio.sfx("gameover")
	_update_score()
	_update_boss_hp()
	_overlay.visible = true


func _on_goal_entered(body: Node2D) -> void:
	if _finished or _dead or not body is CharacterBody2D:
		return
	if bool(_level.get("boss", false)) and not _boss_defeated:
		_show_message("Derrote o chefe primeiro.", 1.5)
		return
	if _coins < _total_coins:
		_show_message("Faltam %d moeda(s)." % (_total_coins - _coins), 1.5)
		return
	_finish()


func _on_boss_defeated() -> void:
	_boss_defeated = true
	_boss = null
	_door.set_locked(false)
	for hazard: Node in get_tree().get_nodes_in_group("hazard"):
		hazard.queue_free()
	Audio.stop_music()
	Audio.sfx("door")
	Audio.play_music("victory")
	for i in range(4):
		_spawn_burst(
			Vector2(640, 560) + Vector2(randf_range(-160, 160), randf_range(-120, 60)),
			Color("#ffa53d"), 30.0
		)
	_shake(14.0, 0.5)
	_update_boss_hp()
	_show_message("Chefe derrotado! A porta do trono está livre.", 2.8)


func _on_boss_slam(origin: Vector2) -> void:
	_shake(11.0, 0.35)
	for direction: float in [-1.0, 1.0]:
		var wave := Shockwave.new()
		wave.position = Vector2(origin.x, 660.0)
		wave.direction = direction
		add_child(wave)
	_spawn_burst(Vector2(origin.x, 652.0), Color("#ff8a3d"), 26.0)


func _on_boss_blast(origin: Vector2) -> void:
	_spawn_burst(origin, Color("#ffb347"), 26.0)
	_shake(6.0, 0.2)


func _on_boss_phase(phase: int) -> void:
	_shake(12.0, 0.45)
	_spawn_burst(Vector2(_boss.global_position.x, _boss.global_position.y - 20),
		Color("#ff4d5e"), 36.0)
	_show_message("O Senhor das Trevas está furioso! Fase %d." % phase, 1.8)


func _finish() -> void:
	_finished = true
	_player.stop()
	Game.add_level(_coins, _elapsed)

	if _level_index < _level_count - 1:
		_transitioning = true
		Game.current_level = _level_index + 1
		Audio.sfx("door")
		_show_message("Fase concluída! %d/%d moedas" % [_coins, _total_coins], 1.4)
		_hint_label.text = "Preparando a próxima fase..."
		await get_tree().create_timer(1.4).timeout
		get_tree().reload_current_scene()
		return

	var is_record := Game.finish_run()
	Audio.stop_music()
	Audio.play_music("victory")
	_show_message(
		"Você salvou o reino! %d moedas em %.1f s." % [Game.run_coins, Game.run_time],
		0.0
	)
	_hint_label.text = "R para jogar de novo · Esc para o menu"
	if is_record:
		_message_label.text += "  Novo recorde!"
	_update_record()


func _show_message(text: String, seconds: float) -> void:
	_message_label.text = text
	_message_timer.stop()
	if seconds > 0.0:
		_message_timer.start(seconds)


func _clear_message() -> void:
	if not _finished:
		_message_label.text = ""
