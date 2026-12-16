extends RefCounted
## Slot IO. A completed temporary file replaces the destination in one rename.

const Snapshot := preload("res://scripts/campaign_snapshot.gd")
const Camp := preload("res://scripts/camp_manager.gd")
const FORMAT_VERSION := 1
const COMPATIBLE_GAME_VERSIONS := ["0.2.0", "0.2.1", "0.2.2", "0.2.3", "0.2.4"]
const MAX_BYTES := 16 * 1024 * 1024

var _directory: String


func _init(directory: String = "user://saves") -> void:
	_directory = directory


func has_slot(slot: String) -> bool:
	return _valid_slot(slot) and FileAccess.file_exists(_path(slot))


func save_slot(slot: String, camp: Camp) -> Dictionary:
	if not _valid_slot(slot):
		return _failure("Invalid save slot name.")
	if camp == null:
		return _failure("There is no campaign to save.")
	var data := Snapshot.encode(camp)
	var document := {
		"format_version": FORMAT_VERSION,
		"game_version": ProjectSettings.get_setting("application/config/version"),
		"saved_at": int(Time.get_unix_time_from_system()),
		"campaign": data,
	}
	var contents := JSON.stringify(document, "\t", false, true).to_utf8_buffer()
	if contents.size() > MAX_BYTES:
		return _failure("The campaign exceeds the save size limit.")
	if Snapshot.decode(data) == null:
		return _failure("The current campaign state could not be saved safely.")
	var error := DirAccess.make_dir_recursive_absolute(_directory)
	if error != OK:
		return _failure("Could not create the save directory.", error)
	var path := _path(slot)
	var temporary := "%s.%d.%d.tmp" % [path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return _failure("Could not open a temporary save file.", FileAccess.get_open_error())
	var written := file.store_buffer(contents)
	file.flush()
	error = file.get_error()
	file.close()
	if not written or error != OK:
		DirAccess.remove_absolute(temporary)
		return _failure("Could not write the save file.")
	error = DirAccess.rename_absolute(temporary, path)
	if error != OK:
		DirAccess.remove_absolute(temporary)
		return _failure("Could not replace the save slot.", error)
	return {"ok": true, "message": "Campaign saved to %s." % slot}


func load_slot(slot: String) -> Dictionary:
	if not _valid_slot(slot):
		return _failure("Invalid save slot name.")
	var file := FileAccess.open(_path(slot), FileAccess.READ)
	if file == null:
		return _failure("Could not open the save slot.", FileAccess.get_open_error())
	if file.get_length() > MAX_BYTES:
		return _failure("The save file exceeds the size limit.")
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return _failure("The save file contains invalid JSON.")
	var document: Dictionary = json.data
	if document.get("format_version") != FORMAT_VERSION or document.get("game_version") not in COMPATIBLE_GAME_VERSIONS:
		return _failure("This save uses an unsupported version.", ERR_UNAVAILABLE)
	var saved_at: Variant = document.get("saved_at")
	if not (saved_at is float or saved_at is int) or not is_finite(saved_at) or saved_at < 0 or saved_at > 253402300799 or saved_at != floor(saved_at):
		return _failure("The save file has an invalid timestamp.")
	var camp := Snapshot.decode(document.get("campaign"))
	if camp == null:
		return _failure("The save file contains invalid campaign data.")
	return {"ok": true, "message": "Campaign loaded from %s." % slot, "camp": camp,
		"saved_at": int(saved_at)}


func list_slots() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(_directory):
		return result
	for filename in DirAccess.get_files_at(_directory):
		var slot := filename.get_basename()
		if filename.get_extension() != "json" or not _valid_slot(slot):
			continue
		var loaded := load_slot(slot)
		var item := {"slot": slot, "ok": loaded["ok"], "message": loaded["message"]}
		if loaded["ok"]:
			item["house_name"] = loaded["camp"].house_name
			item["day"] = loaded["camp"].day
			item["saved_at"] = loaded["saved_at"]
		result.append(item)
	return result


func _path(slot: String) -> String:
	return _directory.path_join(slot + ".json")


static func _valid_slot(slot: String) -> bool:
	if slot.is_empty() or slot.length() > 40:
		return false
	for character in slot:
		if not character in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			return false
	# Device names are reserved even when followed by .json on Windows.
	return slot not in ["con", "prn", "aux", "nul", "com0", "com1", "com2", "com3", "com4",
		"com5", "com6", "com7", "com8", "com9", "lpt0", "lpt1", "lpt2", "lpt3", "lpt4",
		"lpt5", "lpt6", "lpt7", "lpt8", "lpt9"]


static func _failure(message: String, error: int = ERR_FILE_CORRUPT) -> Dictionary:
	return {"ok": false, "message": message, "error": error}
