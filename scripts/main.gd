extends Node2D
## Fase única da Quest: monta o cenário, as moedas, o personagem e o HUD,
## e controla a vitória.

const PlayerScene := preload("res://scenes/player.tscn")
const CoinScene := preload("res://scenes/coin.tscn")

const SKY := Color("#151b2b")
const HILL_FAR := Color("#1f2740")
const HILL_NEAR := Color("#26314f")
const GROUND_COLOR := Color("#3d5a3d")
const GROUND_TOP := Color("#5a8f4f")
const PLATFORM_COLOR := Color("#4a4e69")
const PLATFORM_TOP := Color("#6c7086")

## Chão: x, y, largura, altura.
const SOLID: Array = [
	Rect2(0, 660, 380, 60),
	Rect2(520, 660, 300, 60),
	Rect2(960, 660, 320, 60),
]

## Paredes invisíveis nas bordas, para o personagem não sair da tela.
const WALLS: Array = [
	Rect2(-40, 0, 40, 720),
	Rect2(1280, 0, 40, 720),
]

const PLATFORMS: Array = [
	Rect2(400, 540, 150, 22),
	Rect2(590, 470, 170, 22),
	Rect2(880, 400, 150, 22),
	Rect2(1080, 320, 170, 22),
]

const COIN_SPOTS: Array = [
	Vector2(190, 610),
	Vector2(470, 510),
	Vector2(675, 445),
	Vector2(955, 375),
	Vector2(1165, 295),
	Vector2(610, 610),
]

const GOAL_RECT := Rect2(1206, 590, 54, 70)
const SPAWN := Vector2(70, 600)
const STARTS: Array = [
	Vector2(120, 90), Vector2(260, 150), Vector2(420, 60), Vector2(560, 120),
	Vector2(700, 70), Vector2(860, 140), Vector2(980, 60), Vector2(340, 220),
]

var _player: CharacterBody2D
var _score_label: Label
var _record_label: Label
var _message_label: Label
var _hint_label: Label
var _message_timer: Timer
var _overlay: Control
var _overlay_score: Label

var _coins := 0
var _total_coins := 0
var _elapsed := 0.0
var _started := false
var _finished := false
var _dead := false


func _ready() -> void:
	RenderingServer.set_default_clear_color(SKY)
	_build_level()
	_build_player()
	_build_goal()
	_build_hud()
	_build_game_over()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed(&"restart"):
		get_tree().reload_current_scene()
		return

	if not _started and (Input.get_axis(&"move_left", &"move_right") != 0.0 or Input.is_action_just_pressed(&"jump")):
		_started = true
	if _started and not _finished and not _dead:
		_elapsed += delta


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), SKY)

	for star: Vector2 in STARTS:
		draw_circle(star, 1.6, Color(1, 1, 1, 0.55))

	# Lua em quarto crescente.
	draw_circle(Vector2(1090, 120), 62, Color("#f2ecd0"))
	draw_circle(Vector2(1112, 104), 62, SKY)

	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, 520), Vector2(220, 380), Vector2(430, 520),
			Vector2(640, 360), Vector2(900, 540), Vector2(1280, 420),
			Vector2(1280, 720), Vector2(0, 720),
		]),
		HILL_FAR
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, 640), Vector2(300, 500), Vector2(560, 640),
			Vector2(880, 520), Vector2(1280, 610),
			Vector2(1280, 720), Vector2(0, 720),
		]),
		HILL_NEAR
	)


func _build_level() -> void:
	for rect: Rect2 in SOLID:
		_create_body(rect, GROUND_COLOR, GROUND_TOP)
	for rect: Rect2 in WALLS:
		_create_body(rect, Color.TRANSPARENT, Color.TRANSPARENT, false)
	for rect: Rect2 in PLATFORMS:
		_create_body(rect, PLATFORM_COLOR, PLATFORM_TOP)

	for spot: Vector2 in COIN_SPOTS:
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
	_player.position = SPAWN
	_player.fell.connect(_on_player_fell)
	add_child(_player)


func _build_goal() -> void:
	var door := Polygon2D.new()
	var half := GOAL_RECT.size * 0.5
	door.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y), Vector2(half.x, -half.y),
		Vector2(half.x, half.y), Vector2(-half.x, half.y),
	])
	door.color = Color("#c9a227")
	door.position = GOAL_RECT.get_center()
	add_child(door)

	var area := Area2D.new()
	area.position = GOAL_RECT.get_center()
	var shape := RectangleShape2D.new()
	shape.size = GOAL_RECT.size
	var collision := CollisionShape2D.new()
	collision.shape = shape
	area.add_child(collision)
	add_child(area)
	area.body_entered.connect(_on_goal_entered)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	_score_label = Label.new()
	_score_label.position = Vector2(24, 16)
	_score_label.add_theme_font_size_override("font_size", 24)
	layer.add_child(_score_label)

	_record_label = Label.new()
	_record_label.position = Vector2(24, 50)
	_record_label.add_theme_font_size_override("font_size", 16)
	_record_label.modulate = Color(1, 1, 1, 0.7)
	layer.add_child(_record_label)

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

	_update_score()
	_update_record()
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

	var reason := Label.new()
	reason.text = "Você caiu no abismo."
	reason.position = Vector2(0, 340)
	reason.size = Vector2(1280, 30)
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason.add_theme_font_size_override("font_size", 22)
	_overlay.add_child(reason)

	_overlay_score = Label.new()
	_overlay_score.position = Vector2(0, 390)
	_overlay_score.size = Vector2(1280, 30)
	_overlay_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay_score.add_theme_font_size_override("font_size", 22)
	_overlay.add_child(_overlay_score)

	var retry := Label.new()
	retry.text = "Pressione R para reiniciar"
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
		_record_label.text = "Recorde: %d moeda(s) em %.1f s" % [Game.best_score, Game.best_time]
	else:
		_record_label.text = "Sem recorde ainda"


func _on_coin_collected() -> void:
	_coins += 1
	_update_score()
	if _coins >= _total_coins and not _finished:
		_show_message("Tudo coletado! Vá até a porta dourada.", 1.8)


func _on_player_fell() -> void:
	if _finished or _dead:
		return
	_dead = true
	_player.stop()
	_message_timer.stop()
	_message_label.text = ""
	_hint_label.text = "R para reiniciar"
	_update_score()
	_overlay.visible = true


func _on_goal_entered(body: Node2D) -> void:
	if _finished or _dead or not body is CharacterBody2D:
		return
	if _coins < _total_coins:
		_show_message("Faltam %d moeda(s)." % (_total_coins - _coins), 1.5)
		return
	_finish()


func _finish() -> void:
	_finished = true
	_player.stop()
	var is_record := Game.save_run(_coins, _elapsed)
	_show_message("Fase concluída em %.1f s!" % _elapsed, 0.0)
	_update_record()
	_hint_label.text = "R para jogar de novo"
	if is_record:
		_message_label.text += "  Novo recorde!"


func _show_message(text: String, seconds: float) -> void:
	_message_label.text = text
	_message_timer.stop()
	if seconds > 0.0:
		_message_timer.start(seconds)


func _clear_message() -> void:
	if not _finished:
		_message_label.text = ""
