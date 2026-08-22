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

- GDD 结构基线：v0.1.3
- 数值基线：v0.1.1
- 当前数值文件：`docs/BALANCE_V0.1.1.md`
- M2 竖切：Completed / Approved / Frozen
- M2 规格：`docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
- M2 实施计划：`docs/M2_IMPLEMENTATION_PLAN_V0.1.3.md`
- M3 装备闭环：Completed / Approved / merged into main
- M3 正式规格：`docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- M3-07 补充规格：`docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M3 跟踪：GitHub Issue #4，Closed / completed
- M3-01～M3-07：全部 Approved / merged
- M3 最终实现 checkpoint：`724bd6880c66353ff9e9c3c6315e450ce80ecbad`
- M3 最终测试基线：Godot 4.7.2 / 37 suites / 6024 assertions / 0 failures
- M3 之后独立 Alpha modal UI polish：`fc54af45599086eb6eb97ef8ac4e77a81209f64e`
- M4：战斗奖励与角色成长闭环，**Completed / Approved / merged**
- M4 正式规格：`docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- M4 架构决策：`docs/DECISIONS.md` D-020～D-024
- M4 跟踪：GitHub Issue #5，Closed / completed
- M4-01 Reward 数据契约：**Review Approved / merged**；checkpoint `b5c054be303675e2d453460d7907a6c52230e327`
- M4-02 Character Growth：**Review Approved / merged**；checkpoint `204d5e27da4d04dd3fe9ef79f52cc726b96de0a7`
- M4-03 Profession Growth + ResourceWallet：**Review Approved / merged**；checkpoint `1fc1dd9b22aef0e14e42eaef3c1bedd2f8c9460e`
- M4-04 Reward Settlement：**Review Approved / merged**；checkpoint `15d171d7e1d330d1825d7e946d73312ca11975e8`
- M4-05 Session Integration：**Review Approved / merged**；checkpoint `394751ac65146b94782736bcad4b4b7d425ec6b6`
- M4-06 Main UI：**Review Approved / merged**；checkpoint `6ec1705af4359bd6dbe5bbd7ff054d9e918c7c65`
- M4-07 Finalization：**Review Approved / merged**；checkpoint `77956446e39bebb40473f48261e6c8a5f506d2ce`
- M4 最终测试基线：Godot 4.7.2 / 44 suites / 6878 assertions / 0 failures
- M4 30 / 30 acceptance：PASS
- 当前实施阶段：**M4 已完成；下一里程碑尚未启动**

新 ChatGPT / Codex 接手本项目前必须依次阅读：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. 当前里程碑正式规格（若尚未建立，则先完成设计与范围确认）
4. `docs/PROJECT_GDD.md`
5. `docs/BALANCE_V0.1.1.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`
8. 当前 GitHub tracking issue（若已建立）

需要核对已完成 M4 的历史实现边界时再读取：

- `docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`
- GitHub Issue #5
- `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M2 历史规格

M2 已冻结，M3、M4 已完成。除非存在明确批准的 bugfix / maintenance 范围，不要继续扩大或重写已完成里程碑。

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
- CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落或 UI。
- M2/M4 跨战斗逻辑属于 BattleSessionController / application layer，不得塞回 CombatEngine。
- BattleSessionController 与 BattleSessionState 必须可脱离 SceneTree / UI 做单元测试。
- Session `advance(delta)` 必须跨 battle / intermission / revive 边界消费 leftover delta，结果不得依赖 FPS。
- 胜利后的正 encounter transition 来自配置，M2 首轮为 0.5 秒，防止 t=0 连续战斗零时间循环。
- 战斗开始时使用独立 CombatState 快照；运行中的战斗不得直接引用可变 CharacterState 作为实时真相源。
- UI 只消费 SessionState / Session events / CombatEvent / CombatResult / reward snapshots，不通过动画信号决定实际伤害、胜负、复活、推关或成长结算。
- CombatEngine 提供单场 `get_events_since()`；BattleSessionController 必须在每次推进后及替换 Engine 前 drain，并通过 Session 级 envelope queue 桥接跨场 CombatEvent。
- MainController 只消费 Session / application 层稳定出口，不得维护 per-engine cursor，也不得每帧复制完整 Engine / Session history。
- 存档数据必须独立于场景节点。
- 内容定义优先放在数据文件，而不是硬编码进脚本。
- 所有随机系统必须可注入随机种子，方便测试与复现。
- Combat RNG、Session RNG 与 Loot/Affix RNG 必须使用独立随机流。
- Session RNG 与每场 combat RNG 必须使用不同实例；pre-flight 不消耗 seed，pre-flight 通过后的每个 start attempt 恰好分配一个不回滚、不复用的 battle seed。
- root Loot seed stream 必须与 Session RNG / Combat RNG 使用不同对象；每次 victory 再派生独立 per-victory Loot RNG。
- M4 Reward / Progression 完全 deterministic，不新增 Reward RNG，不得为了经验、金币、修为或职业经验消耗任意 RNG。
- production 装备 `instance_id` 使用 Session event sequence / battle serial / stage / drop index 稳定构造，不得为 ID 新增随机 roll。
- `EquipmentComparisonService` 必须通过 detached Loadout + 正式聚合/属性公式计算 preview，不得调用真实 EquipmentManager、修改运行状态或消耗 RNG。
- EquipmentPanel 只能通过 `EquipmentManager` 执行 equip / swap / unequip；UI 排序只能操作 Inventory 副本。
- CombatResult timeout 在 Session 中一律进入 technical stop，不得解释成 gameplay defeat。
- M4 合法 victory 的成长必须在当前 encounter 结束、下一 encounter preflight 之前同步 settlement；不得等 `Session.advance()` 返回后由 MainController 事后修改成长状态。
- M4 当前 CombatState 不受 settlement 反向修改；之后创建的第一个 encounter 必须读取 settlement 后的 CharacterState / Profession progression。
- M4 Reward Settlement 必须原子化：全部成功或完全不修改长期状态；settlement failure 进入 Session technical stop 且不推进 Stage。
- M4 Profession EXP 必须归属 encounter 开始时的 profession snapshot，不得按战斗结束时 active profession 决定。
- M4 Gold 使用独立 `ResourceWallet`；不得为了方便把经济资源继续塞入 CharacterState。
- M3 Equipment Loot 链保持独立；Growth Settlement 不合并 LootGenerator / LootInventoryCollector，也不得改变 Loot RNG 序列。
- 所有长期成长数值应避免只支持固定上限写死；Alpha Profession Lv.30 cap 是当前内容边界，不代表长期框架只有 30 级。
- 离线收益未来使用快速结算，不逐帧模拟离线时长。
- 角色等级永久根基与职业战斗修正必须分开存储、分开计算。
- 境界层突破不得删除已获得的永久根基属性。
- Boss 特殊机制未来使用 mechanic/component/strategy/registry 扩展，禁止在 CombatEngine 里用大量 `if stage == N`。

## 6. 数值实现规则

以下内容必须配置化/数据化：

- 角色经验公式与境界层倍率
- 职业经验公式与里程碑
- 修为需求
- 怪物 HP / ATK / DEF / 奖励
- Stage materialized `exp_reward / gold_reward / cultivation_reward / profession_exp_reward`
- Boss first progression clear Character EXP bonus policy
- 敌人默认 APS 等 M1 runtime 参数
- 技能 CD、倍率、段数、是否可暴击、DOT 参数
- encounter transition、revive delay、Boss fallback threshold、Boss hint 与 Session transition guard
- 装备槽位 Base
- 品质倍率
- 词条 Tier 范围
- 装备掉率与传奇保底
- 槽位强化金币/精华成本
- 战斗力公式

不得把当前具体平衡数字散落在多个 UI、Session 或战斗脚本中。

StageRepository 返回的 materialized Stage 数据是 runtime 关卡奖励真相源。M4 不得在运行时再次套用 Normal / Elite / Boss EXP / Gold / Cultivation multiplier，避免重复乘算。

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

## 8. M2 Session 与 M4 Reward/Progression 硬约束

- Session phase 至少包含 idle / battle / intermission / revive / technical_stop，Pause 作为正交状态冻结模拟。
- 每场重新读取 CharacterState、EquipmentLoadout、当前 Profession progression，计算属性、读取 Stage/Skill、创建 EnemyState、combat RNG 与 CombatEngine。
- 玩家每场满 HP 开始，不继承上一场残血，不复用 mutable CombatState。
- 首次连续通关才提高 highest cleared；已通关 Stage victory 只重复当前 Stage。
- normal 首次通关才更新 highest stable normal；Elite 不得成为 Boss fallback 目标。
- Boss 第三次 defeat 先完成 5 秒 revive，再退回 highest stable normal。
- fallback 后不得自动爬回卡点；只能由明确 continue challenge 重启 Boss cycle。
- active battle 期间 current stage 必须始终等于该 CombatState 的 Stage；任何输入不得中途改写 encounter identity。
- continue challenge 只登记 pending next-encounter target；当前 fallback battle 与随后的 0.5 秒 intermission / 5 秒 revive 正常完成后才应用，重复点击幂等。
- Stage 50 完成后禁止 Stage 51，后续可以重复 Stage 50。
- timeout 不增加 Boss 连败、不改进度、不 revive、不 fallback、不结算 Reward。
- profession 在进行中的 Boss battle 禁止切换；normal / elite 可切，但只从下一场 snapshot 生效。
- M4 encounter metadata 必须保留 profession snapshot，当前场 Profession EXP 发给 snapshot profession。
- M4 victory 顺序必须是：battle finished fact → synchronous reward settlement → reward/growth events → stage progression → intermission → next encounter。
- BattleSessionController 可以编排注入的 Reward Settlement service，但不得自己复制奖励公式、成长公式、ResourceWallet 逻辑或 UI 逻辑。
- MainController `_process(delta)` 仍先调用 SessionController.advance(delta)，M3 Loot bridge / collector 在其后处理；M4 Growth 不得搬到 MainController 事后结算。
- Combat log formatter、Debug UI 与普通 UI 都不得修改 live battle state、长期成长或消耗 RNG。
- Session event history 在当前版本可完整保留供测试，但 UI 必须增量消费；长期 soak 前需要 bounded / streamed history 策略。

## 9. M4 Reward / Progression 专项规则

- `BattleRewardResolver` 只负责根据正式 Stage / policy 解析奖励，不修改长期状态。
- `CharacterProgressionService` 复用 `ProgressionMath`，支持单笔 Character EXP / Profession EXP 连续多级升级。
- 角色每级永久 foundation growth 继续使用当前 Balance：HP +6 / ATK +1.5 / DEF +0.45。
- 当前境界层 Lv.100 后，剩余 Character EXP 按配置的 70% 且 `floor` 转 Cultivation；Lv.100 `current_exp = 0`。
- Cultivation 在 M4 只累积，不自动执行小层 / 大境界突破。
- `ResourceWallet` M4 第一版只正式接入 Gold；不提前实现 Equipment Essence / Boss Core。
- Profession Alpha 只实现 Lv.1～30；达到 Lv.30 后 `profession_exp = 0`，后续经验不 bank。
- M4 只让当前 StatCalculator 已支持的属性型 milestone 自然生效；不得借 Lv.30 milestone 顺手实现尚未存在的 Fighting Spirit / Hunting Rhythm / Mana Surge Combat runtime。
- Boss first progression clear 在 M4 只实现 Character EXP +100%；不实现 Boss Core 或 First Kill Epic+ Loot。
- Reward / Growth UI 只消费 settlement result / snapshot，不参与成长计算。
- Save / Load、Offline 只保留数据边界，不在 M4 实现。

## 10. 开发调试入口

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

M1 已提供无 UI 的战斗 Demo。

M2 DebugCharacterBuilder 按正式 level_up / breakthrough 规则重建 canonical foundation；Set Level 不得只改 level。Global layer 是唯一权威境界输入，major realm / minor_layer 从 Progression 配置派生。Debug Set Stage 仅无 active battle 时允许。Batch simulation 必须调用正式 CombatEngine，并使用独立 state 与 seed stream，不污染 live Session。

调试入口不得出现在正式发布构建中。

## 11. 代码质量要求

- 单个脚本职责清晰，避免巨型 God Object。
- 核心公式写成可单测的纯函数。
- 重要常量不要散落魔法数字，放入配置或数据定义。
- CombatEvent sequence 必须严格递增，sim_time 必须非递减。
- StageRepository 返回独立数据，不允许运行时用 baseline formula 覆盖 `stages.json`。
- CombatEngine 不直接发奖励。
- BattleSessionController 只编排跨场流程与注入的 M4 settlement，不自行复制 Reward / Progression domain 逻辑。
- Session event sequence 必须严格递增，session_time 必须非递减。
- 跨场 CombatEvent envelope stream sequence 必须严格递增；stage / seed / profession metadata 必须在 encounter 开始时固定，不能回读 later SessionState 作为当前场身份。
- 对存档 Schema 做版本字段和迁移入口。
- 新增系统时优先考虑向后兼容已有存档。
- 中文 UI 文案与内部 key 分离，为未来国际化预留空间。
- 浮点主属性在最终汇总/显示阶段再取整，避免中间步骤累计误差。

## 12. 当前开发顺序

已完成：

- M0：Balance 配置、角色根基、职业即时属性、ProgressionMath、CombatMath、测试基础
- M1：Stage/Enemy、GameRNG、Primary Skills、CombatState/Event/Result、确定性单场 CombatEngine、CLI Demo
- M2：首个可玩竖切、SessionController、最小中文 UI、连续推进、失败/复活/Boss fallback、开发调试面板
- M3：装备闭环；M3-01～M3-07 全部 Approved / merged
- M4 Design：`M4_REWARD_PROGRESSION_SPEC_V0.1.0.md` Design Review Approved / Final
- M4 Tracking：GitHub Issue #5 Closed / completed
- M4-01：Reward 数据契约，Review Approved / merged；checkpoint `b5c054be303675e2d453460d7907a6c52230e327`
- M4-02：Character Growth，Review Approved / merged；checkpoint `204d5e27da4d04dd3fe9ef79f52cc726b96de0a7`
- M4-03：Profession Growth + ResourceWallet，Review Approved / merged；checkpoint `1fc1dd9b22aef0e14e42eaef3c1bedd2f8c9460e`
- M4-04：Reward Settlement，Review Approved / merged；checkpoint `15d171d7e1d330d1825d7e946d73312ca11975e8`
- M4-05：Session Integration，Review Approved / merged；checkpoint `394751ac65146b94782736bcad4b4b7d425ec6b6`
- M4-06：Main UI，Review Approved / merged；checkpoint `6ec1705af4359bd6dbe5bbd7ff054d9e918c7c65`
- M4-07：Finalization，Review Approved / merged；checkpoint `77956446e39bebb40473f48261e6c8a5f506d2ce`
- M4 最终基线：Godot 4.7.2 / 44 suites / 6878 assertions / 0 failures；30 / 30 acceptance PASS

当前阶段：

- M4 Completed / Approved
- 下一里程碑尚未启动

在新的正式规格与 tracking issue 建立前，不得自行开始 M5 或其他未来系统；也不得借下一阶段重写 M2～M4 已批准边界。

## 13. 每次代码改动前

Codex 应先：

1. 阅读相关 Decision。
2. 阅读当前正式规格、GitHub tracking issue 及当前子阶段范围。
3. 阅读 GDD 对应章节。
4. 阅读最新 Balance 文件对应章节。
5. 检查现有数据结构和相关测试。
6. 明确此次改动是否改变正式设计。
7. 判断改动风险级别并确定匹配的验证范围。

若改变正式设计，先更新文档和 CHANGELOG；不得自行替设计侧拍板。

## 14. 每次代码改动后的验证分级

不得机械要求所有改动都执行完整审计和全量回归。验证范围按风险决定。

### 低风险

例如 UI 文案、Label / Margin / 尺寸、非规则 Tooltip、普通 Debug 展示：

- 运行直接相关验证
- 必要时做最小 smoke
- 不要求完整 M0～当前里程碑回归

### 中风险

例如数据字段、Validator、Reward Result、Progression Service 局部算法、ResourceWallet：

- 运行相关 unit tests
- 运行必要 integration tests
- 检查受影响的数据契约 / fixture

### 高风险

例如 BattleSessionController、encounter transition、reward settlement timing、CombatState snapshot、profession snapshot、RNG boundary、atomic settlement、large delta：

- 运行直接相关 unit / integration tests
- 运行确定性 / snapshot / RNG 隔离回归
- 涉及 Session 时检查 10 / 30 / 60 FPS 与 large-delta
- 涉及 M3 共存边界时检查 Loot isolation

### Milestone Finalization

每个新里程碑 Finalization 执行完整正式回归、Main smoke 与最终 Review；M4-07 已按此策略完成。

所有代码改动仍应检查：

- `git diff --check`
- 是否破坏正式配置 Schema
- 中文显示名与内部 ID 是否分离
- 数值是否符合最新正式文档
- 如实现正式新规则，是否需要同步 CHANGELOG

## 15. 禁止事项

- M2 已冻结；未经明确批准的 bugfix / maintenance 范围，不得继续扩大或重写 M2。
- M3、M4 已完成；不得借后续阶段重写其已批准 Equipment / Loot / Reward / Progression 边界。
- M4 maintenance 必须继续遵守 `docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`、D-020～D-024 与最终验收边界。
- 不得为了快速实现把单件装备、单个 Boss 或某一 Stage 的逻辑散落硬编码在 UI / Session 脚本中。
- 不得以动画信号决定实际伤害时机或成长结算时机。
- 不得让 CombatEngine 负责关卡奖励、掉落、最高关、复活、Character EXP、Profession EXP、Cultivation 或 Gold。
- 不得让 MainController 在 `Session.advance()` 返回后补发本应在 encounter boundary 同步生效的成长奖励。
- 不得让 UI 自己计算下一关、5 秒复活、Boss 连败、fallback 或成长结果。
- 不得把 SessionController 变成场景节点状态的附属品或把 UI 当作 Session / Growth 真相源。
- 不得在 active battle 中直接改 current stage、Set Stage 或立即应用 continue challenge。
- 不得在 pre-flight 通过前消耗 battle seed，也不得对已分配 seed 做 rollback / reuse。
- 不得把 `max_processed_events` / `max_battle_duration` 当作玩家 defeat。
- 不得直接在 CombatEngine 中调用全局不可控 RNG。
- 不得为 M4 Reward 新增随机流或复用 Combat / Session / Loot RNG。
- 不得未经文档修改就擅自重写核心公式。
- 不得添加体力、签到、充值战力等与项目红线冲突的设计。
- 不得用新的高阶系统直接让旧成长系统整体失效。
- 不得为了方便测试而压缩正式玩家的长期成长曲线。
- 不得把“完整审计 + 全量回归”当作所有小改动的固定仪式；按实际风险验证，在里程碑 Finalization 再完整收口。

## 16. ChatGPT → Codex 工作流、提示词与推理档位

项目默认采用：**ChatGPT 负责设计 / 拆解 / 风险判断 / Review，Codex 负责实现与验证。**

### 16.1 Codex 提示词原则

ChatGPT 在给 Codex 任务前应先把正式需求、边界、关键实现约束、风险点和验收标准分析清楚，再给出可直接执行的提示词。

提示词以 **精准、够用、不重复** 为默认原则：

- 保留会影响实现正确性的目标、范围、硬边界、关键算法 / 数据契约、禁止事项、测试要求与最终汇报项。
- 已经存在于正式 Spec / Decision / Issue 且 Codex 会先读取的长篇背景，不重复大段抄写；只引用必要章节或强调本阶段容易误解的规则。
- 不为“显得完整”机械重复同一边界多次，不加入与当前阶段无关的未来设计。
- 能用清晰短规则表达的，不扩写成长篇解释。
- 精简不能牺牲准确性；遇到高风险边界、历史兼容或容易误实现的规则，可以保留必要细节。

目标是让 Codex 更快抓住真正约束，而不是单纯追求提示词越短越好。

### 16.2 默认使用 high

当 ChatGPT 已经完成设计与任务拆解、Codex 主要负责按明确方案落地时，默认使用 **high**。

典型 high 任务：

- 明确 Spec 下的数据模型、Repository、Validator、Service、UI 局部实现。
- 有清楚输入 / 输出 / 边界的领域逻辑。
- 常规测试补充、局部 bugfix、已确定方案的跨文件实现。
- 当前阶段类似 M4-01、M4-02 这类“设计已定，按约束实现”的工作。

M4-06 Main UI 使用 **high**。

如果没有特别提示，默认即为 high，不需要用户每次询问。

### 16.3 何时升级到 xhigh

当任务需要 Codex 自己承担明显更多的跨系统推理、架构判断或根因分析时，使用 **xhigh**。

典型情况：

- 同时牵涉多个核心系统，正确性依赖复杂生命周期或调用顺序。
- Session / snapshot / deterministic / RNG isolation / atomicity 等高风险边界交织。
- 复杂跨系统 bug，根因不明确，需要阅读较多旧代码自行定位。
- 大型重构或迁移，需要在多个可行方案间做工程取舍。
- 复杂 Code Review / 根因分析，不能只按既定实现清单执行。
- high 连续实现偏离正式设计，且问题不是提示词遗漏造成的。

M4-05 Session Integration 与 M4-07 Finalization 使用 **xhigh**。

### 16.4 何时使用 max

**max 不是常驻档位，只用于少数确实值得最高推理成本的任务。**

典型情况：

- xhigh 已尝试仍无法稳定定位或解决的复杂问题。
- 仓库级、大范围架构重构，且存在多个互相制约的核心边界。
- 极复杂跨系统故障，现象与根因距离很远，需要大量代码路径联合推断。
- 关键里程碑最终审查中发现高风险疑点，需要做非常重的全局根因分析。

不要仅因为“任务重要”就使用 max；如果方案已由 ChatGPT 定清，执行工作即使文件较多通常仍可使用 high / xhigh。

### 16.5 档位选择责任

用户不需要每次询问该用哪个档位。

ChatGPT 在给出 Codex 实现提示词前自行判断：

- 默认 high。
- 需要 xhigh 时，明确告诉用户本阶段建议切到 xhigh，并说明核心原因。
- 需要 max 时，明确说明为什么 high / xhigh 不够，以及 max 的具体收益点。

推理档位必须通过 Codex / 产品本身的模型设置选择；**不要把“high / xhigh / max”写进提示词正文并假装它能配置 reasoning effort**。ChatGPT 应在可复制提示词之外告诉用户建议档位。

档位选择的目标是 **在保证实现正确性的前提下控制额度与执行成本**，而不是默认追求最高档位。
