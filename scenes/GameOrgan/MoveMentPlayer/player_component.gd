extends CharacterComponent
class_name PlayerComponent
## 组件版玩家 - 使用 CharacterComponents 系统
##
## 与状态机版的区别：
##   - 没有 StateMachine，所有能力由独立组件实现
##   - 组件 self_driven=false，由 Character 统一驱动 delta
##   - 支持时间免疫：重写 _get_physics_delta 传入补偿 delta
##
## 场景结构：
##   CharacterBody2D (player_component.gd)
##     ├── Body (%Body)
##     │   ├── Sprite2D
##     │   ├── HealthComponent (%HealthComponent)
##     │   └── HurtboxComponent
##     ├── CollisionShape2D
##     ├── AnimationPlayer
##     ├── InputComponent       (self_driven=false)
##     ├── GravityComponent     (self_driven=false)
##     ├── MoveComponent        (self_driven=false)
##     ├── JumpComponent        (self_driven=false)
##     ├── DashComponent        (self_driven=false)
##     ├── WallClimbComponent   (self_driven=false)
##     └── AnimationComponent   (self_driven=false)


const HEALTH_COMPONENT_SCRIPT := preload("uid://dkmasl50w1ywq")
const DEFAULT_PULLBACK_STEPS: int = 18
const DEATH_SQUASH_SCALE := Vector2(1.45, 0.18)
const DEATH_FLASH_COLOR := Color(1.0, 0.32, 0.32, 1.0)
const DEFAULT_SPRITE_VISUAL_HEIGHT: float = 32.0

signal died
signal pause_pressed


@onready var canying_component: CanyingComponent = %CanyingComponent
@onready var health_component: Node = %HealthComponent
@onready var animation_component: AnimationComponent = %AnimationComponent
@onready var sprite_2d: Sprite2D = get_node_or_null("Body/Sprite2D")
var _default_sprite_position: Vector2 = Vector2.ZERO
var _default_sprite_modulate: Color = Color.WHITE
## 是否已死亡
var is_dead: bool = false
var can_pause:bool = true

#region 生命周期

func _ready() -> void:
	_setup_component_watchers()
	_refresh_components_cache()
	if sprite_2d != null:
		_default_sprite_position = sprite_2d.position
		_default_sprite_modulate = sprite_2d.modulate
	if canying_component:
		var dash_component = get_component(DashComponent) as DashComponent
		if dash_component != null:
			dash_component.dash_started.connect(_on_dash_start)
			dash_component.dash_ended.connect(_on_dash_end)
	if health_component != null and not health_component.died.is_connected(_on_died):
		health_component.died.connect(_on_died)
	animation_component.animation_finished.connect(_on_animation_finished)

#endregion

func _on_dash_start(_dash_direction: Vector2) -> void:
	canying_component.set_enable(true)

func _on_dash_end() -> void:
	canying_component.set_enable(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") && can_pause:
		pause_pressed.emit()

#region 死亡

func _on_died() -> void:
	if is_dead: return
	is_dead = true
	freeze()
	died.emit()

#func die() -> void:
	### 外部调用死亡（如掉入深渊）
	#var health := get_node_or_null("%HealthComponent") as HealthComponent
	#if health:
		#health.damage(health.max_health)
	#else:
		#_on_died()

func reset_death() -> void:
	is_dead = false
	if health_component != null and health_component.current_health <= 0:
		health_component.set_health(1)
	restore_visual_after_death()
	set_paused(false)


func reset_death_with_full_heal() -> void:
	is_dead = false
	if health_component != null:
		health_component.revive(true)
	restore_visual_after_death()
	set_paused(false)


func pullback_to_position(target_position: Vector2, steps: int = DEFAULT_PULLBACK_STEPS) -> void:
	var start_position := global_position
	for step in range(maxi(steps, 1)):
		var t := float(step + 1) / float(maxi(steps, 1))
		var eased := 1.0 - pow(1.0 - t, 2.0)
		global_position = start_position.lerp(target_position, eased)
		await get_tree().process_frame
	global_position = target_position
	velocity = Vector2.ZERO


func play_flatten_fall_death_animation() -> void:
	if sprite_2d == null:
		return
	var target_position := _default_sprite_position + Vector2(0.0, _get_death_bottom_lock_offset())
	var tween := create_tween()
	tween.tween_property(sprite_2d, "scale", DEATH_SQUASH_SCALE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite_2d, "position", target_position, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite_2d, "modulate", DEATH_FLASH_COLOR, 0.05).set_trans(Tween.TRANS_LINEAR).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(sprite_2d, "rotation", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished


func restore_visual_after_death() -> void:
	if sprite_2d == null:
		return
	sprite_2d.scale = Vector2.ONE
	sprite_2d.rotation = 0.0
	sprite_2d.position = _default_sprite_position
	sprite_2d.modulate = _default_sprite_modulate


func _get_death_bottom_lock_offset() -> float:
	var visual_height := DEFAULT_SPRITE_VISUAL_HEIGHT
	if sprite_2d != null and sprite_2d.texture != null:
		visual_height = maxf(float(sprite_2d.texture.get_size().y), 1.0)
	return visual_height * 0.5 * (1.0 - DEATH_SQUASH_SCALE.y)

#endregion

func _update_body_scale() -> void:
	if is_on_floor():
		pass
	else:
		super._update_body_scale()

func _on_animation_finished(ani_name: StringName) -> void:
	if ani_name == &"change_dir":
		super._update_body_scale()

func get_component_data() -> Dictionary:
	return get_all_component_data().merged({
		"is_dead": is_dead,
		"heading": heading,
		"velocity": velocity,
		"is_on_floor": is_on_floor(),
	})
