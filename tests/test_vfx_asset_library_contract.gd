extends SceneTree

const ELECTRIC_BURST_SCRIPT := "res://scripts/csharp/VfxOrgan/Electric/ElectricBurst2D.cs"
const PLAYER_MOVEMENT_SCRIPT := "res://scripts/csharp/VfxOrgan/PlayerMovementParticles2D.cs"
const PIXEL_SLICE_SCRIPT := "res://scripts/csharp/VfxOrgan/PixelSliceBurst2D.cs"
const SHADER_PATH := "res://reousrces/shader/light_projection_mask.gdshader"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const PLAYER_SCENE := "res://scenes/EntityOrgan/Player/player_component.tscn"

const VFX_SCENES := [
	"res://scenes/VfxOrgan/Electric/electric_spark_particles.tscn",
	"res://scenes/VfxOrgan/Electric/electric_burst_particles.tscn",
	"res://scenes/VfxOrgan/Electric/observation_burst_particles.tscn",
	"res://scenes/VfxOrgan/Electric/electric_burst_2d.tscn",
	"res://scenes/VfxOrgan/stage_foreground_dust_particles.tscn",
	"res://scenes/VfxOrgan/player_movement_particles_2d.tscn",
	"res://scenes/VfxOrgan/pixel_slice_burst_2d.tscn",
]


func _init() -> void:
	var failures: Array[String] = []
	_test_vfx_resources_load(failures)
	_test_shader_contract(failures)
	_test_vfx_library_not_applied_to_authored_flow(failures)

	if failures.is_empty():
		print("VFX_ASSET_LIBRARY_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_vfx_resources_load(failures: Array[String]) -> void:
	for scene_path in VFX_SCENES:
		_expect(ResourceLoader.exists(scene_path), failures, "%s should exist." % scene_path)
		_expect(load(scene_path) != null, failures, "%s should load." % scene_path)

	_expect(ResourceLoader.exists(ELECTRIC_BURST_SCRIPT), failures, "ElectricBurst2D script should exist.")
	_expect(ResourceLoader.exists(PLAYER_MOVEMENT_SCRIPT), failures, "PlayerMovementParticles2D script should exist.")
	_expect(ResourceLoader.exists(PIXEL_SLICE_SCRIPT), failures, "PixelSliceBurst2D script should exist.")


func _test_shader_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(SHADER_PATH), failures, "Light projection mask shader should exist.")
	var source := _read_text(SHADER_PATH)
	_expect(source.contains("render_mode blend_add, unshaded"), failures, "Light projection shader should be additive and unshaded for Sprite2D/TextureRect light sprites.")
	_expect(source.contains("texture(TEXTURE, UV)"), failures, "Light projection shader should use the light image itself as the mask.")
	_expect(source.contains("mask_power"), failures, "Light projection shader should expose mask_power.")
	_expect(source.contains("cone_top_width") and source.contains("cone_bottom_width"), failures, "Light projection shader should expose cone width controls.")
	_expect(source.contains("ray_strength") and source.contains("dust_strength"), failures, "Light projection shader should expose ray and dust controls.")


func _test_vfx_library_not_applied_to_authored_flow(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_SCENE)
	var player_source := _read_text(PLAYER_SCENE)
	_expect(not stage_source.contains("electric_burst_2d.tscn"), failures, "Stage1 should not auto-apply the regenerated electric burst scene yet.")
	_expect(not stage_source.contains("stage_foreground_dust_particles.tscn"), failures, "Stage1 should not auto-apply regenerated dust yet.")
	_expect(stage_source.contains("pixel_slice_burst_2d.tscn"), failures, "Stage1 should apply the fixed pixel slice scene only to the breakable door.")
	_expect(not player_source.contains("player_movement_particles_2d.tscn"), failures, "Player should not auto-apply regenerated movement particles yet.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
