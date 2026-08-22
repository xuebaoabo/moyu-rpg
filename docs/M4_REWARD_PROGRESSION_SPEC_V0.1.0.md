# 《摸鱼修炼录》M4 战斗奖励与角色成长闭环规格

**版本：v0.1.0**  
**状态：Design Review Approved / Final**  
**日期：2026-08-22**  
**技术基线：Godot 4.7.x + GDScript**  
**前置里程碑：M0～M3 Completed，M2 Frozen，M3 Completed**

---

## 1. M4 目标

M4 建立 Alpha v0.1 第一版正式战斗成长闭环：

**战斗胜利 → 角色经验 / 修为 / 金币 / 职业经验 → 角色 / 职业成长 → 永久根基或职业里程碑变化 → UI 反馈 → 下一 encounter 使用新的成长状态。**

M4 的核心目标不是增加更多战斗内容，而是让 M0 已建立、M2/M3 已展示但尚未进入正式 runtime 的成长基础真正接入游戏循环。

---

## 2. 核心原则

### 2.1 CombatEngine 继续只负责单场战斗

CombatEngine 只负责：

- CombatState
- CombatEvent
- CombatResult
- 单场战斗确定性模拟

CombatEngine 不读取或修改：

- Character EXP
- Cultivation
- Gold
- Profession EXP
- ResourceWallet
- Stage Reward
- First Clear Reward

也不执行：

- Character Level Up
- Profession Level Up
- Reward Settlement

奖励与成长继续属于 CombatEngine 之上的 application / progression 层。

### 2.2 奖励必须在 encounter boundary 同步结算

M4 不采用 `Session.advance() → MainController → Reward` 的事后结算方式。

BattleSessionController 可以在单次 `advance(delta)` 中跨过 battle / intermission / 下一 battle；如果奖励等 `advance()` 返回后才结算，large delta 下下一场可能已经用旧角色状态创建 CombatState。

正式顺序冻结为：

```text
Battle A CombatEngine finished
        ↓
CombatResult = victory
        ↓
构造 VictoryRewardContext
        ↓
同步 Reward Settlement
        ↓
CharacterState / ResourceWallet 更新
        ↓
生成 RewardSettlementResult
        ↓
进入 intermission
        ↓
下一 encounter preflight
        ↓
StatCalculator
        ↓
新的 CombatState snapshot
```

必须保证：

- 已结束的 Battle A 不受成长反向影响。
- Battle A 的成长从之后创建的第一个 encounter 开始生效。
- 10 / 30 / 60 FPS、large delta 与 same-seed 下结果一致。

---

## 3. M4 范围

### 3.1 包含

- Stage `profession_exp_reward`
- 战斗奖励数据契约
- `BattleRewardResolver`
- `CharacterProgressionService`
- `BattleRewardSettlementService`
- `ResourceWallet`
- Character EXP 获得与自动升级
- 单笔奖励连续多级升级
- 永久 foundation growth
- Lv.100 EXP overflow → Cultivation
- 战斗修为获得
- Gold 获得
- Profession EXP 获得
- 每个 Profession 独立成长进度
- Alpha Profession Lv.1～30
- 连续 Profession Level Up
- Profession Lv.30 cap
- 当前 runtime 已支持的 Profession milestone 属性生效
- Encounter Profession Snapshot
- Boss 首次正式通关 Character EXP Bonus
- Reward / Growth Session Events
- Reward / Growth UI
- 下一 encounter Growth Snapshot
- Deterministic regression
- M2 Session / M3 Loot 隔离回归

### 3.2 不包含

- Save / Load
- Offline
- 自动分解 / 手动分解
- 装备强化
- Boss 特殊机制
- Legendary Rule Affix
- Boss 首杀 Epic+ 特殊 Loot
- Boss Core 正式获取 / 消耗
- 境界突破操作
- 突破准备度
- 闭关 / 自动修炼
- Profession Lv.31～100
- 职业专精 / 大师 / 觉醒 / 职业融合
- M1 未实现的职业战斗被动
- 第二主动技能
- 办公 / 静态模式
- 新区域
- M5 或其他后续系统

M4 可以使修为达到突破要求，但不提供正式突破操作。

---

## 4. 战斗奖励数据源

每个正式 Stage 直接持有：

```text
exp_reward
gold_reward
cultivation_reward
profession_exp_reward
```

Stage 数据是正式 runtime 基础奖励真相源。

Normal / Elite / Boss 的基础奖励差异已经物化进 Stage；运行时不得再根据 `enemy_type_id` 重复套用 EXP / Gold / Cultivation enemy-type multiplier，否则会重复乘算。

---

## 5. Profession EXP 数据

现有基础公式：

```text
ProfessionExpReward = max(3, floor(3 × 1.06^(Stage - 1)))
```

M4 将结果正式物化到 50 个 Stage 的 `profession_exp_reward`。

Alpha v0.1 当前没有正式定义 Elite / Boss 的额外 Profession EXP multiplier，因此 M4 v0.1.0 中 Normal / Elite / Boss 均直接读取对应 Stage 的 `profession_exp_reward`。

以后如需提高 Elite / Boss Profession EXP，通过 Balance / Stage 数据 tuning 完成，不在 runtime 引入隐式倍率。

---

## 6. Boss 首次正式通关

### 6.1 First Progression Clear

沿用现有 Session progression：

```text
stage_number == highest_cleared_stage + 1
```

Boss first progression clear 定义为：

```text
enemy_type_id == boss
AND
first_progression_clear == true
```

M4 不增加另一套独立 Boss 首杀历史系统。

### 6.2 M4 Boss Bonus

M4 只落地当前正式设计中的：

**Boss 首次正式通关 Character EXP +100%。**

等价于配置化：

```text
character_exp_multiplier = 2.0
```

Boss first progression clear 在 M4 不额外增加 Gold、Cultivation、Profession EXP，也不实现 Boss Core、First Kill Epic+ 或其他 Boss 特殊 Loot。

---

## 7. BattleRewardResolver

新增纯奖励解析服务：`BattleRewardResolver`。

输入至少包含：

```text
stage
enemy_type_id
first_progression_clear
profession_id_snapshot
```

输出 Reward Grant 至少包含：

```text
character_exp
cultivation
gold
profession_exp
boss_first_clear_exp_bonus
```

BattleRewardResolver：

- 不修改 CharacterState
- 不修改 ResourceWallet
- 不修改 SessionState
- 不修改 Equipment
- 不访问 UI
- 不消耗 RNG
- 必须 deterministic

---

## 8. CharacterProgressionService

新增 `CharacterProgressionService`，作为正式 runtime 战斗成长 mutation gateway。

职责：

- Character EXP
- Character Level Up
- 连续多级升级
- Foundation growth
- Lv.100 overflow
- Cultivation
- Profession EXP
- Profession Level Up
- Profession cap
- Profession milestone crossing

必须复用 `ProgressionMath` 与正式 Balance 配置，不得复制第二套升级经验公式。

---

## 9. Character EXP 与升级

角色低于 Lv.100 时，`RewardGrant.character_exp` 进入 `current_exp`。

升级需求使用：

`ProgressionMath.exp_to_next_level(level, global_layer)`

一次 Reward Grant 可以连续提升任意数量等级。

每次 Level Up 按正式根基成长增加：

- HP +6
- ATK +1.5
- DEF +0.45

Settlement Result 至少记录：

```text
character_level_before
character_level_after
character_levels_gained
character_exp_before
character_exp_after
```

---

## 10. Lv.100 EXP Overflow

角色达到当前境界层 Lv.100 后不继续升级。

达到 Lv.100 后本次奖励剩余 EXP 按：

```text
overflow_exp_to_cultivation_rate = 0.7
```

转换为修为，采用：

```text
floor(remaining_exp × 0.7)
```

Lv.100 正式 runtime 状态：

```text
current_exp = 0
```

之后获得的全部 Character EXP 继续按相同比例转换；未转换的 30% 不保留。

---

## 11. Cultivation

本场最终修为增加：

```text
Stage Cultivation Reward
+
EXP Overflow Converted Cultivation
```

Settlement Result 区分：

```text
base_cultivation_reward
overflow_cultivation
total_cultivation_gained
```

M4 只累积修为，不执行突破。

---

## 12. ResourceWallet

新增独立 `ResourceWallet`。

M4 第一版至少持有：

```text
gold
```

Gold 不进入 CharacterState。

CharacterState 继续负责角色自身成长；ResourceWallet 负责玩家经济资源。

M4 不提前加入 Equipment Essence 或 Boss Core，但结构必须允许未来扩展。

ResourceWallet 必须：

- 与 SceneTree 解耦
- 提供稳定 mutation API
- 提供 dictionary snapshot
- Gold 不得小于 0

M4 暂不实现 Gold 消耗。

---

## 13. Profession EXP 与独立进度

每个 Profession 独立保存：

```text
level
exp
```

切换职业不删除旧职业进度。

Profession EXP 必须发给 **encounter 开始时的 profession snapshot**，而不是战斗结束时当前 `CharacterState.profession_id`。

Encounter metadata 至少增加：

```text
profession_id_snapshot
profession_level_snapshot
```

例如一场战斗开始时是 Warrior，战斗过程中 CharacterState 切到 Mage，则该场胜利 Profession EXP 仍发给 Warrior；Mage 从下一 encounter 开始参战后才获得之后的 Profession EXP。

---

## 14. 非当前职业进度写入

M4 不得通过“切换到旧职业 → 加经验 → 切回”的方式修改 snapshot profession。

CharacterState 必须提供正式能力：

- 查询指定 profession progression
- 更新指定 profession progression

且不改变 active profession。

如果目标 profession 正好是当前 active profession，则 `profession_level / profession_exp` 与 `profession_progress[profession_id]` 必须保持一致。

---

## 15. Profession Level

Alpha v0.1 正式开放 Profession Lv.1～30。

升级需求使用：

`ProgressionMath.profession_exp_to_next(level)`

一次奖励必须支持连续多级 Profession Level Up。

---

## 16. Profession Lv.30 Cap

Profession Lv.30 达到 Alpha cap 后：

- 不继续升级
- `profession_exp = 0`
- 后续 Profession EXP 不 bank
- 不为未来 Lv.31～100 暗中累计

Settlement Result 可以记录 `discarded_profession_exp` 用于 Debug / Balance 分析。

---

## 17. Profession Milestone

M4 负责：

- 正确跨越 milestone level
- 记录 milestone reached
- 当前 StatCalculator 已支持的 modifier 在下一 encounter 生效

例如：

- Warrior Lv.10：HP ×1.05
- Ranger Lv.10：CRIT +2%
- Mage Lv.10：Skill Damage ×1.05

### 17.1 Profession Passive 边界

现有配置还包含 Fighting Spirit、Hunting Rhythm、Mana Surge 等 profession parameter；其中部分 Lv.30 milestone 修改这些参数。

当前 CombatEngine 尚未完整实现这些职业被动本体，因此 M4 不为了职业升级顺手实现三套 Profession Combat Passive。

M4 可以正确记录 Lv.30 milestone reached；依赖尚未实现 passive runtime 的参数变化留给未来 Combat milestone。

---

## 18. BattleRewardSettlementService

新增 `BattleRewardSettlementService`，组合：

```text
BattleRewardResolver
+
CharacterProgressionService
+
ResourceWallet
```

完成一次正式 victory settlement。

### 18.1 Settlement 原子性

一次 settlement 必须全部成功，或完全不修改长期状态。

禁止出现 Character EXP 已增加但 Gold / Profession EXP 未增加之类的部分成功。

正式流程：

```text
Preflight
→ 计算完整 Settlement Plan
→ 校验 Resulting State
→ Commit
```

### 18.2 Settlement Failure

合法 victory 已产生但 settlement 无法完成时，Session 进入 `technical_stop`：

- 不推进 Stage
- 不进入正常下一 encounter
- 不把本次 victory 当 defeat
- 不 revive
- 不增加 Boss failure
- 不留下部分长期成长

`battle_finished` 可以保留为已经发生的战斗事实，但 reward settlement 成功前不得继续 progression。

---

## 19. Session Victory 顺序

M4 后正式 victory 顺序：

```text
CombatEngine finished
↓
drain CombatEvent
↓
CombatResult
↓
append battle_finished
↓
构造 VictoryRewardContext
↓
Reward Settlement
↓
append Reward / Growth Events
↓
处理 Stage Clear / Progression
↓
进入 intermission
↓
下一 encounter
```

`battle_finished` 表示战斗事实结束；`reward_settled` 表示该 victory 的长期成长已经正式提交。

---

## 20. M4 Session Events

新增稳定 Session event：

```text
reward_settled
character_level_changed
profession_level_changed
profession_milestone_reached
```

`reward_settled` payload 至少包含：

```text
battle_serial
stage_number
profession_id
character_exp_gained
cultivation_gained
gold_gained
profession_exp_gained
boss_first_clear_bonus
character_level_before
character_level_after
profession_level_before
profession_level_after
```

Event 只用于 UI、Debug、测试以及未来 telemetry / save boundary，不决定成长结果。

---

## 21. Last Reward Snapshot

BattleSessionState 可以保存：

```text
last_reward_settlement
```

用于 Main UI 读取最近一次成功 settlement。

它不是长期玩家资源真相源；长期状态仍来自 CharacterState、ResourceWallet 与 profession progression。

---

## 22. RNG

M4 Reward / Progression 完全 deterministic。

不实现 EXP / Gold / Cultivation / Profession EXP 随机浮动，也不新增 Reward RNG stream。

Reward Settlement 不得调用 RNG API。

现有 Session / Combat / Loot RNG 继续保持隔离。

---

## 23. 与 M3 Loot 的边界

M3 Loot 链路继续保持：

```text
battle_finished
→ SessionLootBridge
→ LootGenerator
→ LootInventoryCollector
```

M4 Growth Reward 不合并进 Loot 系统。

Growth 必须在下一 encounter 前同步生效；Equipment Loot 使用独立 RNG，且新掉落装备不会自动穿戴，因此无需阻塞下一 encounter snapshot。

两个系统共享 victory fact，但职责保持独立。

---

## 24. UI

M4 不重做 Main Scene，只补足最小成长反馈。

正式玩家区域至少展示：

- Character Level
- Character EXP / Next Level
- Realm / Layer
- Cultivation / Requirement
- Profession Name
- Profession Level
- Profession EXP / Next Level
- Gold
- Battle Power
- Last Reward

Lv.100 显示 `角色经验：MAX`，并可提示战斗经验按 70% 转修为。

Profession Lv.30 显示 `职业经验：MAX`。

最近奖励示例：

```text
经验 +88
修为 +1
金币 +17
战士经验 +5
```

连续升级使用聚合反馈：

```text
角色升级：Lv.12 → Lv.15（+3）
战士升级：Lv.9 → Lv.10
职业里程碑：最大生命 +5%
```

UI 不参与 settlement。

---

## 25. Save / Offline 边界

M4 不实现 Save / Load，也不实现 Offline。

但 M4 新增长期状态对象必须与 SceneTree 解耦。

未来 Save 至少需要持久化：

```text
CharacterState
ResourceWallet
profession_progress
```

未来 Offline 可以复用 Reward / Progression 服务进行快速或批量结算，不逐帧模拟离线 CombatEngine。

---

## 26. M4 实施拆分

### M4-01 — Reward 数据契约

- `profession_exp_reward`
- 50 Stage 数据
- Reward Policy
- Boss First Clear EXP Multiplier
- Validator
- Reward Context / Result model

本阶段不接 runtime。

### M4-02 — Character Growth

- CharacterProgressionService
- Character EXP
- 多级升级
- Foundation Growth
- Lv.100 Overflow
- Cultivation

### M4-03 — Profession Growth + ResourceWallet

- ResourceWallet / Gold
- 指定 Profession progression mutation
- Profession EXP
- 多级 Profession Level Up
- Lv.30 cap
- Milestone crossing

不实现 Profession Combat Passive。

### M4-04 — Reward Settlement

- BattleRewardResolver
- BattleRewardSettlementService
- Atomic Settlement
- RewardSettlementResult
- Failure Contract

### M4-05 — Session Integration

M4 核心 runtime integration：

- Encounter Profession Snapshot
- First Progression Clear Context
- Synchronous Victory Settlement
- Settlement technical stop
- Reward Session Event
- Growth Session Event
- Next Encounter Snapshot
- Large-delta correctness

不得扩大 CombatEngine reward responsibility。

### M4-06 — Main UI

- Character EXP
- Cultivation
- Profession Level
- Profession EXP
- Gold
- Last Reward
- Level Up / Milestone Feedback

不重做 Alpha Main UI。

### M4-07 — Finalization

- M4 完整回归
- Deterministic tests
- Large delta
- FPS independence
- Snapshot isolation
- Profession switching reward ownership
- M3 Loot isolation
- Main smoke
- M4 final review

---

## 27. 验证与 Review 分级

M4 开始采用风险分级验证，不要求每一个小改动机械执行完整审计和全量回归。

### 27.1 低风险改动

例如：

- UI 文案
- Label 尺寸
- Margin
- 展示顺序
- 非规则 Tooltip
- 普通 Debug 展示

只执行直接相关验证 / 必要 smoke，不要求完整 M0～M4 回归。

### 27.2 中风险改动

例如：

- Reward Result 字段
- Validator
- Progression Service 局部算法
- ResourceWallet

执行相关 Unit Tests + 必要 Integration Tests。

### 27.3 高风险改动

例如：

- BattleSessionController
- Encounter Transition
- Settlement Timing
- CombatState Snapshot
- Profession Snapshot
- RNG Boundary
- Atomic Settlement
- Large Delta

执行对应确定性和跨系统回归。

### 27.4 Milestone Finalization

M4-07 执行正式完整回归。

原则：**验证成本与修改风险匹配，不把完整审计 / 全量回归当作所有小修改的固定仪式。**

---

## 28. M4 最终验收

M4 最终至少证明：

1. Normal victory 正确获得四类奖励。
2. Elite victory 正确读取 Stage 已物化奖励。
3. Boss victory 正确读取 Stage 已物化奖励。
4. Boss first progression clear Character EXP 正确 +100%。
5. 重复 Boss 不重复获得 first-clear Bonus。
6. Defeat 奖励为 0。
7. Timeout 奖励为 0。
8. 单笔 Character EXP 可连续升级。
9. Foundation 每级正确累计。
10. Lv.100 overflow 按 70% floor 转 Cultivation。
11. Cultivation 正确累积。
12. Gold 正确进入 ResourceWallet。
13. Profession EXP 发给 encounter snapshot Profession。
14. 战斗中切职业不会改变当前场职业经验归属。
15. Profession EXP 可连续升级。
16. Profession Lv.30 后不继续累计 EXP。
17. 当前已支持的 milestone modifier 从下一 encounter 生效。
18. 当前 CombatState 不因 settlement 反向改变。
19. 下一 encounter 读取结算后的 CharacterState。
20. Large delta 中 Battle A 成长能影响随后创建的 Battle B。
21. 10 / 30 / 60 FPS 结果一致。
22. Reward 系统消耗 0 RNG。
23. Session / Combat / Loot RNG 隔离保持不变。
24. M3 Loot 仍仅 victory 产生。
25. Boss First Clear EXP Bonus 不修改 M3 Loot 规则。
26. Settlement failure 不产生部分长期状态。
27. Settlement failure 不推进 Stage。
28. UI 正确显示 EXP / Cultivation / Profession EXP / Gold。
29. 多级升级 UI 聚合反馈。
30. M0～M3 已批准核心行为无回归。

---

## 29. M4 完成定义

M4 完成后，Alpha 正式 runtime 闭环应达到：

```text
自动战斗
→ 战斗胜利
→ 战斗奖励
→ Character EXP
→ Profession EXP
→ Cultivation
→ Gold
→ Character / Profession Level Up
→ Foundation / Milestone Growth
→ Loot
→ UI Feedback
→ 装备处理
→ 下一 Encounter
→ 使用新的成长与装备状态继续战斗
```

M4 完成不代表 Alpha v0.1 全部完成。境界突破、装备强化、自动分解、Save / Load、Offline、Boss Mechanics、Legendary Rule Affix、Office Mode 等继续留给后续里程碑。
