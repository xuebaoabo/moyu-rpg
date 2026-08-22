# Project Status

## 当前阶段

- 项目：摸鱼修炼录 / Moyu RPG
- 当前里程碑：M5 — 境界突破与突破材料闭环
- 状态：M5 Completed / Approved / merged
- 正式规格：`docs/M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md`
- GitHub Issue：#6 `M5: 境界突破与突破材料闭环` — Closed / completed
- GDD 当前结构基线：v0.1.4
- 数值基线：`docs/BALANCE_V0.1.1.md`
- M5 架构 / 产品决策：`docs/DECISIONS.md` D-025～D-028
- M5 最终实现 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`
- M5 最终完整测试基线：Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures
- M5 正式 acceptance：38 / 38 PASS

## 已完成里程碑

- M0：Completed / Approved / merged
- M1：Completed / Approved / merged
- M2：Completed / Approved / Frozen
- M3：Completed / Approved / merged
- M4：Completed / Approved / merged
- M5：Completed / Approved / merged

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

## M5 Design Review 结论

M5 正式主题：**境界突破与突破材料闭环**。

目标闭环：

`战斗 / M4 成长 → 当前层 Lv.100 + Cultivation → Breakthrough Evaluation → 玩家主动突破 → 小层消费修为 / 大境界消费修为 + Boss Core → global layer 推进 → Lv.1 / EXP reset → 永久成长保留 → 下一 encounter 使用新层状态`

同时接入：

`关键 Boss first progression clear → deterministic Boss Core → ResourceWallet → 大境界突破消费`

已冻结关键规则：

- 小层与大境界突破同属 M5，但分阶段实现。
- 首版突破 deterministic / 0 RNG。
- `global_layer` 是正式境界映射权威，production / Debug 共享 Realm resolver。
- 突破修为是实际消费，超额修为保留。
- 突破不删除 permanent foundation、Profession progression、Equipment 或 Stage progression。
- Boss Core 是 stackable progression material，不属于 M3 Equipment Loot。
- Stage 10 / 20 / 30 Boss first progression clear 分别提供进入炼体 / 聚气 / 筑基所需 Core；映射数据驱动。
- Breakthrough Readiness 是显式条件的派生视图，不新增持久化准备度资源。
- ResourceWallet M5 使用 all-or-nothing resource delta，Gold + Core 不能顺序 mutation 产生半提交。
- active battle 中突破只登记 pending intent；当前 CombatState 不变。
- pending breakthrough 在下一 encounter preflight 前、既有 scheduled / fallback / continue-challenge boundary 之前重新 Evaluate 并提交。
- 正常资格不足只 gameplay reject；内部 transaction 一致性错误才阻止下一 encounter / technical stop。
- M5 不实现装备强化、自动分解、闭关、Offline、Save / Load、Boss mechanics、第二技能、职业专精、Legendary Rule Affix 或套装。

## M5 实施拆分

- M5-01 — Realm / Breakthrough Data Contract：Code Review Approved / merged
  - checkpoint：`698f267893ccc9cf6993af29ebc88e30aff8d1d5`
  - resources / structured major breakthrough / Stage first-clear material schema
  - shared RealmLayerResolver / Debug reuse / ProgressionMath compatibility
  - BalanceRepository / BalanceValidator contract validation
  - 45 suites / 6984 assertions / 0 failures
- M5-02 — Minor Layer Breakthrough：Code Review Approved / merged
  - checkpoint：`afc8c504790d734bf1b14f0b66033d1ed1089518`
  - pure Evaluation / stable blockers / Level + Cultivation Readiness
  - exact resolver-driven minor transition
  - Cultivation spend / excess preservation / Lv.1 + EXP reset
  - long-term state preservation / commit validation / rollback diagnostics
  - 46 suites / 7082 assertions / 0 failures
- M5-03 — Boss Core Reward + ResourceWallet Materials：Code Review Approved / merged
  - checkpoint：`011049254870660a65053ab941ff9c7145ecbdc0`
  - stackable ResourceWallet materials / signed atomic resource delta
  - data-driven Boss first progression clear Core reward
  - repeat Boss no Core / Stage 40-50 no M5 Core
  - Gold + Core settlement atomicity / Character + Profession rollback
  - Session first-clear integration / Reward 0 RNG / M3 Loot isolation preserved
  - 46 suites / 7218 assertions / 0 failures
- M5-04 — Major Realm Breakthrough：Code Review Approved / merged
  - checkpoint：`ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
  - generic minor / major / cap BreakthroughService entry
  - resolver + structured requirement driven major transition
  - dynamic Level + Cultivation + N materials Readiness
  - exact Cultivation / Boss Core spend and unrelated resource preservation
  - CharacterState + ResourceWallet cross-system atomic transaction
  - final validation / rollback / rollback-failure diagnostics
  - 46 suites / 7445 assertions / 0 failures
- M5-05 — Session Boundary Integration：Code Review Approved / merged
  - checkpoint：`ce42b6646f92a5893fae9e276863e03eca9ee1b2`
  - Session breakthrough query / request gateway
  - active battle idempotent pending intent / safe-state immediate commit
  - pending re-evaluation before scheduled / fallback / continue-challenge boundary
  - stable requested / succeeded / rejected events and state snapshots
  - breakthrough technical failure blocks Stage boundary / preflight / new seed
  - 10 / 30 / 60 FPS / same-seed / large-delta / RNG isolation regression
  - 47 suites / 7615 assertions / 0 failures
- M5-06 — Main UI + Debug：Code Review Approved / merged
  - checkpoint：`bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
  - data-driven Realm / Layer / Cultivation / Core / Readiness UI
  - localized blockers / pending / success / rejection / technical / cap feedback
  - formal UI hides breakthrough realm / resource / blocker / technical internal IDs
  - Debug high-layer / Level / EXP / Cultivation / material controls
  - debug-only safe-state progression gateway / shared Realm resolver / atomic Wallet delta
  - 47 suites / 7706 assertions / 0 failures
- M5-07 — Finalization：Code Review Approved / merged
  - checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`
  - M5 acceptance：38 / 38 PASS
  - M2 Session / M3 Equipment & Loot / M4 Reward & Growth regressions PASS
  - 10 / 30 / 60 FPS / same-seed / large-delta PASS
  - Breakthrough / Core grant 0 RNG，Session / Combat / Loot RNG isolation PASS
  - Main production headless smoke PASS
  - 47 suites / 7715 assertions / 0 failures

## M5 最终完成状态

M5 正式闭环已完成并冻结：

`战斗 / M4 成长 → Lv.100 + Cultivation → Breakthrough Evaluation → 玩家主动突破 → 小层消费修为 / 大境界消费修为 + Boss Core → CharacterState 原子推进 global layer → Lv.1 / EXP reset → 永久成长保留 → 下一 encounter 使用新层状态`

Boss Core 闭环同样完成：

`关键 Boss first progression clear → deterministic Boss Core → ResourceWallet → 大境界突破消费`

最终验收确认：

- 38 / 38 M5 acceptance PASS。
- Reward Settlement Gold + Core 原子性、Major Character + Wallet 回滚、pending boundary、technical-stop 语义全部通过。
- 10 / 30 / 60 FPS、same-seed、large-delta、M3 Loot RNG isolation 全部通过。
- 正式 UI 中文显示与 Debug 高层验证入口通过。
- Main production smoke PASS。

## 当前下一步

M5 已 Completed / Approved / merged。当前没有已批准的下一里程碑实现任务。

进入新的开发阶段前，先由 ChatGPT 基于最新 `DECISIONS.md`、`PROJECT_GDD.md`、Balance 与 Alpha 现状完成下一里程碑 Design Review；正式规格、Issue 和实施拆分冻结后，再交给 Codex 开始实现。不得直接把未评审的后续系统当作 M6 开工。

## 验证策略

M5 已冻结。除明确批准的 bugfix / maintenance 外，不重写 M2～M5 已通过的架构边界。下一里程碑继续按风险分级验证，并在其 Finalization 执行完整跨系统回归。