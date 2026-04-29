# Boundary Window 当前交接状态

最后更新：2026-04-29

## 当前目标

先完成 Stage1 的最小可玩教学闭环：锁相机、主角离开观测、陷阱失活、窗口机关变化、回归观测和对应情绪对话。不要在 Stage1 闭环成型前把重心转到完整 Boss 或第二到五关内容。

## 已完成的主要系统

- `BootStrap` 已作为真实启动入口，用于区分首次进菜单、正常读档和异常退出后的进入流程。
- 读档进入游戏时会恢复 `PlayerModule.position`，不会被门出生点覆盖。
- 门传送已跨场景传递 `target_stage_id / target_door_id`，由 `Game` 切换关卡，再由目标关卡找指定门位置。
- `LevelModule.levels[str(level_id)].state` 已作为关卡内状态容器，当前保存检查点、Stage1 开场状态、窗口永久边界变化和永久机关效果记录。
- `StageCheckpointArea` 已刷新当前游戏内玩家存档点，并记录每个检查点触发次数；Stage1 的检查点第一次进入才触发对应对话。
- Stage1 首次进入已有开场序列：禁用输入 / 重力，传送到 mark point，播放 start 动画，再接开场对话。
- 相机暂停逻辑已存在；相机动态跟随使用 PhantomCamera2D 插件 damping / lookahead。
- 玩家离开主 viewport 后有观测倒计时、进度条、`ErrorVfx` shader 反馈和真实 `SubViewport` 离屏投影。
- `MainViewportVisibility2D` 已替代 `VisibleOnScreenEnabler2D`，按主 viewport 矩形输出 `NONE / PARTIAL / FULL`，并有 editor 内红框调试绘制。
- 玩家和 `VisualSpike` 已接入 `MainViewportVisibility2D`；尖刺屏幕外 sprite 不显示，主 viewport 内部分相交即显示并启用攻击检测。
- 玩家已有攻击框、受击框、死亡计数、死亡 / 复活动画、第一次死亡 revive 对话和冲刺朝向锁定。
- 空中冲刺结束保留滞空，但会释放跳跃曲线的重力覆盖，让 `GravityComponent` 回到 `NORMAL`。
- Pause、Setting、ButtonLayer、Thanks UI 已按 `1280x720` 基准做窗口尺寸缩放适配。
- 设置页保留现有结构，收敛为音频设置和按键绑定两个标签页；菜单入口显示 `ThanksButton`，游戏内入口隐藏。
- `MechanismButton2D` 固定脚本 / 场景已存在，支持一次性、可重复、定时激活刷新，并发送 `pressed / released / triggered / activation_*` 信号。
- `WindowBoundsManager` 和 `WindowResizeButton2D` 已存在，支持永久、踩住临时、定时窗口边界变化；窗口位置和尺寸变化使用 Tween。
- `EyeObservedState` 和 `EyeTeleportPoint` 固定脚本 / 场景已存在；v1 支持未被观测时传送到预设点。

## 需要继续完成

- 把窗口机关正式摆进 Stage1，完成“锁相机 -> 离开观测 -> 陷阱失活 -> 回归观测”的可玩教学节奏。
- 为窗口机关做一个实际可调样板：永久按钮、踩住临时按钮、定时按钮各一个，并在 Stage1 或测试场景中可复现。
- 把眼睛砖块从组件底座推进到真实砖块预设：眼睛图标、实体 / 消失表现、2-3 个 `EyeTeleportPoint`。
- 审查正常退出 / 异常退出链路：`StatsModule.on_win_closed()`、`SaveSystem.quick_save()`、下次启动对话是否完整串联。
- 统一设置页 / 感谢页视觉细节，继续保留现有菜单动效，不要改成大卡片页面。
- Stage1 完成后再做 Boss 原型；Boss 第一目标是验证窗口变化、离屏投影和动态攻击的可读性。

## 重要设计决定

- 固定资源优先，不用运行时动态生成主要场景结构。
- 关卡状态继续复用 `LevelModule.levels[str(level_id)].state`，不要新增平行保存结构。
- 可见性判断使用 viewport 坐标，不上升到 OS screen。
- 离屏投影共享主世界 `World2D`，因此所有“主窗口内可见性”都必须用自研 `MainViewportVisibility2D`，不要换回 `VisibleOnScreenEnabler2D`。
- 窗口变化作用于系统 `Window`，并且必须 Tween。
- 空中冲刺不是要立即下落；修复目标是重力模式恢复正常，而不是破坏滞空。

## 验证记录

2026-04-29 验证命令使用：

```powershell
& 'D:\Hopes_and_Dream\Godot_v4.6.1-stable_mono_win64\Godot_v4.6.1-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_runtime.gd
& 'D:\Hopes_and_Dream\Godot_v4.6.1-stable_mono_win64\Godot_v4.6.1-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_contract.gd
```

输出 OK 标记：

- `PLAYER_COMBAT_ANIMATION_RUNTIME_OK`
- `PLAYER_COMBAT_ANIMATION_CONTRACT_OK`

已知测试噪声：

- SoundManager bus warning 是既有配置噪声。
- 部分 headless 测试会在 OK 后因为资源泄漏清理警告返回非零。看结果时要确认是否有新的断言错误。

## 下次接手建议

1. 先跑相关测试，确认当前工作树没有新的断言错误。
2. 如果继续运动系统，重点看 `DashComponent`、`JumpComponent`、`StateCoordinator` 三者的相位交接。
3. 如果继续窗口机关，重点看 `WindowBoundsManager`、`WindowResizeButton2D`、`LevelModule` 的永久效果保存。
4. 如果继续 Stage1，先在编辑器里实机走通教学节奏，再补 headless 合同测试。
