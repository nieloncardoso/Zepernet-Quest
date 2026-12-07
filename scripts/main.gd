extends Node2D
## Fase atual: monta cenário, moedas, chefe e HUD a partir de `levels.gd`,
## e controla vitória, game over e a passagem para a próxima fase.

const PlayerScene := preload("res://scenes/player.tscn")
const CoinScene := preload("res://scenes/coin.tscn")
const BossScene := preload("res://scenes/boss.tscn")
const Levels := preload("res://scripts/levels.gd")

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
var _door_polygon: Polygon2D

var _boss = null
var _boss_max_hp := 0
var _boss_defeated := false
var _stomp_cooldown := 0.0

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
	_build_level()
	_build_player()
	_build_goal()
	if bool(_level.get("boss", false)):
		_build_boss()
	_build_hud()
	_build_game_over()
	_show_message(
		"Fase %d/%d — %s" % [_level_index + 1, _level_count, _level["name"]],
		2.2
	)


func _process(delta: float) -> void:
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


## Atalho de teste: teclas 1 a 6 pulam direto para a fase.
func _unhandled_input(event: InputEvent) -> void:
	if _transitioning or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	var index := int(key.physical_keycode) - int(KEY_1)
	if index >= 0 and index < _level_count:
		Game.start_run()
		Game.current_level = index
		_transitioning = true
		get_tree().reload_current_scene()


func _physics_process(delta: float) -> void:
	_stomp_cooldown = maxf(_stomp_cooldown - delta, 0.0)
	if _dead or _finished or _boss == null or not is_instance_valid(_boss):
		return
	if _stomp_cooldown > 0.0:
		return

	var player_rect := Rect2(_player.global_position - Vector2(14, 20), Vector2(28, 40))
	var boss_rect := Rect2(_boss.global_position - Vector2(45, 45), Vector2(90, 90))
	if not player_rect.intersects(boss_rect):
		return

	var player_bottom := player_rect.position.y + player_rect.size.y
	if _player.velocity.y > 0.0 and player_bottom <= boss_rect.position.y + 32.0:
		_stomp_cooldown = 0.55
		_player.bounce()
		if _boss.hit():
			_show_message("Golpe! O chefe perdeu vida.", 0.9)
		_update_boss_hp()
	else:
		_game_over("O chefe venceu desta vez.")


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), _level["sky"])

	if bool(_level.get("stars", true)):
		for star: Vector2 in STARS:
			draw_circle(star, 1.6, Color(1, 1, 1, 0.5))

	var body_color: Color = _level.get("sky_body", Color.TRANSPARENT)
	if body_color.a > 0.0:
		draw_circle(Vector2(1090, 120), 62, body_color)
		if bool(_level.get("crescent", false)):
			draw_circle(Vector2(1112, 104), 62, _level["sky"])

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


func _build_level() -> void:
	var ground: Array = _level["ground"]
	var platforms: Array = _level["platforms"]
	var coin_spots: Array = _level["coins"]

	for rect: Rect2 in ground:
		_create_body(rect, _level["ground_color"], _level["ground_top"])
	for rect: Rect2 in WALLS:
		_create_body(rect, Color.TRANSPARENT, Color.TRANSPARENT, false)
	for rect: Rect2 in platforms:
		_create_body(rect, _level["platform_color"], _level["platform_top"])

	for spot: Vector2 in coin_spots:
		var coin := CoinScene.instantiate()
		coin.position = spot
		coin.collected.connect(_on_coin_collected)
		add_child(coin)
		_total_coins += 1


func _create_body(rect: Rect2, color: Color, top_color: Color, draw_visual: bool = true) -> void:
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

	add_child(body)


func _build_player() -> void:
	_player = PlayerScene.instantiate()
	_player.position = _level["spawn"]
	_player.fell.connect(_on_player_fell)
	add_child(_player)


func _build_goal() -> void:
	var rect: Rect2 = _level["door"]
	_door_polygon = Polygon2D.new()
	var half := rect.size * 0.5
	_door_polygon.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
	])
	var locked := bool(_level.get("boss", false))
	_door_polygon.color = Color("#5b5b66") if locked else Color("#c9a227")
	_door_polygon.position = rect.get_center()
	add_child(_door_polygon)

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
	_boss.min_x = _level["boss_min_x"]
	_boss.max_x = _level["boss_max_x"]
	_boss.max_hp = 3
	_boss.hp = 3
	_boss_max_hp = 3
	_boss.defeated.connect(_on_boss_defeated)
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
	_boss_label.position = Vector2(940, 48)
	_boss_label.size = Vector2(316, 28)
	_boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_boss_label.add_theme_font_size_override("font_size", 20)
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
	_hint_label.text = "A/D ou setas para andar · Espaço para pular · R para reiniciar"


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
		return
	if _boss_defeated:
		_boss_label.text = "Chefe derrotado"
	elif is_instance_valid(_boss):
		_boss_label.text = "Chefe: %d/%d" % [_boss.hp, _boss_max_hp]
	else:
		_boss_label.text = ""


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
	_hint_label.text = "R para reiniciar a fase"
	_overlay_reason.text = reason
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
	_door_polygon.color = Color("#c9a227")
	_update_boss_hp()
	_show_message("Chefe derrotado! A porta está livre.", 2.5)


func _finish() -> void:
	_finished = true
	_player.stop()
	Game.add_level(_coins, _elapsed)

	if _level_index < _level_count - 1:
		_transitioning = true
		Game.current_level = _level_index + 1
		_show_message("Fase concluída! %d/%d moedas" % [_coins, _total_coins], 1.4)
		_hint_label.text = "Preparando a próxima fase..."
		await get_tree().create_timer(1.4).timeout
		get_tree().reload_current_scene()
		return

	var is_record := Game.finish_run()
	_show_message(
		"Você salvou o reino! %d moedas em %.1f s." % [Game.run_coins, Game.run_time],
		0.0
	)
	_hint_label.text = "R para jogar de novo"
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
