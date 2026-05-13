extends SceneTree

const STAGE3_SCENE := "res://scenes/Game/Stage/stage3.tscn"
const BG_LAYER_PATH := "TileLayer/BgLayer"
const MIN_BG_CELLS := 1200
const MIN_BG_WORLD_WIDTH := 4300.0
const MIN_BG_WORLD_HEIGHT := 480.0
const MIN_DISTINCT_BG_ATLAS := 6
const MAX_SINGLE_ATLAS_SHARE := 0.50
const ALLOWED_BG_ATLAS := [
	Vector2i(5, 17),
	Vector2i(5, 18),
	Vector2i(6, 17),
	Vector2i(6, 18),
	Vector2i(7, 17),
	Vector2i(7, 18),
]
const BANNED_BRIGHT_BG_ATLAS := [
	Vector2i(4, 15),
	Vector2i(5, 15),
	Vector2i(7, 15),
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
	_expect(used_cells.size() >= MIN_BG_CELLS, failures, "Stage3 BgLayer should keep enough authored wall coverage without needing dense noise.")
	var bounds := _tilemap_world_bounds(bg_layer)
	_expect(bounds.size.x >= MIN_BG_WORLD_WIDTH and bounds.size.y >= MIN_BG_WORLD_HEIGHT, failures, "Stage3 BgLayer should cover the long route as broad wall mass, not isolated wallpaper flecks.")

	var seen_atlas := {}
	var atlas_counts := {}
	for cell in used_cells:
		var source_id := bg_layer.get_cell_source_id(cell)
		var atlas := bg_layer.get_cell_atlas_coords(cell)
		seen_atlas[atlas] = true
		atlas_counts[atlas] = int(atlas_counts.get(atlas, 0)) + 1
		_expect(source_id == 1, failures, "Stage3 BgLayer cell %s should use the laboratory atlas source." % cell)
		_expect(ALLOWED_BG_ATLAS.has(atlas), failures, "Stage3 BgLayer cell %s uses a non-lab atlas tile: %s." % [cell, atlas])
		_expect(not BANNED_BRIGHT_BG_ATLAS.has(atlas), failures, "Stage3 BgLayer cell %s should not use bright/yellow guide-light atlas tile: %s." % [cell, atlas])
		_expect(not BROKEN_BG_ATLAS.has(atlas), failures, "Stage3 BgLayer cell %s still uses the broken pre-repair atlas tile: %s." % [cell, atlas])

	_expect(seen_atlas.size() >= MIN_DISTINCT_BG_ATLAS, failures, "Stage3 BgLayer should keep several lab panel variants instead of one repeated wallpaper tile.")
	for banned_atlas in BANNED_BRIGHT_BG_ATLAS:
		var bright_count := int(atlas_counts.get(banned_atlas, 0))
		_expect(bright_count == 0, failures, "Stage3 BgLayer should leave bright/yellow dash-light tiles for manual authoring only. atlas=%s got=%d" % [banned_atlas, bright_count])
	for atlas in atlas_counts.keys():
		var share := float(atlas_counts[atlas]) / float(used_cells.size())
		_expect(share <= MAX_SINGLE_ATLAS_SHARE, failures, "Stage3 BgLayer atlas tile %s should not dominate the wall. share=%.2f" % [atlas, share])

	for required_atlas in [
		Vector2i(5, 17),
		Vector2i(5, 18),
		Vector2i(6, 17),
		Vector2i(6, 18),
		Vector2i(7, 17),
		Vector2i(7, 18),
	]:
		_expect(seen_atlas.has(required_atlas), failures, "Stage3 BgLayer should use lab background tile %s." % required_atlas)

	stage.free()


func _tilemap_world_bounds(layer: TileMapLayer) -> Rect2:
	var cells := layer.get_used_cells()
	if cells.is_empty():
		return Rect2()
	var min_cell := cells[0]
	var max_cell := cells[0]
	for cell in cells:
		min_cell.x = min(min_cell.x, cell.x)
		min_cell.y = min(min_cell.y, cell.y)
		max_cell.x = max(max_cell.x, cell.x)
		max_cell.y = max(max_cell.y, cell.y)
	var half_tile := Vector2(layer.tile_set.tile_size) * 0.5
	var start := layer.to_global(layer.map_to_local(min_cell) - half_tile)
	var end := layer.to_global(layer.map_to_local(max_cell) + half_tile)
	return Rect2(start, end - start)


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
