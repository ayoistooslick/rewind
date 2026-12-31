extends Node

func save(slot: String = "autosave") -> bool:
	return GameState.save_to_disk(slot)

func load(slot: String = "autosave") -> bool:
	return GameState.load_from_disk(slot)

func has_save(slot: String = "autosave") -> bool:
	return FileAccess.file_exists("user://" + slot + ".json")

func delete_save(slot: String = "autosave") -> void:
	var path := "user://" + slot + ".json"
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)