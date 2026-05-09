extends SceneTree

const STAGE1_PATH := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_DIALOGUE_PATH := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"
const ITEM_PICKUP_PATH := "res://scripts/csharp/StageOrgan/Interactables/ItemPickup.cs"
const FRAGILE_OBSTACLE_PATH := "res://scripts/csharp/StageOrgan/Obstacles/FragileObstacle2D.cs"
const STAGE1_SCRIPT_PATH := "res://scripts/csharp/Game/Stage/Stage1.cs"
const EYE_STATE_SCRIPT_PATH := "res://scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs"


class StageHost:
	extends Node

	var current_stage: Node


class DummyStage:
	extends Node

	signal dialogue_requested(dialogue_resource: Resource, title: String)

	var dialogue_resource: Resource


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var failures: Array[String] = []
	_test_stage1_scene_wires_knife_obstacle(failures)
	_test_stage1_eye_platform_story_contract(failures)
	_test_stage1_dialogue_narrates_without_broken_inventory_mutation(failures)
	_test_item_pickup_requests_find_knife_once(failures)
	await _test_item_pickup_hides_when_knife_already_owned(failures)
	await _test_fragile_obstacle_hides_when_persisted_destroyed(failures)
	await _test_fragile_obstacle_requires_knife_and_reports_outcome_once(failures)

	if failures.is_empty():
		print("STAGE1_KNIFE_OBSTACLE_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_stage1_scene_wires_knife_obstacle(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_PATH)
	var item_source := _read_text(ITEM_PICKUP_PATH)
	var obstacle_source := _read_text(FRAGILE_OBSTACLE_PATH)
	_expect(stage_source.contains("[node name=\"ItemPickup\" parent=\"Mechanism\""), failures, "Stage1 should keep the knife pickup in Mechanism.")
	_expect(stage_source.contains("item_id = \"rusty_knife\"") or item_source.contains("item_id = \"rusty_knife\""), failures, "Stage1 ItemPickup should award the rusty_knife item id.")
	_expect(stage_source.contains("dialogue_title = \"find_knife\"") or item_source.contains("dialogue_title = \"find_knife\""), failures, "Stage1 ItemPickup should request the find_knife dialogue.")
	_expect(stage_source.contains("[node name=\"FragileObstacle2D\" parent=\"Mechanism\""), failures, "Stage1 should keep the fragile obstacle in Mechanism.")
	_expect(stage_source.contains("required_item_id = &\"rusty_knife\""), failures, "Stage1 fragile obstacle should require rusty_knife before it breaks.")
	_expect(stage_source.contains("doors = [NodePath(\"Mechanism/Door\")]"), failures, "Stage1 should connect its authored exit door through BaseStage.doors.")
	_expect(stage_source.contains("RectangleShape2D_fragile_obstacle"), failures, "Stage1 fragile obstacle should have an authored solid collision shape.")
	_expect(stage_source.contains("collision_layer = 16") and stage_source.contains("receiver_path = NodePath(\"..\")"), failures, "Stage1 fragile obstacle hurtbox should be on the player attack layer and route hits to the obstacle.")
	_expect(stage_source.contains("CircleShape2D_item_pickup") and stage_source.contains("collision_mask = 2"), failures, "Stage1 knife pickup should have a player-detecting collision shape.")
	_expect(stage_source.contains("fail_dialogue_title = \"obstacle_fail\"") or obstacle_source.contains("fail_dialogue_title = \"obstacle_fail\""), failures, "Stage1 fragile obstacle should point missing-knife attempts at obstacle_fail.")
	_expect(stage_source.contains("success_dialogue_title = \"obstacle_success\"") or obstacle_source.contains("success_dialogue_title = \"obstacle_success\""), failures, "Stage1 fragile obstacle should point successful breaks at obstacle_success.")
	_expect(stage_source.contains("pixel_slice_burst_2d.tscn") and stage_source.contains("debris_scene"), failures, "Stage1 fragile obstacle should play the fixed pixel slice burst when destroyed.")
	_expect(obstacle_source.contains("emit_from_sprite"), failures, "FragileObstacle2D should emit pixel slices from its authored Sprite2D texture.")
	_expect(obstacle_source.contains("destroyed_cleanup_nodes"), failures, "FragileObstacle2D should support authored cleanup nodes such as the door light.")
	_expect(not obstacle_source.contains("hurtbox.AreaEntered +="), failures, "FragileObstacle2D should not bypass Hitbox2D.hit_landed with a direct hurtbox AreaEntered destroy path.")
	_expect(obstacle_source.contains("BodyEntered += OnPlayerBodyTouched"), failures, "FragileObstacle2D should report the missing-knife dialogue when the player bumps into the blocked door.")
	_expect(item_source.contains("hide_when_item_owned") and item_source.contains("pickup_"), failures, "ItemPickup should remove itself on load after its item has already been collected.")
	_expect(obstacle_source.contains("persist_destroyed") and obstacle_source.contains("set_stage_flag") and obstacle_source.contains("get_stage_flag"), failures, "FragileObstacle2D should persist successful destruction so the door stays gone after loading.")


func _test_stage1_eye_platform_story_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_PATH)
	var stage_script := _read_text(STAGE1_SCRIPT_PATH)
	var eye_state_source := _read_text(EYE_STATE_SCRIPT_PATH)
	_expect(stage_source.contains("WeaponPointOutside") and stage_source.contains("WeaponPointNearDoor") and stage_source.contains("WeaponPointInside"), failures, "Stage1 should keep far, near-door, and room preset points for the weapon platform story.")
	_expect(stage_script.contains("_weaponPointNearDoor") and stage_script.find("_weaponPointNearDoor") < stage_script.find("_weaponPointInside"), failures, "Stage1 should send the weapon platform to the near-door point before the inside point.")
	_expect(stage_script.contains("PlatformTeleDialogueTitle") and stage_script.contains("platfrom_tele"), failures, "Stage1 should request platfrom_tele during the scripted platform sequence.")
	_expect(stage_script.contains("ConfigureStage1EyePlatformStory"), failures, "Stage1 should configure the weapon platform as a short story sequence before normal behavior.")
	_expect(stage_script.contains("set_scripted_teleport_points"), failures, "Stage1 should drive the first eye-platform teleports through an authored sequence.")
	_expect(stage_script.contains("clear_scripted_teleport_sequence"), failures, "Stage1 should restore normal eye-platform behavior after the door is broken.")
	_expect(eye_state_source.contains("scripted_teleport_points"), failures, "EyeObservedState should support an optional authored teleport sequence before random pooling.")
	_expect(eye_state_source.contains("TakeScriptedTeleportPoint"), failures, "EyeObservedState should consume scripted points before returning to shuffled preset points.")


func _test_stage1_dialogue_narrates_without_broken_inventory_mutation(failures: Array[String]) -> void:
	var dialogue_source := _read_text(STAGE1_DIALOGUE_PATH)
	_expect(dialogue_source.contains("~ find_knife"), failures, "stage1.dialogue should define find_knife.")
	_expect(not dialogue_source.contains("PlayerModule.add_item"), failures, "find_knife should not use the broken PlayerModule.add_item dialogue mutation.")
	_expect(not dialogue_source.contains("PlayerModule.instance.add_item"), failures, "find_knife should let ItemPickup grant inventory instead of mutating a chained PlayerModule instance from dialogue.")
	_expect(dialogue_source.contains("~ obstacle_fail"), failures, "stage1.dialogue should define obstacle_fail.")
	_expect(dialogue_source.contains("~ obstacle_success"), failures, "stage1.dialogue should define obstacle_success.")
	_expect(dialogue_source.contains("~ platfrom_tele"), failures, "stage1.dialogue should define the Stage1 platform teleport hint.")


func _test_item_pickup_requests_find_knife_once(failures: Array[String]) -> void:
	var context := _make_stage_context()
	var stage := context["stage"] as DummyStage
	var requested: Array[String] = []
	stage.dialogue_requested.connect(func(_dialogue_resource: Resource, title: String) -> void:
		requested.append(title)
	)

	var pickup := Area2D.new()
	pickup.set_script(load(ITEM_PICKUP_PATH))
	pickup.set("item_id", "rusty_knife")
	pickup.set("dialogue_title", "find_knife")
	var prompt_sprite := Sprite2D.new()
	pickup.add_child(prompt_sprite)
	pickup.set("show_image", prompt_sprite)
	stage.add_child(pickup)

	var player := Node2D.new()
	player.add_to_group("player")
	PlayerModule.new()
	pickup.call("_on_body_entered", player)
	pickup.call("_collect")
	pickup.call("_collect")

	_expect(requested == ["find_knife"], failures, "ItemPickup should request find_knife only once when collected.")
	_expect(PlayerModule.instance.has_item("rusty_knife"), failures, "ItemPickup should grant rusty_knife when collected.")
	_expect(pickup.is_queued_for_deletion(), failures, "ItemPickup should remove itself after collection.")

	player.free()
	_free_stage_context(context)


func _test_item_pickup_hides_when_knife_already_owned(failures: Array[String]) -> void:
	var context := _make_stage_context()
	var stage := context["stage"] as DummyStage
	PlayerModule.new()
	PlayerModule.instance.add_item("rusty_knife", 1)

	var pickup := Area2D.new()
	pickup.set_script(load(ITEM_PICKUP_PATH))
	pickup.set("item_id", "rusty_knife")
	stage.add_child(pickup)
	await process_frame

	_expect(not is_instance_valid(pickup) or pickup.is_queued_for_deletion(), failures, "ItemPickup should not reappear after rusty_knife is already in the saved inventory.")

	_free_stage_context(context)


func _test_fragile_obstacle_hides_when_persisted_destroyed(failures: Array[String]) -> void:
	var context := _make_stage_context()
	var stage := context["stage"] as DummyStage
	LevelModule.new()
	LevelModule.instance.current_level_id = 1
	LevelModule.instance.set_stage_flag(1, &"FragileObstacle2D_destroyed", true)

	var obstacle := StaticBody2D.new()
	obstacle.name = "FragileObstacle2D"
	obstacle.set_script(load(FRAGILE_OBSTACLE_PATH))
	stage.add_child(obstacle)
	await process_frame

	_expect(not is_instance_valid(obstacle) or obstacle.is_queued_for_deletion(), failures, "FragileObstacle2D should stay removed after its destroyed flag was saved.")

	_free_stage_context(context)


func _test_fragile_obstacle_requires_knife_and_reports_outcome_once(failures: Array[String]) -> void:
	var context := _make_stage_context()
	var stage := context["stage"] as DummyStage
	var requested: Array[String] = []
	stage.dialogue_requested.connect(func(_dialogue_resource: Resource, title: String) -> void:
		requested.append(title)
	)

	PlayerModule.new()
	LevelModule.new()
	LevelModule.instance.current_level_id = 1
	var obstacle := StaticBody2D.new()
	obstacle.set_script(load(FRAGILE_OBSTACLE_PATH))
	obstacle.set("required_item_id", &"rusty_knife")
	var hurtbox := Area2D.new()
	hurtbox.name = "Hurtbox2D"
	obstacle.add_child(hurtbox)
	stage.add_child(obstacle)
	await process_frame

	var body := Node2D.new()
	body.name = "PlayerComponent"
	body.add_to_group("player")
	hurtbox.emit_signal("body_entered", body)

	obstacle.call("attempt_destroy")
	obstacle.call("attempt_destroy")
	_expect(requested == ["obstacle_fail"], failures, "FragileObstacle2D should request obstacle_fail when rusty_knife is missing.")
	_expect(not obstacle.is_queued_for_deletion(), failures, "FragileObstacle2D should stay in place after a failed break attempt.")

	PlayerModule.instance.add_item("rusty_knife", 1)
	obstacle.call("attempt_destroy")
	obstacle.call("attempt_destroy")
	_expect(requested == ["obstacle_fail", "obstacle_success"], failures, "FragileObstacle2D should request obstacle_success once after rusty_knife is owned.")
	_expect(obstacle.is_queued_for_deletion(), failures, "FragileObstacle2D should remove itself after a successful break.")
	body.free()

	_free_stage_context(context)


func _make_stage_context() -> Dictionary:
	var host := StageHost.new()
	var stage := DummyStage.new()
	host.current_stage = stage
	host.add_child(stage)
	root.add_child(host)
	current_scene = host
	return {
		"host": host,
		"stage": stage,
	}


func _free_stage_context(context: Dictionary) -> void:
	var host := context["host"] as Node
	if current_scene == host:
		current_scene = null
	host.free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
