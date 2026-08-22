# Codex / AI 开发规范

本文件约束 Codex、Copilot 和其他 AI 工具对本仓库进行代码开发时的行为。

## 1. 真相源优先级

结构与产品方向：

1. `docs/DECISIONS.md`
2. 当前里程碑的最新正式规格（M4：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`）
3. `docs/PROJECT_GDD.md`

当前正式数值：

4. 最新版本的 `docs/BALANCE_*.md`
5. `docs/CHANGELOG.md`
6. 当前代码与数据文件
7. 聊天中的临时描述

当前里程碑规格只在其明确覆盖的范围内比 GDD 更具体；不属于该规格范围的产品结构仍以 Decisions + GDD 为准。

如果最新 Balance 文件与旧 GDD 的具体数值存在冲突，**仅在数值/成长规则范围内以最新 Balance 为准**；结构性方向以 Decisions + 当前里程碑规格 + GDD 为准。

如果聊天内容与文档冲突，必须先更新文档，再修改代码。

## 2. 当前技术基线

- Godot 4.7.x
- GDScript
- Windows 10/11
- 简体中文第一优先
- 单机优先
- 数据驱动

## 3. 当前正式设计版本与交接状态

- GDD 结构基线：v0.1.3
- 数值基线：v0.1.1
- 当前数值文件：`docs/BALANCE_V0.1.1.md`
- M2 竖切：Completed / Approved / Frozen
- M3 装备闭环：Completed / Approved / merged into main
- M3 最终实现 checkpoint：`724bd6880c66353ff9e9c3c6315e450ce80ecbad`
- M3 最终测试基线：Godot 4.7.2 / 37 suites / 6024 assertions / 0 failures
- M4：战斗奖励与角色成长闭环
- M4 正式规格：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- M4 状态：**Implementation In Progress**
- M4 架构决策：`docs/DECISIONS.md` D-020～D-024
- M4 跟踪：GitHub Issue #5
- M4-01：Review Approved / merged，checkpoint `b5c054be303675e2d453460d7907a6c52230e327`
- M4-02：Review Approved / merged，checkpoint `204d5e27da4d04dd3fe9ef79f52cc726b96de0a7`
- 当前阶段：**M4-03 — Profession Growth + ResourceWallet**

新 ChatGPT / Codex 接手及继续 M4 前必须依次阅读：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
4. `docs/PROJECT_GDD.md`
5. `docs/BALANCE_V0.1.1.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`
8. GitHub Issue #5

需要核对历史实现边界时再读取 M3/M2 历史规格。

## 4. 目录约定

```text
scenes/
  main/
  battle/
  character/
  ui/

scripts/
  core/
  combat/
  session/
  main/
  ui/
  debug/
  character/
  equipment/
  profession/
  cultivation/
  loot/
  offline/
  save/

data/
  balance/

assets/
  icons/
  sprites/
  fonts/

tests/

tools/

docs/
```

## 5. 架构硬规则

- 战斗逻辑不得依赖动画帧。
- CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落或 UI。
- M2/M4 跨战斗逻辑属于 BattleSessionController / application layer，不得塞回 CombatEngine。
- BattleSessionController 与 BattleSessionState 必须可脱离 SceneTree / UI 做单元测试。
- Session `advance(delta)` 必须跨 battle / intermission / revive 边界消费 leftover delta，结果不得依赖 FPS。
- 战斗开始时使用独立 CombatState 快照；运行中的战斗不得直接引用可变 CharacterState 作为实时真相源。
- UI 只消费稳定事件 / snapshot，不决定伤害、胜负、推关或成长结算。
- Combat RNG、Session RNG 与 Loot/Affix RNG 必须使用独立随机流。
- M4 Reward / Progression 完全 deterministic，不新增 Reward RNG。
- CombatResult timeout 在 Session 中一律进入 technical stop，不得解释成 gameplay defeat。
- M4 合法 victory 的成长必须在当前 encounter 结束、下一 encounter preflight 之前同步 settlement。
- M4 当前 CombatState 不受 settlement 反向修改；下一 encounter 读取 settlement 后的长期状态。
- M4 Reward Settlement 必须原子化；失败进入 technical stop 且不推进 Stage。
- M4 Profession EXP 必须归属 encounter 开始时的 profession snapshot。
- M4 Gold 使用独立 `ResourceWallet`，不得塞入 CharacterState。
- M3 Equipment Loot 链保持独立，不得改变 Loot RNG 序列。
- 角色等级永久根基与职业战斗修正分开存储、分开计算。
- 境界层突破不得删除已获得的永久根基属性。

## 6. 数值实现规则

必须配置化/数据化的内容包括：角色/职业经验、修为需求、Stage 奖励、Boss first progression clear Character EXP policy、战斗参数、技能、装备与掉落规则。

StageRepository 返回的 materialized Stage 数据是 runtime 关卡奖励真相源。M4 不得在运行时再次套用 Normal / Elite / Boss EXP / Gold / Cultivation multiplier。

## 7. M1 战斗运行时硬约束

- 普攻第一发在 `1 / APS`，不是 t=0。
- M1 第一主动技能在 t=0 Ready 并自动释放。
- 技能和普通攻击是独立计时器。
- 同时间戳顺序：DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期。
- 每个伤害 packet 后立即死亡检查。
- 每个允许暴击的实际伤害 packet 恰好消耗一次 combat RNG roll。
- 10/30/60 FPS 与快速模拟必须在同 seed 下得到一致结果。

## 8. M2 Session 与 M4 Reward/Progression 硬约束

- Session phase 至少包含 idle / battle / intermission / revive / technical_stop。
- 每场重新读取长期状态并创建新的 CombatState snapshot。
- timeout 不增加 Boss 连败、不改进度、不 revive、不 fallback、不结算 Reward。
- profession 在进行中的 Boss battle 禁止切换；normal / elite 可切，但只从下一场 snapshot 生效。
- M4 encounter metadata 必须保留 profession snapshot。
- M4 victory 顺序：battle finished → synchronous reward settlement → reward/growth events → stage progression → intermission → next encounter。
- BattleSessionController 只编排注入的 settlement service，不复制 Reward / Progression 领域逻辑。
- MainController 不得在 `Session.advance()` 返回后补发成长奖励。

## 9. M4 Reward / Progression 专项规则

- `BattleRewardResolver` 只解析奖励，不修改长期状态。
- `CharacterProgressionService` 是正式角色/职业成长 mutation gateway，复用 `ProgressionMath`。
- Character EXP 支持连续多级；Lv.maximum 后剩余 EXP 按配置比例 `floor` 转 Cultivation，max level `current_exp = 0`。
- Cultivation 在 M4 只累积，不自动突破。
- `ResourceWallet` M4 第一版只接入 Gold。
- Profession Alpha 只实现 Lv.1～30；Lv.30 `profession_exp = 0`，后续经验不 bank。
- Profession EXP 修改指定 profession progression，不得通过临时切换 active profession 实现。
- 当前 StatCalculator 已支持的 milestone modifier 从下一 encounter 自然生效；不实现 Fighting Spirit / Hunting Rhythm / Mana Surge 被动本体。
- Boss first progression clear 在 M4 只实现 Character EXP +100%。
- Save / Load、Offline 不在 M4 实现。

## 10. 代码质量要求

- 单个脚本职责清晰，避免 God Object。
- 核心公式复用正式配置/纯函数，不复制第二套算法。
- 重要常量不散落魔法数字。
- 返回 snapshot / dictionary 时避免泄漏可变内部状态。
- 新增 mutation service 要考虑失败时不留下部分长期状态。
- 中文 UI 文案与内部 key 分离。

## 11. 当前开发顺序

已完成：M0、M1、M2、M3、M4 Design、M4-01、M4-02。

当前：**M4-03 — Profession Growth + ResourceWallet**。

M4-03 Review Approved 前不得提前实现 M4-04～M4-07。

## 12. 每次代码改动前

1. 阅读相关 Decision、M4 Spec、Issue #5 和当前子阶段范围。
2. 检查相关现有数据结构和测试。
3. 判断是否改变正式设计；若改变则先回到 Design 侧。
4. 按风险确定验证范围。

## 13. 验证分级

- 低风险 UI / 文案 / 布局：targeted validation / 必要 smoke。
- 中风险数据与领域逻辑：相关 unit + 必要 integration。
- 高风险 Session / snapshot / RNG / settlement timing：确定性与跨系统回归；涉及 Session 时检查 FPS / large-delta。
- M4-07：完整正式回归与最终 Review。
- 所有代码改动检查 `git diff --check`。

## 14. 禁止事项

- 不得借 M4 重写已批准的 M2/M3 边界。
- 不得让 CombatEngine 负责 Reward / Progression。
- 不得让 MainController 事后补发 encounter-boundary 成长。
- 不得为 M4 Reward 新增或复用 RNG。
- 不得未经文档批准重写核心公式。
- 不得把完整回归当作每个小改动的固定仪式。

## 15. ChatGPT → Codex 工作流、提示词与推理档位

项目默认：**ChatGPT 负责设计 / 拆解 / 风险判断 / Review，Codex 负责实现与验证。**

### 15.1 提示词原则

提示词默认 **精准、够用、不重复**：保留会影响实现正确性的目标、范围、硬边界、关键算法/契约、测试与汇报项；正式 Spec/Decision/Issue 已写清的背景不重复大段抄写。精简不能牺牲准确性，高风险或易误解边界保留必要细节。

### 15.2 high

默认使用 **high**：设计和拆解已明确，Codex 主要按方案落地。典型包括数据模型、Repository、Validator、领域 Service、UI 局部实现、常规测试与明确方案的跨文件修改。

### 15.3 xhigh

当 Codex 需要承担明显更多跨系统推理、架构判断或根因分析时使用 **xhigh**，例如复杂 Session/snapshot/RNG/atomicity 交织、复杂跨系统 bug、大型重构、重 Code Review。M4-05 属于开始前应重新评估、可能使用 xhigh 的阶段。

### 15.4 max

**max 仅用于少数最高复杂度任务**：xhigh 仍无法稳定解决的复杂问题、仓库级高约束重构、极复杂跨系统根因分析或关键最终审查中的重疑点。不要仅因为任务重要就使用 max。

### 15.5 选择责任

用户无需每次询问。ChatGPT 默认 high；需要 xhigh/max 时，在给 Codex 提示词前主动说明原因。目标是在保证正确性的前提下控制额度与执行成本。
