class_name SaveStore
extends RefCounted

const SAVE_PATH: String = "user://my_succulent_save.json"
const BACKUP_PATH: String = "user://my_succulent_save.json.bak"
const TEMP_PATH: String = "user://my_succulent_save.json.tmp"


static func load_game(now_epoch: int) -> Dictionary:
	var loaded: Dictionary = _read_valid(SAVE_PATH)
	if not loaded.is_empty():
		return loaded
	var backup: Dictionary = _read_valid(BACKUP_PATH)
	if not backup.is_empty():
		return backup
	if FileAccess.file_exists(SAVE_PATH):
		var corrupt_path: String = "user://my_succulent_save.corrupt.%d.json" % now_epoch
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(corrupt_path))
	return GameRules.create_new_game(now_epoch)


static func save_game(save_data: Dictionary) -> Error:
	var temporary: FileAccess = FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if temporary == null:
		return FileAccess.get_open_error()
	temporary.store_string(JSON.stringify(save_data, "\t"))
	temporary.flush()
	var write_error: Error = temporary.get_error()
	temporary.close()
	if write_error != OK:
		return write_error

	var main_absolute: String = ProjectSettings.globalize_path(SAVE_PATH)
	var backup_absolute: String = ProjectSettings.globalize_path(BACKUP_PATH)
	var temporary_absolute: String = ProjectSettings.globalize_path(TEMP_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		var backup_error: Error = DirAccess.copy_absolute(main_absolute, backup_absolute)
		if backup_error != OK:
			return backup_error
		var remove_error: Error = DirAccess.remove_absolute(main_absolute)
		if remove_error != OK:
			return remove_error
	var rename_error: Error = DirAccess.rename_absolute(temporary_absolute, main_absolute)
	if rename_error != OK and FileAccess.file_exists(BACKUP_PATH):
		DirAccess.copy_absolute(backup_absolute, main_absolute)
	return rename_error


static func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return {}
	var result: Dictionary = parsed
	if int(result.get("save_version", 0)) != 1:
		return {}
	if not (result.get("plants", []) is Array):
		return {}
	return result
