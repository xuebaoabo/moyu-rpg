# 《摸鱼修炼录》项目状态入口

**最后更新：2026-08-20（Asia/Singapore）**  
**用途：新 ChatGPT 会话、Codex 会话和人工接手时的项目入口页**

> 本文件用于快速说明“项目现在做到哪里、下一步做什么”。
> 正式设计仍以 `DECISIONS.md`、当前里程碑规格、`PROJECT_GDD.md`、最新 `BALANCE_*.md` 和 `CHANGELOG.md` 为准。

---

## 1. 项目与仓库

- 项目：《摸鱼修炼录 / Moyu RPG》
- 仓库：`xuebaoabo/moyu-rpg`
- 技术：Godot 4.7.x + GDScript
- 平台：Windows 10/11
- 核心方向：适合上班摸鱼的长线单机 RPG；自动战斗、装备 Build、职业成长、等级/修炼和战斗力增长是核心。
- GitHub 仓库是跨聊天、跨工具的持久真相源；聊天本身不是正式项目状态存储。

---

## 2. 新会话接手顺序

新的 ChatGPT / Codex 会话应先读本文件，然后按当前阶段阅读：

1. `docs/DECISIONS.md`
2. `docs/M1_COMBAT_SPEC_V0.1.2.md`
3. `docs/PROJECT_GDD.md`
4. `docs/BALANCE_V0.1.1.md`
5. `docs/CODEX_GUIDE.md`
6. `docs/M1_IMPLEMENTATION_PLAN_V0.1.2.md`
7. GitHub Issue #2：`M1: 敌人与确定性单场自动战斗`

若本文件与正式设计文档冲突，以正式设计文档为准；本文件只负责状态导航。

---

## 3. 已完成

### M0：数据配置、角色根基与纯公式层

状态：**Completed / Approved / 已合入 main**

正式提交：

`e669047e3b6afc4bd2291c0edddfd2c45f7489e8`

提交信息：

`Implement M0 core data and math foundation`

M0 已包含：

- Balance 数据配置和校验
- CharacterState / StatCalculator
- ProgressionMath
- CombatMath
- 角色永久 foundation 与职业即时修正解耦
- 50 关运行时配置
- 自动测试

M0 最终基线测试：

- 6 suites
- 699 assertions
- 0 failures

GitHub Issue #1 已关闭为 completed。

---

## 4. 当前阶段：M1

### M1 正式目标

**敌人与确定性单场自动战斗**

正式规格：

`docs/M1_COMBAT_SPEC_V0.1.2.md`

GitHub Issue：#2

M1 核心架构已经正式确定：

- event-driven simulated timeline
- `advance(delta_seconds)` 与 `run_to_completion()` 共用同一事件调度路径
- 与 UI / FPS / 动画解耦
- 战斗开始时建立独立 player/enemy snapshot
- StageRepository 直接读取 `stages.json`，不重新套公式
- 每场战斗使用独立、可注入 RNG
- 同时间戳有正式固定优先级
- 每个 damage packet 后立即检查死亡
- CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落或离线收益

M1 第一主动技能：

- 战士：重斩
- 游侠：连射
- 法师：火球术 + 灼烧

M1 不包含：UI、自动推关、连续刷怪、5 秒复活、奖励、Loot、装备、存档、离线、Boss 特殊机制、第二技能、职业战斗被动、传奇词条。

---

## 5. GitHub main 与本地 working tree 的区别

### GitHub `main` 当前已包含

- M0 正式代码
- M1 正式设计规格
- M1 实现计划
- M1 相关 DECISIONS / CHANGELOG / CODEX_GUIDE 更新
- Issue #2 及 Review 记录

### 本地 Codex working tree（尚未 push）

根据 2026-08-20 最新开发报告：

- M1-01 ～ M1-08 已在本地实现
- 尚未 commit
- 尚未 push
- 尚未开始 M2
- `m1_review.patch` 已生成并经过 ChatGPT 第一轮代码 Review

因此：**GitHub main 目前看不到最新 M1 运行时代码；不要仅根据 main 判断 M1 代码已经合入。**

---

## 6. M1 本地第一版测试结果

Codex 最新报告：

- Godot 4.7.2
- 11 suites
- 1671 assertions
- 0 failures
- M0 原 699 条基线断言继续保留并全部通过

已验证：

- Golden Mini Battle 精确通过
- 10 FPS / 30 FPS / 60 FPS / `run_to_completion()` 完整结果一致
- same seed 可重放
- 重斩、连射、火球、灼烧行为通过
- 连射中途击杀后停止后续 hit，并停止额外 RNG 消耗
- 灼烧 4 Tick、不暴击、不消耗 RNG
- 灼烧刷新不重置现有 next tick cadence
- DOT 同时间戳优先级正确
- Snapshot isolation 通过
- 600 秒 timeout 通过
- CLI Battle Demo 正常运行

---

## 7. 当前 Review 状态

M1 第一轮代码 Review 结论：

**Changes Requested — 架构通过，但暂时不能 commit。**

需要先修复以下 3 项：

### R1：禁止 0 HP 单位开始新战斗

要求：

- 新战斗玩家 max HP 必须 > 0
- 敌人 max/current HP 必须 > 0
- 非法输入时 `CombatEngine.start_battle()` 返回 false，不产生 `battle_started`
- `stage.hp` 在 BalanceValidator 中必须严格 > 0
- ATK / DEF 仍允许为 0

### R2：`max_processed_events` 必须真正约束 multi-hit 内循环

当前风险：

- 一个 skill cast 可以包含异常巨大的 `hit_count`
- 若 guard 只按 skill event 计数，multi-hit 内循环可以绕开技术安全阀

要求：

- 每个实际执行的 multi-hit packet 也必须受到有界 guard 保护，或采用等价安全机制
- 不新增正式玩法 hit_count 上限
- 正常 3-hit 连射行为和 RNG 规则不得改变
- 未执行 hit 不得继续消耗 RNG

### R3：正式补齐 t=0 瞬杀的 Average DPS 语义

正式定案：

当：

`duration_seconds <= time_epsilon`

则：

`average_dps = 0.0`

这里的 0.0 是“瞬间结束，平均战斗 DPS 无定义”的哨兵值，不代表真实 DPS 为 0。

未来 UI 应显示“瞬杀”，而不是“0 DPS”。

该规则需要同步到：

- `docs/M1_COMBAT_SPEC_V0.1.2.md`
- `docs/PROJECT_GDD.md`
- `docs/CHANGELOG.md`

并补 t=0 lethal fixture 的明确测试。

以上 Review 已记录在 GitHub Issue #2。

---

## 8. 当前下一步（最重要）

**不要开始 M2。**

当前唯一正确流程：

1. 将 Issue #2 最新 Review 要求交给本地 Codex。
2. Codex 修复 R1 / R2 / R3。
3. 跑全部 M0 + M1 tests，必须 0 failures。
4. 验证 Golden Mini Battle 不变。
5. 验证 10/30/60 FPS + `run_to_completion()` 一致性不回归。
6. 运行 CLI Demo。
7. `git diff --check`。
8. 生成完整 `m1_review_v2.patch`。
9. 不 commit、不 push。
10. 将 v2 patch 交给 ChatGPT 做第二轮 Review。
11. 只有 Review Approved 后才允许 commit/push M1。

---

## 9. M1 第一轮 Review 后的非阻塞技术事项

以下不属于本轮整改，不要顺手扩大范围：

- CombatEngine 后续 Buff / Boss / 传奇机制不能继续无限塞进一个文件，需要在对应阶段再拆组件/策略。
- M2 实时 UI 接入前，可考虑提供按 sequence 增量消费 CombatEvent 的接口，避免每帧复制完整历史事件。

---

## 10. 文档管理纪律

正式流程保持：

**ChatGPT 设计/Review → 正式文档 → Codex 本地实现 → 自动测试 → Review patch → Approved → commit/push**

任何新聊天都不应凭聊天记忆自行重建设计；先读取仓库文档和当前 Issue。
