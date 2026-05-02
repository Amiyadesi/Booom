# Boundary Window 当前交接状态

最后更新：2026-05-01

## 当前目标

完成 Stage1 的最小可玩教学闭环，完善 Stage2 的 Boss 战逻辑与眼睛平台交互，并探索最终 Boss 机制。

---

## 已完成的主要系统

- **C# 子窗口架构（2026-05-02 分支）**：
    - 菜单仍在主窗口；开始/读档进入 `WindowManager` shell 后，主窗口作为透明 overlay，游戏运行在原生 `game` 子窗口。
    - 主 overlay 的鼠标穿透走 Windows `user32.dll` / `SetWindowLong`，只作用于主窗口；子窗口和观察窗保持正常输入。
    - `Game`、`BaseStage`、`Stage1`、`Stage2`、`Menu`、`BootStrap`、`WindowBoundsManager`、`WindowManager`、`ManagedWindowController`、`FinalBoss` 已迁到 `scripts/csharp/**`。
    - 观察窗采用新原生 `Window` 共享 `game` 窗口的 `World2D`，每个观察窗只挂自己的 `Camera2D` 和轻量 overlay，不复制 `Game.tscn`。
- **功能化 Organ 架构**：项目已完成全面的目录重构，职责清晰：
    - `CoreOrgan`: 窗口边界管理、视口观测基类、启用器。
    - `ComponentOrgan`: 移动（跳跃/冲刺/重力）、战斗（血量/Hitbox）、状态机基础。
    - `EntityOrgan`: 组装好的玩家 (`Player`)、Polygon Boss、Final Boss 骨架。
    - `StageOrgan`: 关卡环境物件（门、拾取物、检查点、易碎障碍、尖刺）。
    - `UiOrgan` & `VfxOrgan`: 界面缩放、视觉特效。
- **视口可见性统一系统**：
    - `MainViewportVisibilityBase2D`: 提取了所有观测逻辑的基类，处理坐标变换与相交计算。
    - 统一了形状观测 (`Visibility2D`)、多边形观测 (`PolygonVisibility2D`) 与逻辑启用器 (`Enabler2D`)。
- **重构版战斗系统**：
    - **观测值即生命值**：受击扣除观测值而非即死。观测球 UI (ColorRect + Shader) 实时同步显示水位。
    - **伤害分权**：受击损失由 `Hitbox2D.damage` 属性决定（1 点伤害 = 0.15 观测值）。
    - **受击反馈**：带有无敌时间、正弦波闪烁效果和变红反馈。
    - **秒杀机制**：`Hitbox2D` 支持 `is_lethal` 属性，用于地刺等即死陷阱。
- **激光系统 Shader 化**：`LaserBeam2D` 驱动 Shader 参数 (`thickness`, `progress`, `color`)，实现数字感的开火/熄灭动画。
- **增强版眼睛平台**：
    - **循环轮询传送**：使用 Shuffle 池确保所有预设点都被选中一次，传送不再受视野限制。
    - **Y 轴压扁动画**：支持平台及其携带物的同步 Y 轴缩放动画（base_scale <-> 0）。
    - **视觉独立化**：`EyeVisual2D` 组件负责材质复制（duplicate）与睁闭眼动画，各实例视觉状态互不干扰。
    - **持续激光定格**：被激光照射后持续睁眼定格，直到退出视野后重置。
    - **物理阻挡**：眼睛平台可阻挡激光（Layer 7），普通墙壁不可。
- **玩家输入对话锁定**：对话期间自动禁用移动/输入/激光/相机暂停。支持 `# interactive` 标签实现特殊对话期间的自由行动。
- **Boss 1 (Polygon Boss) 升级**：
    - **HSM 架构**：逻辑完全解耦至独立状态脚本。
    - **二阶段优化**：视口环绕轨道移动，蓄力时逐渐减速并变为流线型。
    - **三阶段护卫**：召唤最多 3 个护卫（Core+Body 视觉），挡住玩家激光并辅助攻击。
    - **动态蠕动**：顶点抽动频率随移动状态和阶段深度动态加速。
    - **电影化死亡**：相机锁定、高频颤抖、向内塌缩消失。
- **基础框架优化**：
    - `BootStrap` 入口区分首次进入、读档与异常恢复。
    - 门传送修复了相机关卡切换时的瞬间定位（强制位移并跳过 PhantomCamera 缓动）。
    - 脚本预加载全面使用 `uid://` 以支持目录重构。

---

## 能力系统（已确定）

| 能力 | 键位 | 说明 | 解锁时机 |
|------|------|------|----------|
| 移动/跳跃 | WASD + Space | 基础平台跳跃 | 初始 |
| 冲刺 | 鼠标左键 | 多方向冲刺 | 初始 |
| 暂停相机 | Q | 锁死/恢复相机；Boss 战中使用后有冷却 | 初始 |
| 近战接触攻击 | 自动 | 碰到受击框自动触发；伤害由 Hitbox 决定 | 初始 |
| 观测光线 | 鼠标右键 | 消耗观测值；定格眼睛平台；远程攻击 | 第二关解锁 |
| 扩展窗口 | F | 窗口扩展至 150%，消耗观测值 | 第三关解锁 |

---

## 需要继续完成

1. **Stage1 情感曲线串联**：按照“成长→恐惧→勇气→信任”的弧线摆放谜题与对话。
2. **窗口机关实装**：在 Stage1 部署移动/缩放窗口的物理按钮及永久保存效果。
3. **最终 Boss 机制开发**：实现“逻辑崩溃（假报错窗）”与“视窗重力”的具体逻辑。
4. **代码整洁度**：定期使用 `#region` 整理长脚本，保持主脚本作为“能力中心”。

---

## 重要设计决定

- **固定资源优先**：核心场景结构保持静态。
- **UID 引用优先**：支持灵活重构。
- **可见性坐标**：仅限主 viewport。
- **窗口变化**：系统 `Window` 变化必须走 Tween。

---

## 验证记录

2026-05-01 验证命令：
`& 'D:\Hopes_and_Dream\Godot_v4.6.1-stable_mono_win64\Godot_v4.6.1-stable_mono_win64_console.exe' --headless --path . --script tests/test_player_combat_animation_runtime.gd`

OK 标记：`PLAYER_COMBAT_ANIMATION_RUNTIME_OK`
