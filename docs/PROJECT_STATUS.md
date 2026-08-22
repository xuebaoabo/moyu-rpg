# Project Status

## 当前阶段

- 项目：摸鱼修炼录 / Moyu RPG
- 当前里程碑：M4 — 战斗奖励与角色成长闭环
- 状态：Implementation In Progress
- 正式规格：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- GitHub Issue：#5 `M4: 战斗奖励与角色成长闭环`
- 当前实现基线：`394751ac65146b94782736bcad4b4b7d425ec6b6`

## 已完成

- M0：Completed / Approved / merged
- M1：Completed / Approved / merged
- M2：Completed / Approved / Frozen
- M3：Completed / Approved / merged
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

## 当前下一步

开始 **M4-06 — Main UI**。

M4-06 Review Approved 前，不提前实现 M4-07。

M4 继续遵守 `docs/DECISIONS.md` D-020～D-024、M4 正式 Spec 与 Issue #5 的边界。

## M4 后续拆分

- M4-06 — Main UI
- M4-07 — Finalization

## 验证策略

按风险分级验证：低风险做 targeted validation / smoke；中风险做相关 unit / integration；高风险 Session / snapshot / RNG / settlement timing 做确定性与跨系统回归；M4-07 统一完整收口。
