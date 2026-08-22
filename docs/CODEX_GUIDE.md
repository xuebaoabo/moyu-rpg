# Codex / AI 开发规范

本文件约束 Codex、Copilot 和其他 AI 工具对本仓库进行代码开发时的行为。

## 1. 真相源优先级

结构与产品方向：

1. `docs/DECISIONS.md`
2. 当前里程碑的最新正式规格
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

- GDD 结构基线：v0.1.4
- 数值基线：v0.1.1
- 当前数值文件：`docs/BALANCE_V0.1.1.md`
- M2 竖切：Completed / Approved / Frozen
- M2 规格：`docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- M2 实施计划：`docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- M3 装备闭环：Completed / Approved / merged into main
- M3 正式规格：`docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- M3-07 补充规格：`docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M3 跟踪：GitHub Issue #4，Closed / completed
- M3 最终实现 checkpoint：`724bd6880c66353ff9e9c3c6315e450ce80ecbad`
- M3 最终测试基线：Godot 4.7.2 / 37 suites / 6024 assertions / 0 failures
- M3 之后独立 Alpha modal UI polish：`fc54af45599086eb6eb97ef8ac4e77a81209f64e`
- M4 战斗奖励与角色成长闭环：Completed / Approved / merged
- M4 正式规格：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- M4 架构决策：D-020～D-024
- M4 跟踪：GitHub Issue #5，Closed / completed
- M4-01～M4-07：全部 Review Approved / merged
- M4 最终 checkpoint：`77956446e39bebb40473f48261e6c8a5f506d2ce`
- M4 最终测试基线：Godot 4.7.2 / 44 suites / 6878 assertions / 0 failures
- M4 30 / 30 acceptance：PASS
- M5 境界突破与突破材料闭环：**Implementation in progress；M5-06 Code Review Approved**
- M5 正式规格：`docs/M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md`
- M5 架构 / 产品决策：D-025～D-028
- M5 跟踪：GitHub Issue #6，Open
- M5-01：Review Approved / merged，checkpoint `698f267893ccc9cf6993af29ebc88e30aff8d1d5`
- M5-02：Review Approved / merged，checkpoint `afc8c504790d734bf1b14f0b66033d1ed1089518`
- M5-03：Review Approved / merged，checkpoint `011049254870660a65053ab941ff9c7145ecbdc0`
- M5-04：Review Approved / merged，checkpoint `ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
- M5-05：Review Approved / merged，checkpoint `ce42b6646f92a5893fae9e276863e03eca9ee1b2`
- M5-06：Review Approved / merged，checkpoint `bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- M5-07：Not started
- 当前实现基线：M5-06 checkpoint `bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- 当前测试基线：Godot 4.7.2 / 47 suites / 7706 assertions / 0 failures
- 当前实施阶段：**M5-07 — Finalization，next implementation stage**

新 ChatGPT / Codex 接手本项目前必须依次阅读：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md`
4. `docs/PROJECT_GDD.md`
5. `docs/BALANCE_V0.1.1.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`
8. GitHub Issue #6

需要核对历史实现边界时再读取：

- `docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- GitHub Issue #5
- `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M2 历史规格

M2 已冻结，M3、M4 已完成。除明确批准的 bugfix / maintenance 外，不要重写已批准里程碑。M5 必须按 M5-01～M5-07 顺序逐阶段实现、Review、再进入下一阶段；不得一次性实现整个 M5。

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
  reward/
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
- CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落、境界突破或 UI。
- M1 CombatEngine 使用事件驱动模拟时间轴，不绑定固定 Tick / FPS。
- M2/M4/M5 跨战斗编排属于 BattleSessionController / application layer，不得塞回 CombatEngine。
- BattleSessionController 与 BattleSessionState 必须可脱离 SceneTree / UI 做单元测试。
- Session `advance(delta)` 必须跨 battle / intermission / revive 边界消费 leftover delta，结果不得依赖 FPS。
- 胜利后的正 encounter transition 来自配置，M2 首轮为 0.5 秒。
- 战斗开始使用独立 CombatState 快照；运行中的战斗不得直接引用可变 CharacterState 作为实时真相源。
- UI 只消费 SessionState / Session events / CombatEvent / CombatResult / reward / breakthrough snapshots，不反向决定伤害、胜负、推关、成长或突破。
- CombatEngine 提供 `get_events_since()`；SessionController 在每次推进后及替换 Engine 前 drain 并桥接跨场事件。
- MainController 不维护 per-engine cursor，不每帧复制完整 Engine / Session history。
- 存档数据独立于场景节点。
- 内容定义优先数据化，不在脚本散落单装备、单 Boss、单 Stage 特判。
- 所有随机系统必须可注入种子；Combat RNG、Session RNG、Loot/Affix RNG 使用独立随机流。
- Session pre-flight 不消耗 seed；通过 pre-flight 后的 start attempt 恰好分配一个不回滚、不复用 battle seed。
- root Loot seed stream 与 Session / Combat RNG 不同对象；每次 victory 派生独立 per-victory Loot RNG。
- M4 Reward / Progression deterministic / 0 RNG，不得为经验、金币、修为、职业经验消耗 RNG。
- production Equipment `instance_id` 不新增随机 roll。
- `EquipmentComparisonService` 通过 detached Loadout + 正式聚合 / 属性公式 preview，不修改真实 EquipmentManager 或消耗 RNG。
- EquipmentPanel equip / swap / unequip 只能走 EquipmentManager；UI 排序只操作 Inventory 副本。
- CombatResult timeout 在 Session 中一律 technical stop，不解释成 gameplay defeat。
- 合法 victory 的 M4 成长必须在当前 encounter 结束、下一 encounter preflight 前同步 settlement；不得等 `Session.advance()` 返回后由 MainController 补发。
- 当前 CombatState 不被 settlement 反向修改；下一 encounter 读取 settlement 后状态。
- M4 Reward Settlement 全部成功或完全不修改本场长期奖励；失败 technical stop 且不推进 Stage。
- Profession EXP 归 encounter-start profession snapshot。
- Gold 与 stackable player resources 使用独立 ResourceWallet，不塞进 CharacterState。
- M3 Equipment Loot 链独立；Reward / Growth / Boss Core 不得改变 Loot RNG 序列。
- 角色永久 foundation 与职业战斗修正分开；境界突破不得删除永久 foundation。
- Boss 特殊机制使用 mechanic/component/strategy/registry，禁止 CombatEngine `if stage == N`。

### 5.1 M5 境界突破硬规则

- `global_layer` 是正式境界层映射权威；major realm / minor layer 通过同一 Realm resolver 从 Progression 数据派生。
- Production 与 Debug 必须复用同一 Realm resolver，不保留两套 derive logic。
- 小层与大境界突破都通过正式 BreakthroughService / transaction gateway；UI / Main 不直接扣修为、扣 Core、改 global layer、reset level/exp。
- 突破只能精确推进到 next global layer，不允许跳层。
- 突破所需 Cultivation 是实际消费；超额保留。
- 突破后 level reset 到配置 minimum、current_exp = 0；foundation / profession / equipment / stage progression 保留。
- Breakthrough Readiness 是 derived view，不在 CharacterState / ResourceWallet 持久化。
- `is_eligible == true` 必须与 `readiness_percent == 100` 等价；显式 Level / Cultivation / Materials 条件是资格真相源。
- Boss Core 是 stackable progression material，不是 EquipmentInstance，不进入 LootGenerator，0 RNG。
- Stage 10 / 20 / 30 first progression clear 的 Core mapping 必须数据驱动。
- ResourceWallet 必须提供 all-or-nothing resource delta；正式跨资源事务不得顺序调用多个 add/spend 伪造原子性。
- M5-03 后 Reward Settlement 使用一次 Wallet delta 同时提交 Gold + Boss Core；Core grant failure 不留下本场部分 Character / Profession / Gold / Core reward。
- 大境界 Breakthrough transaction 必须原子覆盖 CharacterState mutation + Wallet material spend，并具备 rollback / commit validation。
- active battle 中 eligible 突破只登记幂等 pending intent，当前 CombatState 不变。
- pending intent 真正提交前必须重新 Evaluate。
- timer 结束后的固定顺序：pending breakthrough → 既有 scheduled/fallback/continue-challenge boundary → next encounter preflight。
- normal eligibility rejection 不 technical stop；内部 commit / rollback 一致性错误才阻止下一 encounter 并进入 M5 technical stop。
- 可选突破失败不得反向撤销此前合法 battle reward / stage progression。
- 筑基九层为 Alpha 当前 realm cap；不得伪造下一境界或消费资源。

## 6. 数值实现规则

以下必须配置化 / 数据化：

- 角色经验公式与境界层倍率
- 职业经验公式与里程碑
- 小层 / 大境界修为需求
- major realm 顺序、minor layer count
- required Boss Core resource id / amount
- progression resource id / 中文名
- Stage first progression clear material reward
- 怪物 HP / ATK / DEF / 奖励
- Stage materialized `exp_reward / gold_reward / cultivation_reward / profession_exp_reward`
- Boss first progression clear Character EXP bonus policy
- 敌人默认 APS 等 runtime 参数
- 技能 CD、倍率、段数、暴击、DOT 参数
- encounter transition、revive、Boss fallback threshold、Boss hint、Session transition guard
- 装备槽位 Base、品质倍率、词条 Tier、装备掉率 / 传奇保底
- 槽位强化金币 / 精华成本
- 战斗力公式

不得把当前具体数值散落在 UI、Session 或 Combat 脚本。

StageRepository 的 materialized Stage 数据是 runtime 关卡奖励真相源；不得再次套 Normal / Elite / Boss EXP / Gold / Cultivation multiplier。

## 7. M1 战斗运行时硬约束

- 普攻第一发在 `1 / APS`，不是 t=0。
- 第一主动技能 t=0 Ready 并自动释放。
- 技能和普攻独立计时器。
- 同时间戳：DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期。
- 每个 damage packet 后立即死亡检查；死亡后取消同时间戳未执行后续攻击。
- HP / damage 内部浮点；DPS 用 effective damage，不计 overkill。
- 每个允许暴击的实际 damage packet 恰好消耗一次 combat RNG roll。
- CombatEngine 同时支持 `advance(delta)` 与 `run_to_completion()`。
- 10 / 30 / 60 FPS 与快速模拟同 seed 一致。
- M1 600 秒是技术 timeout，不等于 180 秒 Boss UI hint。

## 8. M2 Session 与 M4 Reward/Progression 硬约束

- Session phase 至少 idle / battle / intermission / revive / technical_stop；Pause 正交冻结模拟。
- 每场重新读取 CharacterState、EquipmentLoadout、Profession progression，计算属性并创建新 EnemyState / CombatState / combat RNG / Engine。
- 每场满 HP 开始，不继承上一场残血。
- 首次连续通关才提高 highest cleared；已通关 victory 重复当前 Stage。
- normal 首通更新 highest stable normal；Elite 不能成为 fallback target。
- Boss 第三次 defeat 先完成 revive，再 fallback 到 highest stable normal。
- fallback 后不自动爬回卡点；continue challenge 明确重启。
- active battle current stage 必须等于 encounter Stage；输入不得中途改 encounter identity。
- continue challenge 只登记 pending next-encounter target，重复点击幂等。
- Stage 50 后禁止 Stage 51。
- timeout 不结算 Reward、不增加 Boss 连败、不改进度、不 revive/fallback。
- Boss battle 禁止切 profession；normal / elite 切换只从下一场生效。
- M4 encounter metadata 保留 profession snapshot；Profession EXP 发给 snapshot profession。
- M4 victory 顺序：battle finished fact → synchronous reward settlement → reward/growth events → stage progression → intermission → next encounter。
- SessionController 可编排注入 Reward Settlement，不复制 Reward / Progression 公式或 Wallet 逻辑。
- Main `_process` 先 Session.advance，M3 Loot bridge / collector 后处理；M4 Growth 不搬到 Main 事后结算。
- UI / Debug / formatter 不修改 live battle / 长期成长或消耗 RNG。

## 9. M4 Reward / Progression 与 M5 Breakthrough 专项规则

### 9.1 M4

- BattleRewardResolver 只解析正式 Stage / policy，不修改长期状态。
- CharacterProgressionService 复用 ProgressionMath，支持 Character / Profession multi-level。
- 每级 permanent foundation：HP +6 / ATK +1.5 / DEF +0.45。
- 当前层 Lv.100 后剩余 Character EXP 按 70% floor 转 Cultivation；Lv.100 current_exp = 0。
- Profession Alpha Lv.1～30；Lv.30 后 exp = 0，不 bank。
- M4 只落地当前 StatCalculator 已支持的属性型 milestone，不顺带实现职业战斗被动。
- Reward / Growth UI 只消费 settlement snapshot。

### 9.2 M5

- 小层：等级上限 + Cultivation requirement → 玩家主动 deterministic breakthrough。
- 大境界：等级上限 + major Cultivation + required Core/materials → deterministic breakthrough。
- Readiness 只摘要显式条件，不成为额外成长资源。
- Boss Core first progression clear grant 是 M4 Reward Settlement 的 M5 扩展；Breakthrough 本身不是 Victory Reward Settlement 的一部分。
- Boss Core repeat Boss 不重复发放。
- Breakthrough 成功消费 requirement，保留 excess Cultivation。
- 当前 active CombatState 永不因突破反向变化；新 layer 从下一 encounter 生效。
- M5 不实现对应 realm 的强化 / 自动分解 / 第二技能 / Legendary / 套装等后续解锁系统。

## 10. 开发调试入口

正式成长节奏较长，开发构建逐步支持：

- 设置角色等级 / 经验
- 设置 global layer（realm / minor layer 派生）
- 添加修为
- 设置 Boss Core / stackable materials
- 设置关卡
- 添加金币 / 装备精华
- 指定 ItemLevel / 品质 / 词条生成装备
- 模拟离线 1h / 8h / 24h / 7d
- 一键设置职业 Lv.30
- 固定 RNG 种子
- 输出 DPS、承伤、暴击率、技能占比、击杀时间

DebugCharacterBuilder 必须复用正式 Realm resolver；Production breakthrough 验证必须走正式 BreakthroughService。调试入口不得出现在正式发布构建。

## 11. 代码质量要求

- 单脚本职责清晰，避免 God Object。
- 核心公式 / Evaluation 写成可单测纯逻辑。
- 重要常量进入配置 / 数据定义。
- CombatEvent sequence 严格递增，sim_time 非递减。
- StageRepository 返回独立数据，不用 baseline formula 覆盖 `stages.json`。
- CombatEngine 不发奖励、不突破。
- SessionController 只编排跨场流程及注入 service，不复制 domain 规则。
- Session event sequence 严格递增，session_time 非递减。
- 跨场 CombatEvent envelope metadata 在 encounter start 固定。
- 存档 Schema 预留版本与迁移入口。
- 中文显示名与内部 key 分离。
- 浮点主属性最终汇总 / 显示阶段再取整。

## 12. 当前开发顺序

已完成：

- M0：Balance / Character / Profession / ProgressionMath / CombatMath / 测试基础
- M1：Stage / Enemy / GameRNG / Primary Skills / 确定性单场 CombatEngine / CLI Demo
- M2：SessionController / Main UI / 连续推进 / revive / Boss fallback / Debug
- M3：Equipment Loot → Inventory → Comparison → Equip / Swap / Unequip → next encounter，Completed
- M4：Reward / Character & Profession Growth / ResourceWallet / atomic settlement / Session integration / UI，Completed

当前：

- M5 Design Review：Approved / Final
- M5 Tracking：GitHub Issue #6 Open
- M5-01 Realm / Breakthrough Data Contract：**Review Approved / merged**，checkpoint `698f267893ccc9cf6993af29ebc88e30aff8d1d5`
- M5-02 Minor Layer Breakthrough：**Review Approved / merged**，checkpoint `afc8c504790d734bf1b14f0b66033d1ed1089518`
- M5-03 Boss Core Reward + ResourceWallet Materials：**Review Approved / merged**，checkpoint `011049254870660a65053ab941ff9c7145ecbdc0`
- M5-04 Major Realm Breakthrough：**Review Approved / merged**，checkpoint `ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
- M5-05 Session Boundary Integration：**Review Approved / merged**，checkpoint `ce42b6646f92a5893fae9e276863e03eca9ee1b2`
- M5-06 Main UI + Debug：**Review Approved / merged**，checkpoint `bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- M5-07 Finalization：**next implementation stage / Not started**

M5-07 只做正式验收、必要的最小修复与 milestone closeout。不得借 Finalization 扩大 M5 范围或提前实现 M6 功能。

## 13. 每次代码改动前

Codex 应先：

1. 阅读相关 Decision。
2. 阅读当前正式 Spec、Issue #6 和当前子阶段范围。
3. 阅读 GDD 对应章节。
4. 阅读最新 Balance 对应章节。
5. 检查现有数据结构与测试。
6. 明确此次改动是否改变正式设计。
7. 判断风险级别与验证范围。

若需要改变正式设计，停止实现并明确报告，由设计侧先更新文档；Codex 不自行替设计侧拍板。

## 14. 验证分级

### 低风险

UI 文案、Label / Margin / 尺寸、非规则 Tooltip、普通 Debug 展示：直接相关验证 + 必要最小 smoke。

### 中风险

数据字段、Validator、Repository、Result、局部 Progression / Realm resolver、ResourceWallet：相关 unit tests + 必要 integration + fixture / contract 检查。

### 高风险

BattleSessionController、encounter boundary、Reward settlement timing、CombatState snapshot、RNG isolation、Wallet / Breakthrough atomicity、large delta：

- 直接相关 unit / integration
- deterministic / snapshot / RNG isolation regression
- 涉及 Session 时检查 10 / 30 / 60 FPS + large-delta
- 涉及 M3 共存时检查 Loot isolation

### Milestone Finalization

M5-07 执行完整正式回归、Main production smoke 与最终 Review。

所有改动仍应检查 `git diff --check`、Schema、中文 ID 分离、数值与正式文档一致性；正式新规则需要同步 CHANGELOG / 状态文档。

## 15. 禁止事项

- 不扩大 / 重写已冻结 M2 或已完成 M3 / M4，除明确 maintenance。
- 不借 M5 重写 Equipment / Loot / Reward / Progression 已批准边界。
- 不把单装备、单 Boss、单 Stage 逻辑散落硬编码在 UI / Session。
- 不以动画信号决定伤害、结算或突破时机。
- 不让 CombatEngine 负责奖励、掉落、最高关、复活、Character / Profession EXP、Cultivation、Gold、Boss Core 或 Breakthrough。
- 不让 Main 在 Session.advance 返回后补发必须在 encounter boundary 生效的成长 / 突破。
- 不让 UI 自己计算关卡、revive、Boss fallback、成长、Readiness 或 breakthrough result。
- 不在 active battle 直接改 current Stage 或 Character realm。
- 不在 pre-flight 前消耗 battle seed，不 rollback/reuse 已分配 seed。
- 不把 timeout 当玩家 defeat。
- 不为 M4 Reward / M5 Boss Core / Breakthrough 新增 RNG 或复用 Combat / Session / Loot RNG。
- 不把 Boss Core 塞进 Equipment Loot。
- 不把 Breakthrough Readiness 做成未批准的持久化 grind resource。
- 不让修为只检查门槛却不在成功突破时消费。
- 不顺序 add Gold、再 add Core 来假装 Reward atomicity；正式跨资源提交必须走 Wallet atomic delta。
- 不在 pending breakthrough 提交前创建下一 encounter。
- 不把 realm 功能解锁（强化、自动分解、第二技能、Legendary、套装）顺手塞入 M5。
- 不未经文档批准重写核心公式。
- 不添加体力、签到、充值战力等项目红线设计。
- 不为了测试压缩正式长期成长曲线。
- 不对每个小改机械执行全量回归；按风险验证，Finalization 完整收口。

## 16. ChatGPT → Codex 工作流、提示词与推理档位

项目默认：**ChatGPT 负责设计 / 拆解 / 风险判断 / Review，Codex 负责实现与验证。**

### 16.1 提示词原则

ChatGPT 先把正式需求、边界、关键约束、风险和验收分析清楚，再给 Codex 可直接执行提示词。

提示词以精准、够用、不重复为原则：保留会影响正确性的目标、范围、硬边界、关键数据契约、禁止事项、测试与最终汇报；已存在于 Spec / Decision / Issue 且 Codex 会读取的背景不重复大段抄写。

### 16.2 默认 high

设计与任务拆解已明确、Codex 主要负责落地时默认 **high**。

典型：数据模型、Repository、Validator、Service、局部 UI、常规测试、方案明确的跨文件实现。

M5-01、M5-02、M5-03、M5-04、M5-06 默认从 **high** 开始；如实现中出现明显跨系统疑点，再由 ChatGPT Review 决定是否升级。

### 16.3 xhigh

任务需要明显更多跨系统生命周期 / 原子性 / Session 推理时使用 **xhigh**。

典型：Session / snapshot / deterministic / RNG isolation / atomicity 交织，复杂跨系统 bug，大型迁移，复杂 Code Review。

M5-05 Session Boundary Integration 与 M5-07 Finalization 建议 **xhigh**。

### 16.4 max

max 只用于 xhigh 仍无法稳定解决的复杂跨系统根因、仓库级重大架构重构或关键 Final Review 高风险疑点，不因“任务重要”常驻使用。

### 16.5 档位选择责任

用户无需每次询问。ChatGPT 给实现提示词时自行判断：默认 high；需要 xhigh / max 时在可复制提示词外说明原因。不要把 reasoning effort 写进提示词正文并假装能配置模型。
