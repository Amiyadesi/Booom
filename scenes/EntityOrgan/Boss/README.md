# Polygon Boss Combat Pack

This pack is designed for Godot 4.x and your current node names:

- PolygonBoss
- Body
- Core
- Hurtbox/CollisionShape2D
- BossVisibility
- BossLaserBeam

Recommended install paths:

- polygon_boss.gd -> res://scenes/EntityOrgan/Boss/polygon_boss.gd
- polygon_boss.tscn -> res://scenes/EntityOrgan/Boss/polygon_boss.tscn
- polygon_boss_projectile_2d.gd -> res://scenes/EntityOrgan/Boss/polygon_boss_projectile_2d.gd
- polygon_boss_projectile_2d.tscn -> res://scenes/EntityOrgan/Boss/polygon_boss_projectile_2d.tscn
- particles/*.tscn -> res://scenes/EntityOrgan/Boss/particles/
- laser_beam_2d.gd -> res://scenes/ComponentOrgan/Combat/laser_beam_2d.gd
- laser_beam_2d.tscn -> res://scenes/ComponentOrgan/Combat/laser_beam_2d.tscn
- main_viewport_polygon_visibility_2d.gd -> res://scenes/CoreOrgan/Visibility/main_viewport_polygon_visibility_2d.gd

Main gameplay changes:

1. Boss can be hit while invulnerable, but does not lose HP unless its viewport visibility state is PARTIAL.
2. Invulnerable hits return true from receive_hit so laser cooldown/hit feedback still works.
3. Boss shape vertex count changes by phase: 7, 9, 13.
4. Boss body uses tweened wobble and rainbow color cycling.
5. Effective damage triggers twitch, red/white flash, scale punch, and sparks.
6. Phase 2 dash has pre-aim and streamline polygon stretching.
7. Boss laser no longer tracks player during the active beam. It locks direction during warning, then fires along that direction.
8. Rotating laser attack has warning first, then sweeps.
9. Polygon projectiles inherit phase vertex count and only apply damage/effects when partially visible.

If your project folders differ from the paths above, open the .tscn files in a text editor and adjust res:// paths, or drag scripts/scenes again in the Godot editor.


## GPU 粒子版本说明

本包内所有粒子节点均已改为 `GPUParticles2D`，并使用 `ParticleProcessMaterial` 控制速度、角速度、扩散角、缩放和颜色。

新增共享贴图：

```text
res://scenes/EntityOrgan/Boss/particles/particle_dot.png
```

导入时请确保这个贴图和 `particles/*.tscn` 保持在同一套推荐目录下；如果你的项目目录不同，需要在 Godot 内重新指定粒子节点的 `texture` 或批量替换 `.tscn` 中的 `res://scenes/EntityOrgan/Boss/particles/particle_dot.png` 路径。

脚本里的粒子类型引用也已从 `CPUParticles2D` 改成 `GPUParticles2D`。

## 2026-05-02 优化版改动说明

本版按新需求继续优化了 Boss 行为，核心改动集中在 `polygon_boss.gd`、`States/Phase2/*`、`States/phase3_state.gd` 和 `boss_minion.gd`：

1. **二阶段视口环绕**：二阶段普通走位不再围绕玩家坐标移动，而是通过 `get_viewport()` 获取当前可见视口，把目标点放在视口世界矩形周围环绕。
   - `phase_2_viewport_orbit_margin`：控制 Boss 离视口边缘多远。
   - `phase_2_viewport_orbit_offset`：给视口环绕中心额外加一个世界坐标偏移，方便按关卡微调。
   - `phase_2_viewport_orbit_angular_speed`：控制绕视口移动的角速度。
2. **二阶段冲刺预备**：准备冲刺时 Boss 仍沿视口环绕路径移动，但速度会用 smoothstep 逐渐降到接近 0，同时切换到流线型外形，最后锁定方向冲向玩家。
3. **死亡动画**：Boss 死亡后会把相机焦点对准 Boss；随后顶点急剧抖动，最后通过 `_death_collapse_ratio` 向中心塌缩并淡出。
4. **激活 Flag**：新增/整理 `is_activated`、`activate()`、`deactivate()`、`set_activated()`。未激活时 Boss 不移动、不攻击、不跑状态机，只播放原地待机蠕动动画。
5. **移动与待机抽动区分**：新增 `wobble_idle_seconds_multiplier`、`wobble_moving_seconds_multiplier`、`wobble_phase_speedup_per_phase`。移动时顶点抽动明显更快；阶段越高，抽动也越快。
6. **阶段加速**：新增 `phase_speed_growth_per_phase`，统一影响阶段移动、冲刺、弹幕速度和攻击冷却，让每过一个阶段后整体稍微加速。
7. **三阶段护卫**：三阶段会召唤中等大小护卫多边形，最多 3 个。护卫默认 10 滴血，会在 Boss 左侧形成纵向护卫队列，并周期性发射小激光攻击玩家。

如果项目路径不是推荐路径，请继续按上方说明替换 `.tscn` 里的 `res://scenes/EntityOrgan/Boss/...` 引用。

## 2026-05-02 冲撞 / 护卫 / 碰撞修复补丁

本补丁继续修复实测反馈：

1. **hurtbox / hitbox 偏移量**：`polygon_boss.gd` 里保留并实际应用了两个导出参数：
   - `hurtbox_offset`：偏移 Boss 的受击判定多边形，用来调玩家打 Boss 是否更容易。
   - `hitbox_offset`：偏移 Boss 的本体冲撞判定多边形，用来调 Boss 冲撞是否更容易命中玩家。
2. **冲撞无效修复**：原脚本只尝试启停 `ContactHitbox/CollisionShape2D`，但场景里实际节点是 `ContactHitbox/HitboxPolygon`。现在会正确启停 `CollisionPolygon2D`，并在冲刺期间同时使用重叠检测和上一帧到当前帧的扫掠检测，避免高速冲撞穿过玩家 hurtbox 时漏判。
3. **Boss 弹幕销毁报错修复**：`polygon_boss_projectile_2d.gd` 里销毁时不再在物理 signal / query 内直接切 `monitorable`，改为 `call_deferred("_disable_physics_after_destroy")`。
4. **凸分解失败修复**：视觉多边形仍可抖动、塌缩、变流线型，但物理碰撞不再直接使用这些可能自交的点，而是使用稳定的凸多边形近似；死亡时也不再刷新碰撞多边形。
5. **护卫不再挡 Boss 激光**：`boss_minion.gd` 的 `receive_hit()` 会检查攻击源阵营，非玩家阵营返回 `false`，因此 Boss 自己的激光/弹幕不会被护卫消耗。
6. **护卫外观优化**：护卫现在是缩小版 Boss 风格：外层变色多边形 + 内核多边形；外层/内核颜色会跟随 Boss 当前颜色，护卫小激光继承 Boss 激光颜色并调淡。

## 2026-05-04 Stage2 追逐战修订

本版保留原 HSM 结构，只改各阶段行为参数与房间信号协作：

1. **Phase1 教学阶段**：Boss 更慢地沿主视口边缘游荡，主要发慢速弹幕；仍只有 `PARTIAL` 可见时能受伤，75% 血量进入二阶段。
2. **Phase2 穿窗冲刺**：Boss 保持视口边缘走位，每轮预警后连续两次穿窗冲刺；冲刺后硬直 1.5 秒，40% 血量进入三阶段。
3. **Phase3 横向追逐**：Boss 和玩家传送到外部横向追逐路线，Boss 在右侧、玩家在左侧，保持约 260px 追逐间距；相机锚点位于 Boss 左侧，Q 键冷却由 `Game.set_camera_pause_cooldown_seconds(3.0)` 控制。
4. **护卫保留但改位**：三阶段仍召唤护卫；`BossMinion` 新增 `LEFT_OF_BOSS` 布阵，护卫排在 Boss 左侧纵列/微弧，避免继续从 Boss 下方错位生成。
5. **房间负责场地**：`stage2_boss_arena.gd` 监听 Boss 信号，启动 `Phase3ChasePlatformSpawner`、提供 Boss 左上方的三阶段死亡复活点、播放原地爆炸、生成上方返回传送门并开启出口。Boss 脚本不直接操作场地节点。
6. **死亡收尾**：Boss 塌缩后由房间在原地播放爆炸，生成上方 `Phase3ReturnPortal` 返回 Stage2 Boss 房间，再启用 `ExitDoor` 通往 Stage3。
