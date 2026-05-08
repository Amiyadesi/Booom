# AGENT.md - Boundary Window 项目 AI 协作规则

最后更新：2026-05-07

## 协作原则

这个项目以作者自己的能力和判断为主。AI 的角色是教、解释、诊断、代做重复性技术活，而不是替作者夺走设计控制权。

- 除非用户明确说“帮我实现 / 写代码 / 修复 / 继续执行计划”，否则默认先讲思路、结构和最小实现路径。
- 用户明确要求实现时，直接完成并验证，不停下来问“要不要继续”。
- 对重要改动要解释核心逻辑，让作者知道以后该在哪里维护。
- 保留作者的设计决定；如果技术实现会冲突，先指出冲突，再给可执行替代方案。
- 不要为了“像 AI 做的”而重做整套结构；优先在现有场景和脚本上小步迭代。
- 场景文件以作者当前手调版本为准。即使 AI 之前生成过某个场景状态，后续也必须在用户已经调整过的基础上继续改，不要把场景回归到 AI 旧版本或“整理”掉用户微调。

## Skill 使用约定

- 关卡 / 场景 / TileMap / 机关 / 碰撞 / 危险区 / 灯光摆放前，默认使用 `godot-authored-puzzle-dev`、`booom-level-composition-audit`、`level-design`，视觉调整后再用 `visual-verdict` 检查。
- 主线流程 / 关卡节奏 / game jam 取舍前，默认使用 `booom-game-flow-design`、`interest-curve`、`indirect-control`、`puzzle-design`。
- 菜单 / HUD / 监控 UI / 视觉审美调整前，默认使用 `godot-ui`、`frontend-design`、`booom-visual-direction`。
- `team`、`ultrawork`、`autopilot` 等 OMX 工作流只在真实 OMX CLI / tmux runtime 中启用；Codex App 普通会话只用普通执行、规划或 Codex native subagents。

## 项目概况

- Godot 项目名：`Boundary Window`
- 主入口：`scenes/Game/boot_strap.tscn`
- 游戏主场景：`scenes/Game/Game.tscn`
- 当前已有关卡：`scenes/Game/Stage/stage1.tscn`、`scenes/Game/Stage/stage2.tscn`、Stage3 窗口对齐 / 计算器 / 最终压缩收尾短关卡 `scenes/Game/Stage/stage3.tscn`、Stage4 开场解锁 F 并进入 FinalBoss 的 C# 三阶段机制 Boss `scenes/Game/Stage/stage4.tscn`、Stage4 胜利后通往 THE END 的最简结局房间 `scenes/Game/Stage/stage5.tscn`
- Stage3 / Stage4 场景结构已按 Stage1 风格收回：根下 `TileLayer` 承载碰撞地形 TileMap 与非碰撞背景层，`Mechanism` 承载门、检查点、对白触发器、谜题机关和 Boss 机关。不要再用散落的 StaticBody / Polygon2D 灰盒替代地形。
- 设计设定笔记：`D:\tools\obsidian\notes\littel-story\小故事的笔记\其他项目\Booom Jam\Boundary Window_设定_2026-04-28.md`
- 项目内交接文档：`docs/current-state.md`

## 当前架构入口

- 启动 / 菜单 / 读档：`scripts/csharp/Game/BootStrap.cs`、`scripts/csharp/Game/Menu/Menu.cs`
- 游戏总控：`scripts/csharp/Game/Game.cs`
- 音频总控：`scripts/csharp/CoreOrgan/Audio/AudioCues.cs`
- 关卡基类与当前关卡脚本：`scripts/csharp/Game/BaseStage.cs`、`scripts/csharp/Game/Stage/Stage1.cs`、`scripts/csharp/Game/Stage/Stage2.cs`、`scripts/csharp/Game/Stage/Stage3.cs`、`scripts/csharp/Game/Stage/Stage4.cs`
- 门传送：`scripts/csharp/StageOrgan/Interactables/GameDoor.cs`
- 玩家组件：`scripts/csharp/EntityOrgan/Player/PlayerComponent.cs`
- 玩家状态协调：`scenes/ComponentOrgan/State/state_coordinator.gd`
- 子窗口管理 / 鼠标穿透 / 窗口边界管理：`scripts/csharp/CoreOrgan/Window/WindowManager.cs`、`scripts/csharp/CoreOrgan/Window/GlobalClickThroughApi.cs`、`scripts/csharp/CoreOrgan/Window/WindowBoundsManager.cs`
- 视口可见性基类：`scenes/CoreOrgan/Visibility/main_viewport_visibility_base_2d.gd`
- 机关按钮：`scripts/csharp/StageOrgan/Interactables/MechanismButton2D.cs`
- 窗口机关按钮：`scripts/csharp/StageOrgan/Interactables/WindowResizeButton2D.cs`
- 眼睛观测组件：`scripts/csharp/StageOrgan/Interactables/EyeObservedState.cs`
- 眼睛视觉组件：`scenes/StageOrgan/Interactables/eye_visual_2d.gd`
- 关卡内存档点：`scripts/csharp/StageOrgan/Interactables/StageCheckpointArea.cs`
- HStory 对话写作工具：源文件在 `story_src/*.hstory`，编译工具在 `tools/hstory/`，生成 `.dialogue` 到 `addons/dialogue_manager/dialogue_file/generated/`，生成翻译 CSV / manifest 到 `assets/i18n/`
- HStory 运行时：`addons/hstory_runtime/hstory_runtime.gd` 是 autoload，`addons/hstory_runtime/hstory_overlay.tscn` 是固定模板 overlay；GDScript / C# 两个气球都实例化同一个 `addons/hstory_runtime/balloons/hstory_balloon_frame.tscn`，分别由 `hstory_gd_balloon.gd` 和 `HStoryCsBalloon.cs` 驱动
- Stage2 激光解锁物：`scenes/StageOrgan/Interactables/laser_unlock_pickup.tscn`
- Stage2 多边形晶体：`scenes/StageOrgan/Obstacles/polygon_crystal.tscn`
- Stage2 Boss 横向追逐：`scenes/StageOrgan/Interactables/boss_chase_eye_platform.tscn`、`scenes/Game/Stage/phase3_chase_platform_spawner.tscn`、`scripts/csharp/Game/Stage/Stage2Phase3ChaseCoordinator.cs`、`scenes/StageOrgan/Interactables/portal_node.tscn`
- 关卡状态保存：`addons/enhance_save_system/Modules/level_module.gd`
- 玩家状态保存：`addons/enhance_save_system/Modules/player_module.gd`
- 正常 / 异常退出状态：`addons/enhance_save_system/Modules/stats_module.gd`

## 当前稳定约定

- 固定脚本、固定资源、固定场景优先。不要把主要功能做成运行时动态生成结构，调试会变困难。
- HStory / 对话 UI 也遵守固定模板原则：overlay、气球、按钮、提示标签都必须优先来自 `.tscn` 模板；确实需要重复项时只能实例化固定模板场景，不要在脚本里手搓 UI 节点。
- HStory 只作为 Dialogue Manager 3 的上层源语言，不替代现有运行时。`toast` / `hint` 编译为 Dialogue Manager 原生非阻塞 mutation `do! HStoryRuntime...`，`popup confirm/timed/confirm_or_timed` 编译为阻塞 `do HStoryRuntime...`。
- HStory 的 `toast` / `hint` / `popup` 默认在当前气球所在的 `Window` canvas 空间中显示；布局语法支持 `center`、`top_right`、`center+0,-80`、`center@520x180`、`center+0,-80@520x180` 等 anchor / offset / size 组合。
- HStory V1 不迁移主线 Stage1-5 剧情对白；先用 `scenes/Dev/hstory_demo.tscn` 和生成的 `hstory_demo.dialogue` 验证链路。后续迁移必须先补合同，不要直接覆盖手写 `.dialogue`。
- 主线教程提示层已经接入 HStory：`KeyPromptHud` 仍保留 `show_intro_basics`、`show_pause_hint`、`show_laser_hint_for_seconds` 等旧入口，但优先桥接到 `HStoryRuntime.toast/hint`，用于 Stage1 开局提示、Q 暂停相机提示和 Stage2 激光解锁提示；旧 HUD 面板只作运行时缺失时的降级模板。
- Stage3/Stage4 的关卡外壳必须保持 authored TileMap：`TileLayer/TileMapLayer` 负责碰撞地形，`TileLayer/BgLayer` / `BgLayer2` 只做背景；`Mechanism` 下面只放真正机制节点。不要恢复 `ArenaFloorVisual`、`FrameGuideLeft/Right`、Phase 常驻调试标签，或用平台 StaticBody 重新铺地。
- 关卡内状态继续写入 `LevelModule.levels[str(level_id)].state`，不要另开平行保存变量。
- 读档进入游戏时使用保存位置，不要被门传送点覆盖。
- 门之间跨场景传递 `target_stage_id` 和 `target_door_id`，由 `Game` 切关卡，再由目标 `BaseStage` 找门的 spawn 位置。
- 可见性判断只上升到主 viewport 坐标，不使用 OS screen 坐标。
- `MainViewportVisibility2D` 是项目内替代 `VisibleOnScreenEnabler2D` 的通用组件；后者会被离屏 `SubViewport` 干扰，不适合判断“是否在主窗口内”。
- 离屏玩家投影使用共享 `World2D` 的真实 `SubViewport`，用于显示 Boss 动态攻击等真实场景信息。
- 窗口变化对象是系统 `Window`；大小和位置变化必须走 Tween，避免突兀跳变。
- 永久窗口变化保存在 `LevelModule` 当前关卡状态中，不做全局跨关卡永久效果。
- PhantomCamera2D 使用插件自身 damping / lookahead，不叠加 Godot 原生相机平滑。
- 空中冲刺结束要保留滞空手感，但必须释放跳跃曲线的 `NO_GRAVITY` 覆盖，让 `GravityComponent` 回到 `NORMAL`。不要强制塞一个立即下落速度。
- Stage2 激光能力默认锁定，拾取 `LaserUnlockPickup` 后写入 `PlayerModule.custom["laser_unlocked"]`；右键激光逻辑由 `PlayerComponent.can_laser` 门槛控制。
- F 键窗口扩展能力属于 Stage4 开场：`Stage4.cs` 的 `BossStartTrigger` 先直接调用 `PlayerComponent.unlock_window_expand()`，通过既有 `PlayerModule.custom["window_expand_unlocked"]` 持久化；若解锁对白已看过或能力已存在，则直接启动 Boss。Stage3 不写 `window_expand_unlocked`，只在最终压缩段用 `WindowBoundsManager.begin_temporary_edges/end_temporary_edges` 做可恢复压力，并必须在解除机关、玩家死亡或 stage exit 时结束临时边界和 keyed loop。
- Stage2 对话合同允许机制事件自己触发对白：激光拾取使用 `LaserUnlockPickup.dialogue_title = "stage2_t02_laser_memory"`，不再要求额外信号型 marker 节点或全局 `[#interactive]`。
- Stage2/Stage3 普通眼睛平台谜题仍使用 `EyeTeleportPoint`；激光命中普通眼睛平台时会顺序传送到下一个可用点，不再有“激光固定/定格”模式。Stage3 的激光顺序传送平台嵌在 `FinalCompression` 内，用来穿过最终压缩压力，不再是独立关卡段。Boss 三阶段横向追逐专用平台独立于点位系统，被激光命中时由 `Phase3ChasePlatformSpawner` 回收生成到下一段，从左向右追逐。击败后 `Phase3ReturnPortal` 在 Boss 爆炸点上方生成，返回 Stage2 Boss 房间的 authored `ReturnPoint`，再由常规 `stage2_end` 门进入 Stage3。
- Polygon Boss 受击规则继续只认 `MainViewportPolygonVisibility2D.VisibilityState.PARTIAL`，不要改 `MainViewportVisibility` 判定本身。
- 玩家生命只由观测值驱动：玩家场景不挂 `HealthComponent` / 摔落伤害组件，普通受击扣观测值，秒杀清空观测值后进入死亡流程。
- 音频循环只由 `AudioCues.StartLoop/StopLoop` 控制，禁止用导入规则里的 loop flag 作为循环来源；激光持续音、相机暂停音、ambient/drone 都走 keyed loop，重复启动不得叠播放器。
- Stage4 / FinalBoss 目前是 C# 三阶段机制 Boss：`Stage4.cs` 在开场触发器中解锁 F，播放 `stage4_t02_window_expand_unlock` 后调用统一 `StartFinalBoss()`；`FinalBoss.cs` 是权威实现，旧 `States/*.gd` 占位已删除。Boss 房间地形和背景在根 `TileLayer`，`Mechanism/FinalBossArena` 只保留 Boss、SpawnPoints、BossStartTrigger、DeathZone、Phase3HintLabel、VictoryBeacon、胜利后启用的 `VictoryDoor` 等机制节点。Phase1 固定四角点位弹幕/激光/受伤 0.5 秒瞬移；Phase2 继续弹幕，并让 `WindowBoundsManager.apply_timed_edges()` 缩窗与引力拉玩家保持非重叠节奏，F 键反制只清当前 Phase2 压力；Phase3 由 `Stage4.cs` 负责相机解绑、OS Window 可拖动、提示显示和胜利收尾。Phase3 不禁用、不改写玩家已有 F 键窗口扩展能力。Stage5 只做最简结局房间，不新增关卡机制。

## 视觉和 UI 约定

- 设置页、感谢页、暂停页等 UI 尽量沿用现有场景结构和动效，不要重做成大卡片式 UI。
- UI 基准分辨率是 `1280x720`；因为项目窗口 stretch 需要处于 `ignore`，部分 UI 自己监听窗口尺寸并缩放。
- 菜单入口打开设置时显示 `ThanksButton`；游戏内打开设置时隐藏。

## 验证命令

当前 Windows 本机可用 Godot console 路径：

```powershell
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_visibility_tool_and_checkpoint.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_menu_thanks_and_window_mechanisms.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_stage2_flow_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_stage2_boss_arena_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_phase3_chase_platform_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_stage2_dialogue_triggers_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_laser_unlock_pickup_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_eye_laser_teleport_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_stage3_window_expand_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_window_puzzle_components_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_audio_cues_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_visual_polish_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_stage4_final_boss_contract.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.2-stable_mono_win64\Godot_v4.6.2-stable_mono_win64_console.exe' --headless --path . --script tests/test_full_story_route_contract.gd
```

已知噪声：

- SoundManager 会输出 `Both music and sounds are using the same bus: Master`。
- 一些测试会打印 OK 标记后仍因 Godot 资源泄漏清理警告返回非零。判断时要同时看 OK 标记和具体断言错误，不要只看退出码。

## 接手前必读

下次新对话开始时，先读：

1. `AGENT.md`
2. `docs/current-state.md`
3. Obsidian 设定文档中的“当前实现状态（2026-04-29）”

如果要继续做功能，优先做 Stage2/Stage3/Stage4/Stage5 实机走查与调参：检查 Stage2 浮空间距、Boss Phase3 横向追逐平台密度、Stage3 窗口对齐、窗口计算器、最终压缩、压缩中激光顺序传送和恢复机关是否可读；Stage4 重点看开场 F 解锁是否自然接上 Boss、FinalBoss 四角点位、Phase1 受伤瞬移、Phase2 缩窗/引力串行节奏/F 键反制、Phase3 相机解绑后拖窗口追 Boss 与观测值压力是否成立；Stage4 胜利后确认 `VictoryDoor` 出现并能进入 Stage5，Stage5 验收 authored TileMap 终点房间、结局对白、THE END 和返回主菜单。
