extends SceneTree

const PIXEL_SLICE_SCRIPT := "res://scripts/csharp/VfxOrgan/PixelSliceBurst2D.cs"
const PIXEL_SLICE_SCENE := "res://scenes/VfxOrgan/pixel_slice_burst_2d.tscn"
const FRAGILE_OBSTACLE_SCRIPT := "res://scripts/csharp/StageOrgan/Obstacles/FragileObstacle2D.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var failures: Array[String] = []
	_test_static_contract(failures)
	await _test_pixel_slice_runtime(failures)

	if failures.is_empty():
		print("VFX_PIXEL_SLICE_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_static_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(PIXEL_SLICE_SCRIPT), failures, "PixelSliceBurst2D script should exist.")
	_expect(ResourceLoader.exists(PIXEL_SLICE_SCENE), failures, "PixelSliceBurst2D scene should exist.")
	_expect(load(PIXEL_SLICE_SCRIPT) != null, failures, "PixelSliceBurst2D script should load.")
	_expect(load(PIXEL_SLICE_SCENE) != null, failures, "PixelSliceBurst2D scene should load.")
	var source := _read_text(PIXEL_SLICE_SCRIPT)
	var obstacle_source := _read_text(FRAGILE_OBSTACLE_SCRIPT)
	var stage_source := _read_text(STAGE1_SCENE)
	_expect(source.contains("emit_from_sprite"), failures, "PixelSliceBurst2D should expose emit_from_sprite(Sprite2D).")
	_expect(source.contains("RegionRect"), failures, "PixelSliceBurst2D should slice the current texture region.")
	_expect(source.contains("Hframes") and source.contains("Frame"), failures, "PixelSliceBurst2D should respect Sprite2D hframes/vframes frame selection.")
	_expect(obstacle_source.contains("pixel_slice_burst_scene"), failures, "FragileObstacle2D should expose a pixel_slice_burst_scene.")
	_expect(stage_source.contains("pixel_slice_burst_2d.tscn"), failures, "Stage1 should wire the fragile obstacle to the pixel slice scene.")


func _test_pixel_slice_runtime(failures: Array[String]) -> void:
	if not ResourceLoader.exists(PIXEL_SLICE_SCRIPT):
		return
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.2, 0.8, 1.0, 1.0))
	var texture := ImageTexture.create_from_image(image)
	var source := Sprite2D.new()
	source.texture = texture
	source.hframes = 2
	source.vframes = 2
	source.frame = 3
	var burst := Node2D.new()
	burst.set_script(load(PIXEL_SLICE_SCRIPT))
	burst.set("cell_size", 4)
	burst.set("lifetime", 0.12)
	root.add_child(source)
	root.add_child(burst)
	await process_frame
	burst.call("emit_from_sprite", source)
	_expect(burst.get_child_count() >= 4, failures, "PixelSliceBurst2D should create fragment sprites from the active frame.")
	for child in burst.get_children():
		_expect(child is Sprite2D, failures, "PixelSliceBurst2D fragments should be Sprite2D nodes.")
		var fragment := child as Sprite2D
		_expect(fragment.region_enabled, failures, "PixelSliceBurst2D fragments should use texture regions.")
		_expect(fragment.region_rect.position.x >= 8.0 and fragment.region_rect.position.y >= 8.0, failures, "PixelSliceBurst2D should slice the currently selected frame, not the whole sheet origin.")
	source.queue_free()
	burst.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
