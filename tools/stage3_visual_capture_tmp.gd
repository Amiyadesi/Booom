extends SceneTree

const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const OUTPUT_DIR := "res://.omx/artifacts"


func _init() -> void:
	var dir := DirAccess.open("res://")
	if dir != null:
		dir.make_dir_recursive(".omx/artifacts")

	var packed := load(STAGE3_SCENE) as PackedScene
	if packed == null:
		push_error("stage3.tscn failed to load")
		quit(1)
		return

	root.size = Vector2i(1280, 720)
	var stage := packed.instantiate()
	root.add_child(stage)

	var camera := Camera2D.new()
	camera.position = Vector2(3760, 442)
	camera.zoom = Vector2(1, 1)
	camera.enabled = true
	root.add_child(camera)
	root.get_viewport().canvas_transform = Transform2D.IDENTITY

	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	var path := OUTPUT_DIR.path_join("stage3-final-compression-capture.png")
	var err := image.save_png(path)
	if err != OK:
		push_error("failed to save capture: %s" % err)
		quit(1)
		return

	print("STAGE3_VISUAL_CAPTURE_OK %s" % ProjectSettings.globalize_path(path))
	quit(0)
