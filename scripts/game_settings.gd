extends RefCounted
## Device preferences are independent of campaign slots.

const DEFAULTS := {"display_mode": "fullscreen", "resolution": "1280x720", "combat_speed": "normal"}
const RESOLUTIONS := {
	"1024x600": Vector2i(1024, 600), "1280x720": Vector2i(1280, 720),
	"1600x900": Vector2i(1600, 900), "1920x1080": Vector2i(1920, 1080),
}
const SPEEDS := {"normal": 1, "fast": 5, "instant": -1}

var values: Dictionary = DEFAULTS.duplicate()
var _path: String


func _init(path: String = "user://settings.json") -> void:
	_path = path


func read() -> void:
	values = DEFAULTS.duplicate()
	if not FileAccess.file_exists(_path):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(_path)) == OK and json.data is Dictionary:
		values = _validated(json.data)


func update(changes: Dictionary) -> Error:
	var candidate := _validated(changes)
	var temp := "%s.%d.%d.tmp" % [_path, OS.get_process_id(), Time.get_ticks_usec()]
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var success := file.store_string(JSON.stringify(candidate, "\t") + "\n")
	file.flush()
	var error := file.get_error()
	file.close()
	if success and error == OK:
		error = DirAccess.rename_absolute(temp, _path)
	elif error == OK:
		error = ERR_FILE_CANT_WRITE
	if error != OK:
		DirAccess.remove_absolute(temp)
		return error
	values = candidate
	return OK


func combat_pace() -> int:
	return SPEEDS[values["combat_speed"]]


func apply_display(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if values["display_mode"] == "fullscreen":
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		window.size = RESOLUTIONS[values["resolution"]]


static func _validated(source: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	if source.get("display_mode") in ["fullscreen", "windowed"]:
		result["display_mode"] = source["display_mode"]
	if RESOLUTIONS.has(source.get("resolution")):
		result["resolution"] = source["resolution"]
	if SPEEDS.has(source.get("combat_speed")):
		result["combat_speed"] = source["combat_speed"]
	return result
