extends Node
## Som do jogo: efeitos curtos e músicas em loop.
##
## Todos os WAV são gerados por `tools/gen_audio.py` (nada baixado). Este nó
## fica como autoload para a música continuar tocando quando a fase recarrega.
## A tecla **M** liga e desliga o som.

signal mute_changed(muted: bool)

const SFX := {
	"jump": preload("res://audio/jump.wav"),
	"coin": preload("res://audio/coin.wav"),
	"stomp": preload("res://audio/stomp.wav"),
	"boss_hit": preload("res://audio/boss_hit.wav"),
	"hurt": preload("res://audio/hurt.wav"),
	"gameover": preload("res://audio/gameover.wav"),
	"door": preload("res://audio/door.wav"),
	"victory": preload("res://audio/victory.wav"),
	"fireball": preload("res://audio/fireball.wav"),
	"roar": preload("res://audio/roar.wav"),
	"slam": preload("res://audio/slam.wav"),
}

const MUSIC := {
	"stage": preload("res://audio/music_stage.wav"),
	"boss": preload("res://audio/music_boss.wav"),
	"victory": preload("res://audio/music_victory.wav"),
}

const LOOPED := ["stage", "boss"]
const SFX_VOLUME := -5.0
const MUSIC_VOLUME := -12.0

var muted := false

var _music_player: AudioStreamPlayer
var _music_name := ""
var _music_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = MUSIC_VOLUME
	add_child(_music_player)

	for i in range(8):
		var player := AudioStreamPlayer.new()
		player.volume_db = SFX_VOLUME
		add_child(player)
		_sfx_players.append(player)

	_build_music_streams()


## Deixa as músicas em loop sem depender de configuração de importação.
func _build_music_streams() -> void:
	for track: String in LOOPED:
		var source: AudioStream = MUSIC[track]
		if source is not AudioStreamWAV:
			_music_streams[track] = source
			continue
		var wav := source as AudioStreamWAV
		var looped := wav.duplicate() as AudioStreamWAV
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_begin = 0
		looped.loop_end = int(round(looped.get_length() * float(looped.mix_rate)))
		_music_streams[track] = looped
	_music_streams["victory"] = MUSIC["victory"]


func sfx(name: String) -> void:
	var stream: AudioStream = SFX.get(name)
	if stream == null or muted:
		return
	var player := _sfx_players[_next_player]
	_next_player = (_next_player + 1) % _sfx_players.size()
	player.stream = stream
	player.play()


## Troca a música só quando for outra faixa; recarregar a fase não reinicia.
func play_music(track: String) -> void:
	if muted:
		return
	if track == _music_name and _music_player.playing:
		return
	var stream: AudioStream = _music_streams.get(track)
	if stream == null:
		return
	_music_name = track
	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_music_name = ""
	_music_player.stop()


func toggle_mute() -> void:
	muted = not muted
	AudioServer.set_bus_mute(0, muted)
	if not muted and _music_name != "":
		_music_player.play()
	mute_changed.emit(muted)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	var code := key.keycode
	if code == 0:
		code = key.physical_keycode
	if key.pressed and not key.echo and code == KEY_M:
		toggle_mute()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	_music_player.stop()
	_music_player.stream = null
	for player: AudioStreamPlayer in _sfx_players:
		player.stop()
		player.stream = null
	_music_streams.clear()

