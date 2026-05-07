# Boundary Window Playability Polish Plan - 2026-05-07

目标：在不新增关卡、不重做架构、不覆盖 authored scene 的前提下，把已成型的五关从“能通关”推进到“更可读、更有反馈、更有峰值”的 normal version。

## 0. First-action 走查记录

### 已找到的关卡文件

- `scenes/Game/Stage/stage1.tscn`
- `scenes/Game/Stage/stage2.tscn`
- `scenes/Game/Stage/stage3.tscn`
- `scenes/Game/Stage/stage4.tscn`
- `scenes/Game/Stage/stage5.tscn`
- 相关 Stage2 Boss 场景：`scenes/Game/Stage/Stage2BossArena.tscn`、`scenes/Game/Stage/phase3_chase_platform_spawner.tscn`

### 已找到的关卡脚本

- `scripts/csharp/Game/Stage/Stage1.cs`
- `scripts/csharp/Game/Stage/Stage2.cs`
- `scripts/csharp/Game/Stage/Stage2Phase3ChaseCoordinator.cs`
- `scripts/csharp/Game/Stage/Stage3.cs`
- `scripts/csharp/Game/Stage/Stage4.cs`
- `scripts/csharp/Game/Stage/Stage5.cs`
- Stage4 Boss 权威实现：`scripts/csharp/EntityOrgan/FinalBoss/FinalBoss.cs`

### 已找到的路线/合同测试

- `tests/test_stage2_flow_contract.gd`
- `tests/test_stage2_boss_arena_contract.gd`
- `tests/test_stage3_window_expand_contract.gd`
- `tests/test_stage4_final_boss_contract.gd`
- `tests/test_full_story_route_contract.gd`

## 1. 全线兴趣曲线判断

| 段落 | 当前作用 | 曲线问题 | 本轮处理 |
| --- | --- | --- | --- |
| Stage1 | 建立观察、相机暂停、武器和眼睛平台语言 | 现在不是主目标，避免打扰手调开局 | 只做回归保护，不主动改 |
| Stage2 前半 | 激光解锁、浮空/眼睛平台、晶体 | 解锁后 agency 需要更快被看懂 | 不用工具提示解释；依赖已有 demo / 对话 / 场景演出，HUD 只保留短键位提醒 |
| Stage2 Boss/Phase3 | 第一个高峰，横向追逐 | Phase3 loop 和战后返回门的意图不够显性 | 加强 chase loop / return portal 的声音、闪光和提示 |
| Stage3 | 低谷后重新建立掌控，再以最终压缩收尾 | 压缩开始、解除、计算器成败反馈有，但玩家目标仍偏抽象 | 保留音频/vignette 等非文字反馈；不要把状态写成工具提示 |
| Stage4 | 最终 Boss 大峰值 | Phase3 的“拖窗口追 Boss”目标需要自然建立；胜利出口承诺偏弱 | 保留 Boss 行为和对话教学，避免动态说明牌；只留 Boss 静止可输出 cue |
| Stage5 | 极简结局释放 | 保持轻，不做完整结局；THE END 出现时缺少一次“落地”反馈 | 只做 canvas reveal 的轻音效/vignette，不加新系统 |

## 2. Ranked playability pain list

1. **Stage2 / `Mechanism/LaserUnlockPickup` / `Stage2.cs` / `KeyPromptHud.cs`**
   - 痛点：激光解锁后虽然有提示和 demo，但“这不是新武器，而是能改写眼睛平台/晶体”的目标感还不够直接。
   - 小改：纠正为“短键位提醒 + authored demo / 对话 / 场景演出教学”；`KeyPromptHud` 不解释眼睛平台/晶体规则。
   - 玩家效果：玩家通过澄息的行动、激光实际照到平台、后续对白自然理解机制，而不是读说明书。
   - 风险：如果 demo 角度/平台位置不够清楚，需要下一轮改演出，不要再加说明牌。
   - 验证：`test_menu_warning_and_key_hints_contract.gd` 检查 HUD 不含“眼睛平台顺序传送 / 先照眼睛平台 / 晶体反应”等说明词。

2. **Stage2 Boss Phase3 / `Stage2Phase3ChaseCoordinator.cs`**
   - 痛点：横向追逐到终点后 loop 回起点会闪，但缺少“这是循环，不是错误”的可读反馈。
   - 小改：loop 时播放现有窗口/传送音效，并在 flash 后发 `chase_looped`；保留现有 authored route 点位。
   - 玩家效果：玩家能把 loop 读成关卡节奏的一部分，而不是突然被重置。
   - 风险：声音过频；用已有 `loop_cooldown_seconds` 控制。
   - 验证：`test_stage2_boss_arena_contract.gd` 检查 coordinator 包含 loop cue 和 cooldown 仍存在。

3. **Stage2 Boss victory / `Stage2Phase3ChaseCoordinator.cs` + `stage2_boss_arena.gd`**
   - 痛点：Boss 下坠后 return portal/ExitDoor 的“回主路线”承诺不够强。
   - 小改：finish_chase 打开 portal 时播放 checkpoint cue；portal 激活回到 `stage2_end` 时保留相机回玩家。
   - 玩家效果：胜利后更自然地走向返回点，再进 Stage3。
   - 风险：不能改门 id；只加反馈，不改 `stage2_end -> stage3_enter` 路由。
   - 验证：`test_stage2_flow_contract.gd` + `test_stage2_boss_arena_contract.gd`。

4. **Stage3 FinalCompression / `Stage3.cs`**
   - 痛点：最终压缩开始、解除压力和可走侧路是机制状态，但现在主要靠环境变化和压缩 loop，缺少“状态已切换”的短反馈。
   - 小改：撤回显性 `KeyPrompts` 状态文本；维持压缩 loop、窗口变化、vignette 和机关显隐作为反馈。若后续仍不清楚，应改 authored 演出/对白 hook。
   - 玩家效果：不打断沉浸，玩家从场景变化和澄息反应理解压力状态。
   - 风险：当前只是撤掉不合适文本，尚未新增更好的自然演出。
   - 验证：`test_stage3_window_expand_contract.gd` 检查 final compression 仍调用 temporary edges / StopLoop，且不引入 `SetMechanicPrompt`。

5. **Stage3 Calculator / `Stage3.cs` + `stage3.tscn` existing labels**
   - 痛点：计算器按钮失败/成功有音效和 vignette，但玩家不一定知道错在哪里。
   - 小改：撤回“组合不稳定”等工具提示；保留成功/失败音效和 vignette。若需要更强反馈，下一轮做按钮/窗口/澄息反应。
   - 玩家效果：避免把谜题变成 UI 讲题。
   - 风险：可读性仍需实机判断。
   - 验证：`test_stage3_window_expand_contract.gd` 防止重新引入显性 tooltip 字符串。

6. **Stage4 Phase3 / `stage4.tscn` + `Stage4.cs` + `FinalBoss.cs`**
   - 痛点：Phase3 的“拖窗口追 Boss”目标需要自然建立，Boss 静止窗口缺少一次性反馈。
   - 小改：撤回两行目标说明；保留原 authored 短 label，不再动态改文案。FinalBoss 进入 Still 时播放现有成功音效并保持橙色脉冲，避免每帧播放。
   - 玩家效果：用 Boss 行为和澄息/阶段演出来教学，而不是屏幕上直接写“把 Boss 留在视野里输出”。
   - 风险：不修改 F 能力或相机解绑 ownership；Still cue 是否足够仍需实机。
   - 验证：`test_stage4_final_boss_contract.gd` 检查不引入 `Phase3ChaseHintText` / `VictoryExitHintText`，并保留 `StartPhase3Still()` 反馈。

7. **Stage4 victory exit / `Stage4.cs` + `stage4.tscn`**
   - 痛点：胜利信标和 `VictoryDoor` 出现，但“去出口进入结局房间”的承诺可以更强。
   - 小改：撤回胜利出口文字提示；保留 VictoryBeacon / VictoryDoor 和门路由。若玩家迷路，下一轮优先调 beacon/门演出位置，不写说明牌。
   - 玩家效果：胜利出口仍由场景装置表达。
   - 风险：门/信标是否足够明显仍需实机。
   - 验证：`test_stage4_final_boss_contract.gd` 和 full route door contract。

8. **Stage5 ending / `stage5.tscn` + `Stage5.cs`**
   - 痛点：Stage5 应保持极简，但 THE END canvas 出现时只有 UI 切换，收束落点偏轻。
   - 小改：canvas reveal 时播放一次现有成功音效并轻 pulse window vignette；不新增机制、不新增 death/revive/encourage title。
   - 玩家效果：轻结局仍有“完成/落幕”的微弱峰值。
   - 风险：结局过度展开；本轮低优先，只在主线测试稳定后做。
   - 验证：`test_full_story_route_contract.gd` 保持 Stage5 title/door/canvas 合同，并检查 reveal 反馈。

## 3. 本轮选中的 6 组小改

1. Stage2 激光解锁 HUD 改回短键位提醒；禁止用 HUD 讲平台/晶体规则。
2. Stage2 Phase3 loop 加已有音效反馈。
3. Stage2 Boss 胜利 return portal 打开时加可读反馈。
4. Stage3 撤回 FinalCompression / Calculator 显性 prompt，锁定为非工具提示教学。
5. Stage4 撤回 Phase3 / 胜利出口动态说明牌，保留 Boss Still 非文字反馈。
6. Stage5 THE END reveal 一次轻反馈；不扩展为完整结局。

## 4. 不做的内容

- 不新增 Stage6 / 新系统 / 新依赖。
- 不移动 TileMap/碰撞/伤害区，不覆盖 hand-tuned authored scene 区域。
- 不新增死亡鼓励标题，不迁移 `global.dialogue` 的 `revive`。
- 不扩大 Stage5 为完整结局。

## 5. Playtest 问题

1. 拿到激光后的 10 秒内，玩家是否自然尝试右键照眼睛平台或晶体？
2. Stage2 Phase3 被 loop 回起点时，玩家是否理解这是追逐失败/循环，而不是 bug？
3. Stage3 最终压缩开始后，玩家能否说出“我要顺着传送点穿过去并解除压力”？
4. Stage3 计算器失败后，玩家是否知道可以继续试按钮组合？
5. Stage4 Phase3 玩家是否理解“拖窗口把 Boss 留在视野里”才是输出窗口？
6. 打完 Stage4 Boss 后，玩家是否不需要外部提示就进入 Stage5？
