# Boundary Window 当前交接状态

最后更新：2026-05-07

## 当前目标

Stage2 已有一版“有质感的灰盒雏形”：浮空平台流程、激光解锁、晶体谜题、Boss 三阶段横向追逐、Boss 坠落演出、击败后返回 `stage2_end` 的传送门和 Stage3 出口已接入。Stage3 现在回收到 Stage1 式 TileMap 关卡外壳内的“正常推进后以时空压缩收尾”短关卡：窗口对齐、窗口计算器、最终压缩综合段、压缩中激光顺序传送平台、解除机关和 Stage4Door；Stage3 不再解锁 F，也不再写 `window_expand_unlocked`。Stage4 / FinalBoss 现在也使用根 `TileLayer` 承载 Boss 房间地形和背景，开场触发器解锁 F，播放一次 `stage4_t02_window_expand_unlock` 后进入 C# 三阶段机制 Boss：Phase1 四角点位弹幕/激光/受伤瞬移，Phase2 串行缩窗/引力节奏 + F 键反制清压，Phase3 相机解绑后拖窗口追 Boss；击败后显示胜利信标和 `VictoryDoor`，通往只含结局触发、THE END、返回主菜单的最简 Stage5 房间。下一步优先做 Stage2/Stage3/Stage4/Stage5 实机走查、手感调参和演出打磨。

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
	- **死亡演出**：Boss 先塌缩，再由 BossArena 接管实体下坠，留下彩色 `BossFallTrail`，出口门随后开启。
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

### 8. Stage2 质感雏形（2026-05-04）
- `scenes/Game/Stage/stage2.tscn` 已扩为固定节点关卡：入口平台、眼睛平台+危险点、激光解锁、浮空隧道、晶体谜题、Boss 入口、Boss 房间、坠落滑道出口。
- 底部新增可见 `LaserDeathZone`，用发光线和火花表达“跳空隙失败即死”，不再靠隐形坑。
- 新增 `LaserUnlockPickup`：收集后调用 `PlayerComponent.unlock_laser()`，写入 `PlayerModule.custom["laser_unlocked"]`，播放 `laser_unlock` 音效，并通过 `dialogue_title = "stage2_t02_laser_memory"` 请求 Stage2 激光记忆对白；`Stage2.cs` 不再重复请求同一段对白。
- `PlayerComponent` 新增 `can_laser` 门槛；未解锁时右键不会出光束。
- 新增 `PolygonCrystal`：挂 `MainViewportVisibility2D`，只有 `PARTIAL` 时接受伤害；近战立即破坏，玩家激光持续照射 1.5 秒破坏，`FULL/NONE` 只给无效反馈。
- Stage2 普通谜题眼睛平台继续使用 `EyeTeleportPoint`；Boss Phase3 专用 `BossChaseEyePlatform` 不依赖点位，由 `Phase3ChasePlatformSpawner` 在 Boss 房间 x 范围内回收生成。
- `Stage2BossArena` 负责三阶段场地扩展、横向追逐平台启动、三阶段临时复活点、Boss 坠落演出和击败后的 `Phase3ReturnPortal`；传送门把玩家送回 Stage2 的 `stage2_end`，再由常规门进入 Stage3。Boss 脚本只发信号，不直接操作场地。
- `stage3.tscn` / `Stage3.cs` 已回收到 Stage3 压缩收尾短关卡：Stage2 出口可加载，Stage3 入口门可返回 `stage2_end`，流程为窗口对齐、窗口计算器、`FinalCompression` 最终压缩综合段、压缩中激光顺序传送平台、解除机关和 Stage4Door。场景结构按 Stage1 风格整理为根 `TileLayer` + `Mechanism`：`TileLayer/TileMapLayer` 承载碰撞地形，`TileLayer/BgLayer` 和 `BgLayer2` 只做非碰撞背景；门、检查点、对白触发器、Puzzle3、Puzzle4、FinalCompression 和 KeyPrompts 都在 `Mechanism`。Stage3 不包含 `AbilityUnlockZone`，不调用 `unlock_window_expand()`，不写 `window_expand_unlocked`；最终压缩只用 `begin_temporary_edges/end_temporary_edges` 临时边界，并在解除机关、玩家死亡或 stage exit 时恢复，同时停止 keyed loop。窗口对齐、计算器和压缩反馈保留短音效 / vignette，计算器临时边界仍不污染永久 LevelModule 状态。

---

## 能力系统（已确定）

| 能力 | 键位 | 说明 | 解锁时机 |
|------|------|------|----------|
| 移动/跳跃 | WASD + Space | 基础平台跳跃 | 初始 |
| 冲刺 | 鼠标左键 | 多方向冲刺 | 初始 |
| 暂停相机 | Q | 锁死/恢复相机；有冷却 | 初始 |
| 近战攻击 | 自动 | 碰到受击框触发；伤害由 Hitbox 决定 | 初始 |
| 观测光线 | 鼠标右键 | 消耗观测值；刷新眼睛平台；远程攻击 | 第二关解锁 |
| 扩展窗口 | F | 窗口扩展至 150%，消耗观测值；Stage4 Phase2 可用作压力反制 | 第四关开场 `BossStartTrigger` 解锁 |

实现备注：观测光线默认锁定，Stage2 的 `LaserUnlockPickup` 写入 `PlayerModule.custom["laser_unlocked"]` 后由 `PlayerComponent.can_laser` 放行。窗口扩展默认锁定，Stage4 的 `BossStartTrigger` 调用 `PlayerComponent.unlock_window_expand()`，复用 `PlayerModule.custom["window_expand_unlocked"]` 持久化；Stage3 不再承担 F 能力教学或持久化。按住 F 时通过 `WindowBoundsManager.begin_temporary_edges(...)` 扩展窗口，松开 / 观测值不足 / 死亡 / 对话锁输入时 `end_temporary_edges(...)` 还原，临时窗口尺寸不持久化。

---

## 需要继续完成

1. **Stage2 实机调参**：走完整段，重点看浮空平台间距、底部激光危险层可读性、激光解锁提示、晶体 PARTIAL 输出窗口、Boss Phase3 平台密度和坠落滑道速度；本轮只做合同回归，没有大改 Stage2。
2. **Stage1 情感曲线串联**：继续把“成长→恐惧→勇气→信任”的弧线和正式谜题/对话摆放完整。
3. **窗口状态保存**：继续完善 `LevelModule` 对子窗口位置/尺寸的永久记忆。
4. **FinalBoss 实机调参**：检查 Stage4 开场 F 解锁是否自然引爆 Boss，Phase1 四角点位和受伤瞬移是否可读，Phase2 缩窗/引力/F 键反制是否压迫但不乱，Phase3 窗口拖动追 Boss 是否能在观测值耗尽前形成清晰目标。
5. **Stage3 实机调参**：检查窗口对齐、窗口计算器、最终压缩负 delta、压缩中激光顺序传送冷却、解除机关恢复和各平台间距是否真的能形成“自信→遭遇未知→动摇→重新站稳”的短流程。

---

## 重要设计决定

- **C# 第一优先级**：核心系统和跨窗口逻辑优先使用 C#。
- **UID 引用**：脚本/场景加载必须使用 `uid://`。
- **窗口变化**：所有系统级 `Window` 变换必须走 Tween。

---

## 验证记录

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
