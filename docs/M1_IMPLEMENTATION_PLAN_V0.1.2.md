# 《摸鱼修炼录》M1 实现计划

**设计版本：v0.1.2**  
**日期：2026-08-19**  
**状态：准备交给 Codex**

> 本文件只负责把 `M1_COMBAT_SPEC_V0.1.2.md` 拆成实现任务，不拥有独立游戏设计权。若实现需要改变正式规则，停止对应部分并回到设计侧更新文档。

---

# M1-00 开工前同步与检查

开始代码前：

1. `git status -sb` 必须确认工作区无未知改动。
2. `git pull --ff-only origin main`，确保包含最新 M1 文档。
3. 完整阅读：
   - `docs/DECISIONS.md`
   - `docs/M1_COMBAT_SPEC_V0.1.2.md`
   - `docs/PROJECT_GDD.md`
   - `docs/BALANCE_V0.1.1.md`
   - `docs/CODEX_GUIDE.md`
   - 本文件
4. 运行现有 M0 测试，建立回归基线。
5. 在真正写运行时代码前，把 M1 spec 覆盖的战斗规则摘要同步进 `PROJECT_GDD.md` 对应战斗章节，并将 GDD 文档版本更新为 v0.1.2；这一步只是同步已定案内容，不允许重新设计。

---

# M1-01 数据配置与 Repository

新增：

```text
data/balance/combat_runtime.json
data/balance/skills.json
```

修改：

- `BalanceRepository` 加载两个新配置。
- `BalanceValidator` 校验两个新配置及跨配置引用。

## combat_runtime.json 至少包含

- default_enemy_aps = 1.0
- max_battle_duration_seconds = 600.0
- time_epsilon
- 同时间戳 event priority

## skills.json 至少包含

- warrior_heavy_slash
- ranger_rapid_shot
- mage_fireball
- burn status 参数

## 校验要求

- skill profession_id 必须存在于 professions.json
- cooldown > 0
- direct damage coefficient >= 0
- hit_count >= 1
- can_crit 必须是 bool
- DOT interval / duration > 0
- duration >= interval
- runtime APS > 0
- timeout > 0
- priority ID 不重复
- balance_version 继续与现有数据一致

---

# M1-02 StageRepository / EnemyFactory

新增建议：

```text
scripts/combat/stage_repository.gd
scripts/combat/enemy_state.gd
scripts/combat/enemy_factory.gd
```

要求：

- 1～50 关全部可查询。
- StageRepository 不重新计算/覆盖 stages.json。
- EnemyFactory 创建独立 runtime enemy state。
- Enemy APS 从 combat_runtime 配置读取。
- M1 enemy 无 crit、无 penetration、无技能。
- 不实现 Boss 特殊机制。
- 禁止 stage-number 特判。

---

# M1-03 GameRNG

新增建议：

`scripts/core/game_rng.gd`

要求：

- 可传 seed。
- 提供 CombatEngine 需要的随机接口。
- 同 seed 结果可重现。
- CombatEngine 不调用全局 randf/randi。
- 测试允许注入 scripted/test RNG，精确验证 roll 消耗。
- 为未来 combat / loot / affix 独立 stream 保持接口边界。

---

# M1-04 SkillRepository

新增建议：

`scripts/combat/skill_repository.gd`

职责：

- 按 profession_id 取得 M1 主动技能。
- 返回 deep-copy / 不可外部污染语义的数据。
- 不把技能倍率写死进 CombatEngine。

M1 只返回第一主动技能。

职业被动与第二技能不在本任务实现。

---

# M1-05 Combat Domain State

新增建议：

```text
scripts/combat/combat_event.gd
scripts/combat/combat_state.gd
scripts/combat/combat_result.gd
```

要求：

- CombatState 独立于 CharacterState。
- 战斗开始时 snapshot 最终属性。
- CombatEvent 至少有 sequence / sim_time / type / source / target / payload。
- sequence 严格递增；sim_time 非递减。
- CombatResult 使用 M1 spec 的正式统计字段。

---

# M1-06 CombatEngine

新增：

`scripts/combat/combat_engine.gd`

核心接口至少支持：

- start/init battle
- `advance(delta_seconds)`
- `run_to_completion()`
- get result / events / current state

## 必须实现

- 玩家普通攻击调度
- 敌人普通攻击调度
- t=0 自动技能
- 技能真实 CD / HASTE
- 单段技能
- 同时多段技能
- 独立暴击
- 火球灼烧 DOT
- 灼烧 refresh 规则
- 同时间戳 priority
- packet 后即时死亡
- effective damage 统计
- 600 秒 timeout

## 禁止实现

- 奖励
- 掉落
- 自动推关
- 复活
- Boss mechanics
- 职业 combat passives
- UI

---

# M1-07 自动测试

至少新增：

```text
tests/test_game_rng.gd
tests/test_stage_repository.gd
tests/test_enemy_factory.gd
tests/test_skill_repository.gd
tests/test_combat_engine.gd
```

必须覆盖 `M1_COMBAT_SPEC_V0.1.2.md` 第 15 节全部验收。

特别要求：

## Golden Mini Battle

必须精确得到：

- victory
- 3.0s
- player HP 92
- player effective damage 25
- enemy effective damage 8
- player basic attacks 3
- enemy basic attacks 2

## FPS Independence

10 / 30 / 60 FPS + run_to_completion 结果和规范化 event sequence 一致。

## Skill

三职业第一技能、火球 burn、burn refresh、haste、multi-hit RNG consumption 均有独立测试。

## Regression

M0 现有全部测试必须继续通过。

---

# M1-08 CLI Demo

新增：

`tools/m1_battle_demo.gd`

示例：

```powershell
& "C:\Tools\Godot\godot.exe" --headless --path . --script res://tools/m1_battle_demo.gd -- --stage=1 --profession=warrior --seed=12345
```

Demo 只能调用正式：

- BalanceRepository
- StageRepository
- EnemyFactory
- StatCalculator
- SkillRepository
- CombatEngine

禁止在 Demo 中复制战斗公式。

至少打印：

- 输入参数
- 玩家/敌人最终属性
- 关键事件时间线
- 暴击
- 胜负
- duration
- remaining HP
- effective damage
- DPS

---

# M1 完成前最终检查

1. 完整测试 0 failures。
2. `git diff --check` 通过。
3. 搜索 CombatEngine 中不存在奖励/掉落/关卡推进代码。
4. 搜索生产代码不存在全局不可控 combat RNG。
5. 搜索不存在 `if stage == 10/20/...` Boss 特判。
6. 10/30/60 FPS 回归测试通过。
7. CLI Demo 可运行。
8. 文档已同步，GDD 版本为 v0.1.2。
9. 不 commit，先生成 review patch 交给 ChatGPT Review。
