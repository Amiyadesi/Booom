extends CharacterComponentBase
class_name AnimationComponent
## 动画组件 - 管理角色动画播放，优先级系统
##
## 使用方式：
##   作为 CharacterBody2D 的子节点添加
##   自动发现同级的 AnimationPlayer/AnimatedSprite2D 和能力组件
##   监听能力组件信号，自动播放对应动画
##
## 设计理念：
##   能力组件（Jump、Dash、Move 等）完全不知道动画的存在
##   它们只管发射信号，AnimationComponent 负责将信号映射为动画
##   通过 AnimationConfig 资源实现逻辑名→实际动画名的解耦
##
## 优先级（高数字 = 高优先级）：
##   IDLE=0, MOVE=10, FALL=20, LAND=25, JUMP=30, WALL=35, HIT=40, ATTACK=50, DASH=60, INTRO=80, REVIVE=90, DEATH=100
##
## 信号：
##   animation_started(anim_name, priority) - 播放新动画
##   animation_finished(anim_name)          - 动画播放完毕

signal animation_started(anim_name: StringName, priority: int)
signal animation_finished(anim_name: StringName)

#region 优先级常量

enum Priority {
	NONE   = -1,
	IDLE   = 0,
	MOVE   = 10,
	CHANGE_DIR = 15,
	FALL   = 20,
	LAND   = 25,
	JUMP   = 30,
	WALL   = 35,
	HIT    = 40,
	ATTACK = 50,
	DASH   = 60,
	INTRO  = 80,
	REVIVE = 90,
	DEATH  = 100,
}

#endregion

#region 导出

@export var config: AnimationConfig                 ## 动画名映射（拖入 .tres 资源）
@export var animation_player: AnimationPlayer       ## 手动指定（留空则自动发现）
@export var animated_sprite: AnimatedSprite2D       ## 或使用 AnimatedSprite2D（二选一）

@export_group("行为")
@export var auto_connect: bool = true               ## 自动连接同级能力组件信号
@export var transition_time: float = 0.05           ## 动画过渡混合时间（仅 AnimationPlayer）

#endregion

#region 运行状态

var current_animation: StringName = &""
var current_priority: int = Priority.NONE
var _queue: Array[Dictionary] = []   ## [{anim, priority}] 待播放队列
var _has_player: bool = false
var _has_sprite: bool = false

## 缓存的能力组件引用。核心移动组件已经迁到 C#，这里按节点/信号动态连接，避免 GDS 解析期依赖 C# 类型。
var _jump_comp: Node
var _dash_comp: Node
var _move_comp: Node
var _gravity_comp: Node
var _wall_comp: Node

#endregion

#region 生命周期

func _component_ready() -> void:
	if not config:
		config = AnimationConfig.new()

	_discover_player()
	_normalize_config()

	if auto_connect:
		_auto_connect_components()

func _discover_player() -> void:
	## 自动发现 AnimationPlayer 或 AnimatedSprite2D
	if animation_player:
		_has_player = true
	elif animated_sprite:
		_has_sprite = true
	else:
		# 在角色或 Body 节点下搜索
		var search_roots: Array[Node] = []
		if character:
			var body = character.get_node_or_null("%Body")
			if body:
				search_roots.append(body)
			search_roots.append(character)

		for root in search_roots:
			for child in root.get_children():
				if child is AnimationPlayer and not _has_player:
					animation_player = child as AnimationPlayer
					_has_player = true
				elif child is AnimatedSprite2D and not _has_sprite:
					animated_sprite = child as AnimatedSprite2D
					_has_sprite = true

	# 连接完成信号
	if _has_player:
		animation_player.animation_finished.connect(_on_animation_player_finished)
	elif _has_sprite:
		animated_sprite.animation_finished.connect(_on_animation_sprite_finished)

func _auto_connect_components() -> void:
	## 自动发现并连接同级能力组件的信号
	if not character: return
	
	_connect_signal_once(character, &"heading_changed", _on_heading_changed.unbind(1))
	# MoveComponent → idle / run
	_move_comp = _find_component_node(&"MoveComponent")
	if _move_comp:
		_connect_signal_once(_move_comp, &"started_moving", _on_started_moving)
		_connect_signal_once(_move_comp, &"stopped_moving", _on_stopped_moving)

	# JumpComponent → jump / land
	_jump_comp = _find_component_node(&"JumpComponent")
	if _jump_comp:
		_connect_signal_once(_jump_comp, &"jumped", _on_jumped)
		_connect_signal_once(_jump_comp, &"landed", _on_landed)

	# GravityComponent → fall
	_gravity_comp = _find_component_node(&"GravityComponent")
	if _gravity_comp:
		_connect_signal_once(_gravity_comp, &"started_falling", _on_started_falling)

	# DashComponent → dash
	_dash_comp = _find_component_node(&"DashComponent")
	if _dash_comp:
		_connect_signal_once(_dash_comp, &"dash_started", _on_dash_started)
		_connect_signal_once(_dash_comp, &"dash_ended", _on_dash_ended)

	# WallClimbComponent → wall_slide / wall_jump
	_wall_comp = _find_component_node(&"WallClimbComponent")
	if _wall_comp:
		_connect_signal_once(_wall_comp, &"wall_slide_started", _on_wall_slide_started)
		_connect_signal_once(_wall_comp, &"wall_slide_ended", _on_wall_slide_ended)
		_connect_signal_once(_wall_comp, &"wall_jumped", _on_wall_jumped)

	# 初始状态
	play(config.idle, Priority.IDLE)

func _on_disable() -> void:
	# 禁用时停止动画并清空队列
	current_priority = Priority.NONE
	current_animation = &""
	_queue.clear()

func _on_enable() -> void:
	# 重新启用时回退到当前合适的默认动画
	current_priority = Priority.NONE
	current_animation = &""
	_queue.clear()
	_resolve_default_animation()

func _physics_process(delta: float) -> void:
	if not self_driven: return
	physics_tick(delta)

func physics_tick(_delta: float) -> void:
	if not enabled: return
	_reconcile_animation_state()
	_update_airborne_transition()
	_maintain_locomotion_animation()

#endregion

#region 核心播放 API

## 请求播放动画（仅当优先级 >= 当前优先级时才会播放）
func play(anim_name: StringName, priority: int = Priority.IDLE, force: bool = false) -> bool:
	if not enabled: return false
	if anim_name == &"" or anim_name == &"<empty>": return false

	# 优先级不够且非强制
	if not force and priority < current_priority:
		return false

	# 相同动画且正在播放
	if anim_name == current_animation and _is_playing():
		if not force:
			return false

	# 检查动画是否存在
	if not _animation_exists(anim_name):
		return false

	_play_internal(anim_name, priority)
	return true

## 播放动画链：按顺序播放一组动画（相同优先级）
## 例如：play_chain([config.dash_begin, config.dash], Priority.DASH)
func play_chain(anim_names: Array[StringName], priority: int) -> bool:
	if anim_names.is_empty(): return false

	# 过滤掉不存在的动画
	var valid: Array[StringName] = []
	for anim in anim_names:
		if anim != &"" and _animation_exists(anim):
			valid.append(anim)

	if valid.is_empty(): return false

	# 播放第一个
	_queue.clear()
	if not play(valid[0], priority):
		return false

	# 后续入队
	for i in range(1, valid.size()):
		_queue.append({"anim": valid[i], "priority": priority})

	return true

## 强制放弃当前优先级，让低优先级动画接管
func release_priority(released_priority: int = -1) -> void:
	if released_priority < 0:
		released_priority = current_priority
	if current_priority <= released_priority:
		current_priority = Priority.NONE
		_resolve_default_animation()

## 立即停止当前动画
func stop() -> void:
	current_priority = Priority.NONE
	current_animation = &""
	_queue.clear()
	if _has_player:
		animation_player.stop()
	elif _has_sprite:
		animated_sprite.stop()

#endregion

#region 能力信号回调

func _on_heading_changed() -> void:
	if not character.is_on_floor():
		return
	play(config.change_dir, Priority.CHANGE_DIR)

func _on_started_moving() -> void:
	if not character.is_on_floor():
		return
	play(config.move, Priority.MOVE)

func _on_stopped_moving() -> void:
	if character and not character.is_on_floor():
		return
	if current_priority <= Priority.MOVE:
		play(config.idle, Priority.IDLE, true)

func _on_jumped() -> void:
	if config.has_anim(config.jump_start):
		play_chain([config.jump_start, config.jump_rise], Priority.JUMP)
	else:
		play(config.jump_rise, Priority.JUMP)

func _on_landed() -> void:
	if config.has_anim(config.land):
		# 落地动画播放完后自动回到 idle/move
		play(config.land, Priority.LAND, true)
	else:
		release_priority(Priority.JUMP)

func _on_started_falling() -> void:
	# 仅当不在更高优先级动画时才播放下落
	if current_priority <= Priority.FALL:
		play(config.fall, Priority.FALL)

func _on_dash_started(direction: Vector2) -> void:
	var dash_anim := config.get_dash_anim(direction)
	if config.has_anim(config.dash_begin):
		play_chain([config.dash_begin, dash_anim], Priority.DASH)
	else:
		play(dash_anim, Priority.DASH)

func _on_dash_ended() -> void:
	if config.has_anim(config.dash_end):
		play(config.dash_end, Priority.DASH)
		# dash_end 播放完后 _on_animation_finished 会 release
	else:
		release_priority(Priority.DASH)

func _on_wall_slide_started() -> void:
	play(config.wall_slide, Priority.WALL)

func _on_wall_slide_ended() -> void:
	release_priority(Priority.WALL)

func _on_wall_jumped(_direction: Vector2) -> void:
	var anim := config.wall_jump if config.has_anim(config.wall_jump) else config.jump_start
	play(anim, Priority.WALL, true)

#endregion

#region 空中状态自动过渡

func _update_airborne_transition() -> void:
	if not character: return

	# 跳跃上升 → 最高点 → 下落 的自动过渡
	if current_priority == Priority.JUMP and current_animation == config.jump_rise:
		if character.velocity.y >= 0:
			# 到达最高点，过渡到 apex 或 fall
			if config.has_anim(config.jump_apex):
				play(config.jump_apex, Priority.JUMP, true)
			else:
				play(config.fall, Priority.FALL, true)

	# apex → fall
	if current_animation == config.jump_apex:
		if character.velocity.y > 50:
			play(config.fall, Priority.FALL, true)

func _reconcile_animation_state() -> void:
	if not character: return
	if current_priority >= Priority.REVIVE:
		return

	if not _has_anim_name(current_animation) or not _animation_exists(current_animation):
		current_priority = Priority.NONE
		current_animation = &""
		_queue.clear()
		_resolve_default_animation()
		return

	if _should_release_grounded_lock() or _should_release_dash_lock() or _should_release_wall_lock():
		current_priority = Priority.NONE
		current_animation = &""
		_queue.clear()
		_resolve_default_animation()
		return

	if not _queue.is_empty() or _is_playing():
		return

	if _component_bool(_dash_comp, &"is_dashing"):
		var dash_anim := config.get_dash_anim(character.velocity)
		if _has_anim_name(dash_anim):
			play(dash_anim, Priority.DASH, true)
			return

	if _component_bool(_wall_comp, &"is_wall_sliding") and _has_anim_name(config.wall_slide):
		play(config.wall_slide, Priority.WALL, true)
		return

	current_priority = Priority.NONE
	current_animation = &""
	_resolve_default_animation()

func _should_release_grounded_lock() -> bool:
	if not character or not character.is_on_floor():
		return false
	if current_animation == config.land:
		return false

	return current_priority == Priority.JUMP \
		or current_priority == Priority.FALL \
		or current_animation == config.jump_start \
		or current_animation == config.jump_rise \
		or current_animation == config.jump_apex \
		or current_animation == config.fall \
		or current_animation == config.wall_slide

func _should_release_dash_lock() -> bool:
	if current_priority != Priority.DASH:
		return false
	if _component_bool(_dash_comp, &"is_dashing"):
		return false
	return current_animation != config.dash_end

func _should_release_wall_lock() -> bool:
	if current_priority != Priority.WALL:
		return false
	if _component_bool(_wall_comp, &"is_wall_sliding"):
		return false
	return current_animation != config.wall_jump

func _maintain_locomotion_animation() -> void:
	if not character or current_priority > Priority.MOVE:
		return
	if not character.is_on_floor():
		return

	var should_move := false
	if _move_comp:
		should_move = _component_bool(_move_comp, &"is_moving")
	else:
		should_move = absf(character.velocity.x) > 1.0

	var target_anim := config.move if should_move else config.idle
	var target_priority := Priority.MOVE if should_move else Priority.IDLE
	if not _has_anim_name(target_anim):
		return
	if current_animation == target_anim and _is_playing():
		return
	play(target_anim, target_priority, true)

#endregion

#region 动画完成回调

func _on_animation_player_finished(anim_name: StringName) -> void:
	_handle_animation_finished(anim_name)

func _on_animation_sprite_finished() -> void:
	_handle_animation_finished(current_animation)

func _handle_animation_finished(anim_name: StringName) -> void:
	animation_finished.emit(anim_name)

	# 队列中有待播放动画
	if not _queue.is_empty():
		var next: Dictionary = _queue.pop_front()
		_play_internal(next["anim"], next["priority"])
		return

	# 一次性动画完成后回退
	if anim_name == config.land:
		release_priority(Priority.LAND)
	elif anim_name == config.dash_end:
		release_priority(Priority.DASH)
	elif anim_name == config.attack:
		release_priority(Priority.ATTACK)
	elif anim_name == config.hit:
		release_priority(Priority.HIT)
	elif anim_name == config.revive:
		release_priority(Priority.REVIVE)
	elif anim_name == config.wall_jump:
		release_priority(Priority.WALL)

#endregion

#region 内部方法

func _play_internal(anim_name: StringName, priority: int) -> void:
	current_animation = anim_name
	current_priority = priority

	if _has_player:
		if transition_time > 0 and animation_player.is_playing():
			animation_player.play(anim_name, transition_time)
		else:
			animation_player.play(anim_name)
	elif _has_sprite:
		animated_sprite.play(anim_name)

	animation_started.emit(anim_name, priority)

func _animation_exists(anim_name: StringName) -> bool:
	if _has_player:
		return animation_player.has_animation(anim_name)
	elif _has_sprite:
		return animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation(anim_name)
	return false

func _is_playing() -> bool:
	if _has_player:
		return animation_player.is_playing()
	elif _has_sprite:
		return animated_sprite.is_playing()
	return false

## 根据当前角色状态回退到合适的默认动画
func _resolve_default_animation() -> void:
	if not character: return

	# 空中
	if not character.is_on_floor():
		if character.velocity.y < 0:
			play(config.jump_rise, Priority.JUMP)
		else:
			play(config.fall, Priority.FALL)
		return

	# 地面
	if _component_bool(_move_comp, &"is_moving") or absf(character.velocity.x) > 1.0:
		play(config.move, Priority.MOVE)
	else:
		play(config.idle, Priority.IDLE)

func _normalize_config() -> void:
	config.idle = _resolve_animation_name([config.idle, &"idle"])
	config.move = _resolve_animation_name([config.move, &"run", &"walk", config.idle])
	config.jump_start = _resolve_animation_name([config.jump_start, &"jump_start", &"jump"])
	config.jump_rise = _resolve_animation_name([config.jump_rise, &"jump_rise", &"jump", config.fall, config.idle])
	config.jump_apex = _resolve_animation_name([config.jump_apex, &"jump_apex", config.fall, config.jump_rise, config.idle])
	config.fall = _resolve_animation_name([config.fall, &"fall", &"jump_fall", config.jump_rise, config.idle])
	config.land = _resolve_animation_name([config.land, &"land", &"jump_land"])
	config.dash_begin = _resolve_animation_name([config.dash_begin, &"dash_begin"])
	config.dash = _resolve_animation_name([config.dash, &"dash", config.move])
	config.dash_end = _resolve_animation_name([config.dash_end, &"dash_end"])
	config.wall_slide = _resolve_animation_name([config.wall_slide, &"wall_slide", config.fall, config.idle])
	config.wall_jump = _resolve_animation_name([config.wall_jump, &"wall_jump"])
	config.attack = _resolve_animation_name([config.attack, &"attack"])
	config.hit = _resolve_animation_name([config.hit, &"hit"])
	config.death = _resolve_animation_name([config.death, &"death"])
	config.revive = _resolve_animation_name([config.revive, &"revive"])

func _resolve_animation_name(candidates: Array[StringName]) -> StringName:
	for candidate in candidates:
		if _has_anim_name(candidate) and _animation_exists(candidate):
			return candidate
	return &""

func _has_anim_name(anim_name: StringName) -> bool:
	return anim_name != &"" and anim_name != &"<empty>"


func _find_component_node(component_name: StringName) -> Node:
	if not character:
		return null
	var components_root := character.get_node_or_null("Components")
	return components_root.get_node_or_null(NodePath(component_name)) if components_root else null


func _connect_signal_once(source: Object, signal_name: StringName, callable: Callable) -> void:
	if source == null or not source.has_signal(signal_name):
		return
	if not source.is_connected(signal_name, callable):
		source.connect(signal_name, callable)


func _component_bool(component: Object, property_name: StringName) -> bool:
	if component == null:
		return false
	var value = component.get(property_name)
	return value != null and bool(value)

#endregion

#region 外部控制 API（给非能力组件使用，如受击、死亡）

func play_idle() -> bool:
	return play(config.idle, Priority.IDLE, true)

## 播放受击动画
func play_hit() -> bool:
	return play(config.hit, Priority.HIT, true)

## 播放攻击动画
func play_attack() -> bool:
	return play(config.attack, Priority.ATTACK, true)

## 播放死亡动画
func play_death() -> bool:
	return play(config.death, Priority.DEATH, true)

## 播放复活动画
func play_revive() -> bool:
	return play(config.revive, Priority.REVIVE, true)

## 播放自定义动画（直接指定动画名和优先级）
func play_custom(anim_name: StringName, priority: int = Priority.HIT) -> bool:
	return play(anim_name, priority, true)

#endregion

func get_component_data() -> Dictionary:
	return {
		"enabled": enabled,
		"current_animation": current_animation,
		"current_priority": Priority.keys()[clampi(current_priority + 1, 0, Priority.size() - 1)] if current_priority >= 0 else "NONE",
		"current_priority_value": current_priority,
		"is_playing": _is_playing(),
		"queue_size": _queue.size(),
		"has_animation_player": _has_player,
		"has_animated_sprite": _has_sprite,
		"auto_connect": auto_connect,
		"connected_components": _get_connected_component_names(),
	}

func _get_connected_component_names() -> Array[String]:
	var names: Array[String] = []
	if _move_comp: names.append("MoveComponent")
	if _jump_comp: names.append("JumpComponent")
	if _gravity_comp: names.append("GravityComponent")
	if _dash_comp: names.append("DashComponent")
	if _wall_comp: names.append("WallClimbComponent")
	return names
