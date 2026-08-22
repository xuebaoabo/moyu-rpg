# 《摸鱼修炼录》项目状态入口

**最后更新：2026-08-22（Asia/Shanghai）**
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

M2 已完成并冻结。M3 装备闭环已完成并进入人工 Alpha playtest 准备阶段。

新会话依次读取：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/PROJECT_GDD.md`
4. `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
5. `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`

M2 历史真相源：

- `docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- `docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- GitHub Issue #3：`M2: 首个可玩竖切与跨战斗 Session`

M3 当前跟踪：

- M3 spec：`docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- M3-07 补充规格：`docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- GitHub Issue #4：`M3: 装备闭环设计与实现`
- M3：Completed / Approved / merged into main
- M3-01～M3-07：Review Approved / merged into main
- M3-06 checkpoint：`06a49a51b34b6b7cacd62862611d97c18141fbc8`
- M3-07 checkpoint：`724bd6880c66353ff9e9c3c6315e450ce80ecbad`
- M3-07 设计基线：`2b4e7095187da0cdbbe337f09208e707bf4e3226`
- 当前下一阶段：人工 Alpha playtest

若本文件与正式设计文档冲突，以正式设计文档为准；本文件只负责状态导航。

---

## 3. M0：数据配置、角色根基与纯公式层

状态：**Completed / Approved / merged into main**

正式提交：

`e669047e3b6afc4bd2291c0edddfd2c45f7489e8`

提交信息：`Implement M0 core data and math foundation`

M0 已包含：

- Balance 数据配置和校验
- CharacterState / StatCalculator
- ProgressionMath
- CombatMath
- 角色永久 foundation 与职业即时修正解耦
- 50 关运行时配置
- 自动测试

M0 最终基线测试：6 suites / 699 assertions / 0 failures。

GitHub Issue #1：**Closed / completed**

---

## 4. M1：敌人与确定性单场自动战斗

状态：**Completed / Approved / merged into main**

正式提交：

`fb148a7ae44309e91ec64b45b933f94aa912e9ca`

提交信息：`Implement M1 deterministic single-battle combat`

M1 已包含：

- event-driven deterministic single-battle CombatEngine
- `advance(delta_seconds)` 与 `run_to_completion()` 共用事件调度路径
- 独立 CombatState snapshot、CombatEvent 和 CombatResult
- StageRepository、EnemyFactory、SkillRepository 和可注入 GameRNG
- 战士重斩、游侠连射、法师火球术与灼烧
- CLI Battle Demo
- M0 + M1 自动回归测试

M1 最终测试：Godot 4.7.2 / 11 suites / 1720 assertions / 0 failures。

M1 Code Review：**APPROVED**

GitHub Issue #2：**Closed / completed**

---

## 5. M2：首个可玩竖切与跨战斗 Session

状态：**Completed / Approved / merged into main / Frozen**

正式设计：

- `docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- `docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- Balance 数值基线：v0.1.1

正式 runtime 提交：

`4fc5ea2ab0ac1a4723253b053041b40046c03529`

M2 最终关键能力：

- 无 UI 依赖、可单元测试的 BattleSessionController / BattleSessionState
- 独立 Session RNG 与每场 combat RNG
- 跨 battle CombatEvent stable envelope bridge
- 10 / 30 / 60 FPS deterministic Session
- 连续自动战斗、首次通关、重复刷取、0.5 秒 intermission 与 5 秒 revive
- Boss 三连败 fallback 与 encounter-boundary continue challenge
- timeout technical stop
- 正式 Main Scene 与简体中文 UI
- Profession switching 与当前场 snapshot isolation
- DebugCharacterBuilder、Debug Panel、固定 Session Seed
- 调用正式 CombatEngine 的 100 / 1000 Batch Simulation

M2 最终测试：Godot 4.7.2 / 20 suites / 4157 assertions / 0 failures。

M2 各轮 Code Review：**APPROVED**

GitHub Issue #3：**Closed / completed**

M2 没有实现奖励、经验、金币、修为收益、Loot、装备、Save、Offline、正式 Boss mechanics 或 M3 内容。

---

## 6. M3：装备闭环

状态：**Completed / Approved / merged into main**

正式设计：

- `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- GitHub Issue #4

M3-01～M3-03 正式 checkpoint：

`a86199dfd380deea383cdf7d39d1fc02a3d3e778`

提交信息：`Implement M3 equipment generation and loot foundation`

该 checkpoint 已进入 `main`，包含：

- M3-01：EquipmentSlot / EquipmentRarity / EquipmentTemplate / EquipmentInstance
- M3-02：EquipmentRepository / AffixRepository / EquipmentMath / EquipmentGenerator
- M3-03：LootRepository / LootGenerator / LootResult / SessionLootBridge
- M3-01～M3-03 自动测试

M3-01～M3-03 正式测试基线：

- 24 suites
- 4940 assertions
- 0 failures
- `git diff --check` 通过

阶段状态：

- M3-01：装备基础数据模型 — **Review Approved / merged into main**
- M3-02：装备生成与 Affix 系统 — **Review Approved / merged into main**
- M3-03：最小 Loot 流程 — **Review Approved / merged into main**
- M3-04：Inventory / EquipmentLoadout / EquipmentManager — **Review Approved / merged into main**
- M3-05：属性计算与战斗接入 — **Review Approved / merged into main**
- M3-06：基础装备 UI + 正式 Main Loot / Inventory runtime 接线 — **Review Approved / merged into main**
- M3-07：Debug、测试与最终回归 — **Code Review Approved / merged into main**

M3-04 Review Approved 内容：

- `EquipmentInventory`
- `EquipmentLoadout`
- `EquipmentManager`
- `LootInventoryCollector`

M3-04 已批准关键规则：

- M3 Inventory 暂时无容量上限。
- 不做 overflow、邮件箱、装备丢弃或自动分解。
- Inventory 只保存未穿戴装备；Loadout 保存已穿戴装备。
- 同一 `instance_id` 不得同时存在于 Inventory 与 Loadout。
- LootResult 批量写入 Inventory 必须先完整校验，禁止部分成功。
- EquipmentManager 是 equip / unequip 的唯一穿戴变更入口。
- 换装采用原子交换；旧装备返回 Inventory，新装备进入 Loadout。
- 卸下装备回到 Inventory。
- M3-04 不修改 CombatEngine / BattleSessionController / CombatState。
- active battle 期间允许修改 Loadout，但当前 CombatState 不变；M3-05 接入后只从下一场 encounter 生效。

M3-04 正式测试基线：

- 28 suites
- 5130 assertions
- 0 failures
- M0、M1、M2、M3-01～M3-04 全部回归通过
- `git diff --check` 通过

M3-05 Review Approved 内容：

- `EquipmentStatAggregator`
- `StatCalculator` equipment contribution
- 15 个正式 ordinary Affix 全部生效
- `CombatState` modifier snapshot
- `CombatEngine` 通用 outgoing modifiers
- `crit_heal` 共享 ICD
- `BattleSessionController` equipment preflight
- next-encounter Loadout snapshot
- Main runtime equipment stat wiring

M3-05 已批准关键规则：

- Legendary Rule Affix 仍未实现；Legendary 装备继续只使用普通 Affix。
- `BattlePower` 继续使用既有正式公式，不纳入 build-only modifier。
- `CharacterState` 不接管新的 `EquipmentLoadout`，历史装备字段暂时保留。
- active battle 换装不改变当前 `CombatState`，只影响下一场 encounter。
- invalid equipment preflight 在 battle seed 分配前失败，不消费 Session RNG。

M3-05 正式测试基线：

- 32 suites
- 5529 assertions
- 0 failures
- M0、M1、M2、M3-01～M3-05 全部回归通过
- `git diff --check` 通过

M3-05 已批准实现 checkpoint：

`b1aef92101adfb615dbb81d6aaef1ffc744be80f`

提交信息：`Implement M3 equipment combat integration`

M3-06 已批准设计基线：

`f1b1c85e9a610b297fd5466856d3fe19057cd03e`

提交信息：`Define M3-06 equipment UI and runtime integration`

M3-06 已批准实现 checkpoint：

`06a49a51b34b6b7cacd62862611d97c18141fbc8`

提交信息：`Implement M3 equipment UI and runtime integration`

M3-06 Review Approved 内容：

- 正式 Main 持有独立 root Loot seed stream，并按 Session advance → SessionLootBridge → LootInventoryCollector → UI refresh 顺序接线。
- production `instance_id` 由 Session event sequence / battle serial / stage / drop index 稳定构造，不新增 RNG 消耗。
- 新增纯 `EquipmentComparisonService`，通过 detached Loadout + `EquipmentStatAggregator` + `StatCalculator` 计算完整 current / preview FinalCombatStats，并复用 `CombatMath.battle_power()`。
- 新增独立覆盖式 `EquipmentPanel`：背包、详情/比较、正式八槽三栏；Inventory 领域顺序不变，UI 使用副本反向展示最新掉落。
- equip / swap / unequip 只调用 `EquipmentManager`；active battle 当前 `CombatState` / `CombatResult` 不变，下一 encounter 读取新 Loadout。
- Loot / comparison / EquipmentManager 错误通过 Main / Panel 可见诊断，不改变 Session technical-stop 职责。

M3-06 正式测试基线：

- 35 suites
- 5873 assertions
- 0 failures
- M0、M1、M2、M3-01～M3-06 全部回归通过
- Main Scene headless smoke 通过
- 既有 10 / 30 / 60 FPS、same-seed replay 与 large-delta 回归通过
- `git diff --check` 通过

M3-07 正式补充规格：

`docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`

M3-07 已批准设计基线：

`2b4e7095187da0cdbbe337f09208e707bf4e3226`

提交信息：`Define M3-07 finalization scope`

M3-07 已批准实现 checkpoint：

`724bd6880c66353ff9e9c3c6315e450ce80ecbad`

提交信息：`Finalize M3 equipment debug and regression`

M3-07 当前状态：**Code Review Approved / merged into main**

M3-07 Code Review Approved 内容：

- 新增独立 `DebugEquipmentService`，每次请求创建独立 `GameRNG(seed)`，复用正式 `EquipmentGenerator.generate(...)` 并通过 `EquipmentInventory.add_item(...)` 写入 live 背包。
- Debug `instance_id` 使用可读 monotonic suffix，检查 Inventory 与 Loadout 冲突且不消耗 RNG；Debug 不自动装备。
- Debug Panel 的 Template / Rarity / ItemLevel 范围来自正式 Repository 与 Affix tier 配置，Main 复用已经初始化的正式装备 runtime 依赖。
- EquipmentPanel 八个核心最终属性显示 current → preview（delta），继续直接读取 `EquipmentComparisonService` 结果。
- active battle 换装提示记录 `battle_serial`，只在后续 encounter 实际开始后清除；不修改当前 `CombatState`。
- 新增 1000 个合法 victory event 的 Loot / Inventory 应用层 soak，覆盖 normal / elite / boss、bridge cursor、幂等处理与 Inventory 唯一所有权。
- M3-06 no-op render、selection / scroll、战斗 snapshot、10 / 30 / 60 FPS、same-seed replay 与 large-delta 回归继续锁定。

M3 最终测试基线：

- Godot 4.7.2
- 37 suites
- 6024 assertions
- 0 failures
- M0、M1、M2、M3-01～M3-07 全部回归通过
- Main Scene headless smoke 通过
- Debug Panel / Debug Equipment generation smoke 通过
- 10 / 30 / 60 FPS、same-seed replay 与 large-delta 回归通过
- 1000-event Loot / Inventory soak 通过
- `git diff --check` 通过

M3 装备闭环已经完成：

**自动战斗 → Loot → Inventory → 查看装备 → 完整属性比较 → 手动 equip / swap / unequip → 下一 encounter 应用新装备 → Debug 装备生成 → 最终回归**

M3-01～M3-07 已全部 Approved / merged。当前下一阶段为：**人工 Alpha playtest**。未开始新的里程碑实现。

明确不包含：

- 槽位强化
- 宝石
- 洗练
- 套装
- 传奇规则词条及其战斗效果
- 自动分解 / 自动换装
- Boss 首杀特殊掉落
- Legendary pity
- Inventory 容量与溢出系统

---

## 7. 当前 main 状态

`main` 当前已包含：

- M0 正式代码、配置、测试与文档
- M1 确定性单场 CombatEngine、技能、CLI Demo 与最终 Review 修正
- M2 v0.1.3 正式设计与全部 runtime
- M3 Design Review Approved 的正式 Spec
- M3-01～M3-03 正式 runtime 与测试 checkpoint `a86199d...`
- M3-04 EquipmentInventory / EquipmentLoadout / EquipmentManager / LootInventoryCollector 与测试
- M3-05 装备属性聚合、战斗属性接入、encounter snapshot 与测试 checkpoint `b1aef92...`
- M3-06 正式规格 v0.1.1、基础装备 UI、正式 Main Loot / Inventory / EquipmentManager runtime 接线与测试 checkpoint `06a49a5...`
- M3-07 正式补充规格与设计基线 `2b4e709...`
- M3-07 Debug、UX 收尾、soak 与最终回归 checkpoint `724bd68...`

M3-01～M3-07 已全部进入 `main`，M3 状态为 **Completed**。当前下一阶段为人工 Alpha playtest。

Review patch 只作为本地审查产物，不属于正式提交。

---

## 8. 当前阶段

- M0：**Completed**
- M1：**Completed**
- M2：**Completed / Approved / Frozen**
- M3：**Completed / Approved / merged**
- M3-01：**Approved / merged**
- M3-02：**Approved / merged**
- M3-03：**Approved / merged**
- M3-04：**Approved / merged**
- M3-05：**Approved / merged**
- M3-06：**Approved / merged**
- M3-07：**Approved / merged**
- 当前下一阶段：**人工 Alpha playtest**

M3 必须继续遵守：

1. CombatEngine 只负责单场战斗。
2. Loot / Equipment 不消费 Combat RNG 或 Session RNG。
3. EquipmentInstance 保存最终 roll，不通过 seed 重建。
4. EquipmentLoadout 独立于 CharacterState。
5. 装备变化只从下一场 CombatState snapshot 生效。
6. UI / Debug 不直接修改 live battle state。
7. 每一阶段完成后先 Review，再进入下一阶段。

不要借 M3 修改或扩大已冻结的 M2；如发现 M2 bug，先建立明确问题与 Review 范围。

---

## 9. 文档管理纪律

正式流程保持：

**ChatGPT 设计/Review → 正式文档 → Codex 本地实现 → 自动测试 → Review → Approved → commit/push**

任何新聊天都不应凭聊天记忆自行重建设计；先读取仓库文档和当前里程碑 Issue。
