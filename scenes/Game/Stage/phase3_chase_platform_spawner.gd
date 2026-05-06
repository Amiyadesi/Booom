extends Node2D
class_name Phase3ChasePlatformSpawner

enum MotionMode { VERTICAL_UPCHASE, HORIZONTAL_CHASE }

@export var platform_scene: PackedScene = preload("res://scenes/StageOrgan/Interactables/boss_chase_eye_platform.tscn")
@export var motion_mode: MotionMode = MotionMode.VERTICAL_UPCHASE
@export var arena_x_min: float = 96.0
@export var arena_x_max: float = 1184.0
@export var spawn_top_y: float = -360.0
@export var spawn_step_y: float = 112.0
@export var recycle_below_y: float = 760.0
@export var spawn_right_x: float = 180.0
@export var spawn_step_x: float = 132.0
@export var recycle_left_x: float = -180.0
@export var spawn_y_min: float = 180.0
@export var spawn_y_max: float = 630.0
@export var horizontal_platform_speed: float = 92.0
@export var pool_size: int = 7
@export var spawn_interval: float = 0.75
@export var horizontal_margin: float = 80.0
@export var use_viewport_edges_for_horizontal: bool = true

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
			_set_platform_enabled(platform, false)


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
			if is_instance_valid(platform) and _should_recycle(platform):
				_recycle_platform(platform)


func _ensure_pool() -> void:
	while _platforms.size() < maxi(pool_size, 1):
		var platform := platform_scene.instantiate() as Node2D
		if platform == null:
			return
		add_child(platform)
		if platform.has_signal("laser_teleport_requested"):
			var callable := Callable(self, "_on_platform_laser_teleport_requested")
			if not platform.is_connected("laser_teleport_requested", callable):
				platform.connect("laser_teleport_requested", callable)
		_platforms.append(platform)
		_recycle_platform(platform)
	for platform in _platforms:
		if is_instance_valid(platform):
			_set_platform_enabled(platform, true)
			platform.show()


func reset_all_platforms() -> void:
	_spawn_index = 0
	_ensure_pool()
	for platform in _platforms:
		if is_instance_valid(platform):
			_recycle_platform(platform)
			_set_platform_enabled(platform, _active)
			platform.visible = _active


func _recycle_platform(platform: Node2D) -> void:
	if platform == null:
		return
	if motion_mode == MotionMode.HORIZONTAL_CHASE:
		var y_range := maxf(spawn_y_max - spawn_y_min, 1.0)
		var t_y := fmod(float(_spawn_index) * 0.61803398875, 1.0)
		var x := _get_horizontal_spawn_x() + spawn_step_x * float(_spawn_index % maxi(pool_size, 1))
		var y := spawn_y_min + y_range * t_y
		platform.global_position = Vector2(x, global_position.y + y)
		_apply_platform_motion(platform, true)
		if platform.has_method("reset_motion_anchor"):
			platform.call("reset_motion_anchor")
		_spawn_index += 1
		return

	var x_range := maxf(arena_x_max - arena_x_min - horizontal_margin * 2.0, 1.0)
	var t := fmod(float(_spawn_index) * 0.61803398875, 1.0)
	var x := arena_x_min + horizontal_margin + x_range * t
	var y := spawn_top_y - spawn_step_y * float(_spawn_index % maxi(pool_size, 1))
	platform.global_position = global_position + Vector2(x, y)
	_apply_platform_motion(platform, false)
	if platform.has_method("reset_motion_anchor"):
		platform.call("reset_motion_anchor")
	_spawn_index += 1


func _should_recycle(platform: Node2D) -> bool:
	if motion_mode == MotionMode.HORIZONTAL_CHASE:
		return platform.global_position.x < _get_horizontal_recycle_x()
	return platform.global_position.y > global_position.y + recycle_below_y


func _apply_platform_motion(platform: Node2D, horizontal: bool) -> void:
	if _object_has_property(platform, "motion_mode"):
		platform.set("motion_mode", 2 if horizontal else 0)
	if horizontal and _object_has_property(platform, "drift_right_speed"):
		platform.set("drift_right_speed", horizontal_platform_speed)


func _on_platform_laser_teleport_requested(platform: Node2D) -> void:
	if not _active or platform == null or not _platforms.has(platform):
		return
	_recycle_platform(platform)


func _object_has_property(object: Object, property_name: String) -> bool:
	for info in object.get_property_list():
		if String(info.get("name", "")) == property_name:
			return true
	return false


func _get_horizontal_spawn_x() -> float:
	if use_viewport_edges_for_horizontal:
		return _get_viewport_world_rect().end.x + spawn_right_x
	return global_position.x + spawn_right_x


func _get_horizontal_recycle_x() -> float:
	if use_viewport_edges_for_horizontal:
		return _get_viewport_world_rect().position.x + recycle_left_x
	return global_position.x + recycle_left_x


func _get_viewport_world_rect() -> Rect2:
	var viewport := get_viewport()
	if viewport == null:
		return Rect2(global_position - Vector2(640.0, 360.0), Vector2(1280.0, 720.0))
	var viewport_rect := viewport.get_visible_rect()
	var inverse_canvas := viewport.canvas_transform.affine_inverse()
	var corners := [
		viewport_rect.position,
		Vector2(viewport_rect.end.x, viewport_rect.position.y),
		viewport_rect.end,
		Vector2(viewport_rect.position.x, viewport_rect.end.y),
	]
	var world_rect := Rect2(inverse_canvas * corners[0], Vector2.ZERO)
	for i in range(1, corners.size()):
		world_rect = world_rect.expand(inverse_canvas * corners[i])
	return world_rect.abs()


func _set_platform_enabled(platform: Node2D, enabled: bool) -> void:
	platform.process_mode = Node.PROCESS_MODE_INHERIT if enabled else Node.PROCESS_MODE_DISABLED
	for child in platform.find_children("*", "CollisionShape2D", true, false):
		(child as CollisionShape2D).set_deferred("disabled", not enabled)
