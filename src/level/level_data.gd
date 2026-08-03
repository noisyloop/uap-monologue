class_name LevelData
extends Resource
## One level, described as data instead of code.
##
## There is a .tres file per level in resources/level_data/. The level select reads
## them, the level itself reads its own to know which music to start and how many
## cows exist. Adding a level to the game is: make the scene, make one of these,
## drag it into resources/level_list.tres. No script changes.

## Stable key used for save data. Never rename this after release or best times
## for the level are orphaned.
@export var id := ""
## Shown in the level select and on the level complete screen.
@export var display_name := ""
## The playable scene, e.g. res://levels/level_01.tscn
@export_file("*.tscn") var scene_path := ""
## The track for this level, e.g. res://assets/audio/music/level_01.wav
## Left as an empty string, or pointing at a file that does not exist yet, the
## level plays silent instead of crashing.
@export_file("*.wav", "*.ogg", "*.mp3") var music_path := ""
## How many cows the level contains. Only used for the "0 / 8" HUD readout before
## the level has counted its own cows.
@export var cow_total := 0
## Target time in seconds. Beating it is the "you played this well" bar.
@export var par_time := 60.0


func has_music() -> bool:
	return not music_path.is_empty() and ResourceLoader.exists(music_path)
