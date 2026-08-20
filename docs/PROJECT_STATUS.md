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

M2 新会话接手顺序：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
4. `docs/PROJECT_GDD.md`
5. `docs/BALANCE_V0.1.1.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
8. GitHub Issue #3：`M2: 首个可玩竖切与跨战斗 Session`

M1 的历史规格、实施计划和 Review 记录继续保存在 `docs/M1_COMBAT_SPEC_V0.1.2.md`、`docs/M1_IMPLEMENTATION_PLAN_V0.1.2.md` 和已关闭的 GitHub Issue #2。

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

## 4. M1：敌人与确定性单场自动战斗

状态：**Completed / Approved / 已合入 main**

正式提交：

`fb148a7ae44309e91ec64b45b933f94aa912e9ca`

提交信息：

`Implement M1 deterministic single-battle combat`

M1 已包含：

- event-driven deterministic single-battle CombatEngine
- `advance(delta_seconds)` 与 `run_to_completion()` 共用事件调度路径
- 独立 CombatState snapshot、CombatEvent 和 CombatResult
- StageRepository、EnemyFactory、SkillRepository 和可注入 GameRNG
- 战士重斩、游侠连射、法师火球术与灼烧
- CLI Battle Demo
- M0 + M1 自动回归测试

M1 未扩大到 UI、自动推关、连续刷怪、复活、奖励、Loot、装备、存档、离线或 Boss 特殊机制。

---

## 5. M1 最终测试与验证

最终测试基线：

- Godot `4.7.2.stable.official.ed1daf0bf`
- 11 suites
- 1720 assertions
- 0 failures

最终验证：

- Golden Mini Battle 精确通过
- 10 FPS / 30 FPS / 60 FPS / `run_to_completion()` 完整结果与规范化事件序列一致
- same-seed replay 通过
- 三职业第一主动技能通过
- Rapid Shot multi-hit / RNG 规则通过
- Burn 4 ticks / no crit / no RNG / refresh cadence 通过
- snapshot isolation 通过
- 600 秒 timeout 通过
- R1 / R2 / R3 已完成
- ChatGPT M1 第二轮代码 Review：**APPROVED**
- CLI Battle Demo 通过
- `git diff --check` 通过

---

## 6. M1 Review 状态

M1 第一轮 Review 提出的 R1 / R2 / R3 已全部整改并通过自动测试：

- R1：禁止 0 HP 单位开始新战斗
- R2：multi-hit damage packet 受 `max_processed_events` 技术 guard 约束
- R3：t=0 瞬杀使用 `average_dps = 0.0` sentinel

M1 第二轮代码 Review：**APPROVED**

GitHub Issue #2：**Closed / completed**

---

## 7. 当前阶段：M2 Design Complete / Architecture Review

状态：**Design APPROVED / 已合入 main / Issue #3 Open — 等待开工架构 Review；禁止开始 runtime**

M2 正式规格：

`docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`

M2 实施计划：

`docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`

M2 设计目标是首个功能性可玩竖切，包括最小中文 UI、M1 实时接入、跨场 Session、连续推进、复活、Boss fallback、继续挑战、职业切换与 Debug Panel。

当前设计边界：

- CombatEngine 继续只负责单场战斗。
- M2 不发经验、职业经验、金币、修为或 Loot。
- M2 不实现装备、存档、离线、正式 Boss mechanics 或 M3 内容。
- 当前只允许修改 `docs/`，不得创建 runtime、scene、JSON data 或测试代码。

第一轮 Design Review 整改已同步进正式文档：

- R1：Controller 跨 battle bridge CombatEvent，UI 不绑定 per-engine cursor。
- R2：continue challenge 在 encounter 边界应用；active battle 禁止改 current stage；Debug Set Stage 采用无 active battle 才允许的方案 A。
- R3：Encounter 先执行零 RNG pre-flight，再为每个 start attempt 分配不可回滚 / 复用的 seed。
- DebugCharacterBuilder 以 global layer 为权威派生 realm / minor layer；Session history 的 UI 增量消费边界已明确。

ChatGPT M2 Design Review 第二轮结论：**APPROVED**。

M2 正式设计 commit：

`39b62840449f99b930a599b28c290af85955aa73`

GitHub Issue #3：

`https://github.com/xuebaoabo/moyu-rpg/issues/3`

---

## 8. GitHub main 状态

`main` 已包含：

- M0 正式代码、配置、测试与文档
- M1 正式规格与实施计划
- M1 确定性单场战斗代码、配置、测试与 CLI Demo
- M1 Review 整改及最终状态记录
- M2 v0.1.3 正式设计文档已通过 commit `39b62840449f99b930a599b28c290af85955aa73` 合入 `main`
- GitHub Issue #3 已创建并保持 Open，等待开工架构 Review

---

## 9. 当前下一步（最重要）

- M0：**Completed**
- M1：**Completed**
- M2：**Design Completed / Issue #3 Architecture Review**

当前唯一正确流程：

1. M2 Design Review 第二轮已 Approved。
2. M2 正式设计文档已 commit / push 到 `main`。
3. GitHub Issue #3 已创建：`https://github.com/xuebaoabo/moyu-rpg/issues/3`。
4. 下一步只进行 Issue #3 开工同步、M0 + M1 baseline 回归与架构 Review。
5. Issue #3 / 开工架构 Review 通过后，才允许开始 M2 runtime。

**当前禁止开始 M2 代码。**

不得创建 `session_runtime.json`、scripts/session、Main Scene、UI、Debug Panel 或 M2 tests；不得开始 M3。

---

## 10. 文档管理纪律

正式流程保持：

**ChatGPT 设计/Review → 正式文档 → Codex 本地实现 → 自动测试 → Review patch → Approved → commit/push**

任何新聊天都不应凭聊天记忆自行重建设计；先读取仓库文档和当前 Issue。
