extends SceneTree

const GAME_SCENE := "res://scenes/Game/Game.tscn"

var _events: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var failures: Array[String] = []
	var previous_time_scale := Engine.time_scale
	Engine.time_scale = 6.0

	var game_scene := load(GAME_SCENE) as PackedScene
	_expect(game_scene != null, failures, "Game scene should load.")
	if game_scene == null:
		_finish(failures, previous_time_scale)
		return

	var game := game_scene.instantiate()
	game.set("start_with_menu", true)
	root.add_child(game)

	var stage: Node = null
	for _index in range(180):
		await process_frame
		stage = game.get("current_stage") as Node
		if stage != null:
			break

	_expect(stage != null, failures, "Stage1 monitor preview should load.")
	if stage == null:
		game.free()
		_finish(failures, previous_time_scale)
		return

	stage.connect("dialogue_requested", Callable(self, "_on_stage_dialogue_requested"))
	stage.connect("dialogue_finished", Callable(self, "_on_stage_dialogue_finished"))

	var player := game.get_node("PlayerComponent")
	var animation_component := player.get("animation_component") as Node
	_expect(animation_component != null, failures, "Player animation component should be available.")
	if animation_component != null:
		animation_component.connect("animation_started", Callable(self, "_on_animation_started"))
		animation_component.connect("animation_finished", Callable(self, "_on_animation_finished"))

	var menu := game.get_node_or_null("MonitorMenuLayer/Menu")
	if menu != null:
		menu.set("start_fade_seconds", 0.0)
	var modular_balloon := game.get_node_or_null("ModularBalloon")

	game.call("begin_menu_start_sequence")
	for _frame in range(2400):
		await process_frame
		if _events.has("stage_dialogue_requested:start"):
			break

	_expect(_events.has("stage_dialogue_requested:help"), failures, "Menu intro should request help during the slow sweep.")
	_expect(_events.has("stage_dialogue_finished:help"), failures, "Help dialogue should finish before the push-in continues.")
	_expect(not _events.has("stage_dialogue_requested:platfrom_tele"), failures, "Stage1 eye platform story should not request platfrom_tele while the intro still has player control locked.")
	_expect(_events.has("animation_started:start"), failures, "Player start animation should play after the push-in.")
	_expect(_events.has("animation_finished:start"), failures, "Player start animation should finish.")
	_expect(_events.has("stage_dialogue_requested:start"), failures, "Stage1 should request start dialogue after animation and observation fill finish.")

	if modular_balloon != null and modular_balloon.has_method("force_end"):
		modular_balloon.call("force_end")
	await process_frame
	game.free()
	_finish(failures, previous_time_scale)


func _finish(failures: Array[String], previous_time_scale: float) -> void:
	Engine.time_scale = previous_time_scale
	if failures.is_empty():
		print("STAGE1_MENU_INTRO_RUNTIME_OK")
		quit(0)
		return

	print("STAGE1_MENU_INTRO_RUNTIME_EVENTS: ", _events)
	for failure in failures:
		push_error(failure)
	quit(1)


func _on_stage_dialogue_requested(_resource: Resource, title: String) -> void:
	_events.append("stage_dialogue_requested:" + title)


func _on_stage_dialogue_finished(title: String) -> void:
	_events.append("stage_dialogue_finished:" + title)


func _on_animation_started(anim_name: StringName, _priority: int) -> void:
	_events.append("animation_started:" + str(anim_name))


func _on_animation_finished(anim_name: StringName) -> void:
	_events.append("animation_finished:" + str(anim_name))


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
