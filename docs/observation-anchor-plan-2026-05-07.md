# Observation Anchor normal-version plan（2026-05-07）

> 2026-05-11 状态更新：Stage2 的 authored `ObservationAnchorDemo` 仍保留；Stage3 的 `ProjectedObservationBridge` / `BridgeBlindZone` 方案已被当前 Stage3 合同废弃并从可玩场景移除。下面 Stage3 小节只作为历史设计记录，不作为恢复依据。

目标：在不新增自由摆放系统、不改 Boss 结局结构、不加说明牌的前提下，把“观测游戏”向前推进一小步：玩家用已解锁的右键光线点亮 authored 锚点，锚点短时间生成固定观测区域；环境可以存在无法被普通视口观测承认的区域，但玩家只能通过锚点制造局部观测岛。

## 设计边界

- 玩家不能自由放置观测区域，也不能主动制造盲区。
- Boss 本体不是 ObservationAnchor；投射观测区域不直接伤害 Boss / crystal，不调用 `receive_hit` / damage API。
- 盲区是环境机关，不是玩家能力。
- 教学不靠长 HUD：不用“右键激光：……”这种机制说明牌；只用场景反应、短演出、短对白和既有机关反馈。
- Stage5 不扩写；Stage4 不重做最终战。
- 只移动/新增明确小节点，不重排 authored TileMap 或既有关卡壳。

## 已采用的机制

| 机制 | 文件/节点 | 行为 | 玩家看到的效果 | 风险 | 验证 |
| --- | --- | --- | --- | --- | --- |
| `ObservationAnchor` | `scripts/csharp/StageOrgan/Interactables/ObservationAnchor.cs` / `scenes/StageOrgan/Interactables/observation_anchor.tscn` | 只接受 `LaserBeam2D.PLAYER_TEAM` 的激光命中，短充能后激活固定子节点场 | 激光扫到场景锚点后，附近空间被点亮一段时间 | 误把 Boss 激光或其他 Area2D 也算进来 | `test_observation_anchor_runtime.gd` 玩家/Boss laser 分流 |
| `ProjectedObservationField` | `ProjectedObservationField.cs` / `projected_observation_field.tscn` | 固定半径、固定时长，对重叠的 `EyeObservedState` 添加 projected source | 不在普通视口观测内的平台仍可短时间存在/可用 | 误变成攻击源；超时不清理 | runtime 过期清理；静态合同禁止 damage/receive_hit |
| 环境盲区 | `ObservationBlindZone.cs` / `observation_blind_zone.tscn` | 对重叠 receiver 添加 blind source；普通视口观测会被压制 | 有一块“看得到但不被世界承认”的区域 | 变成玩家可制造盲区或破坏全局观测 | `EyeObservedState` source set 合同；无 input/action/free-placement |
| 观测优先级 | `EyeObservedState.cs` | `projected > viewport && !blind` | 投射场可在盲区里制造局部观测岛 | 破坏旧眼睛平台 viewport 合同 | Stage2/Stage3/route tests + 新 runtime |

## 关卡落点

### Stage2：激光解锁后的第一次 authored 锚点

- 新节点：`Mechanism/ObservationAnchorDemo`
- 位置：`Vector2(1120, 360)`
- 依据：
  - `LaserUnlockPickup` 在 `Vector2(942, 480)`；玩家激光 demo 由 Stage2 脚本向右上发射。
  - `EyePlatformTunnel01` 在 `Vector2(1227, 369)`。
  - 眼睛平台碰撞形状为 `88x24`，半对角线约 `45.6px`。
  - 锚点到 `EyePlatformTunnel01` 中心距离约 `107.4px`；field radius 设为 `160px`，覆盖 `107.4 + 45.6 = 153.0px`，留约 `7px` 安全量。
  - 锚点 y=360，避开 `T03_TunnelEntrance` 的触发中心 `Vector2(1120, 430)`，不覆盖对白触发区。
- 玩家侧意图：激光解锁演出后，右上锚点/平台附近短亮，玩家自然把“激光扫到这个东西会让局部空间被承认”连起来。
- 对白只加一句“……刚才那块黑掉的地方，亮了一瞬。”，不解释规则。

### Stage3：已废弃的计算器之后小组合段（历史记录）

- 新容器：`Mechanism/ProjectedObservationBridge`
- 锚点：`BridgeAnchor` at `Vector2(3260, 500)`，field radius `260px`，duration `4.8s`
- 盲区：`BridgeBlindZone` at `Vector2(3460, 560)`
- 依据：
  - `CalculatorGate` 在 `Vector2(3100, 600)`，`CompressionStartTrigger` 在 `Vector2(3300, 612)`；锚点 x=3260 位于二者之间，不改 authored TileMap 壳。
  - 被压制平台 `LaserSequencePlatform` 在 `Vector2(3460, 560)`，碰撞形状仍是 `88x24`。
  - 锚点到平台中心距离约 `208.8px`；field radius `260px` 覆盖 `208.8 + 45.6 = 254.4px`，留约 `5.6px` 安全量。
  - blind zone 半径 `126px`，以平台中心为圆心；覆盖平台 footprint，同时不侵入整个 FinalCompression 路线。
- 历史玩家侧意图：先看到平台在盲区里不稳定/不可被普通视口承认，再用固定锚点投出局部观测岛，最后进入真正的压缩段。
- 当前状态：该桥段已移除；Stage3 当前流程为窗口对齐 -> 窗口计算器 -> 最终压缩 -> 激光顺序平台 -> 解除机关 -> Stage4Door，不再恢复 blind zone / anchor bridge。

## 明确拒绝的方向

- 拒绝自由摆放观测区域：一周内会变成新主系统，需要 UI、资源、存档、关卡重铺和大量 bug 面。
- 拒绝玩家制造盲区：表达上很强，但会吞掉最后一周；先保留为环境规则。
- 拒绝把 Boss 本体做成锚点：会混淆“观测区”和“攻击窗口”，也会破坏 FinalBoss 三阶段节奏。
- 拒绝长工具提示：用户已经明确反馈这种写法破坏沉浸；本轮用 authored demo / 场景反应 / 澄息短句。
- 拒绝新增 Stage6 或重写结局：Stage5 保持最轻结尾房间。

## 验证方法

- `dotnet build Human.csproj`
- `tests/test_observation_anchor_runtime.gd`
- `tests/test_stage2_flow_contract.gd`
- `tests/test_stage3_window_expand_contract.gd`
- 原主线合同：Stage2 boss arena、Stage4 final boss、full story route。

## 手动试玩关注点

1. Stage2 锚点是否在激光解锁演出中自然被看到；如果不够，优先改演出方向/短对白，不加说明牌。
2. Stage3 blind zone / bridge 已废弃，不再作为当前验收项。
3. 若未来重新引入 Stage3 authored anchor，必须先更新当前 Stage3 合同和路线测试，不能直接恢复本历史节点。
4. Projected observation 是否抢走 FinalCompression 的峰值仍是未来扩展风险；如果抢节奏，缩短桥段而不是扩写机制。
