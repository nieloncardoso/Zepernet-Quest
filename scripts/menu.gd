extends Node2D
## Menu de entrada: título, opções (jogar, som e como jogar) e fundo medieval.
##
## Tudo é desenhado por código, como o resto do jogo. As opções funcionam pelo
## teclado (setas/W/S, Enter/Espaço) e também pelo mouse.

const GOLD := Color("#e0b23c")
const GOLD_LIGHT := Color("#f4d47a")
const INK := Color("#120d14")
const CREAM := Color("#efe6d2")

const OPTION_Y := [330.0, 392.0, 454.0]
const OPTION_RECT := Rect2(430, 0, 420, 46)

var _time := 0.0
var _selected := 0
var _help := false
var _starting := false

var _layers: CanvasLayer
var _root: Control
var _title: Label
var _subtitle: Label
var _options: Array[Label] = []
var _best: Label
var _hint: Label
var _footer: Label
var _help_panel: ColorRect
var _help_label: Label


func _ready() -> void:
	Game.load_save()
	_build_ui()
	Audio.mute_changed.connect(_on_mute_changed)
	Audio.play_music("stage")
	_refresh()


func _build_ui() -> void:
	_layers = CanvasLayer.new()
	add_child(_layers)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layers.add_child(root)
	_root = root

	_title = _make_label(root, "ZEPERNET QUEST", 66, GOLD_LIGHT, 86, 10)
	_title.add_theme_constant_override("outline_size", 14)
	_title.add_theme_color_override("font_outline_color", INK)

	_subtitle = _make_label(
		root, "Uma aventura medieval em 8 fases", 21, Color(0.78, 0.80, 0.72), 168, 4
	)

	for i in range(3):
		var option := _make_label(root, "", 28, CREAM, OPTION_Y[i], 3)
		option.add_theme_constant_override("outline_size", 8)
		option.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.9))
		_options.append(option)

	_best = _make_label(root, "", 20, Color(0.85, 0.78, 0.55), 536, 3)
	_hint = _make_label(root, "Enter para começar  ·  setas para escolher", 19,
		Color(0.72, 0.74, 0.68), 610, 3)
	_footer = _make_label(root, "Godot 4.7  ·  desenhado e tocado por código  ·  M liga/desliga o som",
		15, Color(0.58, 0.60, 0.56), 676, 3)

	_help_panel = ColorRect.new()
	_help_panel.color = Color(0.03, 0.02, 0.04, 0.9)
	_help_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_panel.visible = false
	root.add_child(_help_panel)

	_help_label = _make_label(root, "", 21, CREAM, 96, 4)
	_help_label.add_theme_constant_override("outline_size", 6)
	_help_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.03, 0.9))
	_help_label.text = """COMO JOGAR

A / seta esquerda   andar para a esquerda
D / seta direita   andar para a direita
Espaço / W / seta cima   pular (segure para pular mais alto)
R   reiniciar a fase
M   ligar ou desligar o som
1 até 8   ir direto para uma fase
Esc   voltar ao menu

Pegue as moedas e chegue ao portão dourado de cada fase.

Na última fase, o Senhor das Trevas tem 6 pontos de vida em 3 fases:
ele investe, salta soltando ondas de choque e dispara bolas de fogo.
Só um pisão na cabeça tira vida. Encostar nele custa um dos seus 3 corações.

Enter ou Esc para voltar"""
	_help_label.visible = false

	_refresh()


func _make_label(parent: Node, text: String, size: int, color: Color,
		y: float, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.position = Vector2(0, y)
	label.size = Vector2(1280, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if outline > 0:
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _refresh() -> void:
	var texts := ["JOGAR", "SOM: %s" % ("DESLIGADO" if Audio.muted else "LIGADO"), "COMO JOGAR"]
	for i in range(_options.size()):
		_options[i].text = texts[i]
		_options[i].add_theme_color_override(
			"font_color", GOLD_LIGHT if i == _selected else CREAM
		)
		_options[i].modulate.a = 1.0 if i == _selected else 0.78

	if Game.best_score > 0:
		_best.text = "Recorde: %d moedas em %.1f s" % [Game.best_score, Game.best_time]
	else:
		_best.text = "Nenhum recorde ainda — seja o primeiro a salvar o reino"


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	_hint.modulate.a = 0.55 + 0.35 * sin(_time * 3.2)
	_title.modulate = Color(1, 1, 1, 0.94 + 0.06 * sin(_time * 1.8))


func _unhandled_input(event: InputEvent) -> void:
	if _starting:
		return

	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		# No navegador o código físico pode vir errado para setas/Enter/Esc,
		# então o lógico (keycode) tem prioridade.
		var code := key.keycode
		if code == 0:
			code = key.physical_keycode
		if _help:
			if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_BACKSPACE]:
				_close_help()
				get_viewport().set_input_as_handled()
			return
		match code:
			KEY_UP, KEY_W:
				_select(_selected - 1)
			KEY_DOWN, KEY_S:
				_select(_selected + 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_activate()
			KEY_ESCAPE:
				get_viewport().set_input_as_handled()
		Audio.play_music("stage")
		return

	if _help:
		return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		for i in range(OPTION_Y.size()):
			var rect := Rect2(OPTION_RECT.position + Vector2(0, OPTION_Y[i]),
				OPTION_RECT.size)
			if rect.has_point(motion.position) and _selected != i:
				_select(i)
				break

	elif event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			for i in range(OPTION_Y.size()):
				var rect := Rect2(OPTION_RECT.position + Vector2(0, OPTION_Y[i]),
					OPTION_RECT.size)
				if rect.has_point(click.position):
					_select(i)
					_activate()
					break


func _select(index: int) -> void:
	var wrapped := wrapi(index, 0, _options.size())
	if wrapped == _selected:
		return
	_selected = wrapped
	Audio.sfx("coin")
	_refresh()


func _activate() -> void:
	match _selected:
		0:
			_start_game()
		1:
			Audio.toggle_mute()
			Audio.sfx("coin")
		2:
			_help = true
			_help_panel.visible = true
			_help_label.visible = true
			_set_menu_visible(false)
			Audio.sfx("door")


func _close_help() -> void:
	_help = false
	_help_panel.visible = false
	_help_label.visible = false
	_set_menu_visible(true)
	Audio.sfx("coin")


func _set_menu_visible(visible_now: bool) -> void:
	_title.visible = visible_now
	_subtitle.visible = visible_now
	_best.visible = visible_now
	_hint.visible = visible_now
	_footer.visible = visible_now and not _help
	for option in _options:
		option.visible = visible_now


func _start_game() -> void:
	_starting = true
	Audio.sfx("door")
	Game.start_run()
	Game.current_level = 0
	_root.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_root, "modulate:a", 1.0, 0.25)
	await get_tree().create_timer(0.26).timeout
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_mute_changed(_muted: bool) -> void:
	_refresh()


## Fundo: noite, lua, castelo, floresta, névoa e lanternas.
func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#0a1018"))

	# Céu em faixas.
	var bands := [
		[0.0, 720.0, Color("#0a1018")],
		[0.0, 520.0, Color("#0d1723")],
		[0.0, 340.0, Color("#12202c")],
		[0.0, 200.0, Color("#162a33")],
	]
	for band: Array in bands:
		draw_rect(Rect2(0, band[0], 1280, band[1]), band[2])

	# Estrelas.
	for i in range(46):
		var sx := fmod(i * 163.0 + 37.0, 1280.0)
		var sy := 24.0 + fmod(i * 97.0, 330.0)
		var twinkle := 0.25 + 0.55 * absf(sin(_time * 0.9 + i * 1.3))
		draw_circle(Vector2(sx, sy), 1.2 + fmod(i * 0.7, 1.2),
			Color(0.85, 0.9, 1.0, twinkle))

	# Lua com halo.
	draw_circle(Vector2(1010, 150), 108, Color(0.75, 0.82, 0.78, 0.05))
	draw_circle(Vector2(1010, 150), 78, Color(0.85, 0.90, 0.85, 0.09))
	draw_circle(Vector2(1010, 150), 58, Color("#e8e4cc"))
	draw_circle(Vector2(1026, 138), 14, Color(0.82, 0.80, 0.70))
	draw_circle(Vector2(994, 168), 8, Color(0.82, 0.80, 0.70))
	draw_circle(Vector2(1018, 168), 5, Color(0.86, 0.84, 0.74))

	# Montanhas ao longe.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 520), Vector2(170, 380), Vector2(330, 480), Vector2(470, 360),
		Vector2(640, 500), Vector2(820, 390), Vector2(1010, 480), Vector2(1180, 400),
		Vector2(1280, 460), Vector2(1280, 640), Vector2(0, 640),
	]), Color("#141f28"))

	# Castelo no morro, à direita.
	_draw_castle(Vector2(1030, 560), 1.0)

	# Morro e floresta.
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 600), Vector2(220, 520), Vector2(470, 570), Vector2(760, 510),
		Vector2(1030, 560), Vector2(1280, 520), Vector2(1280, 720), Vector2(0, 720),
	]), Color("#0d1714"))

	for tree: Array in [
		[70.0, 430.0, 1.0], [140.0, 460.0, 0.8], [230.0, 420.0, 1.1],
		[330.0, 470.0, 0.9], [430.0, 440.0, 1.0], [520.0, 478.0, 0.75],
		[700.0, 470.0, 0.8], [800.0, 440.0, 0.95], [880.0, 480.0, 0.7],
	]:
		_draw_pine(tree[0], tree[1], tree[2])

	# Névoa baixa.
	for i in range(3):
		var fog_y := 520.0 + i * 34.0
		draw_rect(Rect2(0, fog_y, 1280, 26), Color(0.55, 0.68, 0.62, 0.045))

	# Chão.
	draw_rect(Rect2(0, 640, 1280, 80), Color("#0a120f"))
	draw_rect(Rect2(0, 640, 1280, 4), Color(0.32, 0.45, 0.30, 0.5))
	for i in range(40):
		var gx := fmod(i * 47.0 + 11.0, 1280.0)
		var gh := 6.0 + fmod(i * 5.0, 10.0)
		draw_line(Vector2(gx, 642), Vector2(gx - 3, 642 - gh),
			Color(0.24, 0.36, 0.24, 0.6), 2.0)

	# Lanternas acesas ao lado do menu.
	_draw_lantern(190.0, 640.0)
	_draw_lantern(1090.0, 640.0)

	# Caixa da opção escolhida.
	if not _help:
		for i in range(OPTION_Y.size()):
			var rect := Rect2(OPTION_RECT.position + Vector2(0, OPTION_Y[i]),
				OPTION_RECT.size)
			if i == _selected:
				draw_rect(rect, Color(0.88, 0.70, 0.24, 0.10))
				draw_rect(rect, Color(0.88, 0.70, 0.24, 0.55), false, 2.0)
				var cy := rect.position.y + rect.size.y * 0.5
				draw_colored_polygon(PackedVector2Array([
					Vector2(rect.position.x - 22, cy),
					Vector2(rect.position.x - 10, cy - 8),
					Vector2(rect.position.x - 10, cy + 8),
				]), GOLD)
				draw_colored_polygon(PackedVector2Array([
					Vector2(rect.position.x + rect.size.x + 22, cy),
					Vector2(rect.position.x + rect.size.x + 10, cy - 8),
					Vector2(rect.position.x + rect.size.x + 10, cy + 8),
				]), GOLD)
			else:
				draw_rect(rect, Color(1, 1, 1, 0.03))


func _draw_castle(origin: Vector2, scale_factor: float) -> void:
	var stone := Color("#1a2430")
	var stone_light := Color("#243140")
	var roof := Color("#2b1a24")
	var glow := Color(1.0, 0.78, 0.35, 0.75)
	var o := origin

	# Muralha com ameias.
	draw_rect(Rect2(o.x - 190 * scale_factor, o.y - 120 * scale_factor,
		380 * scale_factor, 130 * scale_factor), stone)
	for i in range(9):
		var bx := o.x - 186 * scale_factor + i * 44 * scale_factor
		draw_rect(Rect2(bx, o.y - 136 * scale_factor, 24 * scale_factor,
			18 * scale_factor), stone_light)

	# Torres.
	for tower: Array in [[-150.0, 150.0], [0.0, 190.0], [150.0, 150.0]]:
		var tx: float = o.x + tower[0] * scale_factor
		var th: float = tower[1] * scale_factor
		draw_rect(Rect2(tx - 34 * scale_factor, o.y - th, 68 * scale_factor,
			th + 8), stone)
		draw_rect(Rect2(tx - 34 * scale_factor, o.y - th, 12 * scale_factor,
			th + 8), stone_light)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx - 46 * scale_factor, o.y - th),
			Vector2(tx, o.y - th - 74 * scale_factor),
			Vector2(tx + 46 * scale_factor, o.y - th),
		]), roof)
		draw_rect(Rect2(tx - 2, o.y - th - 118 * scale_factor, 4,
			30 * scale_factor), Color("#4a4652"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx + 2, o.y - th - 116 * scale_factor),
			Vector2(tx + 34 * scale_factor, o.y - th - 104 * scale_factor),
			Vector2(tx + 2, o.y - th - 92 * scale_factor),
		]), Color("#7a2030"))
		# Janelas acesas.
		for wy in range(2):
			draw_rect(Rect2(tx - 8 * scale_factor,
				o.y - th + (50 + wy * 46) * scale_factor,
				16 * scale_factor, 24 * scale_factor), glow)

	# Portão em arco.
	draw_circle(Vector2(o.x, o.y - 60 * scale_factor), 44 * scale_factor, roof)
	draw_rect(Rect2(o.x - 44 * scale_factor, o.y - 60 * scale_factor,
		88 * scale_factor, 70 * scale_factor), roof)
	draw_arc(Vector2(o.x, o.y - 60 * scale_factor), 44 * scale_factor, PI, TAU, 20,
		stone_light, 4.0)
	draw_line(Vector2(o.x, o.y - 100 * scale_factor), Vector2(o.x, o.y),
		Color("#0b0d12"), 3.0)

	# Janelas da muralha.
	for i in range(5):
		var wx := o.x - 160 * scale_factor + i * 80 * scale_factor
		draw_rect(Rect2(wx, o.y - 96 * scale_factor, 12 * scale_factor,
			20 * scale_factor), glow)


func _draw_pine(x: float, base_y: float, s: float) -> void:
	var dark := Color("#0b1411")
	var dark_light := Color("#0f1c16")
	draw_rect(Rect2(x - 5 * s, base_y - 40 * s, 10 * s, 60 * s), Color("#0a100d"))
	for layer in range(3):
		var w := (44.0 - layer * 10.0) * s
		var top := base_y - (60.0 + layer * 34.0) * s
		var bottom := base_y - (10.0 + layer * 30.0) * s
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - w, bottom),
			Vector2(x, top),
			Vector2(x + w, bottom),
		]), dark if layer % 2 == 0 else dark_light)


func _draw_lantern(x: float, floor_y: float) -> void:
	draw_rect(Rect2(x - 4, floor_y - 190, 8, 190), Color("#2a1e16"))
	draw_rect(Rect2(x - 16, floor_y - 214, 32, 26), Color("#3a2a1c"))
	draw_rect(Rect2(x - 12, floor_y - 210, 24, 18), Color("#ffb347"))
	var flicker := 1.0 + 0.18 * sin(_time * 7.0 + x)
	draw_circle(Vector2(x, floor_y - 200), 34 * flicker, Color(1.0, 0.62, 0.2, 0.06))
	draw_circle(Vector2(x, floor_y - 200), 14 * flicker, Color(1.0, 0.72, 0.28, 0.16))
	draw_circle(Vector2(x, floor_y - 201), 7, Color(1.0, 0.94, 0.65, 0.9))
