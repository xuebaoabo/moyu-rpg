# 《摸鱼修炼录》项目设计文档（GDD）

**文档版本：v0.2.0**

**基线日期：2026-08-25**

**状态：M0～M10 Completed / Approved；M10 final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`；Issue #12 Closed / Completed；M11 Design Frozen；Batch A Completed / Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Batch B Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`；Batch C Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`；Batch D Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`；Batch E Implementation Complete / Human Acceptance + Independent Review #2 Pending；Issue #13 Open**

> 本文档是项目“真相源（Source of Truth）”。任何聊天中的设计、数值、规则，如果没有同步进入本文档，则不视为正式定案。

---

## 0. 项目硬约束

1. Windows 10/11 可运行。
2. 简体中文为第一优先语言。
3. 不追求高成本美术，2D / UI 驱动，优先把资源投入到系统、数值和长期养成。
4. 单机优先，不强制联网。
5. 核心体验是：自动战斗、装备 Build、职业成长、等级/修炼、战斗力增长。
6. 适合上班摸鱼：低操作频率、可静音、可小窗口、可低帧率/静态模式。
7. 长线养成为硬约束：装备、职业、境界、战斗力不能在几天内毕业。
8. 新系统应建立在旧系统之上，不允许频繁用“新货币/新装备”让旧系统整体报废。
9. 不做体力、不做强制每日签到、不做强化失败碎装、不做充值战力。
10. 当前技术基线：Godot 4.7.x + GDScript；数据驱动设计。

---

# 1. 第一版目标：Alpha v0.1

Alpha v0.1 不追求内容量，而是验证以下核心闭环是否“上头”：

**自动战斗 → 掉落 → 装备筛选 → 换装 → 战斗力上涨 → 升级/修炼 → Boss → 新区域 → 继续挂机**

第一版必须完整跑通：

- 1 个可控主角色
- 3 个基础职业
- 角色等级
- 修炼境界
- 自动战斗
- 5 个区域 / 50 个关卡
- 普通怪、精英、Boss
- 8 个装备槽
- 4 个装备品质
- 随机词条
- 战斗力计算
- 装备强化（槽位永久强化）
- 掉落与自动分解
- 本地存档
- 7 天离线收益
- 中文 UI
- 办公/静态模式

---

# 2. 玩家核心循环

## 2.1 在线/后台

1. 角色自动攻击。
2. 击杀怪物获得经验、修为、金币、职业经验和装备。
3. 普通关卡首次击败后自动推进。
4. 玩家可以选择任一已经正式通关的 Normal Stage 进行稳定在线挂机；Elite / Boss 不属于 M8 V1 手动挂机选择。
5. 自然 progression 卡在 Normal / Elite 时继续沿用失败 → 复活 → 重试；UI 提供“前往挂机”，不新增通用 N 连败自动 fallback。
6. Boss 既有三连败 fallback 保留；有合法显式挂机选择时优先返回该关，否则返回系统维护的最高稳定 Normal。
7. 玩家从 farming 点击“继续推进”后，如 progression challenge 失败，恢复此前 resolved farming stage；该规则适用于 Normal / Elite / Boss。
8. 玩家回来时只需处理“值得看的装备”和关键成长点。
9. 普通操作目标：30 秒～2 分钟完成一次整理。

## 2.2 离线

离线期间使用与 Online 相同的 resolved farming selection：显式选择合法已通关 Normal 时优先使用；选择为自动时使用系统维护的最高稳定 Normal。Alpha v0.1 不允许离线首次击败新 Boss。

目的：

- 防止离线后一次跳过大量内容。
- 保留玩家回来后突破 Boss 的阶段目标。
- 简化首版离线模拟。

---

# 3. 核心属性

第一版只保留真正影响 Build 的属性，避免属性过载。

| 属性 | 初始值 | 说明 |
|---|---:|---|
| 生命 HP | 120 | 归零即战斗失败 |
| 攻击 ATK | 10 | 所有首版职业的主要伤害基础 |
| 防御 DEF | 5 | 降低直接伤害 |
| 攻速 APS | 1.00/s | 每秒普通攻击次数 |
| 暴击率 CRIT | 5% | 普攻和允许暴击的技能触发 |
| 暴击伤害 CDMG | 150% | 暴击伤害倍率 |
| 穿透 PEN | 0 | 直接减少目标有效防御 |
| 技能急速 HASTE | 0% | 缩短技能冷却 |

Alpha v0.1 暂不加入：命中、闪避、格挡、韧性、元素抗性。  
这些属性将在世界升格后作为“新规则”逐步开放。

---

# 4. 基础战斗公式

## 4.1 普通攻击

原始伤害：

`RawDamage = ATK`

技能伤害：

`RawDamage = ATK × SkillCoefficient × SkillDamageMultiplier`

有效防御：

`EffectiveDEF = max(0, TargetDEF - PEN)`

防御减伤：

`DamageReduction = min(0.80, EffectiveDEF / (EffectiveDEF + 100))`

最终非暴击伤害：

`FinalDamage = RawDamage × (1 - DamageReduction)`

暴击：

`CritDamage = FinalDamage × CDMG`

暴击率首版硬上限：`75%`  
攻速首版硬上限：`5.0 次/秒`  
防御减伤首版硬上限：`80%`

> 上限的目的不是限制长期成长，而是防止首版公式被单一属性彻底击穿。高阶世界会通过新机制扩展上限或改变规则。

## 4.2 技能急速

`RealCooldown = BaseCooldown / (1 + HASTE)`

例如 HASTE = 50%：

`10秒技能 → 6.67秒`

首版技能急速上限：100%。

## 4.3 M1 单场战斗运行时

M1 战斗内核采用事件驱动模拟时间轴，维护独立的 `simulation_time_seconds`，不以 `_process()`、动画帧、物理帧或 UI 刷新决定伤害时机。CombatEngine 同时支持：

- `advance(delta_seconds)`：供未来实时显示按任意刷新频率推进。
- `run_to_completion()`：直接跳到下一战斗事件，供测试、调试和未来快速模拟使用。

同一玩家战斗快照、敌人、技能配置和 RNG seed，在 10 / 30 / 60 FPS 与 `run_to_completion()` 下必须得到相同结果和规范化事件序列。

战斗开始时复制玩家最终属性和敌人属性形成独立 CombatState。战斗中的外部升级、职业切换或后续装备变化不能修改当前场，只从下一场生效。CombatEngine 只负责单场战斗并输出 CombatResult 与 CombatEvent；奖励、掉落、推关、复活、Boss 首杀和离线结算由更高层系统处理。

CombatEvent 至少包含严格递增的 `sequence`、非递减的 `sim_time`、事件类型、来源、目标和 payload。UI 只能消费事件，不能通过动画回调反写战斗结果。

## 4.4 攻击调度与确定性顺序

- 玩家普通攻击间隔为 `1 / CappedAPS`；APS <= 0 时不调度普通攻击。
- 玩家第一发普通攻击发生在一个完整攻击间隔后，不在 t=0 立即发生。
- M1 敌人默认 APS=1.0，因此第一发普通攻击为 t=1.0；该 APS 来自运行时配置。
- 第一主动技能在 t=0 Ready 并自动释放；技能冷却从实际释放时刻开始。
- 技能与普通攻击使用独立计时器，释放技能不会推迟已经安排好的普通攻击。

同一模拟时间戳从 M10 起固定按以下顺序结算：

1. `boss_mechanic`
2. DOT / `status_tick`
3. 玩家主动技能
4. 玩家普通攻击
5. 敌人普通攻击
6. `status_expire`

Normal / Elite 没有 Boss mechanic 时，既有五类事件的相对顺序不变。Boss mechanic 的 trigger / phase / expiry 必须在 CombatEngine simulation timeline 中处理，不得由 SceneTree Timer、MainController `_process()`、动画或 UI 决定。

每个伤害 packet 后立即检查死亡并将 HP clamp 到 0；死亡后，同时间戳尚未执行的攻击全部取消。因此玩家与敌人普通攻击同时时，玩家先击杀敌人后，敌人本次攻击不会发生。

HP、伤害和中间计算使用浮点数。`attempted_damage` 表示公式伤害，`effective_damage` 表示目标实际损失的 HP；DPS 使用 `TotalEffectiveDamage / BattleDuration`，不计 overkill。当 `duration_seconds <= time_epsilon` 时，`average_dps = 0.0`，作为“瞬杀、平均战斗 DPS 无可定义值”的 sentinel，并不表示真实 DPS 为 0；未来 UI 应显示“瞬杀”而不是“0 DPS”。

所有战斗随机必须由独立 GameRNG/seed 注入。每个实际执行且允许暴击的伤害 packet 恰好消耗一次暴击 roll；不可暴击的 DOT 和 M1 敌人普通攻击不消耗 roll。Combat RNG 与未来 Loot/Affix RNG 使用不同随机流。

单场战斗的技术安全 timeout 为 600 秒模拟时间，超时结果明确为 `timeout`。该安全阀不等于 Boss 战 180 秒的未来 UI 提示规则。

## 4.5 M1 第一主动技能

M1 只实现三个基础职业的第一个主动技能，技能数据必须配置化：

- 战士重斩：4.0 秒基础 CD，单段 180% ATK，可暴击。
- 游侠连射：4.5 秒基础 CD，同一时间戳按 hit 1 → 2 → 3 结算 3 × 70% ATK，每段独立暴击；目标中途死亡后不执行后续段，也不再消耗 RNG。
- 法师火球术：5.5 秒基础 CD，直接伤害 220% ATK，可暴击；命中且目标仍存活时施加 4 秒灼烧。

灼烧每秒基础伤害为：

`ATK_snapshot × 0.25 × SkillDamageMultiplier_snapshot × BurnDamageMultiplier_snapshot`

灼烧在施加后的 t+1 / t+2 / t+3 / t+4 结算，共 4 Tick，默认不能暴击。施加或刷新时快照来源 ATK、PEN、技能伤害倍率和灼烧倍率；每次 Tick 使用目标当前 DEF。重复施加同来源 `burn` 时刷新到期时间并更新来源快照，但不重置已经存在的下一次 Tick 节奏。

M1 不实现第二主动技能、职业战斗被动、传奇词条或 Boss 特殊机制。

## 4.6 M2 跨战斗 Session 层

M2 在 CombatEngine 之上新增独立的 BattleSessionController / BattleSessionState。CombatEngine 继续只负责一场战斗；Session application 层负责：

- current stage、highest cleared 与 highest stable normal
- 连续战斗、暂停、intermission 与复活 timer
- 每场 CombatEngine / EnemyState / CombatState 的重新创建
- 独立 session RNG 与每场 combat RNG
- 首次通关推进、重复关刷取与 Stage 50 完成状态
- Boss 连败、fallback 与 continue challenge
- timeout technical stop
- Session events 与 UI 可读状态
- 当前 Engine CombatEvent cursor 与跨 battle 稳定 bridge queue

UI 的 `_process(delta)` 只能调用 `BattleSessionController.advance(delta)`。Session 时间不得绑定动画或 FPS；一次 advance 跨过 battle / intermission / revive 边界时必须继续消费 leftover delta。同 CharacterState、Stage、profession、session seed 和用户输入序列，在 10 / 30 / 60 FPS 下必须得到相同 battle result / seed / Stage transition / Boss fallback / Session event 序列。

M2 Session runtime 首轮参数：

- victory 后 encounter transition：0.5 秒
- defeat 后 revive：5.0 秒
- Boss fallback 阈值：同一 Boss 连败 3 次
- Boss Build 瓶颈提示：战斗模拟时间 180 秒
- 单次 advance 使用足够高的 transition 技术 guard，首轮 10000

0.5 秒正间隔是必要规则：M1 允许 t=0 技能瞬杀，没有正间隔会让低级关连续战斗在同一 Session timestamp 形成零时间循环。该值后续可依据试玩调整并记录 CHANGELOG。

每场 encounter 先完成不消耗 session RNG 的 pre-flight：验证 Controller 依赖与 runtime config，读取并验证 Stage，构造合法玩家最终属性、存活 EnemyState 与职业第一技能。任一 pre-flight failure 直接 technical stop，不消耗 seed、不增加 attempt / battle serial、不产生 encounter started。

Pre-flight 通过后，每个 start attempt 才从 session RNG 恰好取得一个 battle seed，创建独立 combat RNG / Engine。Seed 分配后不回滚、不复用；start attempt serial 立即增加。`start_battle()` 接受成功后才增加 battle serial、更新 last battle seed 并产生 encounter started；若 Engine 异常拒绝 start，已分配 seed 保持消耗，battle serial 不增加并进入 technical stop。不得复用上一场 mutable CombatState；玩家每场从最大 HP 开始，不继承残血。

进行中的 battle 内，`current_stage_number` 必须始终等于 active encounter 的 Stage。continue challenge 只能登记下一 encounter 的 pending target，不得中途替换 Engine 或改写当前 Stage。

## 4.7 CombatEvent 增量消费与 termination reason

M2 保留 `CombatEngine.get_events()`，并增加 `get_events_since(sequence_exclusive)`：只返回 sequence 大于 cursor 的事件副本，无新事件返回空数组；sequence <= 0 返回已有全部事件。实现利用单场连续 sequence 直接定位起始 index。

BattleSessionController 为 active Engine 维护 cursor，在 start 接受后、每次 Engine 推进后、解释结果前以及替换 / 释放 Engine 前 drain 新事件。每条事件进入 Session 级稳定 envelope，至少携带跨场 stream sequence、battle serial、固定 stage / battle seed、combat sequence 与完整 CombatEvent。`drain_pending_combat_events()` 返回 queue 的 deep copy 后清空；一次可以包含多个 battle serial。MainController 不追踪 per-engine cursor，只消费该 Session 出口，因此一次大 delta 跨多场也不能丢失旧 Engine 的事件。事件读取不得消耗 RNG 或改变模拟结果。

M2 可以暂存完整 Session event history 供测试，但 UI 必须增量消费，不得每帧复制全部历史。长时间 soak / 后续里程碑前再落实 bounded history 或流式策略，本里程碑不提前实现复杂 ring buffer。

CombatResult 增加 `termination_reason`，与 `battle_ended` event reason 一致，当前正式值包括 `unit_died`、`max_battle_duration`、`max_processed_events`。现有 outcome `victory / defeat / timeout` 不变。

任何 timeout 在 Session 中一律是 technical stop：停止自动战斗、显示原因，不计 victory / defeat，不改变关卡进度，不增加 Boss 连败，不复活、不 fallback。180 秒 Boss 提示只显示“当前 Build 可能遇到瓶颈”，不结束战斗；M1 600 秒仍是单场技术上限。

## 4.8 M2 里程碑范围

M2 建立 1280 × 720 的最小简体中文 Main Scene，实时显示 CharacterState、玩家/敌人 HP、Stage、Session phase、Combat log 与战斗统计，并提供开始/暂停、继续挑战、职业选择和仅 Debug build 可见的调试面板。

M2 普通战斗不结算角色经验、职业经验、金币、修为、Loot 或装备。已有 CharacterState 数值只用于显示与 Debug；奖励闭环、装备、存档、离线和正式 Boss mechanics 属于后续里程碑。

DebugCharacterBuilder 以 global layer 为唯一权威，通过 Progression 配置派生 major realm / minor layer；不接受矛盾三元组。Debug Set Stage 采用无 active battle 才允许的方案 A，active battle 中必须返回 false，不能篡改 encounter identity。

---

# 5. 战斗失败规则

角色死亡无装备损坏、经验损失或金币损失。M2 跨场正式规则：

- normal / elite defeat 不改变通关进度，进入 5 秒 revive，之后满 HP 重试同一 Stage。
- Boss 第 1 / 2 次 defeat 各进入 5 秒 revive，之后重试同一 Boss。
- Boss 第 3 次 defeat 仍先完成 5 秒 revive，再退回 M8 resolved farming stage：合法显式选择优先，否则使用 `highest_stable_normal_stage`。
- fallback 后进入明确 farming mode，自动战斗重复该普通关，不会自行爬回 Elite / Boss。
- 玩家点击“继续推进”时只登记 next-encounter progression route。当前 farming battle 继续按原 Stage 结算；victory 的 0.5 秒 intermission 或 defeat 的 5 秒 revive 完成后，下一 encounter boundary 才应用派生 target。重复点击幂等。

首次 victory 仅在 `current_stage == highest_cleared + 1` 时提高 highest cleared；normal 首次通关同时更新 highest stable normal。首次通关在 0.5 秒 intermission 后推进下一 Stage。已通关关卡 victory 只在 0.5 秒后重复当前 Stage。Stage 50 首次胜利设置 progression complete，禁止 Stage 51，之后可以重复 Stage 50。

## 5.1 M8 Progression / Farming navigation

M8 起正式拆分：

- `highest_cleared_stage`：历史 first-clear progression truth；只前进，不因选关或重复挂机倒退；
- `highest_stable_normal_stage`：系统维护的最高已通关 Normal，是自动模式默认安全挂机关；玩家选择不得覆盖；
- `progression_target_stage`：progression 未完成时由 `highest_cleared_stage + 1` 派生；完成时为 none，不持久化第二套 target；
- `selected_farming_stage_number`：0 表示自动；正数必须是存在、已通关、Normal 的显式偏好；
- `online_activity_mode`：长期玩家意图 `progression / farming`；
- `current_stage_number`：仅为 Session 当前 / 下一 encounter runtime Stage，不再是 Save v2 长期导航权威。

统一 farming resolver：正数 selection 先严格验证后使用；只有 selection 为 0 才使用 `highest_stable_normal_stage`。非法 persisted selection 不能静默 fallback。尚未通关任何关卡时 resolved farming stage 为 none，不能默认刷 Stage 1，也不能进入 farming mode。

M8 farming victory 是正常 repeat-clear：Character EXP、Cultivation、Gold、encounter-start Profession EXP、Loot 与 Safe Auto Salvage 均继续；`first_progression_clear = false`，不推进 highest cleared / stable normal，不修改 first-clear、Boss Core、progression complete 或已有解锁记录。

产品入口泛化为“继续推进”。从 farming 发起的 progression challenge 失败后，在 revive / next-encounter boundary 恢复此前 resolved farming stage；自然 progression 的 Normal / Elite defeat 不自动 fallback。Boss 三连败 fallback 继续存在，但目标改为统一 resolved farming stage 并进入明确 farming mode；从 farming 再挑战 Boss 的第一次失败即恢复 farming，不需要重新累计三次。

Active battle 中的 farming / progression route 只登记下一 encounter intent，不修改当前 CombatState。正式 boundary 顺序为：当前 encounter fact 与 Reward / Stage progression 完成并固定不可变 Loot metadata → intermission / revive → pending breakthrough → 显式 route → challenge-failure / Boss fallback / scheduled route → target validation → no-RNG pre-flight → seed allocation / accepted start。实际 Loot ownership 继续由既有 Main post-advance pipeline 在同帧 Save 前完成，不新增 Session↔Main acknowledgement。Rejected selection 与 no-op 本身 0 RNG；large delta 不得越过 pending intent。

M8-04 Main 产品 UI 使用独立紧凑 FarmingPanel：推进目标只由 `highest_cleared_stage + 1` 派生并读取正式 Stage 类型，完成时明确停在第 50 关；当前挂机严格复用 `FarmingStageResolver`。选择器只提供自动项与已通关 Normal，并以 Stage number metadata 调用正式 Session request API；“前往挂机”与“继续推进”在 active battle 中只登记下一 encounter。selection 只有在正式 response `pending_route_changed` 为 true 时才声明本场结束后生效；next-encounter feedback 绑定 response pending route，普通 feedback 绑定 Session event sequence，route 被替换 / 消费或新 progression defeat 出现后旧反馈失效。自然 progression 的 Normal / Elite defeat 只显示轻量挂机建议，不自动切换，不新增失败计数。M8-04 已 Completed / Approved；implementation checkpoint 为 `b1d1f286f5361889ce5f59a45ac15826c5a06cf5`，Code Review Fix checkpoint 为 `4a32173122aab1b718854459b2fb77cc43295d99`。

---

# 6. 战斗力

战斗力是“综合参考值”，不是绝对真理。

## 6.1 预计 DPS

`ExpectedDPS = ATK × APS × [1 + CRIT × (CDMG - 1)]`

穿透暂以标准目标折算：

`OffenseScore = ExpectedDPS × (1 + PEN / 100)`

## 6.2 有效生命

`DamageReduction = min(0.80, max(0, DEF) / (max(0, DEF) + 100))`

`EHP = HP / (1 - DamageReduction)`

EHP 与实际承伤共用同一减伤公式和 80% 上限：HP=120、DEF=5 时 EHP=126；HP=100、DEF=1000 时 EHP=500。

## 6.3 战斗力

`BattlePower = floor(OffenseScore × 8 + EHP × 0.4)`

说明：

- 攻击权重较高，保证换武器时反馈明显。
- 生存属性仍然贡献战斗力。
- 传奇规则词条、流派联动不保证完全反映在战斗力里。
- UI 以后同时展示“战斗力、预计 DPS、生存评分、当前 Boss 评分”。

因此允许出现：

> 战斗力 -4%，但当前 Boss DPS +31%

---

# 7. 等级系统

## 7.1 小阶段等级

每一个“境界层”都有：

`Lv.1 ～ Lv.100`

升级经验需求：

`ExpToNextLevel = floor(100 × Level^1.65)`

每次升级永久获得 HP +6、ATK +1.5、DEF +0.45。该成长写入角色永久 foundation，与当前职业解耦；切换职业不能修改 foundation，境界突破也不能使 foundation 下降。

Lv.100 后：

- 不再继续升级。
- 多余战斗经验的 70% 自动转换为修为。
- 玩家通过境界突破进入下一层后，等级回到 Lv.1。

---

# 8. 修炼与境界

Alpha v0.1 实装 4 个大境界，每个大境界 9 层：

1. 凡体境
2. 炼体境
3. 聚气境
4. 筑基境

`global_layer` 是正式境界层映射权威；`major_realm / minor_layer` 必须由同一份 Progression 数据派生，不允许业务逻辑分别维护三套可能漂移的状态。

数据结构必须支持未来继续增加：金丹、元婴、化神、返虚、合道、天人、圣境、神境……

## 8.1 修为获得

来源：自动战斗、闭关、Boss 首杀、特殊装备、职业被动。

基础闭关：

`修为 +10/分钟`

闭关方向首版只有 3 个：

### 炼体
- 修为正常获得
- 永久 HP 成长略高

### 锻骨
- 修为正常获得
- 永久 DEF 成长略高

### 悟道
- 修为 -10%
- 职业经验 +20%

## 8.2 小层突破

例如：`炼体三层 → 炼体四层`

条件：
- 当前层达到角色等级上限（Alpha 为 Lv.100）
- 当前修为达到该层正式需求

小层突破由玩家主动触发，确定成功，不使用随机失败。

成功时：
- 消耗本次正式修为需求；
- 超出需求的修为继续保留；
- `global_layer` 精确推进到下一层，并由统一 resolver 派生 realm / minor layer；
- 当前等级回到 Lv.1，当前层经验清零；
- 已获得的永久 foundation、Profession progression、Equipment、Stage progression 不回退。

## 8.3 大境界突破

例如：`炼体九层 → 聚气一层`

正式显式条件：
- 当前层达到角色等级上限（Alpha 为 Lv.100）
- 修为达到该大境界正式需求
- 对应 Boss Core / required materials 数量足够

Alpha v0.1 采用确定性突破，不做纯 RNG 卡进度。

成功时原子消费：
- 本次大境界所需修为；
- 对应 Boss Core ×1（或数据定义的 required amount）。

超额修为保留；其它长期成长不重置。

### 8.4 突破准备度

Alpha v0.1 的突破准备度不是第四种持久化资源，而是当前显式条件的派生摘要。

组成：等级完成度、修为完成度，以及大境界所需材料完成度；各 required component 按 0～1 归一化后等权平均，向下取整为 0～100%。

只有所有显式条件都满足时准备度才为 100%，并且：

`is_eligible == true  <=>  readiness == 100%`

UI 必须同时展示具体缺失条件，不能只展示百分比。

### 8.5 突破与进行中的战斗

active battle 中发起 eligible 突破只登记 pending intent，不改变当前 CombatState。当前 encounter 先按旧快照完成，既有 Reward Settlement 与 Stage progression 正常完成；pending breakthrough 在下一 encounter preflight 前重新校验并提交，下一场才使用新 global layer。

无 active CombatState 且处于安全状态时，可以直接执行 eligible 突破。

筑基九层是 Alpha 当前境界内容上限，不伪造下一境界、不消费修为或材料。

---

# 9. 大境界功能解锁

| 境界 | 解锁 |
|---|---|
| 凡体境 | 装备、自动战斗 |
| 炼体境 | 槽位强化、自动分解 |
| 聚气境 | 职业专精预览、第二技能槽 |
| 筑基境 | 传奇规则词条、套装预览 |

从 M6 起，realm-gated feature 使用统一数据驱动 Feature Unlock Resolver，`global_layer` 继续作为境界权威；业务系统、正式 UI 与 Debug 不得分别硬编码大境界名称判断。

M6 正式接入：

- `slot_enhancement`：炼体境一层解锁；
- `auto_salvage`：炼体境一层解锁。

达到炼体境只意味着以上功能变为可用，不会自动执行强化，也不会自动开启 Auto Salvage 设置。聚气境、筑基境表中的第二技能、职业专精、传奇规则词条与套装等仍需后续独立里程碑实现，不能因为 Feature Unlock Resolver 已存在就视为已完成。

---

# 10. 首版职业

首版提供 3 个基础职业：

1. 战士
2. 游侠
3. 法师

玩家可以在非 Boss 战斗中自由切换职业。职业拥有独立职业经验。M2 中，进行中的 Boss battle 禁止切换；normal / elite battle 允许修改 CharacterState profession，但当前 CombatState snapshot 不变，新职业只从下一场 encounter 生效。idle / intermission / revive 期间也可切换，并从下一场生效。

---

# 11. 战士

定位：稳定、耐打、适合首个角色。

即时职业修正：HP ×1.18、DEF ×1.12、ATK ×1.03。切换职业时重新计算，不写入永久 foundation。

职业被动：**越战越勇**  
每持续战斗 5 秒：`伤害 +1%`，最多 10 层，脱离战斗后清空。

技能 1：**重斩**
- 冷却 4 秒
- 180% ATK
- 可暴击

技能 2（聚气境开放）：**战吼**
- 冷却 12 秒
- 8 秒内攻击 +20%

---

# 12. 游侠

定位：攻速、暴击、触发型 Build。

即时职业修正：ATK ×1.02、APS ×1.12、CRIT +4%。切换职业时重新计算，不写入永久 foundation。

职业被动：**猎杀节奏**  
暴击时：`当前所有技能剩余冷却 -0.20 秒`

技能 1：**连射**
- 冷却 4.5 秒
- 连续造成 3 × 70% ATK
- 每一击独立暴击

技能 2：**弱点标记**
- 冷却 10 秒
- 目标 6 秒内受到伤害 +15%

---

# 13. 法师

定位：低攻速、高技能倍率、持续伤害。

即时职业修正：ATK ×1.08、HP ×0.94、技能伤害 ×1.15。切换职业时重新计算，不写入永久 foundation。

职业被动：**法力涌动**  
每次释放技能：`下一次技能伤害 +5%`，最多叠 5 层；释放伤害技能后清空。

技能 1：**火球术**
- 冷却 5.5 秒
- 220% ATK
- 施加灼烧

灼烧：
- 每秒 25% ATK
- 持续 4 秒
- 默认不能暴击

技能 2：**奥术增幅**
- 冷却 14 秒
- 6 秒内技能急速 +35%

---

# 14. 职业长期成长框架

Alpha v0.1 只实际开放职业 Lv.1～30，但数据结构按长期系统设计。

长期正式框架：

`职业 Lv.1～100 → 专精 → 大师 → 觉醒 → 职业融合`

核心规则：

1. 职业切换不清除已获得职业经验。
2. 老职业的成长不能因为换职业而完全失效。
3. 高阶系统将提供“职业传承被动”。
4. 多职业培养最终用于职业融合。
5. 不允许一个职业 2～3 天就永久毕业。

---

# 15. 装备槽位

Alpha v0.1 共 8 个槽：武器、头盔、胸甲、护手、鞋子、项链、戒指、护符。

后续版本再增加腰带和第二戒指。

---

# 16. 装备品质

| 品质 | 随机词条 |
|---|---:|
| 普通 | 0 |
| 稀有 | 1～2 |
| 史诗 | 3 |
| 传奇 | 4 + 1 条规则词条 |

长期预留：神话、远古、太古、圣器、神器。

---

# 17. 装备基础数值

装备有 Item Level。

`BaseStat = SlotBase × 1.12^(ItemLevel - 1)`

掉落 Item Level 按敌人类型区分：

- 普通：`Stage + random(-2, +2)`，最低为 1
- 精英：`Stage + random(-1, +3)`
- Boss：`Stage + random(0, +4)`

Alpha v0.1.1 的词缀 T5 覆盖 ItemLevel 41～54，其中 51～54 是精英/Boss 超前掉落，不新增 T6。

---

# 18. 首版词条池

## 普通词条
- 攻击 +%
- 生命 +%
- 防御 +%
- 暴击率 +%
- 暴击伤害 +%
- 攻速 +%
- 穿透 +固定值
- 技能急速 +%

## Build 词条
- 普攻伤害 +%
- 技能伤害 +%
- Boss 伤害 +%
- 灼烧伤害 +%
- 满生命时伤害 +%
- 低于 40% HP 时伤害 +%
- 暴击时恢复少量生命
- 击杀后 5 秒攻击 +%

## 传奇规则词条（首版 8 条）
1. 灼烧可以暴击
2. 暴击时技能冷却额外 -0.5 秒，每秒最多触发一次
3. 普通攻击有 20% 概率追加一次 60% ATK 攻击
4. 生命低于 40% 时，暴击伤害 +80%
5. 技能释放后，下一次普通攻击伤害 +150%
6. Boss 战开始 15 秒内，伤害 +40%
7. 每 5 次普通攻击，下一次技能伤害 +60%
8. 灼烧结束时爆炸，造成剩余灼烧总伤害的 80%

---

# 19. 装备掉落概率

普通怪基础掉落：

| 品质 | 概率 |
|---|---:|
| 普通 | 70% |
| 稀有 | 24% |
| 史诗 | 5.5% |
| 传奇 | 0.5% |

精英怪：品质抽取结果获得一次“向上重掷”的机会。

Boss：
- 首杀必掉史诗+
- 首杀传奇概率 15%
- 后续重复击杀按精英规则

传奇保底：连续 200 个有效装备掉落未出现传奇，第 200 个必定传奇。

---

# 20. 自动分解

长期目标仍是让玩家可配置：自动分解普通、自动分解稀有、自动分解低 Item Level、保留传奇、保留未解锁图鉴、保留 Build 候选；自动整理最终可扩展为“强烈推荐 / Build 候选 / 收藏价值 / 自动分解”。

但 M6 Auto Salvage V1 采用保守安全策略，不提前实现完整装备评分：

- 只有进入炼体境、`auto_salvage` feature 解锁后才可开启；
- 第一版设置只有“安全自动分解普通装备”；
- 只检查本次刚刚完整生成并正式进入 Inventory 的新掉落；
- 只自动分解 Common；Rare / Epic / Legendary 一律保留；
- 对应槽必须当前已有装备；
- candidate 的全部正式 raw main stat 都必须 `<=` 当前同槽已装备物品对应 main stat，且不存在任何一项更高；
- slot 为空、数据无法确定或任一主属性更高时一律保留；
- 开启功能不扫描历史 Inventory。

Auto Salvage 必须发生在 LootGenerator / EquipmentGenerator 完整消耗既有 Loot RNG、EquipmentInstance 已生成并进入 Inventory 之后，因此打开或关闭自动分解不得改变同 seed 的装备生成序列。

自动分解失败时优先保护玩家所有权：装备继续保留在 Inventory，Equipment Essence 不增加，不回滚已经合法完成的 battle reward、Loot 或 Stage progression，也不因此把整个 BattleSession 切换为 technical stop。

长期目标仍然是：离线回来即使获得 1000 件装备，玩家真正需要手动查看的装备不超过 10 件。Rare+、低 ItemLevel、收藏与 Build 候选等智能规则必须等正式 Equipment Recommendation / Collection 设计后再扩展。

---

# 21. 装备强化：槽位永久强化

装备本体不承担永久强化等级，强化绑定永久槽位。

例如：`武器槽强化 +17`

无论换什么武器，该强化继续存在；空槽也允许提前强化。

M6 正式使用独立 `SlotEnhancementState` 保存八槽强化等级，作为 production 唯一真相源。历史 `CharacterState.slot_enhancement_levels` 从 M6 起只属于 legacy placeholder，不参与正式属性计算，也不与新状态双向同步。

首版槽位强化：`+0 ～ +50`

强化倍率：

`SlotEnhanceMultiplier = 1 + 0.02 × EnhanceLevel + 0.05 × floor(EnhanceLevel / 10)`

其语义只作用于当前该槽 EquipmentInstance 已生成的 `main_stats`；ordinary affix、角色 permanent foundation、职业修正和其它非装备主属性来源不乘该倍率。

强化成本从当前等级 `N` 升到 `N + 1` 时计算：

`GoldCost = floor(100 × 1.18^N)`

`EssenceCost = ceil(2 × 1.12^N)`

Gold + Equipment Essence + SlotEnhancementState level increment 必须作为一个逻辑原子事务提交，不能顺序扣资源后留下半完成状态。

强化 100% 成功，0 RNG，无失败、无掉级、无碎装。炼体境一层通过统一 Feature Unlock Resolver 解锁 `slot_enhancement`。

active battle 中可以完成长期槽位强化事务，但当前 CombatState 快照不被反向修改；新的强化属性从下一 encounter preflight 开始生效。

---

# 22. 首版资源

只使用 5 种核心资源：

1. 金币 —— 常规成长
2. 修为 —— 境界突破；突破成功时消费需求值，超额保留
3. 装备精华 —— 槽位强化
4. 职业经验 —— 职业成长
5. Boss 核心 —— 大境界/关键系统；属于确定性 stackable progression material，不属于装备 Loot

Equipment Essence 在 M6 正式作为 `equipment_essence` stackable material 进入既有 ResourceWallet，不新增独立 EssenceWallet，也不并入 CharacterState。

装备手动分解作为基础 Inventory 管理能力可在炼体境前使用；炼体境解锁的是 Auto Salvage 与 Slot Enhancement。正式分解收益数据驱动：

| 品质 | Equipment Essence |
|---|---:|
| Common / 普通 | 1 |
| Rare / 稀有 | 3 |
| Epic / 史诗 | 12 |
| Legendary / 传奇 | 50 |

手动分解是 0 RNG 的 `EquipmentInventory ownership → ResourceWallet Equipment Essence` 原子转换。正式 UI 保留单件分解，以及从完整 Inventory 按已选品质构造目标的一键分解；旧“批量选择分解”与 Inventory 多选模式删除。`salvage_batch()` 任一 ownership、duplicate、配置、Wallet overflow 或 commit 条件失败时必须整批保持 / 恢复调用前状态；不能出现装备已消失但精华未到账，或只分解一部分的状态。已装备物品必须先卸下回 Inventory 才能分解。单件 Epic / Legendary 保留二次确认；一键分解 Epic / Legendary 按提前选定的品质立即执行，不二次确认。

M5 Alpha 首轮 Boss Core progression mapping：

- Stage 10 Boss first progression clear → `body_refinement_core` ×1
- Stage 20 Boss first progression clear → `qi_gathering_core` ×1
- Stage 30 Boss first progression clear → `foundation_establishment_core` ×1

重复击杀已正式通关 Boss 不重复获得对应 Core。Boss Core grant 0 RNG，不进入 LootGenerator；具体 Stage / resource 映射必须数据驱动。

Gold、Equipment Essence 与 Boss Core 等玩家经济 / 材料资源统一由独立 ResourceWallet 持有。跨多个 Wallet 资源的正式结算必须 all-or-nothing，不能依靠顺序执行多个 add/spend 调用制造部分提交风险。

---

# 23. 关卡

Alpha v0.1：**5 个区域 × 每区域 10 关 = 50 关**

每区域：1～8 普通关、9 精英、10 Boss。

区域暂定：
1. 青石村外
2. 黑风矿洞
3. 腐化林地
4. 古代遗迹
5. 深渊入口

---

# 24. 怪物数值

普通怪关卡序号 `Stage`：

`EnemyHP = floor(100 × 1.18^(Stage - 1))`

`EnemyATK = floor(8 × 1.16^(Stage - 1))`

`EnemyDEF = floor(2 × 1.14^(Stage - 1))`

精英：HP ×3、ATK ×1.35、DEF ×1.25。

Boss：HP ×8、ATK ×1.60、DEF ×1.50。

这些是 Alpha 首轮测试值，必须通过实际试玩后调整。

M1 运行时由 StageRepository 直接读取 `stages.json`，再由 EnemyFactory 创建独立 EnemyState；不得在运行时重新套用上述基线公式覆盖关卡表。M1 敌人默认 APS=1.0，且无暴击、穿透、技能和特殊机制；默认 APS 必须来自战斗运行时配置，不得写死在 CombatEngine。

---

# 25. 首版 Boss 机制

M10 正式主题为 **Boss 特殊机制与阶段挑战闭环**。正式数据链路为：

`Stage → boss_mechanic_id → BossMechanicRepository → BossMechanic Registry / Runtime → CombatEngine`

独立 `boss_mechanics.json` 保存 mechanic type、参数与中文描述；Boss Stage 只保存 `boss_mechanic_id` 与 `enemy_display_name_zh`。禁止 CombatEngine、Session、UI 或其它业务代码按 Stage number 决定 mechanic 行为。

五个正式映射与规则为：

1. **Stage 10 · 黑风头目**：`t=10/20/30...` 每次增加 1 层；每层相对 battle-start Base ATK 线性 +5%，无 M10 额外 cap，每场重置。
2. **Stage 20 · 腐化树王**：`t=1` 首次、之后每秒请求恢复 Max HP ×0.008；HP capped at MaxHP，满血时 effective heal 可为 0 但 timer 继续。
3. **Stage 30 · 遗迹守卫**：`[0,15)` DEF 为 Base DEF ×1.50；精确 `t=15` 进入 overload，DEF 恢复 Base DEF，所有玩家来源伤害最终 ×1.30。
4. **Stage 40 · 深渊猎手**：player-origin critical damage packet 结算后增加 DEF stack；当前触发 packet 使用旧 DEF，后续 packet 使用新 DEF。每层相对 Base DEF +10%，最多 5 层；所有层共享 2 秒 duration，新暴击刷新整体 expiry，5 层时仍刷新；精确 expiry 先清空再处理玩家伤害。
5. **Stage 50 · 深渊看守**：无开场盾；shield window 为 `[20,25)`、`[40,45)`……；active 时所有玩家来源 direct / basic / skill / status damage ×0.30。它不是独立 shield HP、不增加 DEF。

玩家伤害的 Boss incoming modifier 顺序为：现有伤害公式 → existing outgoing modifiers → critical → Boss mechanic incoming modifier → 既有 `_deal_damage()`。Boss mechanic mutable state 只属于当前 battle；`CombatEngine.get_state()` 提供 detached snapshot，CombatEvent stream 使用稳定 `boss_mechanic` 事件供 UI / CombatLog 单向消费。五种 mechanic 均为 0 RNG。

Save v2 不保存 active mechanic state、不新增字段或升级版本；Offline 继续只使用 resolved Normal Stage，不首次挑战 Boss、不模拟 Boss mechanic。完整字段、时序、事件、子阶段与验收以 `docs/M10_BOSS_MECHANICS_SPEC_V0.1.0.md` 为准。

---

# 26. 离线收益

最大完整离线时间：**7 天**。

结算：角色经验、修为、金币、当前激活职业经验、装备，以及 Safe Auto Salvage 实际产生的装备精华。

M8 使用 Online / Offline 共用的 resolved farming selection：`selected_farming_stage_number > 0` 时必须严格验证其存在、已通关且为 Normal 并优先使用；字段为 0 时使用 `highest_stable_normal_stage`。非法 positive selection 属于 persistence consistency failure，不能静默回退；尚无任何 clear 且 stable / selection 均为 0 时仍合法结算为 no-farming-stage。

M8 只修改 farming-stage source。M7 已 Approved 的 7-day cap、1800 秒 bounded chunks、representative Combat、estimated victories、Character EXP / Cultivation / Gold / active Profession EXP、bounded Equipment Loot、Safe Auto Salvage / Equipment Essence、不推进 Stage、不首次击败 Boss、不发 Boss Core / first-clear reward、不自动突破、Offline RNG isolation、startup immediate Save / duplicate prevention / rollback 与 monotonic `saved_at_unix` anchor 全部保持冻结。

M8-03 已把 Offline farming-stage source 接入正式 `FarmingStageResolver`：解析只读取完整 progression snapshot，不读取或改变当前 online activity mode；非法 positive selection 在 Offline seed stream、representative Combat 与 Loot RNG 创建前以 `invalid_farming_stage` 失败。Production Main 继续沿用既有 Load → restore → Offline settlement → positive elapsed immediate Save 顺序，selection 与 online mode 在 settlement / Save / restart 中保持不变，已消费 elapsed 不重复结算。

“最近在线模拟 30 场胜率 ≥ 95% 且平均剩余 HP ≥ 20%”保留为后续稳定性判定升级方向，不属于 M7 / M8 当前范围；M8 不新增 30 场历史统计系统。

离线不首次击败 Boss、不推进 Stage、不产生 Boss Core 或任何 first-clear reward，也不自动突破境界。

---

# 27. 办公模式

快捷键暂定：`F10`

办公模式显示：当前任务、执行效率、资源增速、当前区域、成长趋势、重大事件。

支持：60 FPS、30 FPS、10 FPS、静态 UI 模式。

静态 UI 下战斗逻辑继续运行，动画停止。

Office mode、target presentation FPS 与 static presentation 是独立本机 Client / Presentation Settings，不属于 Save v2 gameplay truth。Alpha 默认值为 office off、60 FPS、static off；FPS 合法值只允许整数 60 / 30 / 10。推荐使用 `user://settings.cfg` 的 `[presentation]` section。

Client settings 文件不存在、无法解析、字段缺失、类型错误或 FPS 非法时，整组回完整安全默认；读取 fallback 不主动写文件，只有玩家明确修改设置后才写。Client settings failure 不影响 gameplay Save，不消耗 gameplay RNG，也不得改变 Combat / Session simulation、Reward / Loot 或 Offline correctness。

M8-05 Code Review 已 Approved，正式状态为 Completed / Approved；implementation checkpoint 为 `a79cc36d878b297b9e03b39d7aa389fb653a1fce`。独立 `ClientSettingsService` 使用 `user://settings.cfg` 与三个正式字段，唯一 defaults 为 false / 60 / false；missing file 不创建，任一正式配置非法时整组 fallback，fallback 不修文件，unknown keys 不进入正式 snapshot。只有显式有效修改才保存；invalid FPS 不改 runtime / 文件，save failure 仅为非致命 Client Settings error，当前进程 presentation 设置可继续生效且不禁用 gameplay persistence。

Production presentation adapter 只通过 `Engine.max_fps` 应用 60 / 30 / 10 外层帧率上限，Main 仍把调用方实际 `delta` 原样传给 `BattleSessionController.advance(delta)`，simulation pipeline 未修改；static flag 与 office toggle 都不暂停 SceneTree、Session、Loot 或 Save pipeline。F10 只处理非 echo press，release / echo 不重复，不依赖 InputMap 且未修改 `project.godot`。Client Settings 不进入 Save v2、不触发 gameplay Save dirty，也不影响 Character / progression / wallet / equipment / gameplay RNG。M8-05 checkpoint 不包含 Office 可视 UI 或 low-refresh scheduler；后续分别由 M8-06A / M8-06B 承担。

M8-06 内部正式拆分为 M8-06A（Office Mode UI + Presentation Controls）与 M8-06B（Low-Refresh / Static Presentation Scheduler）。M8-06A、M8-06B 与 M8-06 overall 均已 Completed / Approved。M8-06A implementation checkpoint 为 `3b4dbbb133267c698a29e9311b06ff19e6044c79`，status-close checkpoint 为 `f5aaad4404bd4a75c198d7bc07a141ec7d64f79c`；M8-06B implementation checkpoint 为 `fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`，Code Review Fix checkpoint 为 `f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`。PresentationPanel 在 Normal / Office 均可见；visible toggle 与 F10 共享 `office_mode_enabled` truth，程序同步由 refresh guard 防止重复保存。FPS Option 使用正式 int metadata，并经 Main setter → `PresentationRuntimeAdapter` → `Engine.max_fps`；static toggle 只更新 Client Settings runtime flag。Client Settings save failure 继续是非致命 presentation error。

OfficePanel 只承担紧凑 projection：office=false 时 Content / FarmingPanel / ControlsPanel 可见、OfficePanel 隐藏，office=true 时反向切换；StartupPersistenceStatus / TechnicalReason / RuntimeError 始终可发现。Office activity 使用 `online_activity_mode`，location 使用实际 `current_stage_number` + 正式 region，progression / farming 分别复用 M8-04 derived helper / `FarmingStageResolver`，completion 不生成 Stage 51。Character、Wallet、Equipment Essence、最近 CombatResult、last reward settlement 与 growth formatter 均读取正式 runtime state，instant result 使用“瞬杀”语义。重大事件只保留独立 runtime-only cursor 与最近一条中文摘要，不写 Save、不修改 Session events，也不新增长期 history / statistics / analytics subsystem。

M8-06A Review 确认 Office / FPS / static 操作不触发 gameplay Save dirty，不改变 Character / progression / wallet / equipment / Combat / RNG，Session routing 与 Save schema 未修改。M8-06B 在 MainController 内以 runtime-only accumulator / force-refresh flag 完成 automatic presentation scheduler：Normal non-static 每 frame，Office non-static 每 0.5 秒，Static 每 2.0 秒且 Static 覆盖 Office；target FPS 不决定 cadence。一次 `_process()` 最多一次 full visual refresh，large delta 不补画；office / static 有效变化 immediate refresh，FPS 有效变化重置 accumulator，`refresh_from_session()` 继续是立即完整刷新。

Main `_process(delta)` 仍每 frame 按 Session.advance(delta) → Loot runtime → Session Save events → periodic Save → Combat event drain → presentation observation → conditional visual refresh 执行，Session 收到原始 delta，Loot / Save / Combat event consumption 不被 throttle。重大 Session event、Main runtime error 与 persistence error bypass interval 并在当 frame gameplay pipeline 完成后 force refresh；event stream、Save dirty 与 RNG 不变。CombatEvent 始终 drain / format 到 capped 100 buffer；Office / Static 冻结 CombatLog visual redraw，返回 Normal non-static 后一次 flush 最新 buffer，explicit clear 始终同时清 buffer / visual / dirty。

重要装备事件在 Loot collection、Inventory ownership、Safe Auto Salvage 与既有 Save dirty 顺序完成后，通过最终 `EquipmentInventory.has_item()` 统计本 batch retained ids；至少一件保留时形成 bounded runtime-only“获得新装备 ×N”并 force refresh，全部已自动分解时不提示。该 observer 0 ownership / Auto Salvage mutation、0 RNG，不新增长期 history / statistics / analytics 或 Save 字段。M8-06B Code Review Fix 在共享 RootVBox 增加 `StaticMajorEventValue`：仅在 Normal + Static 且存在最近重大事件时可见，与 `OfficeMajorEventValue` 复用同一 `_office_major_event_text`、`_office_event_cursor` 与 major-event mapping；未新增第二 observer、cursor、history 或 retained-equipment state。OfficePanel 仍只由 office setting 控制，Office 模式不显示重复 Static surface。Session major event、Main runtime / persistence error 与 retained equipment 可 bypass interval，在当前 frame gameplay work 完成后 full refresh；不修改 Session event stream、gameplay Save dirty 或 RNG。Normal + Static 保持 OfficePanel hidden / Normal Content visible，fully auto-salvaged 不误报。当前 Main / Office 没有 AnimationPlayer、Tween 或持续非必要动画，因此没有建立 speculative animation framework；low-refresh scheduler 与 CombatLog visual freeze 覆盖现有高频 presentation。implementation checkpoint 验证为 targeted 1 suite / 115 assertions / 0 failures、directly related regression 7 suites / 1925 assertions / 0 failures；Review Fix targeted 1 suite / 143 assertions / 0 failures、Main UI + M8-06A directly related regression 2 suites / 398 assertions / 0 failures。Review Fix 未发现跨系统影响；按 D-024 未机械重复 BattleSession / M6 / M8-05 regression，未运行 ordinary full regression 或任何 M8-07 matrix / soak / final smoke。

M8-07 Finalization 已建立独立、可重复的正式验证入口。M8 final acceptance 为 13 suites / 2696 assertions / 0 failures；M8 ordinary functional / integration regression 为 49 suites / 6360 assertions / 0 failures；两阶段 Production Main final smoke 为 PASS（35 assertions / 0 failures）。实际 `BattleSessionController` 60 / 30 / 10 FPS 与 same-seed gameplay fingerprint 一致，覆盖 Session / progression / routing、battle serial / seed、CombatResult、Character、Reward / Wallet 与 Session RNG；actual large-delta 与 incremental gameplay 的 encounter boundary、seed、route、revive / intermission leftover delta 证据 PASS。

M8-07 Finalization checkpoint 为 `410cf159e6c130e1f44e08939ef664dfa7918c31`；Independent Final Review 已 Approved，未要求 production runtime fix、第二次 Finalization Fix、additional ordinary regression 或 historical heavy soak。

Final presentation acceptance 采用清晰的两层证据：真实 BattleSession 负责 gameplay determinism，Main presentation boundary matrix 负责 Normal non-static、Office non-static、Normal Static、Office Static 与 60 / 30 / 10 FPS 的 12-cell isolation。Normal 为每 frame、Office 为 0.5 秒、Static 为 2.0 秒且覆盖 Office，target FPS 不决定 cadence；每 process 仍只把 raw delta 传给 Session 一次，large delta 最多一次 full visual refresh且不补画。Fake Main Session 证据仅用于 presentation boundary，不替代真实 gameplay determinism。

Final acceptance 同时确认 farming Normal-only selection、automatic highest stable、safe next-encounter routing、last legal route wins、0-RNG rejection / no-op、farming challenge return、Boss 三连败 fallback / explicit selection precedence、Online / Offline resolver 一致性与 farming reward 边界；Save v1→v2 exact migration、primary / backup、persistence validation、transactional restore / rollback 与 Client Settings / Save isolation均 PASS。`test_main_loot_runtime` 只补旧 FakeRuntimeSession 的 M8 state fields 与 farming routing request contract，原 Loot / ownership / RNG assertions 未删除或放宽；equipment-session 的两处 Production Main fixture 只增加测试 persistence / Client Settings 隔离。production runtime、Save schema、Combat、Reward、Loot、routing 与 gameplay RNG 均未修改。

Production smoke 实际实例化 `scenes/main/main.tscn`，使用 isolated Save / backup / temp / Client Settings，覆盖 new game defaults false / 60 / false、Office + 10 FPS + Static、`Engine.max_fps == 10`、presentation 修改不 dirty gameplay Save、normal exit 建立 Save、restart 加载 gameplay Save 与 Client Settings、Office + Static 下真实 Session gameplay 继续；结束时恢复 `Engine.max_fps` 并清理测试 artifacts。

M8 正式完成范围为 Progression / Farming truth split、manual cleared-Normal farming、automatic farming resolution、online next-encounter routing、farming challenge return、Boss fallback compatibility、Save v2 与 v1→v2 migration、primary / backup / rollback、Online / Offline farming consistency、独立 Client Settings、Office Mode UI、60 / 30 / 10 FPS、Static Presentation、low-refresh scheduler、CombatLog visual throttling、major-event / retained-equipment visibility，以及最终 gameplay / presentation invariance acceptance。按 D-024 未运行 `test_equipment_loot_soak.gd`、`test_m6_finalization.gd` 或新的 generic long soak，因为正式验证未发现 ownership leak、RNG drift、unbounded state 或 accumulated routing corruption。

当前状态：M0～M10 Completed / Approved。M9 Final Validation checkpoint 为 `a6219c4b843f880371e8512b591e02b10fd3ea5d`，Issue #11 Closed / Completed；M10-05 与 M10 overall 已 Completed / Approved，final checkpoint 为 `98a9c42dff34a28961f2c4d89a9d0d762a288af8`，Issue #12 Closed / Completed。M11 已完成 Design Freeze；Batch A Completed / Approved，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Batch B Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review / Human Acceptance 均 PASS；Batch C Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS；Batch D Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`；Batch E Implementation Complete，等待 Human Acceptance 与 Independent Review #2；Issue #13 保持 Open。

M9-03 将 Approved 的 Comparison → Evaluation → Recommendation 链路接入 EquipmentPanel。Inventory badge、值得关注筛选和候选详情均只消费结构化 recommendation / evaluation 数据；recommendation 不自动装备、不保护或触发分解，也不保存。常驻品质 selector 是 panel-local runtime state，初始只选 Common；一键分解目标严格为完整 Inventory × 选中品质，并通过一次 `salvage_batch()` 立即执行。Epic / Legendary 的 one-click 路径不确认，单件 Epic / Legendary 继续确认，Safe Common Auto Salvage 继续独立；旧手选批量入口已删除。

M9-04 Final Validation 新增正式 SaveService 文件 round-trip 后从恢复状态重新派生 recommendation 的验收，以及 EquipmentPanel → 完整 Inventory 品质过滤 → 正式 EquipmentSalvageService 原子 batch → Inventory / Wallet / UI feedback 的闭环验收。最终审计确认 Save schema 仍为 v2，M9 recommendation 不持久化、不消费 RNG、不自动换装或触发分解；one-click 允许且只允许玩家点击后修改目标 Inventory 与 Equipment Essence。M9-04 未修改 production runtime，最终 Independent Review 已 Approved。

M10-00 冻结独立 Boss mechanic 配置、Stage 引用、Repository / Registry / battle-local runtime、同时间戳 priority、统一伤害 hook、CombatEvent / UI projection、0 RNG、pre-seed preflight、Save v2 与 Offline 不变等边界。M10-01～M10-05 的正式拆分与最低验收以 `docs/M10_BOSS_MECHANICS_SPEC_V0.1.0.md` 为准；M10-00 不修改 production code、tests、scenes 或 balance JSON。

M10-02 已实现只按 resolved mechanic type 选择 strategy 的最小 Registry / battle-local Runtime。`boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire` 已进入 CombatEngine simulation timeline；黑风头目使用 battle-start Base ATK 线性 stack，腐化树王逐 boundary 应用 capped healing，遗迹守卫在精确 t=15 从 fortified 切到 overload。玩家 basic / skill / status damage 统一使用 effective DEF，并在 outgoing / critical 后应用 Boss incoming modifier，再进入既有 `_deal_damage()`；runtime transition 自身 0 RNG。Stage 40 / 50 在 M10-02 保持 deferred no-op；Save v2、Offline、UI、CombatLog 与 Equipment Evaluation 均未修改。

M10-03 已实现深渊猎手与深渊看守正式 strategy。CombatEngine 的 critical resolution 显式返回既有 `was_critical` fact，当前 player-origin packet 先按触发前 DEF 完成 `_deal_damage()`，battle 仍在运行时才进入统一 post-damage hook；Hunter 随后线性增加最多 5 层 DEF、刷新共享 2 秒 expiry，并以 `boss_mechanic` priority 精确清空。Warden 逐 transition 调度 `[20,25)`、`[40,45)` 等 shield window，active 时复用 incoming modifier 令 basic / skill / status damage ×0.30，不增加 DEF 或 shield HP。二者 mutable state 均为 battle-local、snapshot detached、mechanic 自身 0 RNG；Save v2、Offline、UI、CombatLog 与 Equipment Evaluation 继续不变。

M10-04 在既有 BattlePanel 内增加默认隐藏的紧凑 Boss mechanic section。Boss 名称来自 active enemy / Stage `enemy_display_name_zh`，静态说明来自 resolved mechanic `description_zh`，当前状态只按 mechanic type 投影 detached runtime multiplier / phase / stack / shield truth；Normal / Elite 与不完整契约隐藏并清空，UI 不累计时间或重建 mechanic state。CombatLogFormatter 使用正式 boss mechanic config 名称格式化既有 `boss_mechanic` action，并对未知 action 提供中文状态更新 fallback。1600×900 默认与 1280×720 缩放边界均保持无明显 clipping / overlap；CombatEngine、runtime、balance、event production、Save v2 与 Offline 均未修改。

M10-05 Final Validation 通过正式五 Boss repository pipeline 建立统一 integration fingerprint，确认 same-seed、run-to-completion、10 / 30 / 60 FPS 与 large-delta 一致；通过真实 Session 验证 Boss retry、三败 fallback、challenge return、Stage 50 first completion / terminal repeat 与每场 fresh mechanic runtime。最终直接回归继续证明 invalid mechanic preflight 0 seed consumption、Normal / Elite 无 mechanic、Save v2 exact schema、Offline Normal-only settlement，以及真实 CombatEngine mechanic event 可被中文 Formatter / Presenter 发现。M10-05 未修改 production code、balance、scene、Save / Offline 或 M10 Spec，也未加入任何 out-of-scope 系统。

M11 Batch A 已建立正式 `cultivation_domain.json` / `alchemy.json` 与扩展的 progression / resources contract；长期事实由独立 `CultivationDomainState`、`CollectionState`、ResourceWallet、EquipmentInstance 与 gameplay settings 各自拥有。Save v3 一次纳入 cultivation / collection、11 种 material、Legendary Rule / lock 与 Rare setting；v1 / v2 historical validator 固定使用 legacy 4-resource schema，migration 仅沿 v1→v2→v3 与 v2→v3 两条显式链执行。Batch A 已 Completed / Approved。

M11 Batch B 已实现真实 delta 驱动的持续修炼、同一 settled Offline elapsed 的功法 / 药园结算、三路径、聚灵阵、灵根与传承装配、配方炼丹和四种丹药事务。正式 FinalCombatStats 在 Equipment 后、Profession 前应用唯一 detached Cultivation contribution；Online encounter 与 Offline representative combat 均冻结开始时的 contribution / profession EXP multiplier，active battle 中的长期成长只影响下一 encounter。Batch B 已 Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review / Human Acceptance 均 PASS；DebugPanel 继续只是人工验收桥。

M11 Batch C 将每个职业从单 primary 扩展为 FeatureUnlockResolver 控制的 primary + secondary，并以正式 `player_effect` priority、逐技能独立 `next_ready_at` 与 battle-local profession passive runtime 接入现有 CombatEngine。战吼、弱点标记、奥术增幅与越战越勇、猎杀节奏、法力涌动全部 0 RNG；HASTE 只参与 cast 时的新 cooldown，Ranger 只消费 authoritative actual critical packet。BattleSession 与 Offline representative combat 均使用同一 ActiveSkillResolver / CombatEngine 规则并冻结 encounter-start 状态；M9 仅增加被动 / 第二技能解释 reason，不伪造时序 DPS，也不改变既有分类阈值。Batch C 已 Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS。

M11 Batch D 已建立 Legendary Rule active-set 基础设施、实现 8 条 Rule Combat Runtime，并完成正式高级装备管理：Rule 长期 identity 仍只属于 EquipmentInstance；FeatureUnlockResolver 未解锁时保持 sealed，解锁后只从 encounter-start Loadout 解析，重复 Rule 去重并按正式配置顺序输出。BattleSession 在 seed 前 preflight，CombatState / encounter metadata 保存 detached snapshot，Offline representative combat 复用同一 resolver 与 CombatEngine。Rule 效果统一进入既有 damage / crit / cooldown / status 时序，不建立第二套战斗系统。任意品质装备可 lock / unlock，locked fact 穿过 Equip / Unequip / Save 且硬保护全部分解路径；品质批量分解跳过 locked 并返回实际 / 跳过数量。Rare clear-downgrade Auto Salvage 只消费新 acquisition handoff，并要求 unlocked、Evaluation valid 与正式 `clear_downgrade` 分类；Epic / Legendary 永不自动分解。Legendary Evaluation 明确 sealed / active、duplicate 与同名 Rule 不叠加，Rule 型 Legendary 不会仅凭通用数值较低被判定为确定性 clear downgrade。Batch D 已 Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`。

M11 Batch E 以现有 production service / state 为唯一 gameplay owner，完成 Main 常驻修炼摘要与“洞府”入口、修炼 / 功法灵根 / 药园炼丹固定三页、职业被动 / 双技能 / battle-local stack / buff / debuff 展示，以及 Equipment 的 Rule sealed / active、lock、图鉴、duplicate / 不叠加、Evaluation reason 和 Rare clear-downgrade setting / feedback 最终入口。药园继续按 Batch B 正式 settlement 自动收获，UI 只显示进度与 Wallet 结果；所有操作均调用既有 action service，不复制公式或事务。正式 1280×720 下 Main minimum 为 `1126×708`，Cave modal 为 `1256×696`，关键页面通过 ScrollContainer 保持可操作；更高分辨率继续扩展。Batch E 当前为 Implementation Complete / Human Acceptance + Independent Review #2 Pending。

---

# 28. 存档

必须从 Alpha v0.1 开始版本化。M7 已完成 strict exact-field Save v1；M8 使用 `save_version = 2`；M11 Batch A 使用 `save_version = 3`，不原地扩展历史 schema。

Save v3 顶层 exact fields 为 `save_version / saved_at_unix / character / progression / wallet / equipment / cultivation / collection / gameplay_settings`。Character / Progression 延续 Save v2 正式结构；`progression` exact fields 仍为：

```text
highest_cleared_stage
highest_stable_normal_stage
progression_complete
selected_farming_stage_number
online_activity_mode
```

`current_stage_number` 不进入 Save。Save v3 的 Wallet exact 保存 11 种 stackable material；EquipmentInstance exact 增加 `legendary_rule_id / locked`；gameplay settings exact 保存 `safe_common_enabled / rare_clear_downgrade_enabled`。Cultivation 与 Collection 结构以 M11 正式规格第 4 节为准。历史 v1 / v2 validator 永久使用四种 legacy resource ID，不读取未来扩展后的 current resource list；正式迁移链只有 v1→v2→v3 与 v2→v3。migration / Load 不写盘，restore 继续执行完整 snapshot、apply、final validation 与 rollback。active battle、RNG state、cooldown、battle-local effect 与 UI 临时状态不进入 Save。

M8 只建设 v1→v2 narrow migration，不建设通用 migration framework。顺序必须是版本对应的 decode / exact validation → migration plan → validate v2 → restore plan → live snapshot → apply → final validation；失败 rollback 并保持 persistence disabled。Migration / Load 本身不写盘，完整 startup 成功后的第一次既有正式 Save 才写 v2；任何 failure 不得静默 new game，也不得覆盖原 primary / backup。

禁止用 UI 节点状态作为唯一存档来源。

---

# 29. 长线设计红线

- 没有传统“几天毕业”。
- 没有唯一毕业装。
- 新系统不让旧系统失效。
- 设计时间尺度：5 分钟有小提升、1 天有突破目标、1 周形成/改良 Build、1 月开启新成长线、3 月进入更高阶玩法、6～12 月仍有清晰成长目标。

这些是体验目标，不是硬时间锁。

---

# 30. Alpha v0.1 成功标准

1. 无需手操也能持续战斗。
2. 每 5～15 分钟平均有一次可感知成长反馈。
3. 换装备时战斗力变化足够明显。
4. 至少出现两种“战斗力低但实战更强”的装备选择。
5. Boss 至少有一个无法靠单纯堆战斗力轻松解决。
6. 离线回来不会被几百件垃圾装备淹没。
7. 连续运行 8 小时无存档损坏或明显内存问题。
8. 中文 UI 完整可用。
9. 低帧率/静态模式不影响战斗结果。
10. 结构能继续扩展境界、职业和世界，无需推翻底层。

---

# 31. 下一批待定设计

1. 自动装备推荐 / Build 候选评分算法
2. Boss 评分算法
3. 闭关系统正式契约
4. Rare+、低 ItemLevel、收藏 / 锁定等高级自动分解规则
5. 聚气境 / 筑基境后续功能的实际 runtime 接入顺序（第二技能、职业专精、Legendary Rule、套装等）
6. Save v3 之后如有新增长期事实时的下一次版本化 schema 演进（仅在实际需求出现后设计）
7. Offline 稳定性判定升级（例如 bounded 最近战斗统计；不改变 M7 当前结算契约）

M6 已正式冻结“炼体境 → 槽位强化 / Safe Auto Salvage V1”的首批功能解锁；M7 已正式完成 Save v1 JSON Schema 与 Offline 快速结算契约；M8-00 已冻结 Save v2 精确 shape、narrow migration 与 farming resolver；M11 Batch A 已完成 Save v3 schema 与历史迁移链。因此这些已完成事项不再属于待定设计，高级自动整理与 Save v3 之后的 schema / Offline 演进仍需独立 Design Review。

---

# 32. 文档管理规则

所有正式改动必须执行：

1. 修改本 GDD 对应章节。
2. 在 `CHANGELOG.md` 中记录版本、日期、修改内容。
3. 如果属于架构/方向/核心规则，在 `DECISIONS.md` 新增决策记录。
4. 数值平衡小改可以只更新 GDD + CHANGELOG。
5. 聊天中的临时想法未进入文档前，默认仍是“讨论中”。
6. 每次准备交给 Codex 开发前，以最新文档版本为准。
