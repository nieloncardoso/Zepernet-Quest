extends Node2D
## Textura do chão e das plataformas, escolhida por fase: grama, pedra de
## caverna, areia, cristal, madeira ou alvenaria do castelo.

var size := Vector2(100, 60)
var brick_size := Vector2(46, 20)
var style := "stone"
var line_color := Color(0, 0, 0, 0.22)
var light_color := Color(1, 1, 1, 0.07)
var tuft_color := Color(0.45, 0.65, 0.35)


func _draw() -> void:
	match style:
		"grass":
			_draw_grass()
		"rock":
			_draw_rock()
		"sand":
			_draw_sand()
		"crystal":
			_draw_crystal()
		"wood":
			_draw_wood()
		"swamp":
			_draw_swamp_mud()
		"dungeon":
			_draw_dungeon_stone()
		"none":
			pass
		_:
			_draw_stone()


## Alvenaria de castelo: tijolos alternados.
func _draw_stone() -> void:
	var half := size * 0.5
	var row := 0
	var y := -half.y

	while y < half.y - 0.5:
		var bottom := minf(y + brick_size.y, half.y)
		draw_line(Vector2(-half.x, y + 1.0), Vector2(half.x, y + 1.0), light_color, 1.0)
		if bottom < half.y - 0.5:
			draw_line(Vector2(-half.x, bottom), Vector2(half.x, bottom), line_color, 1.5)

		var offset := brick_size.x * 0.5 if row % 2 == 1 else 0.0
		var x := -half.x + offset
		while x < half.x - 1.0:
			if x > -half.x + 1.0:
				draw_line(Vector2(x, y), Vector2(x, bottom), line_color, 1.2)
			x += brick_size.x

		y += brick_size.y
		row += 1


## Terra com tufos de grama no topo.
func _draw_grass() -> void:
	var half := size * 0.5
	var x := -half.x + 5.0
	var i := 0
	while x < half.x - 3.0:
		var h := 4.0 + absf(sin(i * 1.7)) * 5.0
		var w := 2.5 + absf(cos(i * 2.3)) * 1.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - w, -half.y + 1.0),
			Vector2(x, -half.y - h),
			Vector2(x + w, -half.y + 1.0),
		]), tuft_color)
		x += 13.0
		i += 1

	# Pedrinhas e rachaduras discretas na terra.
	i = 0
	var y := -half.y + 20.0
	while y < half.y - 4.0:
		var cx := -half.x + 12.0 + fmod(i * 67.0, maxf(size.x - 24.0, 1.0))
		draw_circle(Vector2(cx, y), 1.6, line_color)
		y += 22.0
		i += 1


## Rocha irregular de caverna.
func _draw_rock() -> void:
	var half := size * 0.5
	var y := -half.y + 9.0
	var row := 0
	while y < half.y - 3.0:
		var offset := 18.0 if row % 2 == 1 else 0.0
		var x := -half.x + offset
		while x < half.x - 8.0:
			var crack := 4.0 + absf(sin(x * 0.7 + y)) * 6.0
			draw_line(Vector2(x, y - 4.0), Vector2(x + crack, y), line_color, 1.2)
			draw_line(Vector2(x + crack, y), Vector2(x + crack + 5.0, y - 3.0), line_color, 1.0)
			x += 34.0
		y += 17.0
		row += 1


## Areia com camadas e grãos.
func _draw_sand() -> void:
	var half := size * 0.5
	var y := -half.y + 12.0
	while y < half.y - 3.0:
		draw_line(Vector2(-half.x, y), Vector2(half.x, y - 1.0), line_color, 1.0)
		draw_line(Vector2(-half.x, y + 1.0), Vector2(half.x, y), light_color, 1.0)
		y += 14.0

	var i := 0
	while i < 14:
		var px := -half.x + fmod(i * 53.0, maxf(size.x - 8.0, 1.0)) + 4.0
		var py := -half.y + fmod(i * 37.0, maxf(size.y - 8.0, 1.0)) + 4.0
		draw_circle(Vector2(px, py), 1.0, line_color)
		i += 1


## Cristal: facetas diagonais.
func _draw_crystal() -> void:
	var half := size * 0.5
	var offset := -size.x
	while offset < size.x:
		draw_line(
			Vector2(-half.x + offset, half.y),
			Vector2(-half.x + offset + size.y, -half.y),
			line_color, 1.2
		)
		offset += 26.0

	draw_line(Vector2(-half.x, -half.y + 3.0), Vector2(half.x, -half.y + 3.0), light_color, 1.5)


## Plataformas de madeira do bosque.
func _draw_wood() -> void:
	var half := size * 0.5
	var y := -half.y
	var row := 0
	while y < half.y - 2.0:
		var bottom := minf(y + 10.0, half.y)
		draw_line(Vector2(-half.x, bottom), Vector2(half.x, bottom), line_color, 1.3)
		draw_line(Vector2(-half.x, y + 1.0), Vector2(half.x, y + 1.0), light_color, 1.0)
		var offset := 20.0 if row % 2 == 1 else 0.0
		var x := -half.x + offset
		while x < half.x - 2.0:
			draw_line(Vector2(x, y), Vector2(x, bottom), line_color, 1.0)
			x += 40.0
		y += 10.0
		row += 1


## Lama do pântano: manchas e bolhas.
func _draw_swamp_mud() -> void:
	var half := size * 0.5
	var i := 0
	while i < 12:
		var px := -half.x + fmod(i * 47.0, maxf(size.x - 10.0, 1.0)) + 5.0
		var py := -half.y + fmod(i * 29.0, maxf(size.y - 10.0, 1.0)) + 5.0
		draw_circle(Vector2(px, py), 4.0 + fmod(i * 3.0, 5.0), line_color)
		i += 1
	draw_line(Vector2(-half.x, -half.y + 3.0), Vector2(half.x, -half.y + 3.0),
		Color(0.55, 0.75, 0.45, 0.16), 2.5)
	# Poça rasa no topo.
	draw_rect(Rect2(-half.x + 6, -half.y + 2, size.x * 0.55, 4), Color(0.3, 0.45, 0.45, 0.3))


## Pedra escura da masmorra: blocos grandes e úmidos.
func _draw_dungeon_stone() -> void:
	var half := size * 0.5
	var y := -half.y
	var row := 0
	while y < half.y - 2.0:
		var bottom := minf(y + 17.0, half.y)
		draw_line(Vector2(-half.x, bottom), Vector2(half.x, bottom),
			Color(0, 0, 0, 0.34), 1.6)
		draw_line(Vector2(-half.x, y + 1.0), Vector2(half.x, y + 1.0),
			Color(1, 1, 1, 0.05), 1.0)
		var x := -half.x + (26.0 if row % 2 == 1 else 0.0)
		while x < half.x - 2.0:
			draw_line(Vector2(x, y), Vector2(x, bottom), Color(0, 0, 0, 0.26), 1.2)
			x += 52.0
		y += 17.0
		row += 1
	draw_line(Vector2(-half.x, -half.y + 3.0), Vector2(half.x, -half.y + 3.0),
		Color(0.42, 0.5, 0.55, 0.18), 2.0)

