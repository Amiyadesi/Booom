extends Node2D
class_name Phase3ChasePlatformSpawner

@export var platform_scene: PackedScene = preload("res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.tscn")
@export var arena_x_min: float = 96.0
@export var arena_x_max: float = 1184.0
@export var spawn_top_y: float = -360.0
@export var spawn_step_y: float = 112.0
@export var recycle_below_y: float = 760.0
@export var pool_size: int = 7
@export var spawn_interval: float = 0.75
@export var horizontal_margin: float = 80.0

var _active := false
var _platforms: Array[Node2D] = []
var _timer := 0.0
var _spawn_index := 0


func activate() -> void:
	if _active:
		return
	_active = true
	process_mode = PROCESS_MODE_INHERIT
	_timer = 0.0
	_ensure_pool()


func deactivate() -> void:
	_active = false
	for platform in _platforms:
		if is_instance_valid(platform):
			platform.hide()


func get_active_platforms() -> Array:
	var result: Array = []
	for platform in _platforms:
		if is_instance_valid(platform):
			result.append(platform)
	return result


func get_nearest_platform_to(target_global: Vector2) -> Node2D:
	var nearest: Node2D = null
	var best_distance := INF
	for platform in _platforms:
		if not is_instance_valid(platform):
			continue
		var distance := platform.global_position.distance_squared_to(target_global)
		if distance < best_distance:
			best_distance = distance
			nearest = platform
	return nearest


func _process(delta: float) -> void:
	if not _active:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = maxf(spawn_interval, 0.05)
		for platform in _platforms:
			if is_instance_valid(platform) and platform.global_position.y > recycle_below_y:
				_recycle_platform(platform)


func _ensure_pool() -> void:
	while _platforms.size() < maxi(pool_size, 1):
		var platform := platform_scene.instantiate() as Node2D
		if platform == null:
			return
		add_child(platform)
		_platforms.append(platform)
		_recycle_platform(platform)
	for platform in _platforms:
		if is_instance_valid(platform):
			platform.show()


func _recycle_platform(platform: Node2D) -> void:
	if platform == null:
		return
	var x_range := maxf(arena_x_max - arena_x_min - horizontal_margin * 2.0, 1.0)
	var t := fmod(float(_spawn_index) * 0.61803398875, 1.0)
	var x := arena_x_min + horizontal_margin + x_range * t
	var y := spawn_top_y - spawn_step_y * float(_spawn_index % maxi(pool_size, 1))
	platform.global_position = global_position + Vector2(x, y)
	if platform.has_method("reset_motion_anchor"):
		platform.call("reset_motion_anchor")
	_spawn_index += 1
