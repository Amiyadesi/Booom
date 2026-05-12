# Boundary Window 当前交接状态

最后更新：2026-05-12

## 当前目标

Stage2 已有一版“有质感的灰盒雏形”：浮空平台流程、激光解锁、晶体谜题、Boss 三阶段横向追逐、Phase3 Q 暂停卡 Boss / 冲击波封印暂停循环、Boss 原地爆炸、击败后上方传送门返回 Boss 房间和 Stage3 出口已接入。Stage3 现在回收到 Stage1 式 TileMap 关卡外壳内的“正常推进后以时空压缩收尾”短关卡：窗口对齐、窗口计算器、最终压缩综合段、压缩中激光顺序传送平台、解除机关和 Stage4Door；Stage3 不再解锁 F，也不再写 `window_expand_unlocked`，场景内不再使用 `StaticBody2D` 灰盒机关门。2026-05-12 二次修正后，Stage3 `BgLayer` 不再含亮色短横灯 `(4,15)`，两道机制门改为高闸门，计算器错误组合也会给临时窗口反馈，最终压缩段改成左下到右上的平台路线。Stage4 / FinalBoss 现在也使用根 `TileLayer` 承载 Boss 房间地形和背景，开场触发器解锁 F，播放一次 `stage4_t02_window_expand_unlock` 后进入 C# 三阶段机制 Boss：Phase1 四角点位弹幕/激光/受伤瞬移，Phase2 串行缩窗/引力节奏 + F 键反制清压，Phase3 相机解绑后拖窗口追 Boss；击败后显示胜利信标和 `VictoryDoor`，通往只含结局触发、THE END、返回主菜单的最简 Stage5 房间。2026-05-07 normal-version polish 已完成一轮小改并修正方向：Stage2 追逐/返回反馈、FinalBoss 静止可输出 cue、Stage5 结尾面板轻反馈保留；显性机制说明牌已撤回，后续机制教学优先用 authored demo、场景演出和澄息对白。2026-05-08 增加的固定 authored `ObservationAnchor` / `ProjectedObservationField` / 环境 `ObservationBlindZone` 当前只落在 Stage2 authored anchor demo；Stage3 的 projected-observation bridge / blind-zone 小段已被当前合同废弃并从可玩场景移除，避免第三关再次承担新机制教学。

---

## 已完成的主要系统

### 1. 核心架构：多窗口元叙事系统 (C# 驱动)
- **Overlay 架构**：主窗口（Root）现为透明、鼠标穿透的覆盖层（基于 `user32.dll`），作为所有子窗口的容器。
- **子窗口管理 (`WindowManager`)**：游戏主体运行在独立的 `game` 子窗口。支持动态创建“观测窗”，观测窗共享主窗口的 `World2D` 物理世界。
- **C# 核心迁移**：`Game`、`BaseStage`、`Stage1/2`、`Menu`、`BootStrap`、`WindowManager` 等核心逻辑已全部由 GDScript 迁移至 C#，提升了底层控制力。

### 2. 功能化 Organ 架构
- 目录结构已按职责完全重组：
	- `CoreOrgan`: 窗口/子窗口管理、视口观测基类、启用器。
	- `ComponentOrgan`: 移动、战斗（伤害/Hitbox）、状态机基础。
	- `EntityOrgan`: 组装好的玩家 (`Player`)、Polygon Boss、Final Boss 骨架。
	- `StageOrgan`: 关卡环境物件（门、拾取物、检查点、易碎障碍、尖刺）。
	- `UiOrgan` & `VfxOrgan`: 界面缩放、视觉特效。

### 3. 视口可见性统一系统
- `MainViewportVisibilityBase2D`: 提取了所有观测逻辑的 C# 基类（对应 GDScript 逻辑），处理坐标变换与相交计算。
- 统一了形状观测、多边形观测与逻辑启用器。

### 4. 战斗与生命系统 (2.0)
- **观测值即生命值**：玩家不再有独立 HP / HealthComponent；受击直接扣除观测值（0.0-1.0），观测值归零触发死亡。观测球 UI (Shader) 实时同步显示水位。
- **伤害分权**：受击损失由 `Hitbox2D.damage` 决定（1 点伤害 = 0.15 观测值）。
- **受击反馈**：带有无敌时间、闪烁效果和红闪反馈。
- **秒杀机制**：`Hitbox2D` 支持 `is_lethal` 属性，秒杀通过清空观测值进入死亡流程。
- **摔落规则**：玩家没有摔落伤害组件；坠落危险应通过关卡危险区 / Hitbox 表达，而不是按落差扣血。

### 5. 增强版眼睛平台
- **循环轮询传送**：使用 Shuffle 池确保所有预设点都被选中一次。
- **Y 轴压扁动画**：支持平台及其携带物的同步 Y 轴缩放动画（base_scale <-> 0）。
- **视觉独立化**：`EyeVisual2D` 组件负责材质副本（duplicate）与睁闭眼动画。
- **激光顺序传送**：被激光命中后立即转移到下一个可用 `EyeTeleportPoint`；旧的“激光固定/定格平台”模式已经删除。

### 6. Boss 设计进化
- **Boss 1 (Polygon Boss)**：
	- **HSM 架构**：逻辑完全解耦至独立状态脚本。
	- **Phase1**：视口边缘慢速游荡，只发慢速基础弹幕，用于教学“半进半出才能打”。
	- **Phase2**：视口边缘游荡，4-6 秒一轮预警，连续两次穿窗冲刺，每次后 1.5 秒硬直。
	- **Phase3**：改为横向追逐。进入三阶段时由 BossArena 闪白、把玩家/Boss 传送到 authored 起点，平台从左向右回收生成，相机跟随 Boss；三阶段 Q 键冷却按 3 秒处理。
	- **护卫保留**：三阶段继续召唤护卫，但 `BossMinion` 改为 Boss 左侧纵向布阵，配合横向追逐的 Boss 右 / 玩家左站位，不再从 Boss 下方错位生成。
	- **死亡演出**：Boss 先塌缩，再由 BossArena 在原地播放爆炸，爆炸点上方生成 `Phase3ReturnPortal`，返回 Boss 房间后再开启常规 Stage3 出口。
- **Final Boss 三阶段机制 Boss（2026-05-06）**：
	- `FinalBoss.cs` 是当前权威实现，旧 `scenes/EntityOrgan/FinalBoss/States/*.gd` 占位脚本已删除，后续不要恢复旧 GDScript HSM。
	- Stage4 开场的 `BossStartTrigger` 先调用 `PlayerComponent.unlock_window_expand()`，通过既有 `PlayerModule.custom["window_expand_unlocked"]` 持久化；新解锁时播放 `stage4_t02_window_expand_unlock`，对白结束后调用统一 `StartFinalBoss()`，已解锁 / 已看对白时直接启动 Boss。
	- Phase1 `phase1_tracking`：Boss 固定在 Stage4 authored 的 `SpawnPoints/SpawnPoint1..4` 之一，每 2 秒朝玩家发 3 发扇形弹幕、每 5 秒横扫激光；处于 PARTIAL/FULL 并累计受伤 0.5 秒后瞬移到不同点位。
	- Phase2 `phase2_window_tug`：70% 血量进入；继续弹幕和激光压力，但缩窗与引力不再乱叠。缩窗通过 `WindowBoundsManager.apply_timed_edges()` 开启 4 秒压力并记录 `_windowCrushHoldRemaining`，`CanStartGravityPressure()` 只在缩窗 hold 结束后放行引力；F 键反制只在 Phase2 压力 active 时消耗观测值，清掉 timed edge / gravity 并给短 relief，不接管 `PlayerComponent` 的 F 键扩展能力。
	- Phase3 `phase3_camera_detach`：35% 血量进入；`Stage4.cs` 负责相机解绑、OS Window 可拖动、提示“拖动窗口追上它”和追逐 BGM。Phase3 不禁用、不改写、不恢复玩家已有 F 键窗口扩展能力，F 仍由 `PlayerComponent` 管。
	- Boss 完全离屏时回血，但按阶段封顶：Phase1 最高 100%，Phase2 最高 70%，Phase3 最高 35%。Boss 死亡本轮恢复相机/窗口状态、显示 VictoryBeacon、请求 Stage4 胜利对白，并启用隐藏的 `VictoryDoor` 进入 Stage5。
	- Stage4 使用根 `TileLayer/TileMapLayer` 地形和 `TileLayer/BgLayer` 背景；`Mechanism/FinalBossArena` 只保留 Boss、BossStartTrigger、DeathZone、Phase3HintLabel、VictoryBeacon 和 authored SpawnPoints。不要恢复 `ArenaFloorVisual`、`FrameGuideLeft/Right`、PhaseGuideLabels 或可见 Phase 调试文字。
	- Stage5 是 authored TileMap 结局房间：`Stage5.cs` 监听 `EndingTrigger`，短暂锁输入并把玩家停到 `ChengxiRestPoint`，通过 DialogueManager 播放 `stage5_t01_ending` 后显示 THE END 和“返回主菜单”按钮；不新增死亡对白、不新增关卡机制。

### 7. 音频与视觉打磨（2026-05-06）
- `AudioCues.cs` 是唯一音频注册入口。新增玩家冲刺、近战、受伤、死亡、4 个金属脚步、眼睛平台传送、窗口缩放、窗口对齐成功、检查点、实验室 ambient、挤压 pressure、Phase3 flash，以及 5 个 BGM cue。
- 循环音频只走代码层 keyed loop：`StartLoop/StopLoop` 持有 key，`Finished` 后仅在 key 仍有效时重启；不再修改 `.import` 的 loop flag。激光持续音、相机暂停循环、ambient/drone 都走这个路径。
- `PlayerComponent` 只在存活、地面、有水平输入时触发低沉金属脚步变体；死亡、跳起、离地、对白锁输入会停止当前脚步。跳跃和落地已有独立 cue，冲刺、攻击、受伤、死亡继续播放对应 cue。
- 对话期间只锁玩家操作输入，不冻结 `GravityComponent` / `JumpComponent` / `MoveComponent`，所以空中触发对白时澄息会继续自然下落。
- 观测球 shader 低值转红；低于 30% 时 HUD 轻微 pulse，低值警告只保留在观测球本身，不再使用全屏红色警告框。玩家低观测值时 sprite 半透明，低于 30% 显示 dissolve overlay，`ErrorVfx` 跟随玩家 Sprite 当前帧/翻转。
- `LaserBeam2D.cs` 是窄范围 C# `[Tool]` 预览脚本：编辑器中只同步已有 Line2D / glow / collision 预览，不生成节点；运行时复制 Line2D ShaderMaterial，避免不同激光实例共享 shader 参数。
- `Game.tscn` 新增 `WindowVignette`，由 `set_window_vignette_strength` / `PulseWindowVignette` 控制；眼睛平台新增 cyan `PlatformLight`，传送时 spike，激光照射时变白。
- `assets/audio_sources.md` 记录本轮程序合成占位音频来源和后续替换规则；替换为下载素材时必须记录 source URL、作者、license 和置信度。

### HStory Dialogue Authoring 插件 V1（2026-05-07）
- 新增 `tools/hstory/` TypeScript 工具链：同一套 AST 支持 parser、static checker、compiler、CLI、LSP helper 和 VSCode extension 入口。CLI 支持 `hstory compile <file>`、`hstory compile --workspace <project>`、`hstory check <file>`。
- `.hstory` 源位于 `story_src/`；编译后 `.dialogue` 进入 `addons/dialogue_manager/dialogue_file/generated/`，CSV 翻译表和 manifest 进入 `assets/i18n/`。CSV 列固定为 `key,zh_CN,en_US,_speaker,_title,_notes,_source`，旧 `en_US` / `_notes` 会在重新编译时保留。
- HStory 仍以 Dialogue Manager 3 为运行时后端：`toast` / `hint` 编译为原生非阻塞 mutation `do! HStoryRuntime...`，`popup confirm/timed/confirm_or_timed` 编译为阻塞 `do HStoryRuntime...`。
- 新增 `addons/hstory_runtime/`：`HStoryRuntime` autoload 提供 toast、hint、popup 方法；overlay、hint label、popup panel、breadcrumb item、response button 都是固定 `.tscn` 模板，脚本只取节点和改状态。需要重复项时只实例化对应模板，禁止手搓 UI 节点。
- GDScript / C# 两个 HStory 气球统一实例化 `addons/hstory_runtime/balloons/hstory_balloon_frame.tscn`，视觉结构和 `DialogueLabel` rich text 支持保持一致；C# lane 的 demo 先设置导出的 `DialogueResource` / `StartFromTitle`，再调用 `start_demo()` 这个无参包装，避免 GDScript 直接调用 C# async 入口。
- `toast` / `hint` / `popup` 默认显示在当前气球所在的 `Window` canvas 空间；布局语法支持 `center`、`top_right`、`center+0,-80`、`center@520x180`、`center+0,-80@520x180`。
- `scenes/Dev/hstory_demo.tscn` 是独立 demo，不迁移、不覆盖 Stage1-5 主线剧情对白。Demo 运行在子窗口内，带 GDScript / C# lane 切换、语言切换和 replay 按钮，后续两个项目都能按需要选运行时表面。
- 主线教程提示层已接入 HStory：`KeyPromptHud` 仍作为 Stage1/Stage2 旧触发点的稳定入口，但会优先调用 `HStoryRuntime.toast/hint` 并用 `set_dialogue_host(this)` 把 overlay 绑定到当前 Window canvas。当前覆盖 Stage1 开局基础操作提示、Q 暂停相机提示、Stage2 激光解锁提示；剧情对白仍留在手写 `.dialogue`。

### Normal-version playability polish（2026-05-07）
- 走查记录和 8 条 ranked pain list 存在 `docs/playability-polish-plan-2026-05-07.md`；后续继续做“好玩”问题时先改这份 pain list，不要直接凭直觉移动 authored 场景。
- 方向修正：不要把“可读性”偷换成工具提示。机制教学应优先通过 authored demo、场景演出、机关反应和澄息对白表达；HUD 只做短键位提醒，不能替代演出。
- Stage2：`KeyPromptHud.show_laser_hint_for_seconds()` 只保留“发射观测光线”的短键位提醒，`LaserUnlockHintSeconds` 调回 3.0 秒；禁止在 HUD 中解释“眼睛平台顺序传送 / 晶体反应”。Phase3 chase loop 播放 `EyePlatformTeleport`，Boss 败后 return portal 打开播放 `Checkpoint`，只加反馈，不改 `stage2_end -> stage3_enter` 路由。
- Stage3：撤回 `SetMechanicPrompt` / `HideMechanicPrompts` 和所有“压缩进行中 / 组合不稳定”等显性状态文案；最终压缩、计算器继续依靠窗口变化、音效、vignette、机关显隐和对白。若实机仍不清楚，下一轮改演出或对白 hook，不加说明牌。
- Stage4 / FinalBoss：撤回 `Phase3ChaseHintText` / `VictoryExitHintText` 和动态改 label 的出口说明；保留 authored 的短 `Phase3HintLabel` 初始文案和 FinalBoss Still 一次性 `WindowAlignSuccess` cue。F-window 行为仍只在 `PlayerComponent` / `WindowBoundsManager`，Stage4 只负责相机/window ownership。
- Stage5：仍是最轻结局房间；`ShowEndingCanvas()` 只加一次 `WindowAlignSuccess` 和轻 `PulseWindowVignette`，不新增结局流程、不新增死亡/复活/鼓励 title。
- 手动试玩剩余风险：Stage2 Phase3 loop 音效是否过频、Stage2 激光 demo 是否足够说明平台/晶体、Stage3 是否需要更自然的澄息/机关演出、Stage4 Phase3 是否仅靠 Boss 行为和短提示就能被理解、Stage5 reveal feedback 是否过于“成功音”而削弱安静情绪，都需要一次完整实机路线判断。

### Observation Anchor / Stage3 桥段废弃状态（2026-05-11）
- 设计记录：`docs/observation-anchor-plan-2026-05-07.md` 现在保留 Stage2 authored anchor 的当前依据，并把 Stage3 `ProjectedObservationBridge` / `BridgeBlindZone` 小段标为历史废弃方案；不要据此恢复 Stage3 bridge。
- `ObservationAnchor.cs` / `observation_anchor.tscn`：固定 Area2D 锚点，只接受 `LaserBeam2D.PLAYER_TEAM`，短充能后激活固定子节点 `ProjectedObservationField`；Boss 激光不会充能。
- `ProjectedObservationField.cs` / `projected_observation_field.tscn`：固定半径和固定时长，只给重叠的 `EyeObservedState` 增加 projected observation source；不调用 `receive_hit`、不造成伤害、不直接打开 Boss 输出窗口。退出树或超时会清理 source。
- `ObservationBlindZone.cs` / `observation_blind_zone.tscn`：环境盲区只对重叠 receiver 加 blind source；玩家没有任何 free-place input/action。`EyeObservedState` 的有效观测优先级为 projected source > viewport observed 且不在 blind source 内。
- Stage2 落点：`Mechanism/ObservationAnchorDemo` at `Vector2(1120, 360)`，`field_radius = 160`。量测依据：`LaserUnlockPickup` at `(942,480)`、`EyePlatformTunnel01` at `(1227,369)`、眼睛平台 footprint `88x24` 半对角线约 `45.6px`；锚点到平台中心约 `107.4px`，半径覆盖 `107.4 + 45.6`。对白只加一句“……刚才那块黑掉的地方，亮了一瞬。”，不解释规则。
- Stage3 当前状态：不再放置 `ProjectedObservationBridge`、`BridgeBlindZone`、`BlindObservationArea` 或 `observation_anchor.tscn`；第三关流程保持窗口对齐 -> 窗口计算器 -> 最终压缩 -> 激光顺序平台 -> 解除机关 -> Stage4Door。
- 维护规则：后续若要继续扩展观测机制，优先在 Stage2 或新 authored 小段里验证 anchor/盲区组合和演出反馈；不要先加自由放置 UI、资源槽、存档或 Boss anchor。若场景不清楚，改动画、光效、机关反应或短对白，不加长 HUD 说明牌。

### 8. Stage2 质感雏形（2026-05-04）
- `scenes/Game/Stage/stage2.tscn` 已扩为固定节点关卡：入口平台、眼睛平台+危险点、激光解锁、浮空隧道、晶体谜题、Boss 入口、Boss 房间、Phase3 上方追逐回路和常规 Stage3 出口。
- 底部新增可见 `LaserDeathZone`，用发光线和火花表达“跳空隙失败即死”，不再靠隐形坑。
- 新增 `LaserUnlockPickup`：收集后调用 `PlayerComponent.unlock_laser()`，写入 `PlayerModule.custom["laser_unlocked"]`，播放 `laser_unlock` 音效，并通过 `dialogue_title = "stage2_t02_laser_memory"` 请求 Stage2 激光记忆对白；`Stage2.cs` 不再重复请求同一段对白。
- `PlayerComponent` 新增 `can_laser` 门槛；未解锁时右键不会出光束。
- 新增 `PolygonCrystal`：挂 `MainViewportVisibility2D`，只有 `PARTIAL` 时接受伤害；近战立即破坏，玩家激光持续照射 1.5 秒破坏，`FULL/NONE` 只给无效反馈。
- Stage2 普通谜题眼睛平台继续使用 `EyeTeleportPoint`；Boss Phase3 专用 `BossChaseEyePlatform` 不依赖点位，由 `Phase3ChasePlatformSpawner` 在 Boss 房间 x 范围内回收生成。
- `Stage2BossArena` 负责三阶段场地扩展、横向追逐平台启动、三阶段临时复活点、Boss 原地爆炸和击败后的 `Phase3ReturnPortal`；传送门把玩家送回 Stage2 Boss 房间的 authored `ReturnPoint`，再由常规 `stage2_end` 门进入 Stage3。Boss 脚本只发信号，不直接操作场地。
- `stage3.tscn` / `Stage3.cs` 已回收到 Stage3 压缩收尾短关卡：Stage2 出口可加载，Stage3 入口门可返回 `stage2_end`，流程为窗口对齐、窗口计算器、`FinalCompression` 最终压缩综合段、压缩中激光顺序传送平台、解除机关和 Stage4Door。场景结构按 Stage1 风格整理为根 `TileLayer` + `Mechanism`：`TileLayer/TileMapLayer` 承载碰撞地形，`TileLayer/BgLayer` 和 `BgLayer2` 只做非碰撞背景；门、检查点、对白触发器、Puzzle3、Puzzle4 和 FinalCompression 都在 `Mechanism`。Stage3 不包含 `AbilityUnlockZone`，不调用 `unlock_window_expand()`，不写 `window_expand_unlocked`，不再保留 `KeyPrompts`、投射观测桥或 Stage3 场景内 `StaticBody2D` 机关；窗口对齐 / 计算器门使用 reusable `stage3_mechanism_gate.tscn`。最终压缩只用 `begin_temporary_edges/end_temporary_edges` 临时边界，并在解除机关、玩家死亡或 stage exit 时恢复，同时停止 keyed loop。窗口对齐、计算器和压缩反馈保留短音效 / vignette，计算器临时边界仍不污染永久 LevelModule 状态。

---

## 能力系统（已确定）

| 能力 | 键位 | 说明 | 解锁时机 |
|------|------|------|----------|
| 移动/跳跃 | WASD + Space | 基础平台跳跃 | 初始 |
| 冲刺 | 鼠标左键 | 多方向冲刺 | 初始 |
| 暂停相机 | Q | 锁死/恢复相机；有冷却 | 初始 |
| 近战攻击 | 自动 | 碰到受击框触发；伤害由 Hitbox 决定 | 初始 |
| 观测光线 | 鼠标右键 | 消耗观测值；刷新眼睛平台；远程攻击；可点亮 authored ObservationAnchor 生成短时固定观测区 | 第二关解锁 |
| 扩展窗口 | F | 窗口扩展至 150%，消耗观测值；Stage4 Phase2 可用作压力反制 | 第四关开场 `BossStartTrigger` 解锁 |

实现备注：观测光线默认锁定，Stage2 的 `LaserUnlockPickup` 写入 `PlayerModule.custom["laser_unlocked"]` 后由 `PlayerComponent.can_laser` 放行。ObservationAnchor 是 authored 场景机关，不是玩家自由放置能力；`PlayerComponent` 不持有投射观测场或环境盲区逻辑。窗口扩展默认锁定，Stage4 的 `BossStartTrigger` 调用 `PlayerComponent.unlock_window_expand()`，复用 `PlayerModule.custom["window_expand_unlocked"]` 持久化；Stage3 不再承担 F 能力教学或持久化。按住 F 时通过 `WindowBoundsManager.begin_temporary_edges(...)` 扩展窗口，松开 / 观测值不足 / 死亡 / 对话锁输入时 `end_temporary_edges(...)` 还原，临时窗口尺寸不持久化。

---

## 需要继续完成

1. **Stage2 实机调参**：走完整段，重点看浮空平台间距、底部激光危险层可读性、激光解锁提示是否读得完、晶体 PARTIAL 输出窗口、Boss Phase3 loop cue 是否过频、Q 暂停卡 Boss / 冲击波封印循环是否可读，以及原地爆炸后的上方 return portal 是否自然。
2. **Stage1 情感曲线串联**：继续把“成长→恐惧→勇气→信任”的弧线和正式谜题/对话摆放完整。
3. **窗口状态保存**：继续完善 `LevelModule` 对子窗口位置/尺寸的永久记忆。
4. **FinalBoss 实机调参**：检查 Stage4 开场 F 解锁是否自然引爆 Boss，Phase1 四角点位和受伤瞬移是否可读，Phase2 缩窗/引力/F 键反制是否压迫但不乱，Phase3 窗口拖动追 Boss 是否能在观测值耗尽前形成清晰目标，Still cue 是否能被玩家理解成“现在可以输出”。
5. **Stage3 实机调参**：检查窗口对齐、窗口计算器、最终压缩负 delta、压缩中激光顺序传送冷却、解除机关恢复、prompt 可读性和各平台间距是否真的能形成“自信→遭遇未知→动摇→重新站稳”的短流程。
6. **Stage5 情绪校准**：只做人工判断，不扩展机制；如果 `WindowAlignSuccess` 太像谜题成功而破坏安静结尾，优先换成已有更柔的 cue 或降低 vignette，而不是写新结局段落。

---

## 重要设计决定

- **C# 第一优先级**：核心系统和跨窗口逻辑优先使用 C#。
- **UID 引用**：脚本/场景加载必须使用 `uid://`。
- **窗口变化**：所有系统级 `Window` 变换必须走 Tween。

---

## 验证记录

2026-05-12 Stage3 关卡与视觉二次修正：
- Stage3：`TileLayer/BgLayer` 亮色短横灯 atlas `(4,15)` 已清零，合同改为 `bright_count == 0`；墙面只保留暗色实验室 panel / 少量功能性 accent，避免后续 AI 为过测试继续铺白色短横灯。
- WindowCalculator：错误组合会应用当前累计 `button_edge_deltas` 作为 failed temporary preview，不显示 alignment zone、不打开 calculator gate、不 commit；失败 preview 保留到下一次按钮输入，下一次输入会先恢复旧 preview、清 latch / error，再把当前按钮作为新计算第一步。Stage3 按钮触发顺序同步改为先调用 calculator，再按返回值 latch 当前按钮。
- Gate / 按钮 / 路线：`stage3_mechanism_gate.tscn` 改为 Stage3 专用高闸门，碰撞 `150x320`、`open_offset = (0,-304)`；AlignmentGate / CalculatorGate 现在位于 `y=491`，闭合时覆盖跳跃上沿，打开后禁用碰撞。计算器按钮不再埋地：A/B/C 全局 y 约 `504`，D/E 全局 y 约 `584`。`CompressionStartTrigger` 在 `(3520,584)`，`CompressionReleaseSwitch` 在 `(4120,408)`。
- FinalCompression：连续平地被打断，激光顺序平台点位形成左下到右上的实际路线：PointA `(3460,624)`、PointB `(3780,500)`、PointC `(4100,376)`；Stage4Door 调到 `(4240,440)`，release 位于右上落点附近。压缩区导视 rail / 支撑视觉跟随上升路线，不再是一条平地上的机制。
- 视觉合同：`test_visual_polish_contract.gd` 增加 Stage3 防回退，禁止大面积高 alpha 近纯黑块，限制巨大透明框和假装饰密度；Stage3 大块机制面板、闸门、压缩墙、前景 rail 改成深蓝灰材质色，cyan/gold/red 只承担功能状态。
- `dotnet build Human.csproj --nologo`：通过，0 warning，0 error。
- Godot headless OK marker：`STAGE3_TILEMAP_VISUAL_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`VISUAL_POLISH_CONTRACT_OK`、`WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`。
- 退出码备注：`test_stage3_tilemap_visual_contract.gd` 和 `test_visual_polish_contract.gd` 在 OK marker 后仍有既有 ObjectDB/resource cleanup 噪声并返回 `-1073741819`；本轮无 assertion failure。`test_stage3_window_expand_contract.gd`、`test_window_puzzle_components_runtime.gd`、`test_stage4_final_boss_contract.gd`、`test_full_story_route_contract.gd` 本轮 exit code 为 0。
- 剩余风险：本轮仍没有替代编辑器隐藏 gizmo 后的人工视觉验收；需要实机看 calculator / final compression / exit 三段的跳跃手感、按钮显眼度和色阶是否符合作者审美。

2026-05-11 Stage3 保守降噪与关卡合同修正：
- Stage3：保留机制坐标和碰撞根，降低 `TileLayer/BgLayer` 亮色短横灯密度，`BgLayer` 当前为 2348 cells、覆盖约 `4544x544px`、亮色短横灯 atlas `(4,15)` 为 12 cells、9 种 atlas、最大单一 atlas 占比约 0.382。`Stage3LabDecor` 保留 3 条导视线和 3 个宽面板，`Stage3LightLayer` 降到 gameplay 后方，前景遮挡层降权。
- 合同：`test_stage3_tilemap_visual_contract.gd` 改为覆盖范围 + 密度上限 + atlas 多样性；`test_stage3_window_expand_contract.gd` / `test_visual_polish_contract.gd` 改为验证低密度层级、机制容器、无显性提示、无灰盒机制，不再要求具体假装饰节点；`test_observation_anchor_runtime.gd` 同步 Stage3 bridge removed 合同，Stage2 authored anchor 仍保留。
- 文档：`docs/observation-anchor-plan-2026-05-07.md` 标注 Stage3 `ProjectedObservationBridge` / `BridgeBlindZone` 为历史废弃方案；Stage2 `ObservationAnchorDemo` 仍是当前保留的 authored anchor demo。
- `dotnet build Human.csproj --nologo`：通过，0 warning，0 error。
- Godot headless OK marker：`STAGE3_TILEMAP_VISUAL_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`VISUAL_POLISH_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`、`OBSERVATION_ANCHOR_RUNTIME_OK`。
- 退出码备注：`test_stage3_tilemap_visual_contract.gd`、`test_visual_polish_contract.gd`、`test_observation_anchor_runtime.gd` 在 OK marker 后仍有既有 ObjectDB/resource cleanup 噪声并返回 `-1073741819`；本轮未出现 assertion failure。Stage3 window expand、Stage4 final boss、full story route 的本轮记录 exit code 为 0。
- 视觉验收备注：headless root/SubViewport 截图脚本在本机 Godot/Mono 进程内超时，未产出可靠 PNG；本轮用静态量测确认白色短横灯不再铺满、装饰节点密度受限、关键机关 position/scale/z_index/collision 未被移动。仍建议后续在编辑器隐藏 gizmo 后做一次完整路线截图/手测。

2026-05-08 Stage2 Boss / Stage3 机关重排修复：
- Stage2：Boss Phase3 现在会在 Q 暂停卡住时发出 stuck 信号，超时后冲击波恢复相机并封印暂停；Phase3 开墙包含 Ceiling / LeftWall / RightWall。Boss 击败后不再执行坠落滑道，改为原地爆炸、清理小兵、在爆炸点上方生成 `Phase3ReturnPortal`，传送回 Stage2 Boss 房间 `ReturnPoint` 后再开放常规 Stage3 出口。
- Stage3：删除 `KeyPrompts` 和场景内所有 `StaticBody2D` 机关；窗口对齐门 / 计算器门改为 reusable `stage3_mechanism_gate.tscn`，遮挡块改为 `AnimatableBody2D` 碰撞根。当前机关节奏为 AlignmentGate 约 `x=1820`、计算器目标/门约 `x=2520/2760`、最终压缩约 `x=3520..4120`、Stage4Door `x=4240`。
- `dotnet build Human.csproj`：通过，31 个既有 addons nullable / unused warning，0 error。
- Godot headless OK marker：`STAGE2_BOSS_ARENA_CONTRACT_OK`、`STAGE2_FLOW_CONTRACT_OK`、`STAGE2_DIALOGUE_TRIGGERS_CONTRACT_OK`、`PHASE3_CHASE_LOOP_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`、`STAGE3_TILEMAP_VISUAL_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`。
- 退出码备注：`test_stage2_flow_contract.gd`、`test_stage2_dialogue_triggers_contract.gd`、`test_phase3_chase_loop_contract.gd`、`test_stage3_tilemap_visual_contract.gd` 仍在 OK marker 后出现既有 C# dispose / ObjectDB/resource cleanup 噪声导致非零退出；本轮无 assertion failure。
- 剩余风险：尚未替代完整人工实机试玩；Stage2 冲击波封印节奏、Boss 爆炸后传送门是否足够显眼、Stage3 新间距和门视觉是否自然，需要路线手测调参。

2026-05-08 Observation Anchor / 投射观测桥段（2026-05-11 更新 Stage3 状态）：
- 计划/交接：新增 `docs/observation-anchor-plan-2026-05-07.md`，记录固定 authored anchor、环境盲区、拒绝自由放置/玩家造盲区/Boss anchor/长工具提示的原因，以及 Stage2 placement 与已废弃 Stage3 placement 的尺寸计算。
- 玩家侧改动：Stage2 `ObservationAnchorDemo` 在激光解锁后提供一次局部观测亮起；Stage3 `ProjectedObservationBridge` / `BridgeBlindZone` 后续已按当前第三关合同废弃，不再作为可玩场景内容。Stage4/Stage5 未扩写，Boss 不作为 anchor。
- `dotnet build Human.csproj`：通过，31 个既有 addons nullable / unused warning，0 error。
- Godot headless OK marker：`OBSERVATION_ANCHOR_RUNTIME_OK`、`STAGE2_FLOW_CONTRACT_OK`、`STAGE2_BOSS_ARENA_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`。
- 退出码备注：`test_observation_anchor_runtime.gd` 和 `test_stage2_flow_contract.gd` 在 OK marker 后仍有既有 ObjectDB/resource cleanup 或 C# dispose / shutdown 噪声导致非零退出；本轮无 assertion failure。Stage2 boss arena、Stage3、Stage4、full story route 本轮记录的 per-test exit code 为 0。
- 剩余风险：没有替代人工实机试玩；Stage2 锚点是否能在激光演出中自然被注意到仍需路线手测。Stage3 bridge / blind zone 已废弃，后续风险转为第三关四个节奏点是否在无文字提示下仍能读清。

2026-05-07 Normal-version playability polish：
- 计划/走查：新增 `docs/playability-polish-plan-2026-05-07.md`，记录 stage1-5 场景、Stage1-5/FinalBoss 脚本、route tests 和 8 条 ranked playability pain list；本轮实现其中 6 组小改。
- 玩家侧改动：Stage2 Phase3 loop / post-boss portal 有现有音效反馈；FinalBoss Still 有一次性可输出 cue；Stage5 THE END reveal 有轻音效/vignette。随后撤回了 Stage2/Stage3/Stage4 中过于显性的工具提示文案，合同改为防止 HUD/Stage 脚本解释机制规则。
- `dotnet build Human.csproj`：通过，31 个既有 addons nullable / unused warning，0 error。
- Godot headless：`MENU_WARNING_AND_KEY_HINTS_CONTRACT_OK`、`STAGE2_FLOW_CONTRACT_OK`、`STAGE2_BOSS_ARENA_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`。
- 退出码备注：`test_stage2_flow_contract.gd` 在 `STAGE2_FLOW_CONTRACT_OK` 后返回 `-1073741819`，输出为既有 C# dispose / ObjectDB/resource cleanup 噪声；本轮无 assertion failure。其他本轮记录的 Godot 检查 exit code 为 0。
- 剩余风险：没有替代人工实机试玩；目前只证明主线合同、门路由、脚本反馈点和场景可加载没有破坏。

2026-05-07 Stage4 胜利出口 / Stage5 authored 结局房间：
- Stage4 `FinalBoss` 击败后会启用隐藏的 `Mechanism/FinalBossArena/VictoryDoor`，目标为 `stage5.tscn` 的 `stage5_enter`；Stage5 已改成标准 `TileLayer/TileMapLayer` + `BgLayer` authored 终点房间，玩家从左侧入口走到右侧 `ChengxiRestPoint` 触发结局对白、THE END 和返回主菜单。
- 对话约束复核：本轮只新增 `stage5_t01_ending`，未新增死亡鼓励标题；`global.dialogue` 的 `revive` 第一次死亡特殊对白仍由 `Game._on_player_died()` 的 `deathCount == 1` 路径触发。
- 验证：`dotnet build Human.csproj` 通过（31 个既有 addon warning，0 error），`git diff --check` 通过；OK marker 包括 `STAGE4_FINAL_BOSS_CONTRACT_OK`、`FULL_STORY_ROUTE_CONTRACT_OK`、`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`STAGE3_TILEMAP_VISUAL_CONTRACT_OK`、`PLAYER_COMBAT_ANIMATION_CONTRACT_OK`。`STAGE3_TILEMAP_VISUAL` / `PLAYER_COMBAT_ANIMATION` 仍会在 OK 后出现既有 C# dispose / ObjectDB cleanup 噪声导致非零退出，无 assertion failure。

2026-05-06 Stage3/Stage4 TileMap 外壳回修：
- 复查 `main` 合并范围：`codex/stage3-stage4-flow-fix` 是 fast-forward 合入，没有冲突选边；`6306f5c..f7030ac` 只动 Stage3/Stage4 相关脚本、场景、对话、测试和文档，未发现 Stage1/Stage2 场景进度被合并覆盖。
- Root cause：上一次合同只检查“有 TileMap”和很低的格子数量阈值，Stage3 后半段机制节点越过 TileMap 外壳，Stage4 只有零散平台仍能通过测试。
- 本轮修复后量测：Stage3 `TileLayer/TileMapLayer` 覆盖到约 `x=4560`，背景覆盖到约 `x=4496`，包住 `Stage4Door x=4240`；Stage4 terrain 为 330 个碰撞 TileMap cell，background 为 666 个非碰撞 cell，房间 bounds 覆盖约 `x=16..1296 / y=16..720`。
- 合同加严：`test_stage3_window_expand_contract.gd` 断言 Stage3 shell 必须延伸到 Stage4Door 后方并打开旧右墙；`test_stage4_final_boss_contract.gd` 断言 Stage4 必须是完整 Boss 房间外壳，不再允许 80 格平台式回退。
- 验证：`dotnet build Human.csproj` 通过，最后一次全量输出 31 个既有 addons warning、0 error；`git diff --check` 通过；OK marker 包括 `STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`、`WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`、`STAGE2_FLOW_CONTRACT_OK`、`CSHARP_TYPE_BOUNDARIES_CONTRACT_OK`。Stage4/Stage2/C# 边界测试仍有既有 C# dispose / ObjectDB cleanup 噪声导致非零退出，无 assertion failure。

2026-05-06 Stage3/Stage4 TileMap 化与结构修复：
- `dotnet build Human.csproj`：通过，31 个既有 addons nullable / unused warning，0 error。
- `git diff --check`：通过，无 whitespace error。
- Godot MCP `list_tilemap_layers`：确认 Stage3 的 `root/TileLayer/BgLayer2` / `TileMapLayer` / `BgLayer` 均在根 `TileLayer`，其中 terrain collision enabled、背景 non-collision；Stage4 的 `root/TileLayer/TileMapLayer` / `BgLayer` 同步成立。
- Stage3 / Stage4 composition OK marker：`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`STAGE4_FINAL_BOSS_CONTRACT_OK`；覆盖 Stage3 `TileLayer` + `Mechanism`、FinalCompression 顺序、无 F 解锁、无可见调试提示，以及 Stage4 root TileMap + mechanism-only `FinalBossArena`。
- 回归 OK marker：`WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`、`STAGE2_FLOW_CONTRACT_OK`、`EYE_LASER_TELEPORT_RUNTIME_OK`、`CSHARP_TYPE_BOUNDARIES_CONTRACT_OK`。
- Stage4 / Stage2 / eye / C# 边界测试仍会在 OK 后因 C# dispose / ObjectDB/resource cleanup 噪声返回非零；本轮无 assertion failure。

2026-05-06 Stage3 压缩收尾 / Stage4 F 解锁修正：
- `dotnet build Human.csproj`：通过，31 个既有 addons nullable / unused warning，0 error（未改 addons）。
- `git diff --check`：通过，无 whitespace error；Git 提示 `docs/current-state.md` 下次 touch 时会按仓库换行规则归一化。
- Stage3 / window puzzle OK marker：`STAGE3_FINAL_COMPRESSION_CONTRACT_OK`、`WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`。
- Stage4 / FinalBoss OK marker：`STAGE4_FINAL_BOSS_CONTRACT_OK`。
- 回归 OK marker：`STAGE2_FLOW_CONTRACT_OK`、`EYE_LASER_TELEPORT_RUNTIME_OK`、`CSHARP_TYPE_BOUNDARIES_CONTRACT_OK`。
- 合同/断言错误计数为 0；部分 Godot headless 测试仍在 OK 后因 C# dispose / ObjectDB/resource cleanup 噪声返回非零。

2026-05-06 玩家生命统一为观测值：
- `dotnet build Human.csproj`：通过，0 error；完整重编译仍有 31 个既有 addons nullable / unused warning。
- `git diff --check`：通过。
- `test_player_combat_animation_contract.gd`：输出 `PLAYER_COMBAT_ANIMATION_CONTRACT_OK`；覆盖玩家场景不再挂 HP / 摔落伤害组件、旧 HealthComponent / FallDamageComponent 文件删除、PlayerModule 不再持久化 `hp/max_hp`。
- `test_player_combat_animation_runtime.gd`：输出 `PLAYER_COMBAT_ANIMATION_RUNTIME_OK`；覆盖普通受击扣观测值、秒杀清空观测值、复活恢复观测值。
- 回归补测：`test_stage3_window_expand_contract.gd` 输出 `STAGE3_WINDOW_EXPAND_CONTRACT_OK`；`test_stage4_final_boss_contract.gd` 输出 `STAGE4_FINAL_BOSS_CONTRACT_OK`，OK 后仍有 C# dispose / ObjectDB cleanup 噪声导致非零退出。

2026-05-06 FinalBoss 三阶段更新：
- `dotnet build Human.csproj`：通过，0 error；完整重编译仍有 31 个既有 addons nullable / unused warning。
- `git diff --check`：通过。
- `test_stage4_final_boss_contract.gd`：输出 `STAGE4_FINAL_BOSS_CONTRACT_OK`；覆盖 C# 权威实现、旧 GDScript Phase 占位删除、Stage4 authored SpawnPoints、投射物/激光资源、70%/35% 阈值、Phase1 0.5 秒受观测瞬移、Phase3 回血封顶、defeated 信号，以及 Phase3 不禁用/改写 F 键窗口扩展能力。
- `test_stage3_window_expand_contract.gd`：输出 `STAGE3_WINDOW_EXPAND_CONTRACT_OK`。
- `test_audio_cues_contract.gd`：输出 `AUDIO_CUES_CONTRACT_OK`；OK 后仍有 ObjectDB/resource cleanup 噪声导致非零退出。
- `test_player_combat_animation_runtime.gd`：输出 `PLAYER_COMBAT_ANIMATION_RUNTIME_OK`。
- `test_window_manager_subwindow_contract.gd`：输出 `WINDOW_MANAGER_SUBWINDOW_CONTRACT_OK`；同步了 FinalBoss 窗口合同到 `apply_timed_edges()` 和 C# 三阶段设计，OK 后仍有 ObjectDB/resource cleanup 噪声导致非零退出。

2026-05-06 音频 / 视觉 / FinalBoss 初版：
- `dotnet build Human.csproj`：通过，0 error；仍有 31 个既有 addons nullable / unused warning。
- `git diff --check`：通过。
- Godot headless import：新增 dialogue、shader、音频资源可导入；退出时仍被 `addons/richtext2/plugin.gd` 的 ProjectSettings 清理噪声和 ObjectDB/resource cleanup 警告打成非零。
- `test_audio_cues_contract.gd`：输出 `AUDIO_CUES_CONTRACT_OK`；覆盖代码层 keyed loop、重复启动不叠加、停止后不复活、脚步变体、BGM crossfade API，以及“不要求/不修改 import loop flag”。
- `test_visual_polish_contract.gd`：输出 `VISUAL_POLISH_CONTRACT_OK`；覆盖观测球低值变色、玩家 dissolve、vignette、眼睛平台光源、离屏投影边框和 tracking 标签。
- `test_stage4_final_boss_contract.gd`：输出 `STAGE4_FINAL_BOSS_CONTRACT_OK`；覆盖 Stage4 scene/dialogue、Stage3Door 连接、FinalBoss 三阶段阈值、Phase3 相机解绑入口和 defeat 信号。
- 回归补测：`test_player_combat_animation_runtime.gd` 输出 `PLAYER_COMBAT_ANIMATION_RUNTIME_OK`；`test_eye_laser_teleport_runtime.gd` 输出 `EYE_LASER_TELEPORT_RUNTIME_OK`；`test_stage3_window_expand_contract.gd` 输出 `STAGE3_WINDOW_EXPAND_CONTRACT_OK`。
- 部分 Godot 测试在 OK 标记后因已知 ObjectDB/resource cleanup 噪声返回非零，需要继续按 OK marker + 断言输出判断。

2026-05-05 复查：
- `dotnet build Human.csproj`：通过；最近一次增量输出 0 warning / 0 error。完整重编译时可能仍打印现有 addons nullable/unused 字段 warning。
- `git diff --check`：通过。
- `test_eye_laser_teleport_runtime.gd`：输出 `EYE_LASER_TELEPORT_RUNTIME_OK`；OK 后仍有 ObjectDB / resource cleanup 噪声并返回非零。
- `test_window_puzzle_components_runtime.gd`：输出 `WINDOW_PUZZLE_COMPONENTS_RUNTIME_OK`；OK 后仍有 ObjectDB / resource cleanup 噪声并返回非零。
- `test_phase3_chase_platform_runtime.gd`：输出 `PHASE3_CHASE_PLATFORM_RUNTIME_OK`，覆盖横向回收；OK 后仍有 ObjectDB / resource cleanup 噪声并返回非零。
- `test_stage2_dialogue_triggers_contract.gd`：输出 `STAGE2_DIALOGUE_TRIGGERS_CONTRACT_OK`；OK 后仍有 C# ObjectDB / resource cleanup 噪声并返回非零。
- `test_laser_unlock_pickup_runtime.gd`：输出 `LASER_UNLOCK_PICKUP_RUNTIME_OK`。
- `test_stage2_flow_contract.gd`：输出 `STAGE2_FLOW_CONTRACT_OK`；OK 后仍有 C# ObjectDB / resource cleanup 噪声并返回非零。
- `test_stage3_window_expand_contract.gd`：输出 `STAGE3_WINDOW_EXPAND_CONTRACT_OK`。

2026-05-04：
- `dotnet build Human.csproj`：通过，仍有项目既有 nullable warning。
- `test_laser_unlock_pickup_runtime.gd`：输出 `LASER_UNLOCK_PICKUP_RUNTIME_OK`。
- `test_stage2_flow_contract.gd`：输出 `STAGE2_FLOW_CONTRACT_OK`；单独实例化 Stage2 时会打印 PhantomCameraManager 单例缺失，这是脱离完整 Game 启动路径的测试噪声。
- `test_stage2_boss_arena_contract.gd`：输出 `STAGE2_BOSS_ARENA_CONTRACT_OK`。
- `test_polygon_crystal_runtime.gd`：输出 `POLYGON_CRYSTAL_RUNTIME_OK`。
- `test_phase3_chase_platform_runtime.gd`：输出 `PHASE3_CHASE_PLATFORM_RUNTIME_OK`。
- 回归验证：`test_player_combat_animation_runtime.gd` 输出 `PLAYER_COMBAT_ANIMATION_RUNTIME_OK`；`test_visibility_tool_and_checkpoint.gd` 输出 `VISIBILITY_TOOL_AND_CHECKPOINT_OK`；`test_audio_cues_contract.gd` 输出 `AUDIO_CUES_CONTRACT_OK`。
- Stage2 对话合同修正后，`test_stage2_dialogue_triggers_contract.gd` 输出 `STAGE2_DIALOGUE_TRIGGERS_CONTRACT_OK`；仍会在 OK 后打印 C# ObjectDB 清理噪声并返回非零。
- Stage3 窗口扩展灰盒新增后，`dotnet build Human.csproj` 通过且 0 error；`git diff --check` 通过；`test_stage3_window_expand_contract.gd` 输出 `STAGE3_WINDOW_EXPAND_CONTRACT_OK`；`test_laser_unlock_pickup_runtime.gd` 输出 `LASER_UNLOCK_PICKUP_RUNTIME_OK`。
- Godot 测试仍会输出 SoundManager bus warning / ObjectDB leak warning；部分测试会在 OK 标记后因清理警告返回非零，需要同时看 OK 标记和具体断言错误。
