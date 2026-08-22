# Codex / AI 开发规范

本文件约束 Codex、Copilot 和其他 AI 工具对本仓库进行代码开发时的行为。

## 1. 真相源优先级

结构与产品方向：

1. `docs/DECISIONS.md`
2. 当前里程碑的最新正式规格（M2 已完成并冻结；M3 正在实施）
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
- M2 竖切历史规格：v0.1.3，状态 Completed / Approved / Frozen
- M2 规格：`docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- M2 实施计划：`docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- M1 单场战斗历史基线：`docs/M1_COMBAT_SPEC_V0.1.2.md`
- 数值基线：v0.1.1
- 当前数值文件：`docs/BALANCE_V0.1.1.md`
- M3 装备闭环：Design Approved / Implementation In Progress
- M3 正式规格：`docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- M3 跟踪：GitHub Issue #4
- M3-01：Approved / merged
- M3-02：Approved / merged
- M3-03：Approved / merged
- M3-04：Approved / merged
- M3-04 内容：EquipmentInventory / EquipmentLoadout / EquipmentManager / LootInventoryCollector
- M3-04 规则：Inventory 无容量上限；Inventory / Loadout 所有权互斥；equip / swap / unequip 原子化
- M3-04 战斗边界：active battle 当前 CombatState 不受装备操作影响
- M3-04 测试基线：28 suites / 5130 assertions / 0 failures
- M3-05：Review Approved / merged；checkpoint `b1aef92101adfb615dbb81d6aaef1ffc744be80f`
- M3-05 内容：EquipmentStatAggregator / StatCalculator equipment contribution / 15 ordinary Affix / CombatState modifier snapshot / CombatEngine outgoing modifiers / crit-heal shared ICD / BattleSession equipment preflight / next-encounter Loadout snapshot / Main runtime equipment stat wiring
- M3-05 边界：Legendary Rule Affix 未实现；BattlePower 公式未修改；CharacterState 不接管新的 EquipmentLoadout；active battle 换装只影响下一场；invalid equipment preflight 不消费 battle seed
- M3-05 测试基线：32 suites / 5529 assertions / 0 failures
- M3-06：Review Approved；design baseline `f1b1c85e9a610b297fd5466856d3fe19057cd03e`
- M3-06 当前状态：Review Approved / merged；checkpoint `06a49a51b34b6b7cacd62862611d97c18141fbc8`
- M3-06 内容：正式 Main Loot / Inventory runtime 接线、独立 root Loot seed stream、稳定 instance ID、纯 EquipmentComparisonService、独立覆盖式 EquipmentPanel、最新优先 Inventory view、EquipmentManager equip / swap / unequip
- M3-06 边界：Inventory 领域获得顺序不变；preview 不修改真实状态且不消费 RNG；active battle 换装只影响下一场；BattlePower 复用既有公式；不实现自动推荐、评分或 Legendary Rule Affix
- M3-06 正式测试基线：35 suites / 5873 assertions / 0 failures
- M3-07 正式补充规格：`docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M3-07：Code Review Approved / checkpoint pending；design baseline `2b4e7095187da0cdbbe337f09208e707bf4e3226`
- M3-07 内容：独立 DebugEquipmentService 与 live Inventory 写入、正式 Debug Panel 装备生成入口、八项核心属性 current → preview（delta）、基于 battle_serial 的 next-encounter hint、1000-event Loot / Inventory soak 与 M3 最终回归
- M3-07 边界：Debug 每次请求使用独立 GameRNG；Debug instance_id 检查 Inventory + Loadout 且消耗 0 RNG；Debug 不自动装备；不修改正式装备公式、CombatMath.battle_power() 或当前战斗 snapshot
- M3-07 Code Review Approved 测试基线：37 suites / 6024 assertions / 0 failures；Main Scene、Debug Panel / Debug Equipment smoke、10 / 30 / 60 FPS、same-seed replay、large-delta、1000-event Loot / Inventory soak 与 `git diff --check` 通过
- M3 尚未 Completed；Issue #4 保持打开，等待 M3-07 checkpoint commit、push 与远端确认

新 ChatGPT / Codex 接手及继续 M3 前必须依次阅读：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/PROJECT_GDD.md`
4. `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
5. `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`

M2 已冻结。除非存在明确批准的 bugfix / maintenance 范围，不要继续修改 M2；M3 runtime 必须按已 Approved 的正式规格和分阶段 Review 范围实施。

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
- 战斗结果由独立 CombatEngine / combat domain 计算。
- M1 CombatEngine 使用事件驱动模拟时间轴，不绑定固定 Tick / FPS。
- M1 CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落或 UI。
- M2 跨战斗逻辑只属于 BattleSessionController / Session domain，不得塞回 CombatEngine。
- BattleSessionController 与 BattleSessionState 必须可脱离 SceneTree / UI 做单元测试。
- Session `advance(delta)` 必须跨 battle / intermission / revive 边界消费 leftover delta，结果不得依赖 FPS。
- 胜利后的正 encounter transition 来自配置，M2 首轮为 0.5 秒，防止 t=0 连续战斗零时间循环。
- 战斗开始时使用独立 CombatState 快照；运行中的战斗不得直接引用可变 CharacterState 作为实时真相源。
- UI 只消费 SessionState / Session events / CombatEvent / CombatResult，不通过动画信号决定实际伤害、胜负、复活或推关。
- CombatEngine 提供单场 `get_events_since()`；BattleSessionController 必须在每次推进后及替换 Engine 前 drain，并通过 Session 级 envelope queue 桥接跨场 CombatEvent。
- MainController 只 drain Session 级稳定事件出口，不得维护 per-engine cursor，也不得每帧复制完整 Engine / Session history。
- 存档数据必须独立于场景节点。
- 内容定义优先放在数据文件，而不是硬编码进脚本。
- 所有随机系统必须可注入随机种子，方便测试与复现。
- Combat RNG 与未来 Loot/Affix RNG 必须使用独立随机流。
- Session RNG 与每场 combat RNG 必须使用不同实例；pre-flight 不消耗 seed，pre-flight 通过后的每个 start attempt 恰好分配一个不回滚、不复用的 battle seed。
- root Loot seed stream 必须与 Session RNG / Combat RNG 使用不同对象；每次 victory 再派生独立 per-victory Loot RNG。
- production 装备 `instance_id` 使用 Session event sequence / battle serial / stage / drop index 稳定构造，不得为 ID 新增随机 roll。
- `EquipmentComparisonService` 必须通过 detached Loadout + 正式聚合/属性公式计算 preview，不得调用真实 EquipmentManager、修改运行状态或消耗 RNG。
- EquipmentPanel 只能通过 `EquipmentManager` 执行 equip / swap / unequip；UI 排序只能操作 Inventory 副本。
- CombatResult timeout 在 Session 中一律进入 technical stop，不得解释成 gameplay defeat。
- 所有长期成长数值应避免只支持固定上限写死。
- 离线收益使用快速结算，不逐帧模拟离线时长。
- 角色等级永久根基与职业战斗修正必须分开存储、分开计算。
- 境界层突破不得删除已获得的永久根基属性。
- Boss 特殊机制未来使用 mechanic/component/strategy/registry 扩展，禁止在 CombatEngine 里用大量 `if stage == N`。

## 6. 数值实现规则

以下内容必须配置化/数据化：

- 角色经验公式与境界层倍率
- 职业经验公式与里程碑
- 修为需求
- 怪物 HP / ATK / DEF / 奖励
- 敌人默认 APS 等 M1 runtime 参数
- 技能 CD、倍率、段数、是否可暴击、DOT 参数
- encounter transition、revive delay、Boss fallback threshold、Boss hint 与 Session transition guard
- 装备槽位 Base
- 品质倍率
- 词条 Tier 范围
- 装备掉率与传奇保底
- 槽位强化金币/精华成本
- 战斗力公式

不得把当前具体平衡数字散落在多个 UI 或战斗脚本中。

## 7. M1 战斗运行时硬约束

- 普攻第一发在 `1 / APS`，不是 t=0。
- M1 第一主动技能在 t=0 Ready 并自动释放。
- 技能和普通攻击是独立计时器。
- 同时间戳顺序按 M1 spec：DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期。
- 每个伤害 packet 后立即死亡检查；死亡后取消尚未处理的同时间戳后续攻击。
- HP 和伤害内部使用浮点；DPS 使用 effective damage，不计 overkill。
- 每个允许暴击的实际伤害 packet 恰好消耗一次 combat RNG roll。
- CombatEngine 必须同时支持实时 `advance(delta)` 与快速 `run_to_completion()`。
- 10/30/60 FPS 与快速模拟必须在同 seed 下得到一致结果。
- M1 600 秒只是一场战斗的技术 timeout，不等于 GDD 的 180 秒 Boss UI 提示规则。

## 8. M2 Session 与竖切硬约束

- Session phase 至少包含 idle / battle / intermission / revive / technical_stop，Pause 作为正交状态冻结模拟。
- 每场重新读取 CharacterState、计算属性、读取 Stage/Skill、创建 EnemyState、combat RNG 与 CombatEngine。
- 玩家每场满 HP 开始，不继承上一场残血，不复用 mutable CombatState。
- 首次连续通关才提高 highest cleared；已通关 Stage victory 只重复当前 Stage。
- normal 首次通关才更新 highest stable normal；Elite 不得成为 Boss fallback 目标。
- Boss 第三次 defeat 先完成 5 秒 revive，再退回 highest stable normal。
- fallback 后不得自动爬回卡点；只能由明确 continue challenge 重启 Boss cycle。
- active battle 期间 current stage 必须始终等于该 CombatState 的 Stage；任何输入不得中途改写 encounter identity。
- continue challenge 只登记 pending next-encounter target；当前 fallback battle 与随后的 0.5 秒 intermission / 5 秒 revive 正常完成后才应用，重复点击幂等。
- Stage 50 完成后禁止 Stage 51，后续可以重复 Stage 50。
- timeout 不增加 Boss 连败、不改进度、不 revive、不 fallback。
- profession 在进行中的 Boss battle 禁止切换；normal / elite 可切，但只从下一场 snapshot 生效。
- MainController `_process(delta)` 先调用 SessionController.advance(delta)，再按 SessionLootBridge.process → LootInventoryCollector.process → UI refresh 顺序处理 M3-06 应用层接线；不得直接推进 CombatEngine 或自行重算 Session。
- Combat log formatter、Debug UI 与普通 UI 都不得修改 live battle state 或消耗 RNG。
- Session event history 在 M2 可完整保留供测试，但 UI 必须增量消费；长期 soak 前需要 bounded / streamed history 策略。
- M2 不发角色 / 职业经验、金币、修为，不做 Loot、装备、Save、Offline 或 Boss mechanics。

## 9. 开发调试入口

正式成长节奏故意较长，开发构建必须逐步支持：

- 设置角色等级/经验
- 设置境界与小层
- 添加修为
- 设置关卡
- 添加金币与装备精华
- 指定 ItemLevel / 品质 / 词条生成装备
- 模拟离线 1h / 8h / 24h / 7d
- 一键设置职业 Lv.30
- 固定 RNG 种子
- 输出 DPS、承伤、暴击率、技能占比、击杀时间

M1 必须先提供无 UI 的 `tools/m1_battle_demo.gd`，直接调用正式 CombatEngine 输出单场战斗事件和结果。

M2 必须新增 DebugCharacterBuilder，按正式 level_up / breakthrough 规则重建 canonical foundation；Set Level 不得只改 level。Global layer 是唯一权威境界输入，major realm / minor layer 从 Progression 配置派生，不接受冲突三元组。Debug Set Stage 采用方案 A：active battle 中返回 false，只有无 active battle 时才允许。100 / 1000 次 batch simulation 必须调用正式 CombatEngine，并使用独立 state 与 seed stream，不污染 live Session。

调试入口不得出现在正式发布构建中。

## 10. 代码质量要求

- 单个脚本职责清晰，避免巨型 God Object。
- 核心公式写成可单测的纯函数。
- 重要常量不要散落魔法数字，放入配置或数据定义。
- CombatEvent sequence 必须严格递增，sim_time 必须非递减。
- StageRepository 返回独立数据，不允许运行时用 baseline formula 覆盖 `stages.json`。
- CombatEngine 不直接发奖励。
- BattleSessionController 不直接发 M2 未实现的奖励或 Loot。
- Session event sequence 必须严格递增，session_time 必须非递减。
- 跨场 CombatEvent envelope stream sequence 必须严格递增；stage / seed metadata 必须在 encounter 开始时固定，不能回读 later SessionState。
- 对存档 Schema 做版本字段和迁移入口。
- 新增系统时优先考虑向后兼容已有存档。
- 中文 UI 文案与内部 key 分离，为未来国际化预留空间。
- 浮点主属性在最终汇总/显示阶段再取整，避免中间步骤累计误差。

## 11. 当前开发顺序

已完成：

- M0：Balance 配置、角色根基、职业即时属性、ProgressionMath、CombatMath、测试基础
- M1：Stage/Enemy、GameRNG、Primary Skills、CombatState/Event/Result、确定性单场 CombatEngine、CLI Demo
- M2：首个可玩竖切、SessionController、最小中文 UI、连续推进、失败/复活/Boss fallback、开发调试面板

当前实施阶段：

- M3：装备闭环 — Implementation In Progress
- M3-01：装备基础数据模型 — Approved / merged
- M3-02：装备生成与 Affix 系统 — Approved / merged
- M3-03：最小 Loot 流程 — Approved / merged
- M3-04：Inventory / EquipmentLoadout / EquipmentManager — Approved / merged
- M3-05：属性计算与战斗接入 — Approved / merged
- M3-06：基础装备 UI + 正式 Main Loot / Inventory runtime 接线 — Approved / merged
- M3-07：Debug、测试与回归 — Code Review Approved / checkpoint pending

后续（未开始）：

- M4：首个完整 Alpha 核心循环
- 存档 / 离线 / 自动整理 / 正式 Boss 机制 / 办公模式

## 12. 每次代码改动前

Codex 应先：

1. 阅读相关 Decision。
2. 阅读当前里程碑正式规格。
3. 阅读 GDD 对应章节。
4. 阅读最新 Balance 文件对应章节。
5. 检查现有数据结构和测试。
6. 明确此次改动是否改变正式设计。

若改变正式设计，先更新文档和 CHANGELOG；不得自行替设计侧拍板。

## 13. 每次代码改动后

至少完成：

- 运行 M0 + 当前里程碑全部相关测试。
- 检查固定 seed 重现性。
- 检查是否引入 UI/FPS 对战斗结果的依赖。
- M2 检查 Session 10/30/60 FPS、leftover delta、t=0 intermission / event bridge、seed pre-flight、pending challenge、timeout technical stop 与 Boss fallback。
- 检查 `git diff --check`。
- 检查是否破坏已有配置 Schema 或存档兼容预留。
- 检查中文显示名与内部 ID 是否分离。
- 检查数值是否符合最新正式文档。
- 如实现正式新规则，同步更新 CHANGELOG。

## 14. 禁止事项

- M2 已冻结；未经明确批准的 bugfix / maintenance 范围，不得继续扩大或重写 M2。
- M3 必须遵守 `docs/M3_EQUIPMENT_SPEC_V0.1.1.md` 与逐阶段 Review；不得未经批准提前实现后续阶段。

- 不得为了快速实现而把单件装备、单个 Boss 的逻辑散落硬编码在 UI 脚本中。
- 不得以动画信号决定实际伤害时机。
- 不得让 CombatEngine 负责关卡奖励、掉落、最高关或复活。
- 不得让 UI 自己计算下一关、5 秒复活、Boss 连败或 fallback。
- 不得把 SessionController 变成场景节点状态的附属品或把 UI 当作 Session 真相源。
- 不得在 active battle 中直接改 current stage、Set Stage 或立即应用 continue challenge。
- 不得在 pre-flight 通过前消耗 battle seed，也不得对已分配 seed 做 rollback / reuse。
- 不得把 `max_processed_events` / `max_battle_duration` 当作玩家 defeat。
- 不得直接在 CombatEngine 中调用全局不可控 RNG。
- 不得未经文档修改就擅自重写核心公式。
- 不得添加体力、签到、充值战力等与项目红线冲突的设计。
- 不得用新的高阶系统直接让旧成长系统整体失效。
- 不得为了方便测试而压缩正式玩家的长期成长曲线。
