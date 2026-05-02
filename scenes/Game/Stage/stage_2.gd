extends BaseStage

@onready var phantom_camera_2d: PhantomCamera2D = $CameraZone/PhantomCamera2D
@onready var boss_arena: Stage2BossArena = $Stage2BossArena


func enter(spawn_door_id:StringName = &"", restore_saved_position:bool = false) -> void:
	super.enter(spawn_door_id, restore_saved_position)
	phantom_camera_2d.follow_target = player
	boss_arena.setup(player, phantom_camera_2d)
	
	# 连接 Boss 区域触发器
	var trigger = get_node_or_null("BossArenaTrigger")
	if trigger and not trigger.body_entered.is_connected(_on_boss_trigger_entered):
		trigger.body_entered.connect(_on_boss_trigger_entered)


func _on_boss_trigger_entered(body: Node) -> void:
	# 检查是否是玩家
	if body is PlayerComponent:
		boss_arena.activate()
		# 激活后销毁触发器，避免重复触发
		var trigger = get_node_or_null("BossArenaTrigger")
		if trigger:
			trigger.queue_free()
