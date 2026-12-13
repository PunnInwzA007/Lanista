extends SceneTree

## Responsive check: drives the window through small and wide sizes.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1024, 600))
	await process_frame
	await process_frame
	var camp_scene = load("res://scenes/camp_screen.tscn").instantiate()
	root.add_child(camp_scene)
	current_scene = camp_scene
	await process_frame
	await process_frame
	print("RESPONSIVE: small viewport=%s root=%s" % [str(root.size), str(camp_scene.size)])
	_capture("responsive_1024")
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await process_frame
	await process_frame
	print("RESPONSIVE: wide viewport=%s root=%s" % [str(root.size), str(camp_scene.size)])
	_capture("responsive_1600")
	quit(0)


func _capture(label: String) -> void:
	var texture := root.get_texture()
	if texture == null:
		return
	var image := texture.get_image()
	if image != null:
		image.save_png(ProjectSettings.globalize_path("res://.godot/ui_%s.png" % label))
