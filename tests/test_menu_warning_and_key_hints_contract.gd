extends SceneTree

const MENU_SCRIPT := "res://scripts/csharp/Game/Menu/Menu.cs"
const MENU_SCENE := "res://scenes/Game/Menu/menu.tscn"
const SETTING_SCREEN_SCRIPT := "res://scenes/Game/Menu/setting_screen.gd"
const SETTINGS_MODULE := "res://addons/enhance_save_system/Modules/settings_module.gd"
const GD_ACCESS_SCRIPT := "res://scripts/csharp/Game/GdAccess.cs"
const PROJECT_CONFIG := "res://project.godot"
const GAME_SCENE := "res://scenes/Game/Game.tscn"
const KEY_PROMPT_SCRIPT := "res://scripts/csharp/UiOrgan/InputHints/KeyPromptHud.cs"
const KEY_PROMPT_SCENE := "res://scenes/UiOrgan/InputHints/key_prompt_hud.tscn"
const STAGE1_SCRIPT := "res://scripts/csharp/Game/Stage/Stage1.cs"
const STAGE1_SCENE := "res://scenes/Game/Stage/stage1.tscn"
const STAGE1_DIALOGUE := "res://addons/dialogue_manager/dialogue_file/stage1.dialogue"


func _init() -> void:
	var failures: Array[String] = []
	_test_menu_warning_contract(failures)
	_test_controls_seen_contract(failures)
	_test_key_prompt_hud_contract(failures)
	_test_stage1_prompt_dialogue_contract(failures)

	if failures.is_empty():
		print("MENU_WARNING_AND_KEY_HINTS_CONTRACT_OK")
		quit(0)
		return

	for failure in failures:
		push_error(failure)
	quit(1)


func _test_menu_warning_contract(failures: Array[String]) -> void:
	var menu_source := _read_text(MENU_SCRIPT)
	var menu_scene := _read_text(MENU_SCENE)
	_expect(load(MENU_SCRIPT) != null, failures, "Menu C# script should load.")
	_expect(load(MENU_SCENE) != null, failures, "Menu scene should load.")
	_expect(menu_scene.contains("WarningDrop"), failures, "Menu should contain a screen-space warning drop.")
	_expect(menu_scene.contains("WarningText"), failures, "Menu warning should contain a text label.")
	_expect(menu_scene.contains("WarningSettingsButton"), failures, "Menu warning should offer a settings/controls button before controls are seen.")
	_expect(menu_scene.contains("WarningConfirmButton"), failures, "Menu warning should offer a confirm start button.")
	_expect(menu_source.contains("ShowStartWarning"), failures, "Start should show the warning before emitting start_requested.")
	_expect(menu_source.contains("ControlsHelpSeenKey"), failures, "Menu should read the persistent controls-help-seen flag.")
	_expect(menu_source.contains("open_controls_tab"), failures, "Warning settings button should jump directly to the controls tab.")


func _test_controls_seen_contract(failures: Array[String]) -> void:
	var setting_source := _read_text(SETTING_SCREEN_SCRIPT)
	var settings_source := _read_text(SETTINGS_MODULE)
	var gd_access_source := _read_text(GD_ACCESS_SCRIPT)
	_expect(setting_source.contains("CONTROLS_HELP_SEEN_KEY"), failures, "SettingScreen should define the controls-help-seen key.")
	_expect(setting_source.contains("CONTROLS_HELP_VIEW_SECONDS := 5.0"), failures, "SettingScreen should require 5 seconds on the controls tab.")
	_expect(setting_source.contains("_controls_view_seconds"), failures, "SettingScreen should track controls tab dwell time.")
	_expect(setting_source.contains("open_controls_tab"), failures, "SettingScreen should expose open_controls_tab for the warning button.")
	_expect(settings_source.contains("\"controls_help_seen\""), failures, "SettingsModule defaults should persist the controls-help-seen flag.")
	_expect(gd_access_source.contains("SettingsModule"), failures, "C# scripts should have typed access to SettingsModule.")


func _test_key_prompt_hud_contract(failures: Array[String]) -> void:
	var project_source := _read_text(PROJECT_CONFIG)
	var game_scene := _read_text(GAME_SCENE)
	var prompt_source := _read_text(KEY_PROMPT_SCRIPT)
	var prompt_scene := _read_text(KEY_PROMPT_SCENE)
	_expect(project_source.contains('HStoryRuntime='), failures, "Project should autoload HStoryRuntime before mainline tutorial prompts use it.")
	_expect(ResourceLoader.exists(KEY_PROMPT_SCRIPT), failures, "KeyPromptHud C# script should exist.")
	_expect(ResourceLoader.exists(KEY_PROMPT_SCENE), failures, "Key prompt HUD scene should exist.")
	_expect(load(KEY_PROMPT_SCRIPT) != null, failures, "KeyPromptHud C# script should load.")
	_expect(load(KEY_PROMPT_SCENE) != null, failures, "Key prompt HUD scene should load.")
	_expect(game_scene.contains("KeyPromptLayer"), failures, "Game scene should contain a screen-space KeyPromptLayer.")
	_expect(game_scene.contains("key_prompt_hud.tscn"), failures, "Game scene should instance the fixed key prompt HUD scene.")
	_expect(not prompt_scene.contains("gdb-keyboard-2.png"), failures, "KeyPromptHud should not depend on the keyboard atlas for the current text-only prompt style.")
	_expect(not prompt_source.contains("AtlasTexture"), failures, "KeyPromptHud should not create keyboard atlas slices for the current text-only prompt style.")
	_expect(prompt_scene.contains("RichTextLabel"), failures, "KeyPromptHud scene should use RichTextLabel for text-only key prompts.")
	_expect(prompt_source.contains("Bbcode") or prompt_source.contains("BBCode") or prompt_source.contains("[color="), failures, "KeyPromptHud should highlight key names through BBCode/RichTextLabel text.")
	_expect(prompt_source.contains("InputMap.ActionGetEvents"), failures, "KeyPromptHud should read the real current InputMap bindings.")
	_expect(prompt_source.contains("show_intro_basics"), failures, "KeyPromptHud should expose the intro movement/action prompts.")
	_expect(prompt_source.contains("show_pause_hint"), failures, "KeyPromptHud should expose the near-player pause-camera prompt.")
	_expect(prompt_source.contains("pause_hint_visible_seconds"), failures, "KeyPromptHud pause-camera prompt should have an authored auto-hide duration.")
	_expect(prompt_source.contains("/root/HStoryRuntime"), failures, "KeyPromptHud should bridge mainline prompt triggers into HStoryRuntime.")
	_expect(prompt_source.contains("set_dialogue_host"), failures, "KeyPromptHud should bind HStory overlays to its current Window/subwindow.")
	_expect(prompt_source.contains("ShowHStoryToast"), failures, "KeyPromptHud should use HStory timed toast methods for tutorial prompts.")
	_expect(not prompt_source.contains("ShowHStoryHint"), failures, "KeyPromptHud should not show a second non-countdown HStory hint for intro/pause/laser prompts.")
	_expect(not prompt_source.contains("IntroHintLayout") and not prompt_source.contains("CameraHintLayout") and not prompt_source.contains("LaserHintLayout"), failures, "KeyPromptHud should not keep persistent non-countdown hint layouts for intro/pause/laser prompts.")
	_expect(prompt_source.contains("HideLegacyPromptImmediately"), failures, "KeyPromptHud should hide old anchored prompt panels instead of falling back to non-countdown prompts.")
	_expect(prompt_source.contains("HidePauseHintAfterAsync") and prompt_source.contains("CreateTimer"), failures, "KeyPromptHud should hide the Q pause prompt after a short timed display.")
	_expect(not prompt_source.contains("眼睛平台顺序传送") and not prompt_source.contains("先照眼睛平台") and not prompt_source.contains("晶体反应"), failures, "Laser unlock HUD should stay as a short key reminder; platform/crystal teaching belongs to authored demo/dialogue, not tooltips.")


func _test_stage1_prompt_dialogue_contract(failures: Array[String]) -> void:
	var stage_source := _read_text(STAGE1_SCRIPT)
	var stage_scene := _read_text(STAGE1_SCENE)
	var dialogue_source := _read_text(STAGE1_DIALOGUE)
	_expect(stage_source.contains("ShowIntroKeyHints"), failures, "Stage1 should show key prompts during intro camera movement.")
	_expect(stage_source.contains("ShowPauseHintNearPlayer"), failures, "Stage1 should show the Q pause prompt after walk_edge.")
	_expect(stage_source.contains("CallKeyPromptHud") and stage_source.contains("HasMethod"), failures, "Stage1 should only call KeyPromptHud methods after checking the screen-space HUD exposes them.")
	_expect(stage_source.contains("FirstPauseDialogueTitle"), failures, "Stage1 should request first_pause after the first partial-intersection pause.")
	_expect(stage_source.contains("FreezePlayerForFirstPauseDialogue") and stage_source.contains("ReleaseFirstPauseDialogueFreeze"), failures, "Stage1 first_pause should immediately freeze the player during the partial-intersection dialogue and release afterward.")
	_expect(stage_source.contains("_firstPausePreviousPaused") and stage_source.contains("_firstPausePreviousCanPause"), failures, "Stage1 first_pause should snapshot pause/control state before freezing.")
	_expect(not stage_source.contains("player.set_paused(false);"), failures, "Stage1 first_pause should restore the previous paused state instead of blindly unpausing the player.")
	_expect(stage_source.contains("AfterSpikeDialogueTitle"), failures, "Stage1 should request after_spike after the spike crossing and camera return.")
	_expect(stage_source.contains("visibility_state_changed"), failures, "Stage1 should listen to the player's main viewport visibility.")
	_expect(stage_source.contains("first_pause_seen"), failures, "Stage1 should persist first_pause as a stage flag.")
	_expect(stage_source.contains("after_spike_seen"), failures, "Stage1 should persist after_spike as a stage flag.")
	_expect(stage_scene.contains("AfterSpikeArea"), failures, "Stage1 scene should include an authored after-spike trigger area.")
	_expect(dialogue_source.contains("~ first_pause") and dialogue_source.contains("~ after_spike"), failures, "Stage1 dialogue should expose first_pause and after_spike sections.")
	_expect(dialogue_source.contains("~ first_pause") and dialogue_source.contains("=> END"), failures, "Stage1 dialogue sections should terminate cleanly.")


func _read_text(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()


func _expect(condition: bool, failures: Array[String], message: String) -> void:
	if not condition:
		failures.append(message)
