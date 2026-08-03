extends Node
## Every sound in the game goes through this node. Nothing else creates an
## AudioStreamPlayer, and nothing else touches the audio buses.
##
## It owns two music players so one can fade out while the other fades in, plus a
## small pool of one-shot players for sound effects. It never generates audio: it
## only loads files the developer put in assets/audio/ and plays them. If a file
## is missing it warns once and stays silent, so a level with no track yet is
## still playable.

## How long a crossfade takes when the caller does not say.
@export var default_fade_time := 0.5
## Music volume in dB when fully faded in. Lower this if tracks are mastered hot.
@export var music_volume_db := 0.0
## Number of sound effects that can overlap before the oldest is cut off.
@export var sfx_voice_count := 8
## dB value treated as "silent". -60 is inaudible but avoids denormal noise.
@export var silence_db := -60.0

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

var _music_players: Array[AudioStreamPlayer] = []
var _active_music := 0
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_sfx := 0
var _fade_tween: Tween
var _warned_paths := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # music keeps playing while paused
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = MUSIC_BUS
		player.volume_db = silence_db
		add_child(player)
		_music_players.append(player)
	for i in sfx_voice_count:
		var player := AudioStreamPlayer.new()
		player.bus = SFX_BUS
		add_child(player)
		_sfx_players.append(player)
	print("AudioManager ready")


## Crossfade to a new track. Passing the stream that is already playing does nothing,
## so a level restart will not restart the music.
func play_music(stream: AudioStream, fade_time := -1.0) -> void:
	if fade_time < 0.0:
		fade_time = default_fade_time
	if stream == null:
		stop_music(fade_time)
		return
	var current := _music_players[_active_music]
	if current.stream == stream and current.playing:
		return
	_active_music = 1 - _active_music
	var incoming := _music_players[_active_music]
	incoming.stream = stream
	incoming.volume_db = silence_db
	incoming.play()
	_crossfade(incoming, current, fade_time)


## Convenience wrapper so callers can hold a path in a .tres instead of a preloaded
## resource. Missing files are not an error: the level just plays silent.
func play_music_path(path: String, fade_time := -1.0) -> void:
	play_music(_load_stream(path), fade_time)


func stop_music(fade_time := -1.0) -> void:
	if fade_time < 0.0:
		fade_time = default_fade_time
	var current := _music_players[_active_music]
	_kill_tween()
	_fade_tween = create_tween()
	_fade_tween.tween_property(current, "volume_db", silence_db, fade_time)
	_fade_tween.tween_callback(current.stop)


## Fire and forget. pitch_variation of 0.1 means +/- 10%, which is enough to stop
## a repeated sound (abducting a row of cows) from sounding like a machine gun.
func play_sfx(stream: AudioStream, pitch_variation := 0.0) -> void:
	if stream == null:
		return
	var player := _sfx_players[_next_sfx]
	_next_sfx = (_next_sfx + 1) % _sfx_players.size()
	player.stream = stream
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()


func play_sfx_path(path: String, pitch_variation := 0.0) -> void:
	play_sfx(_load_stream(path), pitch_variation)


func set_bus_volume(bus_name: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return
	AudioServer.set_bus_volume_db(index, linear_to_db(clampf(linear, 0.0, 1.0)))


func get_bus_volume(bus_name: String) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 0.0
	return db_to_linear(AudioServer.get_bus_volume_db(index))


func _crossfade(incoming: AudioStreamPlayer, outgoing: AudioStreamPlayer, fade_time: float) -> void:
	_kill_tween()
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_property(incoming, "volume_db", music_volume_db, fade_time)
	if outgoing.playing:
		_fade_tween.tween_property(outgoing, "volume_db", silence_db, fade_time)
		_fade_tween.chain().tween_callback(outgoing.stop)


func _kill_tween() -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()


func _load_stream(path: String) -> AudioStream:
	if path.is_empty():
		return null
	if not ResourceLoader.exists(path):
		if not _warned_paths.has(path):
			_warned_paths[path] = true
			push_warning("AudioManager: no audio file at %s yet. Playing silence." % path)
		return null
	return load(path) as AudioStream
