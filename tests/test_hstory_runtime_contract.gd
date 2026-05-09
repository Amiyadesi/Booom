extends SceneTree

const PROJECT_CONFIG := "res://project.godot"
const RUNTIME_SCRIPT := "res://addons/hstory_runtime/hstory_runtime.gd"
const RUNTIME_SCENE := "res://addons/hstory_runtime/hstory_overlay.tscn"
const HINT_LABEL_SCENE := "res://addons/hstory_runtime/hstory_hint_label.tscn"
const POPUP_PANEL_SCENE := "res://addons/hstory_runtime/hstory_popup_panel.tscn"
const BREADCRUMB_ITEM_SCENE := "res://addons/hstory_runtime/hstory_breadcrumb_item.tscn"
const BALLOON_FRAME_SCENE := "res://addons/hstory_runtime/balloons/hstory_balloon_frame.tscn"
const GD_BALLOON_SCENE := "res://addons/hstory_runtime/balloons/hstory_gd_balloon.tscn"
const GD_BALLOON_SCRIPT := "res://addons/hstory_runtime/balloons/hstory_gd_balloon.gd"
const CS_BALLOON_SCENE := "res://addons/hstory_runtime/balloons/hstory_cs_balloon.tscn"
const CS_BALLOON_SCRIPT := "res://addons/hstory_runtime/balloons/HStoryCsBalloon.cs"
const RESPONSE_BUTTON_SCENE := "res://addons/hstory_runtime/balloons/hstory_response_button.tscn"
const GENERATED_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/generated/hstory_demo.dialogue"
const DEMO_SCENE := "res://scenes/Dev/hstory_demo.tscn"


func _init() -> void:
	var failures: Array[String] = []
	_test_project_runtime_contract(failures)
	_test_generated_dialogue_contract(failures)
	await _test_runtime_overlay_contract(failures)
	await _test_demo_scene_contract(failures)
	await process_frame

	if failures.is_empty():
		print("HSTORY_RUNTIME_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_project_runtime_contract(failures: Array[String]) -> void:
	var project_source := _read_text(PROJECT_CONFIG)
	_expect(project_source.contains('HStoryRuntime='), failures, "project.godot should autoload HStoryRuntime.")
	_expect(project_source.contains('HStoryRuntime="*uid://'), failures, "HStoryRuntime autoload should use a UID reference to the reusable runtime script.")
	_expect(ResourceLoader.exists(RUNTIME_SCRIPT), failures, "HStoryRuntime script should exist.")
	_expect(ResourceLoader.exists(RUNTIME_SCENE), failures, "HStory overlay scene should exist.")
	_expect(ResourceLoader.exists(HINT_LABEL_SCENE), failures, "HStory hint labels should come from a fixed scene template.")
	_expect(ResourceLoader.exists(POPUP_PANEL_SCENE), failures, "HStory popup should come from a fixed scene template.")
	_expect(ResourceLoader.exists(BREADCRUMB_ITEM_SCENE), failures, "HStory breadcrumb feed items should come from a fixed scene template.")
	_expect(ResourceLoader.exists(BALLOON_FRAME_SCENE), failures, "HStory balloons should share one fixed frame template.")


func _test_generated_dialogue_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(GENERATED_DIALOGUE), failures, "Generated HStory dialogue should exist.")
	var dialogue_source := _read_text(GENERATED_DIALOGUE)
	_expect(dialogue_source.contains("~ popup_demo"), failures, "Generated dialogue should expose popup_demo.")
	_expect(dialogue_source.contains("[ID:hstory_demo.popup_demo.line_001]"), failures, "Generated dialogue should carry stable translation IDs.")
	_expect(dialogue_source.contains("HStoryRuntime.popup_confirm"), failures, "Generated dialogue should call blocking popup runtime methods.")
	_expect(dialogue_source.contains("do! HStoryRuntime.toast"), failures, "Generated toast should use Dialogue Manager's non-blocking do! mutation.")
	_expect(dialogue_source.contains("do! HStoryRuntime.hint"), failures, "Generated hint should use Dialogue Manager's non-blocking do! mutation.")
	_expect(dialogue_source.contains('"hstory_demo.popup_demo.popup_001.title"'), failures, "Generated popup calls should use translatable HStory keys.")
	_expect(dialogue_source.contains('"hstory_demo.popup_demo.toast_001.text"'), failures, "Generated toast calls should use translatable HStory keys.")
	_expect(dialogue_source.contains('popup_confirm("center+0,-40@520x180"'), failures, "Generated popup calls should preserve canvas layout specs with position offset and size.")
	_expect(dialogue_source.contains('toast(3.5, "hstory_demo.popup_demo.toast_001.title", "hstory_demo.popup_demo.toast_001.text", "top_right+0,0@360x84"'), failures, "Generated breadcrumb/toast calls should preserve canvas layout specs.")


func _test_runtime_overlay_contract(failures: Array[String]) -> void:
	var runtime_script := load(RUNTIME_SCRIPT) as GDScript
	_expect(runtime_script != null, failures, "HStoryRuntime script should load.")
	var runtime_source := _read_text(RUNTIME_SCRIPT)
	var overlay_source := _read_text("res://addons/hstory_runtime/hstory_overlay.gd")
	_expect(not overlay_source.contains("Label.new") and not overlay_source.contains("Button.new") and not overlay_source.contains("PanelContainer.new") and not overlay_source.contains("RichTextLabel.new"), failures, "HStory overlay should use fixed scene templates instead of hand-built UI nodes.")
	_expect(runtime_source.contains("set_dialogue_host"), failures, "HStoryRuntime should let balloons bind popup/toast overlays to their current Window.")
	var cs_balloon_source := _read_text(CS_BALLOON_SCRIPT)
	_expect(not cs_balloon_source.contains("new Button"), failures, "HStory C# balloon should instantiate response buttons from a fixed template.")
	var gd_balloon_source := _read_text(GD_BALLOON_SCRIPT)
	_expect(not gd_balloon_source.contains("Button.new") and not gd_balloon_source.contains("Label.new") and not gd_balloon_source.contains("PanelContainer.new"), failures, "HStory GDScript balloon should use fixed scene templates instead of hand-built UI nodes.")
	if runtime_script == null:
		return

	var runtime := runtime_script.new() as Node
	root.add_child(runtime)
	await process_frame
	_expect(runtime.has_method("toast"), failures, "HStoryRuntime should expose toast(seconds, title, text).")
	_expect(runtime.has_method("hint"), failures, "HStoryRuntime should expose hint(channel, text, mode).")
	_expect(runtime.has_method("hide_hint"), failures, "HStoryRuntime should expose hide_hint(channel).")
	_expect(runtime.has_method("popup_confirm"), failures, "HStoryRuntime should expose popup_confirm(position, title, text).")
	_expect(runtime.has_method("popup_timed"), failures, "HStoryRuntime should expose popup_timed(position, seconds, title, text).")
	_expect(runtime.has_method("popup_confirm_or_timed"), failures, "HStoryRuntime should expose popup_confirm_or_timed(position, seconds, title, text).")
	runtime.toast(0.01, "右上角提示", "这个提示不会阻塞对白。")
	runtime.hint("controls", "按 Q 暂停相机。", "show")
	await process_frame
	var overlay: Node = root.get_node_or_null("HStoryOverlay")
	_expect(overlay != null, failures, "HStoryRuntime should instantiate HStoryOverlay.")
	if overlay != null:
		_expect(overlay.has_method("show_toast"), failures, "HStoryOverlay should expose show_toast.")
		_expect(overlay.has_method("show_hint"), failures, "HStoryOverlay should expose show_hint.")
		_expect(overlay.has_method("clear_hints"), failures, "HStoryOverlay should expose clear_hints so dialogue-owned hints close with their balloon.")
		_expect(overlay.has_method("show_popup_confirm"), failures, "HStoryOverlay should expose show_popup_confirm.")
		_expect(overlay.has_method("apply_canvas_layout_spec"), failures, "HStoryOverlay should expose reusable canvas-space layout specs for popup and breadcrumb templates.")
		_expect(overlay is CanvasLayer, failures, "HStoryOverlay should be a CanvasLayer so popups render above dialogue balloons.")
		var overlay_layer: int = overlay.layer if overlay is CanvasLayer else 0
		_expect(overlay_layer > 100, failures, "HStoryOverlay layer should be higher than HStory balloon CanvasLayer layer 100.")

	runtime.hide_hint("controls")
	await process_frame
	runtime.hint("sized", "自定义位置提示。", "show", "center+10,-20@420x60")
	await process_frame
	if overlay != null:
		var sized_hint := overlay.get_node_or_null("%HintFeed/HStoryHintLabel") as Control
		_expect(sized_hint != null, failures, "HStoryRuntime.hint should create hint labels in the overlay hint feed.")
		if sized_hint != null:
			_expect(sized_hint.custom_minimum_size == Vector2(420, 60), failures, "HStoryRuntime.hint should accept explicit layout sizes.")
			_expect(sized_hint.size == Vector2(420, 60), failures, "HStoryRuntime.hint should apply explicit hint sizes to the Control.")
		if runtime.has_method("clear_hints"):
			runtime.call("clear_hints")
			await process_frame
			_expect(overlay.get_node_or_null("%HintFeed/HStoryHintLabel") == null, failures, "HStoryRuntime.clear_hints should remove active hint labels.")
	runtime.queue_free()


func _test_demo_scene_contract(failures: Array[String]) -> void:
	_expect(ResourceLoader.exists(GD_BALLOON_SCENE), failures, "HStory should provide a GDScript balloon scene that reuses the current ModularBalloon path.")
	_expect(ResourceLoader.exists(CS_BALLOON_SCENE), failures, "HStory should provide a C# balloon scene for C#-first projects.")
	_expect(ResourceLoader.exists(CS_BALLOON_SCRIPT), failures, "HStory C# balloon script should exist.")
	_expect(ResourceLoader.exists(RESPONSE_BUTTON_SCENE), failures, "HStory response buttons should come from a fixed scene template.")
	_expect(ResourceLoader.exists(GD_BALLOON_SCRIPT), failures, "HStory GDScript balloon script should exist.")
	var gd_scene_source := _read_text(GD_BALLOON_SCENE)
	var cs_scene_source := _read_text(CS_BALLOON_SCENE)
	_expect(gd_scene_source.contains("hstory_balloon_frame.tscn"), failures, "HStory GDScript balloon should instance the shared balloon frame.")
	_expect(cs_scene_source.contains("hstory_balloon_frame.tscn"), failures, "HStory C# balloon should instance the shared balloon frame.")
	var frame_scene_source := _read_text(BALLOON_FRAME_SCENE)
	_expect(frame_scene_source.contains("dialogue_label.tscn"), failures, "Shared HStory balloon frame should use DialogueLabel for rich text effects.")
	_expect(frame_scene_source.contains("hstory_typewriter_audio.gd") and frame_scene_source.contains("dialogue_typewriter.wav"), failures, "Shared HStory balloon frame should play the same real typewriter audio from DialogueLabel.spoke.")
	_expect(_read_text(POPUP_PANEL_SCENE).contains("dialogue_label.tscn"), failures, "HStory popup template should use DialogueLabel for rich text effects.")
	_expect(_read_text(BREADCRUMB_ITEM_SCENE).contains("dialogue_label.tscn"), failures, "HStory breadcrumb template should use DialogueLabel for rich text effects.")

	var gd_balloon_scene := load(GD_BALLOON_SCENE) as PackedScene
	_expect(gd_balloon_scene != null, failures, "HStory GDScript balloon scene should load.")
	if gd_balloon_scene != null:
		var gd_balloon := gd_balloon_scene.instantiate()
		root.add_child(gd_balloon)
		await process_frame
		_expect(gd_balloon.has_method("start"), failures, "HStory GDScript balloon should expose the ModularBalloon start API.")
		_expect(gd_balloon is BaseBalloon, failures, "HStory GDScript balloon should integrate with the modular BaseBalloon mutation lifecycle.")
		gd_balloon.queue_free()

	var cs_balloon_scene := load(CS_BALLOON_SCENE) as PackedScene
	_expect(cs_balloon_scene != null, failures, "HStory C# balloon scene should load.")
	if cs_balloon_scene != null:
		var cs_balloon := cs_balloon_scene.instantiate()
		root.add_child(cs_balloon)
		await process_frame
		_expect(cs_balloon.has_method("start_demo"), failures, "HStory C# balloon should expose a no-argument GDScript start wrapper after exported properties are set.")
		_expect(cs_balloon.has_method("force_end_demo"), failures, "HStory C# balloon should expose a no-argument GDScript force-end wrapper for replay.")
		cs_balloon.queue_free()

	_expect(ResourceLoader.exists(DEMO_SCENE), failures, "HStory demo scene should exist.")
	var packed := load(DEMO_SCENE) as PackedScene
	_expect(packed != null, failures, "HStory demo scene should load.")
	if packed == null:
		return

	var demo := packed.instantiate()
	demo.set("auto_start", false)
	root.add_child(demo)
	await process_frame
	_expect(demo.get_node_or_null("DemoWindow") is Window, failures, "HStory demo should run inside a project-style Window subwindow.")
	_expect(demo.get_node_or_null("DemoWindow/DemoRoot/GDScriptBalloonDemo") != null, failures, "HStory demo should include the GDScript balloon lane inside the subwindow.")
	_expect(demo.get_node_or_null("DemoWindow/DemoRoot/CSharpBalloonDemo") != null, failures, "HStory demo should include the C# balloon lane inside the subwindow.")
	_expect(demo.get_node_or_null("DemoWindow/DemoRoot/Toolbar/LanguageButton") != null, failures, "HStory demo should expose a language toggle button.")
	_expect(demo.get_node_or_null("DemoWindow/DemoRoot/Toolbar/ReplayButton") != null, failures, "HStory demo should expose a replay button.")
	_expect(str(demo.get("dialogue_title")) == "popup_demo", failures, "HStory demo should start from popup_demo.")
	var demo_source := _read_text("res://scenes/Dev/hstory_demo.gd")
	var gd_balloon_source := _read_text(GD_BALLOON_SCRIPT)
	var cs_balloon_source := _read_text(CS_BALLOON_SCRIPT)
	_expect(gd_balloon_source.contains("extends BaseBalloon"), failures, "HStory GDScript balloon should inherit the modular BaseBalloon lifecycle instead of duplicating dialogue flow.")
	_expect(gd_balloon_source.contains("_on_mutation_visibility_cooldown_finished"), failures, "HStory GDScript balloon should hide during blocking DialogueManager mutations.")
	_expect(demo_source.contains('call("start_demo"'), failures, "HStory demo should call the C# balloon's exported no-argument start wrapper instead of a non-exported async entrypoint.")
	_expect(demo_source.contains("TranslationServer.set_locale"), failures, "HStory demo should include a language switch path.")
	_expect(demo_source.contains("dialogue_hstory_demo.csv"), failures, "HStory demo should load the generated CSV so the language switch works without hand-authored translation resources.")
	_expect(cs_balloon_source.contains("DialogueManager.Mutated"), failures, "HStory C# balloon should hide during blocking DialogueManager mutations.")
	_expect(cs_balloon_source.contains("clear_hints"), failures, "HStory C# balloon should clear runtime hints when the balloon ends.")
	demo.queue_free()


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
