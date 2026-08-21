# 《摸鱼修炼录》项目状态入口

**最后更新：2026-08-21（Asia/Shanghai）**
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

M2 已完成并冻结。开始 M3 前依次读取：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/PROJECT_GDD.md`
4. 未来正式创建并通过 Review 的 M3 规格与实施计划

在 M3 正式文档创建并 Approved 前，不要自行推断装备闭环的实现细节，也不要继续扩大 M2。

M2 历史真相源继续保存在：

- `docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- `docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- GitHub Issue #3：`M2: 首个可玩竖切与跨战斗 Session`

若本文件与正式设计文档冲突，以正式设计文档为准；本文件只负责状态导航。

---

## 3. M0：数据配置、角色根基与纯公式层

状态：**Completed / Approved / merged into main**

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

GitHub Issue #1：**Closed / completed**

---

## 4. M1：敌人与确定性单场自动战斗

状态：**Completed / Approved / merged into main**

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

M1 最终测试：

- Godot `4.7.2.stable.official.ed1daf0bf`
- 11 suites
- 1720 assertions
- 0 failures

M1 Code Review：**APPROVED**

GitHub Issue #2：**Closed / completed**

---

## 5. M2：首个可玩竖切与跨战斗 Session

状态：**Completed / Approved / merged into main**

正式设计：

- M2 spec：`docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- M2 implementation plan：`docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- 设计版本：v0.1.3
- Balance 数值基线：v0.1.1

正式 runtime 提交：

`4fc5ea2ab0ac1a4723253b053041b40046c03529`

完成阶段：

- M2-00：开工同步、文档与 M1 baseline
- M2-01：Session runtime 配置与校验
- M2-02：termination reason 与 CombatEvent 增量读取
- M2-03：BattleSessionState / BattleSessionController、Session RNG、leftover delta 与跨场 bridge
- M2-04：连续推进、intermission、revive、Boss fallback、continue challenge 与 technical stop
- M2-05：正式 Main Scene、最小简体中文 UI 与 Combat log
- M2-06：Profession switching 与 next-battle snapshot
- M2-07：DebugCharacterBuilder、Debug Panel 与 100 / 1000 batch simulation
- M2-08：Session FPS independence、same-seed、Pause / Resume、leftover、bridge 与稳定性测试
- M2-09：最终回归、smoke、文档同步、提交、Push 与 Issue #3 收尾

M2 最终关键能力：

- 无 UI 依赖、可单元测试的 BattleSessionController / BattleSessionState
- 独立 Session RNG 与每场 combat RNG
- 跨 battle CombatEvent stable envelope bridge
- 10 / 30 / 60 FPS deterministic Session
- 连续自动战斗、首次通关、重复刷取、0.5 秒 intermission 与 5 秒 revive
- Boss 三连败 fallback 与 encounter-boundary continue challenge
- timeout technical stop
- 1280 × 720 正式 Main Scene 与简体中文 UI
- Profession switching 与当前场 snapshot isolation
- DebugCharacterBuilder、Debug Panel、固定 Session Seed
- 调用正式 CombatEngine 的 100 / 1000 Batch Simulation

M2 最终测试：

- Godot `4.7.2.stable.official.ed1daf0bf`
- 20 suites
- 4157 assertions
- 0 failures
- M0、M1、M2-01～M2-08 全部 regression 通过
- Session 10 / 30 / 60 FPS 与 same-seed replay 通过
- Headless editor/import、Main Scene headless 与 Windows Main Scene smoke 通过

M2 各轮 Code Review：**APPROVED**

GitHub Issue #3：**Closed / completed**

M2 没有实现奖励、经验、金币、修为收益、Loot、装备、Save、Offline、正式 Boss mechanics 或 M3 内容。

---

## 6. 当前 main 状态

`main` 已包含：

- M0 正式代码、配置、测试与文档
- M1 确定性单场 CombatEngine、技能、CLI Demo 与最终 Review 修正
- M2 v0.1.3 正式设计
- M2-01～M2-09 runtime、Session、Main Scene、UI、Debug 工具、完整测试与最终状态文档

Review patch 只作为本地审查产物，不属于正式提交。

---

## 7. 当前下一阶段

- M0：**Completed**
- M1：**Completed**
- M2：**Completed / Approved / Frozen**
- 下一阶段：**M3：装备闭环设计与实现（尚未开始）**

M3 开始前必须：

1. 读取 `docs/PROJECT_STATUS.md`。
2. 读取 `docs/DECISIONS.md`。
3. 读取 `docs/PROJECT_GDD.md`。
4. 创建并 Review M3 正式规格与实施计划。
5. 规格 Approved 后才开始 M3 runtime。

不要继续修改 M2；如发现 M2 bug，先建立明确问题与 Review 范围，不得借 M3 开工扩大 M2。

---

## 8. 文档管理纪律

正式流程保持：

**ChatGPT 设计/Review → 正式文档 → Codex 本地实现 → 自动测试 → Review patch → Approved → commit/push**

任何新聊天都不应凭聊天记忆自行重建设计；先读取仓库文档和当前里程碑 Issue。
