extends Node
## Estado global do jogo: recordes, salvamento e mapa de teclas.
##
## O progresso fica em `user://save.json` (na pasta de dados do Godot,
## fora do repositório). As teclas são criadas aqui para o projeto
## funcionar sem depender de configuração manual no editor.

const SAVE_PATH := "user://save.json"

var best_score: int = 0
var best_time: float = 0.0
var runs: int = 0

## Progresso da partida atual (uma partida = as oito fases seguidas).
var current_level := 0
var run_coins := 0
var run_time := 0.0
var run_active := false


func _ready() -> void:
	_setup_input()
	load_save()


func _setup_input() -> void:
	_add_action(&"move_left", [KEY_A, KEY_LEFT])
	_add_action(&"move_right", [KEY_D, KEY_RIGHT])
	_add_action(&"jump", [KEY_SPACE, KEY_W, KEY_UP])
	_add_action(&"restart", [KEY_R])


func _add_action(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)
		# Reserva pelo código lógico: alguns navegadores não informam o físico.
		var logical := InputEventKey.new()
		logical.keycode = key
		if not InputMap.action_has_event(action, logical):
			InputMap.action_add_event(action, logical)


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	best_score = int(data.get("best_score", 0))
	best_time = float(data.get("best_time", 0.0))
	runs = int(data.get("runs", 0))


## Começa uma partida nova na primeira fase.
func start_run() -> void:
	current_level = 0
	run_coins = 0
	run_time = 0.0
	run_active = true


## Soma o resultado da fase concluída ao total da partida.
func add_level(coins: int, time: float) -> void:
	run_coins += coins
	run_time += time


## Fecha a partida e grava o recorde (total de moedas e tempo).
func finish_run() -> bool:
	run_active = false
	return save_run(run_coins, run_time)


## Grava a partida e devolve `true` se ela virou recorde.
func save_run(score: int, time: float) -> bool:
	runs += 1
	var improved := score > best_score
	if score == best_score and (best_time <= 0.0 or time < best_time):
		improved = true
	if improved:
		best_score = score
		best_time = time

	var data := {
		"best_score": best_score,
		"best_time": best_time,
		"runs": runs,
		"last_played": Time.get_date_string_from_system(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()
	return improved
