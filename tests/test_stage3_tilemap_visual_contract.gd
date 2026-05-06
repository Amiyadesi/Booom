extends SceneTree

const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const BG_LAYER_PATH := "TileLayer/BgLayer"
const MIN_BG_CELLS := 1700
const ALLOWED_BG_ATLAS := [
	Vector2i(4, 15),
	Vector2i(5, 15),
	Vector2i(5, 17),
	Vector2i(5, 18),
	Vector2i(6, 17),
	Vector2i(6, 18),
	Vector2i(7, 15),
	Vector2i(7, 17),
	Vector2i(7, 18),
]
const BROKEN_BG_ATLAS := [
	Vector2i(0, 0),
	Vector2i(0, 1),
	Vector2i(1, 0),
	Vector2i(1, 1),
	Vector2i(2, 0),
	Vector2i(2, 1),
	Vector2i(2, 5),
]


func _init() -> void:
	var failures: Array[String] = []
	_test_stage3_bg_tilemap(failures)

	if failures.is_empty():
		print("STAGE3_TILEMAP_VISUAL_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_stage3_bg_tilemap(failures: Array[String]) -> void:
	var packed := load(STAGE3_SCENE) as PackedScene
	_expect(packed != null, failures, "stage3.tscn should load.")
	if packed == null:
		return

	var stage := packed.instantiate()
	var bg_layer := stage.get_node_or_null(BG_LAYER_PATH) as TileMapLayer
	_expect(bg_layer != null, failures, "Stage3 should keep TileLayer/BgLayer.")
	if bg_layer == null:
		stage.free()
		return

	_expect(not bg_layer.collision_enabled, failures, "Stage3 BgLayer should remain non-collision.")
	_expect(bg_layer.scale == Vector2(2, 2), failures, "Stage3 BgLayer should keep the authored 2x scale.")

	var used_cells := bg_layer.get_used_cells()
	_expect(used_cells.size() >= MIN_BG_CELLS, failures, "Stage3 BgLayer should preserve full authored wall coverage.")

	var seen_atlas := {}
	for cell in used_cells:
		var source_id := bg_layer.get_cell_source_id(cell)
		var atlas := bg_layer.get_cell_atlas_coords(cell)
		seen_atlas[atlas] = true
		_expect(source_id == 1, failures, "Stage3 BgLayer cell %s should use the laboratory atlas source." % cell)
		_expect(ALLOWED_BG_ATLAS.has(atlas), failures, "Stage3 BgLayer cell %s uses a non-lab atlas tile: %s." % [cell, atlas])
		_expect(not BROKEN_BG_ATLAS.has(atlas), failures, "Stage3 BgLayer cell %s still uses the broken pre-repair atlas tile: %s." % [cell, atlas])

	for required_atlas in [
		Vector2i(4, 15),
		Vector2i(5, 15),
		Vector2i(6, 17),
		Vector2i(6, 18),
		Vector2i(7, 15),
		Vector2i(7, 17),
		Vector2i(7, 18),
	]:
		_expect(seen_atlas.has(required_atlas), failures, "Stage3 BgLayer should use lab background tile %s." % required_atlas)

	stage.free()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
