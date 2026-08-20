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

新的 ChatGPT / Codex 会话应先读本文件，然后阅读：

1. `docs/DECISIONS.md`
2. `docs/PROJECT_GDD.md`
3. `docs/BALANCE_V0.1.1.md`
4. `docs/CODEX_GUIDE.md`
5. `docs/CHANGELOG.md`

M1 的历史规格、实施计划和 Review 记录分别保存在：

- `docs/M1_COMBAT_SPEC_V0.1.2.md`
- `docs/M1_IMPLEMENTATION_PLAN_V0.1.2.md`
- GitHub Issue #2：`M1: 敌人与确定性单场自动战斗`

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

## 7. GitHub main 状态

`main` 已包含：

- M0 正式代码、配置、测试与文档
- M1 正式规格与实施计划
- M1 确定性单场战斗代码、配置、测试与 CLI Demo
- M1 Review 整改及最终状态记录

---

## 8. 当前下一步（最重要）

M1 已正式完成。

下一阶段为 M2。

本轮只完成 M1 状态收尾，不开始 M2。

后续新会话应先读取 `docs/PROJECT_STATUS.md`，再开展 M2 设计与实现准备。

在 M2 正式规格和实施计划完成设计定案前，不要自行开始 M2 代码实现。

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
