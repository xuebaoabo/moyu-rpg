# Project Status

## 当前阶段

- 项目：摸鱼修炼录 / Moyu RPG
- 当前里程碑：M6 — 装备精华、分解与槽位强化闭环
- 状态：M6 Design Review Approved / Final；runtime 尚未开始实现
- 正式规格：`docs/M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md`
- GitHub Issue：#7 `M6: 装备精华、分解与槽位强化闭环` — Open
- GDD 当前结构基线：v0.1.5
- 数值基线：`docs/BALANCE_V0.1.1.md`
- M6 架构 / 产品决策：`docs/DECISIONS.md` D-029～D-032
- M5 最终实现 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`
- 当前完整测试基线：Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures（M5 final；M6 尚未实现）
- M6 正式最低 acceptance：50 项

## 已完成里程碑

- M0：Completed / Approved / merged
- M1：Completed / Approved / merged
- M2：Completed / Approved / Frozen
- M3：Completed / Approved / merged
- M4：Completed / Approved / merged
- M5：Completed / Approved / merged
- M6：Design Review Approved / Final；implementation not started

### M4 最终完成状态

- M4-01 — Reward 数据契约：Review Approved / merged
  - checkpoint：`b5c054be303675e2d453460d7907a6c52230e327`
  - 38 suites / 6178 assertions / 0 failures
- M4-02 — Character Growth：Review Approved / merged
  - checkpoint：`204d5e27da4d04dd3fe9ef79f52cc726b96de0a7`
  - Character EXP / multi-level / Foundation / Lv.maximum overflow → Cultivation
  - 39 suites / 6335 assertions / 0 failures
- M4-03 — Profession Growth + ResourceWallet：Review Approved / merged
  - checkpoint：`1fc1dd9b22aef0e14e42eaef3c1bedd2f8c9460e`
  - Profession EXP / multi-level / Lv.30 cap / milestone / ResourceWallet
  - 41 suites / 6470 assertions / 0 failures
- M4-04 — Reward Settlement：Review Approved / merged
  - checkpoint：`15d171d7e1d330d1825d7e946d73312ca11975e8`
  - BattleRewardResolver / BattleRewardSettlementService / RewardSettlementResult
  - Character / Profession preview + Wallet preflight
  - 跨 Character / Profession / Wallet 原子 settlement 与 rollback
  - 43 suites / 6641 assertions / 0 failures
- M4-05 — Session Integration：Review Approved / merged
  - checkpoint：`394751ac65146b94782736bcad4b4b7d425ec6b6`
  - synchronous victory settlement / encounter profession snapshot
  - settlement failure → technical stop
  - next encounter re-snapshot / large-delta / FPS / same-seed
  - Reward 0 RNG / M3 Loot isolation
  - 44 suites / 6818 assertions / 0 failures
- M4-06 — Main UI：Review Approved / merged
  - checkpoint：`6ec1705af4359bd6dbe5bbd7ff054d9e918c7c65`
  - Character / Profession EXP requirement、Cultivation requirement、Gold
  - Last Reward / aggregated Growth Feedback / MAX display
  - M4 technical-stop 中文文案
  - 44 suites / 6863 assertions / 0 failures
- M4-07 — Finalization：Review Approved / merged
  - checkpoint：`77956446e39bebb40473f48261e6c8a5f506d2ce`
  - 30 / 30 M4 acceptance PASS
  - deterministic / 10-30-60 FPS / same-seed / large-delta PASS
  - snapshot / profession ownership / settlement atomicity PASS
  - Reward 0 RNG / M3 Loot isolation / Main production smoke PASS
  - 44 suites / 6878 assertions / 0 failures

M4 正式成长闭环：

`战斗胜利 → Character EXP / Cultivation / Gold / Profession EXP → Character / Profession Growth → Foundation / Milestone → UI Feedback → 下一 encounter 使用新的成长状态`

M4 已冻结，不因后续里程碑重写 CombatEngine、Reward timing、Profession snapshot 或 M3 Equipment Loot 边界。

## M5 最终完成状态

M5 正式主题：**境界突破与突破材料闭环**。

正式闭环：

`战斗 / M4 成长 → Lv.100 + Cultivation → Breakthrough Evaluation → 玩家主动突破 → 小层消费修为 / 大境界消费修为 + Boss Core → CharacterState 原子推进 global layer → Lv.1 / EXP reset → 永久成长保留 → 下一 encounter 使用新层状态`

Boss Core 闭环：

`关键 Boss first progression clear → deterministic Boss Core → ResourceWallet → 大境界突破消费`

M5-01～M5-07 已全部 Code Review Approved / merged：

- M5-01 checkpoint：`698f267893ccc9cf6993af29ebc88e30aff8d1d5`
- M5-02 checkpoint：`afc8c504790d734bf1b14f0b66033d1ed1089518`
- M5-03 checkpoint：`011049254870660a65053ab941ff9c7145ecbdc0`
- M5-04 checkpoint：`ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
- M5-05 checkpoint：`ce42b6646f92a5893fae9e276863e03eca9ee1b2`
- M5-06 checkpoint：`bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- M5-07 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`

最终验收：

- 38 / 38 M5 acceptance PASS。
- Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures。
- Reward Settlement Gold + Core 原子性、Major Character + Wallet 回滚、pending boundary、technical-stop 语义全部通过。
- 10 / 30 / 60 FPS、same-seed、large-delta、M3 Loot RNG isolation 全部通过。
- 正式 UI 中文显示与 Debug 高层验证入口通过。
- Main production smoke PASS。

## M6 Design Review 结论

M6 正式主题：**装备精华、分解与槽位强化闭环**。

目标闭环：

`战斗掉落 → Inventory → 手动分解 / 安全自动分解 → Equipment Essence → Gold + Equipment Essence → 槽位永久强化 → 装备主属性提高 → 下一 encounter 使用强化后属性 → 更高效战斗与后续掉落`

已冻结关键规则：

- Equipment Essence 使用既有 ResourceWallet，不新增独立 EssenceWallet。
- Common / Rare / Epic / Legendary 分解收益分别为 1 / 3 / 12 / 50 Equipment Essence，数据驱动。
- 手动分解在基础 Inventory 管理层可用；Epic / Legendary UI 二次确认。
- Batch salvage all-or-nothing；任何失败都必须恢复 Inventory / Wallet，不能部分提交。
- 槽位强化绑定 slot，不绑定 EquipmentInstance。
- M6 正式新增独立 `SlotEnhancementState`；历史 `CharacterState.slot_enhancement_levels` 只保留为 legacy placeholder，不作为 production truth，也不做双向同步。
- 强化 +0～+50；每级 main stat +2%，每 +10 额外 +5%。
- `GoldCost = floor(100 × 1.18^N)`；`EssenceCost = ceil(2 × 1.12^N)`，N 为当前等级。
- 100% 成功、0 RNG、无失败 / 掉级 / 碎装。
- SlotEnhanceMultiplier 只放大 Equipment main_stats，不放大 ordinary affix。
- Gold + Essence + SlotEnhancementState 必须原子提交。
- active battle 可进行强化，但当前 CombatState 不变，下一 encounter 生效。
- 炼体境正式解锁 `slot_enhancement` 与 `auto_salvage`；通过统一数据驱动 Feature Unlock Resolver 判定。
- Auto Salvage V1 仅处理本次新掉落、确定被当前同槽装备支配的 Common。
- Rare / Epic / Legendary 在 M6 V1 永不自动分解。
- Auto Salvage 必须位于完整 Loot 生成并进入 Inventory 之后，不改变 LootGenerator / EquipmentGenerator RNG consumption。
- 自动分解失败时装备保留、Essence 不增加，不回滚已合法完成的 battle reward / loot / stage progression。
- M6 不实现 Save / Load、Offline、完整智能推荐、Boss mechanics、第二技能、职业专精、Legendary Rule Affix、套装等后续系统。

## M6 实施拆分

- M6-01 — Equipment Progression Data Contract
- M6-02 — Manual Salvage + Equipment Essence
- M6-03 — Slot Enhancement Transaction
- M6-04 — Stats / Comparison / Encounter Integration
- M6-05 — Safe Auto Salvage V1
- M6-06 — Main UI + Debug
- M6-07 — Finalization

完整范围、错误语义、事务规则与 50 项最低 acceptance 以 `docs/M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md` 为准。

## 当前下一步

M6 Design Review 已 Approved / Final，Issue #7 已建立，`PROJECT_GDD.md` v0.1.5、`DECISIONS.md` D-029～D-032 与 `CHANGELOG.md` 已完成同步；**M6 runtime 尚未开始实现**。

下一步为 **M6-01 — Equipment Progression Data Contract**。应先向 Codex 下发只覆盖 M6-01 的 implementation prompt，完成实现、测试与 Review 后再进入 M6-02，不提前实现后续子阶段。

## 验证策略

M2～M5 已冻结。M6 继续遵守 D-024 风险分级：低风险 UI 改动针对性验证；中风险领域逻辑执行 unit / integration；Inventory ownership、Wallet + SlotEnhancement 原子事务、Stat Aggregator、next-encounter snapshot 与 Loot RNG isolation 等高风险边界执行跨系统回归；M6-07 Finalization 再执行完整 M2～M6 正式回归。