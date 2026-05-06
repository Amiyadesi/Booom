# Boundary Window 当前交接状态

最后更新：2026-05-06

## 当前目标

Stage2 已有一版“有质感的灰盒雏形”：浮空平台流程、激光解锁、晶体谜题、Boss 三阶段横向追逐、Boss 坠落演出、击败后返回 `stage2_end` 的传送门和 Stage3 出口已接入。Stage3 已从单机关灰盒扩为四段 Puzzle 灰盒：窗口扩展、激光顺序传送眼睛平台、窗口对齐目标、窗口计算器，并接到 Stage4Door。Stage4 / FinalBoss 现在有 first playable 灰盒：FinalBoss 受主视口观测伤害、离屏回血，70% 进入窗口拉锯，35% 进入相机解绑。下一步优先做 Stage2/Stage3/Stage4 实机走查、调参和演出打磨。

---

## 已完成的主要系统

### 1. 核心架构：多窗口元叙事系统 (C# 驱动)
- **Overlay 架构**：主窗口（Root）现为透明、鼠标穿透的覆盖层（基于 `user32.dll`），作为所有子窗口的容器。
- **子窗口管理 (`WindowManager`)**：游戏主体运行在独立的 `game` 子窗口。支持动态创建“观测窗”，观测窗共享主窗口的 `World2D` 物理世界。
- **C# 核心迁移**：`Game`、`BaseStage`、`Stage1/2`、`Menu`、`BootStrap`、`WindowManager` 等核心逻辑已全部由 GDScript 迁移至 C#，提升了底层控制力。

### 2. 功能化 Organ 架构
- 目录结构已按职责完全重组：
	- `CoreOrgan`: 窗口/子窗口管理、视口观测基类、启用器。
	- `ComponentOrgan`: 移动、战斗（血量/Hitbox）、状态机基础。
	- `EntityOrgan`: 组装好的玩家 (`Player`)、Polygon Boss、Final Boss 骨架。
	- `StageOrgan`: 关卡环境物件（门、拾取物、检查点、易碎障碍、尖刺）。
	- `UiOrgan` & `VfxOrgan`: 界面缩放、视觉特效。

### 3. 视口可见性统一系统
- `MainViewportVisibilityBase2D`: 提取了所有观测逻辑的 C# 基类（对应 GDScript 逻辑），处理坐标变换与相交计算。
- 统一了形状观测、多边形观测与逻辑启用器。

### 4. 战斗与生命系统 (2.0)
- **观测值即生命值**：受击扣除观测值（0.0-1.0）而非即死。观测球 UI (Shader) 实时同步显示水位。
- **伤害分权**：受击损失由 `Hitbox2D.damage` 决定（1 点伤害 = 0.15 观测值）。
- **受击反馈**：带有无敌时间、闪烁效果和红闪反馈。
- **秒杀机制**：`Hitbox2D` 支持 `is_lethal` 属性。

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
	- **护卫保留**：三阶段继续召唤护卫，但 `BossMinion` 改为 Boss 下方横排/微弧布阵，不再挡在 Boss 与玩家中间。
	- **死亡演出**：Boss 先塌缩，再由 BossArena 接管实体下坠，留下彩色 `BossFallTrail`，出口门随后开启。
- **Final Boss**：已搭建 HSM 骨架，预留“UI 欺骗”与“窗口挤压”接口。
- **Final Boss 初版（2026-05-06）**：
	- `FinalBoss.cs` 改为三阶段 first playable：进入主视口 PARTIAL/FULL 时按秒受伤，完全离屏时回血；血量 70% 进入窗口拉锯，35% 进入相机解绑。
	- Phase2 复用 `WindowBoundsManager.begin_temporary_edges/end_temporary_edges` 做临时缩窗，不新建窗口系统。
	- Phase3 由 `Stage4.cs` 负责解绑相机跟随、解锁 OS Window 拖动、显示“拖动窗口追上它”提示、切换追逐 BGM，并在胜利/退出时恢复。
	- Stage4 是 first playable 灰盒：使用 TileMapLayer 地形和背景、ReturnDoor、BossStartTrigger、Phase3HintLabel 和 VictoryBeacon；没有新增 `StaticBody2D`。

### 7. 音频与视觉打磨（2026-05-06）
- `AudioCues.cs` 是唯一音频注册入口。新增玩家冲刺、近战、受伤、死亡、4 个金属脚步、眼睛平台传送、窗口缩放、窗口对齐成功、检查点、实验室 ambient、挤压 pressure、Phase3 flash，以及 5 个 BGM cue。
- 循环音频只走代码层 keyed loop：`StartLoop/StopLoop` 持有 key，`Finished` 后仅在 key 仍有效时重启；不再修改 `.import` 的 loop flag。激光持续音、相机暂停循环、ambient/drone 都走这个路径。
- `PlayerComponent` 在地面移动时触发金属脚步变体，并在冲刺、攻击、受伤、死亡时播放对应 cue。
- 观测球 shader 低值转红；低于 30% 时 HUD 轻微 pulse，低于 20% 时警告框闪烁。玩家低观测值时 sprite 半透明，低于 30% 显示 dissolve overlay。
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
- `stage3.tscn` / `Stage3.cs` 已扩为四段 Puzzle 灰盒：Stage2 出口可加载，Stage3 入口门可返回 `stage2_end`，并包含 F 键窗口扩展解锁、时空挤压踏板、激光顺序传送眼睛平台、窗口对齐目标、窗口计算器、检查点、TileMap 背景层和 Stage4Door。

---

## 能力系统（已确定）

| 能力 | 键位 | 说明 | 解锁时机 |
|------|------|------|----------|
| 移动/跳跃 | WASD + Space | 基础平台跳跃 | 初始 |
| 冲刺 | 鼠标左键 | 多方向冲刺 | 初始 |
| 暂停相机 | Q | 锁死/恢复相机；有冷却 | 初始 |
| 近战攻击 | 自动 | 碰到受击框触发；伤害由 Hitbox 决定 | 初始 |
| 观测光线 | 鼠标右键 | 消耗观测值；刷新眼睛平台；远程攻击 | 第二关解锁 |
| 扩展窗口 | F | 窗口扩展至 150%，消耗观测值 | 第三关触碰 `AbilityUnlockZone` 后解锁 |

实现备注：观测光线默认锁定，Stage2 的 `LaserUnlockPickup` 写入 `PlayerModule.custom["laser_unlocked"]` 后由 `PlayerComponent.can_laser` 放行。窗口扩展默认锁定，Stage3 的 `AbilityUnlockZone` 调用 `PlayerComponent.unlock_window_expand()`，并写入 `LevelModule` stage 3 状态和 `PlayerModule.custom["window_expand_unlocked"]`；读档已解锁时拾取区隐藏。按住 F 时通过 `WindowBoundsManager.begin_temporary_edges(...)` 扩展窗口，松开 / 观测值不足 / 死亡 / 对话锁输入时 `end_temporary_edges(...)` 还原，临时窗口尺寸不持久化。

---

## 需要继续完成

1. **Stage2 实机调参**：走完整段，重点看浮空平台间距、底部激光危险层可读性、激光解锁提示、晶体 PARTIAL 输出窗口、Boss Phase3 平台密度和坠落滑道速度。
2. **Stage1 情感曲线串联**：继续把“成长→恐惧→勇气→信任”的弧线和正式谜题/对话摆放完整。
3. **窗口状态保存**：继续完善 `LevelModule` 对子窗口位置/尺寸的永久记忆。
4. **FinalBoss 实机调参**：检查视口受伤/离屏回血是否容易理解，Phase2 缩窗频率是否压迫但不乱，Phase3 窗口拖动追 Boss 是否能在观测值耗尽前形成清晰目标。
5. **Stage3 实机调参**：检查 F 键扩展消耗、窗口 Tween 手感、挤压踏板负 delta、激光顺序传送冷却、窗口对齐判定、计算器临时边界恢复和各平台间距是否真的能形成“自信→遭遇未知→动摇→重新站稳”的短流程。

---

## 重要设计决定

- **C# 第一优先级**：核心系统和跨窗口逻辑优先使用 C#。
- **UID 引用**：脚本/场景加载必须使用 `uid://`。
- **窗口变化**：所有系统级 `Window` 变换必须走 Tween。

---

## 验证记录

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
