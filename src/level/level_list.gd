class_name LevelList
extends Resource
## The ordered campaign. One resource, edited in the inspector, holding every
## LevelData in play order.
##
## This exists so nothing has to scan the filesystem at runtime. Directory scanning
## behaves differently in an exported build than it does in the editor, and that is
## exactly the kind of bug that only shows up after you ship.

@export var levels: Array[LevelData] = []


func size() -> int:
	return levels.size()


func get_level(index: int) -> LevelData:
	if index < 0 or index >= levels.size():
		return null
	return levels[index]


## -1 when the level is not in the campaign, which is what an unsaved test scene
## run straight from the editor will return.
func index_of_id(id: String) -> int:
	for i in levels.size():
		if levels[i] != null and levels[i].id == id:
			return i
	return -1
