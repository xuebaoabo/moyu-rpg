# Project Status

## 当前阶段

- 项目：摸鱼修炼录 / Moyu RPG
- 当前里程碑：M4 — 战斗奖励与角色成长闭环
- 状态：Completed / Approved
- 正式规格：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- GitHub Issue：#5 `M4: 战斗奖励与角色成长闭环` — Closed / completed
- M4 最终实现 checkpoint：`77956446e39bebb40473f48261e6c8a5f506d2ce`
- M4 最终测试基线：Godot 4.7.2 / 44 suites / 6878 assertions / 0 failures

## 已完成

- M0：Completed / Approved / merged
- M1：Completed / Approved / merged
- M2：Completed / Approved / Frozen
- M3：Completed / Approved / merged
- M4：Completed / Approved / merged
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

## M4 完成结论

M4 正式成长闭环已完成并通过最终 Review：

`战斗胜利 → Character EXP / Cultivation / Gold / Profession EXP → Character / Profession Growth → Foundation / Milestone → UI Feedback → 下一 encounter 使用新的成长状态`

关键边界保持成立：

- CombatEngine 不承担 Reward / Progression。
- Victory Growth 在 encounter boundary 同步 settlement。
- Settlement 原子化，失败进入 technical stop 且不推进 Stage。
- Profession EXP 归属 encounter-start profession snapshot。
- Reward / Progression 0 RNG；Session / Combat / Loot RNG 隔离保持。
- M3 Equipment Loot 链保持独立。
- Main UI 只读取长期状态与 settlement snapshot，不参与成长结算。

## 当前下一步

M4 已结束，不继续扩大 M4 范围。

下一里程碑尚未启动。开始下一阶段前，应先完成新的设计 / 范围确认并建立对应正式规格与 GitHub tracking issue；在此之前不要直接实施 M5 或其他未来系统。

## 验证策略

后续继续按风险分级验证：低风险 targeted validation；中风险相关 unit / integration；高风险 Session / snapshot / RNG / atomicity 做确定性与跨系统回归；每个新里程碑 Finalization 再执行完整正式回归与 Main smoke。
