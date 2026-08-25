# 《摸鱼修炼录》设计决策记录

> 只记录会显著影响后续开发和长期设计的关键决策。

---

## D-001：项目以“长线单机养成 RPG”为核心，而不是短周期挂机小游戏

**日期：2026-08-19**  
**状态：已采纳**

### 决策
装备、职业、境界、战斗力和永久成长必须能持续扩展，目标是支持半年到一年以上的持续养成，而不是数天毕业。

### 原因
项目的核心吸引力来自持续变强、Build 研究和阶段突破。若短时间满级/毕业，自动战斗的长期价值会迅速消失。

### 影响
所有系统必须预留扩展层，不能依赖单次满级内容作为终局。

---

## D-002：等级与修炼境界并存

**日期：2026-08-19**  
**状态：已采纳**

### 决策
角色使用“Lv.1～100 的短期等级 + 多层境界的长期修炼”双结构。

### 原因
等级提供高频反馈，境界提供长期目标；两者同时存在能避免单一等级系统后期缺乏层次。

### 影响
等级达到阶段上限后不会永久毕业，而是通过境界突破重新进入下一阶段等级循环。

---

## D-003：装备强化绑定槽位，不绑定具体装备

**日期：2026-08-19**  
**状态：已采纳**

### 决策
武器、胸甲等槽位拥有永久强化等级；更换装备不丢失强化进度。

### 原因
游戏核心之一是高频换装和比较 Build。如果强化绑在具体装备上，会让玩家抗拒换装备，并产生沉没成本。

### 影响
装备本身负责随机性和构筑，槽位强化负责长期稳定成长。

---

## D-004：战斗力是参考值，不是真实强度的唯一真理

**日期：2026-08-19**  
**状态：已采纳**

### 决策
战斗力提供直观成长爽感，但规则词条、Boss 克制和技能联动允许“战斗力下降，实战反而增强”。

### 原因
若绿色箭头永远正确，装备 Build 会退化成无脑自动替换。

### 影响
UI 后续还要提供预计 DPS、生存评分、Boss 评分等辅助信息。

---

## D-005：首版突破采用确定性规则

**日期：2026-08-19**  
**状态：已采纳**

### 决策
Alpha v0.1 的小层突破和大境界突破不使用纯随机失败。大境界通过准备度与材料达成后确定成功。

### 原因
该项目定位为低压力的长期摸鱼养成，纯 RNG 卡境界容易制造无意义挫败和时间浪费。

### 影响
未来如加入概率突破，只能作为“提前赌突破”的可选加速机制，并必须有保底/失败收益。

---

## D-006：离线收益完整保留 7 天，但离线不首次击败 Boss

**日期：2026-08-19**  
**状态：已采纳**

### 决策
玩家离线最多 7 天获得完整基础收益；离线只刷已稳定通关的关卡，不首次突破新 Boss。

### 原因
允许玩家真正离开游戏而不焦虑，同时保留 Boss 作为需要玩家回来观察和调整 Build 的阶段节点。

### 影响
离线模拟与在线自动推进需要使用同一战斗/收益数据源，但结算规则不同。

---

## D-007：项目以数据驱动为核心架构

**日期：2026-08-19**  
**状态：已采纳**

### 决策
装备、词条、职业、技能、怪物、Boss、境界和世界规则尽量使用数据定义，核心逻辑与具体内容分离。

### 原因
这是长期扩展型 RPG，后续内容量会快速增加。如果写死在代码中，平衡和新增内容的维护成本会失控。

### 影响
Codex 实现时必须优先设计数据结构和加载器，避免为单个装备/怪物写特殊硬编码。

---

## D-008：设计文档是项目唯一正式真相源

**日期：2026-08-19**  
**状态：已采纳**

### 决策
所有正式设计、规则和数值调整必须写入 GDD；所有变更同步进入 CHANGELOG；结构性决策进入本文件。

### 原因
聊天记录会分散或在新会话中缺失，不能依赖对话作为项目状态存储。

### 影响
每次 ChatGPT / Codex 工作前先读取最新文档，开发结果必须与文档版本对应。

---

## D-009：GitHub 私有仓库作为跨聊天、跨工具的持久项目真相源

**日期：2026-08-19**  
**状态：已采纳**

### 决策
使用私有仓库 `xuebaoabo/moyu-rpg` 保存设计文档、代码、数据和后续开发记录。

### 原因
ChatGPT 会话本身不应承担长期项目存储职责；Git 能提供稳定版本、历史差异和回滚能力。

### 影响
以后所有正式开发均应以仓库最新 `main` 内容为基线；重要改动先更新文档，再实现代码。

---

## D-010：角色等级永久沉淀为根基，职业与角色等级解耦

**日期：2026-08-19**  
**状态：已采纳**

### 决策
角色在每个境界层仍使用 Lv.1～100，但升级获得的 HP、ATK、DEF 会永久沉淀为角色根基；境界层突破只重置当前等级和当前层经验，不删除已获得基础属性。职业不再决定角色每次升级获得的永久基础属性，职业改为提供即时属性修正、技能、被动和 Build 风格。

### 原因
如果境界突破清除等级属性，玩家突破后会明显变弱；如果永久属性由当前职业决定，又会产生升级前切职业刷属性的最优解，破坏职业自由切换和长期养成。

### 影响
v0.1.0 中战士/游侠/法师“每角色等级获得不同基础属性”的描述被 v0.1.1 数值基线替代。角色等级成长使用统一永久根基；职业成长单独计算。

---

## D-011：正式成长节奏不能为了 Alpha 测试而压缩

**日期：2026-08-19**  
**状态：已采纳**

### 决策
Alpha 的玩家正式数值继续按长线游戏目标设计。高境界、高关卡和离线场景通过开发调试入口直接构造测试状态，而不是把正式升级、修为、装备成长压缩到几小时内。

### 原因
如果为了开发测试方便把 Alpha 设计成几小时通关，后续很容易把短周期节奏固化到正式架构，与项目的半年到一年以上养成目标冲突。

### 影响
开发构建必须具备设置等级/境界/关卡、生成装备、模拟离线和输出战斗统计等调试能力；发布构建关闭这些入口。

---

## D-012：战斗运行时采用事件时间轴，不绑定固定 Tick 或 FPS

**日期：2026-08-19**  
**状态：已采纳**

### 决策
CombatEngine 使用独立模拟时间和事件时间轴。普攻、技能 CD、DOT Tick 等均按明确时间戳调度；10/30/60 FPS 只改变外部调用 `advance(delta)` 的频率，不能改变同 seed 的战斗结果。引擎同时提供可跳事件的 `run_to_completion()`。

### 原因
项目必须支持低 FPS、静态办公模式、快速测试和未来离线模拟。若战斗逻辑绑定 `_process()` 或固定帧 Tick，会产生 FPS 相关结果、CD 漂移和离线复用困难。

### 影响
所有战斗逻辑必须脱离动画帧；M1 必须测试 10/30/60 FPS 与快速模拟的一致性。

---

## D-013：CombatEngine 只负责单场战斗，不负责奖励、推关和复活

**日期：2026-08-19**  
**状态：已采纳**

### 决策
CombatEngine 的输入是战斗快照、敌人、技能和 RNG；输出是 CombatResult 与 CombatEvent。经验、金币、修为、掉落、最高关卡、Boss 首杀、连败、5 秒复活和下一场战斗都由更高层系统负责。

### 原因
把奖励、关卡状态和 UI 流程塞进 CombatEngine 会导致离线计算、自动推关、Boss 重试和未来多人队伍难以复用同一战斗内核。

### 影响
M1 只完成单场战斗。自动推进和复活仍属于 M2；奖励/掉落属于后续服务层。

---

## D-014：战斗开始时使用属性快照，外部成长从下一场生效

**日期：2026-08-19**  
**状态：已采纳**

### 决策
进入一场战斗时，将角色最终战斗属性和敌人属性复制为 CombatState 快照。战斗进行中，外部 CharacterState 的升级、职业切换、装备变化不得改变当前场；这些变化从下一场战斗开始生效。

### 原因
单场战斗必须可复现。如果运行中的 CombatEngine 直接引用可变 CharacterState，UI 或成长系统的外部修改会造成半场属性变化，破坏测试、离线模拟和事件重放。

### 影响
CombatState 与 CharacterState 分离；CombatEngine 不持有可被外部修改的角色长期状态引用。

---

## D-015：所有战斗随机必须注入，且与掉落等随机流隔离

**日期：2026-08-19**  
**状态：已采纳**

### 决策
CombatEngine 禁止使用全局不可控随机函数，必须接收独立 GameRNG/seed。每个允许暴击的伤害 packet 按正式规则消耗 RNG。未来 Loot/Affix 使用独立随机流，不能因为掉落多一次 roll 改变一场战斗的暴击序列。

### 原因
固定 seed 是自动测试、Bug 复现和批量战斗分析的基础；不同子系统共享一个随调用次数变化的随机流会制造难以重现的耦合。

### 影响
M1 新增可注入 GameRNG，并提供同 seed 重放测试。跨 Godot 大版本保持历史 RNG 序列暂不作为 M1 要求。

---

## D-016：跨战斗流程由 BattleSessionController / application layer 管理

**日期：2026-08-20**

**状态：已采纳**

### 决策
CombatEngine 永远只负责单场战斗。当前关卡、最高通关、稳定普通关、连续战斗、intermission、复活、Boss 连败、fallback、继续挑战、跨场 seed 和 Session UI 状态全部由独立的 BattleSessionController / Session domain 管理。Active battle 期间 current stage 必须始终表示该 encounter；continue challenge 只能作为下一 encounter request，不能中途替换快照。

### 原因
单场战斗与跨场进度具有不同生命周期。若把推关、复活和 Boss 卡点塞回 CombatEngine，会破坏 M1 的可复现单场边界，并让未来奖励、离线、存档和 UI 难以复用同一战斗内核。

### 影响
M2 新增可脱离 UI 单元测试的 BattleSessionState / BattleSessionController。UI 只调用 SessionController 并消费状态和事件；CombatEngine 不读取最高关、连败或复活 timer。Controller 对 encounter 创建执行无 RNG pre-flight，再为每个通过 pre-flight 的 start attempt 分配一个不回滚、不复用的 seed；battle serial 只在 Engine 接受 start 后增加。

---

## D-017：连续战斗 Session 时间独立于 FPS，并使用正 encounter transition

**日期：2026-08-20**

**状态：已采纳**

### 决策
BattleSessionController 使用独立模拟时间和 `advance(delta_seconds)`。跨 battle / intermission / revive 边界必须继续消费 leftover delta；10 / 30 / 60 FPS 在同输入与同 seed 下得到相同跨场结果。胜利到下一场必须存在正 encounter transition，M2 首轮为 0.5 秒。

### 原因
M1 允许 t=0 主动技能瞬杀。若连续胜利之间没有正时间间隔，低级关卡可能在同一个 Session timestamp 无限创建 t=0 战斗；若丢弃跨 phase 的 leftover delta，不同 FPS 又会产生不同推进和复活结果。

### 影响
0.5 秒成为 `session_runtime` 的首轮正式参数，可在试玩后记录调整。单次 `advance` 还必须有足够高的 transition 技术 guard，但该 guard 不是玩法限制。由于一次 advance 可以跨多个 encounter，Controller 还必须在 Engine 替换前桥接完旧场事件，leftover delta 不能导致事件生命周期丢失。

---

## D-018：CombatEngine timeout 在 Session 中是技术停止，不是 gameplay defeat

**日期：2026-08-20**

**状态：已采纳**

### 决策
任何 CombatResult `outcome=timeout` 都使 Session 进入 `technical_stop`。`max_battle_duration`、`max_processed_events` 等 termination reason 不计 victory 或 defeat，不增加 Boss 连败，不修改进度，不触发 fallback、奖励或 5 秒复活。

### 原因
Timeout 表示配置、性能保护或逻辑安全阀被触发，并不证明角色在正式规则中被敌人击败。把技术异常当成玩家失败会污染关卡进度与 Boss 卡点数据，并隐藏真正的运行时问题。

### 影响
CombatResult 在 M2 增加稳定的 `termination_reason` 字段。Session 与 UI 必须显示明确技术原因，并等待用户或开发者处理后显式重新启动。

---

## D-019：实时 UI 增量消费 CombatEvent，不反向决定战斗结果

**日期：2026-08-20**

**状态：已采纳**

### 决策
CombatEngine 保留 `get_events()` 兼容接口，同时提供按严格递增 sequence 增量读取的 `get_events_since(sequence_exclusive)`。BattleSessionController 为 active Engine 维护内部 cursor，在每次推进后与替换 / 释放前 drain，并把事件包装为带 battle serial、固定 stage / seed、combat sequence 的 Session 级稳定 envelope。UI 只增量消费 Session 出口；返回值必须是 deep copy。UI、日志和动画不得修改 CombatState、消耗 RNG 或决定胜负。

### 原因
每帧复制完整事件历史会让实时 UI 的成本随战斗时长持续增长，也容易诱使 UI 根据显示状态反向控制战斗。M1 已有连续 sequence，能够提供高效、确定性的单场增量边界；但 Session 一次 advance 可替换 Engine，因此 per-engine UI cursor 不能保证旧场事件仍可取得。

### 影响
每开新战斗时由 Controller 重置内部 Engine cursor，MainController 不拥有 Engine 生命周期 cursor。`drain_pending_combat_events()` 可以一次返回多个 battle serial 并在 deep-copy 后清空 pending queue。Combat log 只保留有限显示窗口；M2 可暂存完整 Session event history 供测试，但 UI 必须增量消费，长期 soak 前需要 bounded 或流式策略。

---

## D-020：战斗奖励与成长结算属于 Session 之上的成长服务，不进入 CombatEngine

**日期：2026-08-22**  
**状态：已采纳**

### 决策
角色经验、职业经验、修为、金币以及由这些奖励触发的角色 / 职业成长统一由独立 Reward / Progression 服务处理。CombatEngine 继续只输出单场 CombatResult / CombatEvent，不读取或修改长期成长状态。

### 原因
奖励结算与单场战斗具有不同生命周期。保持 CombatEngine 纯净，才能继续复用现有确定性战斗、未来离线快速结算以及不同上层玩法流程。

### 影响
M4 使用 BattleRewardResolver、CharacterProgressionService、BattleRewardSettlementService 等高层服务完成成长闭环；不得为了实现奖励而扩张 CombatEngine 职责。

---

## D-021：Victory 成长必须在下一 encounter 创建前同步结算

**日期：2026-08-22**  
**状态：已采纳**

### 决策
合法 victory 的成长结算必须发生在当前 encounter 结束与下一 encounter preflight 之间，并由 Session orchestration 同步完成。不能等 BattleSessionController.advance(delta) 完全返回后再由 MainController 事后应用成长。

### 原因
Session 可以在一次 large delta 中跨越 battle、intermission 并创建下一场。若成长晚于 advance 返回才应用，下一场可能使用旧 CharacterState，导致 FPS / delta 相关成长结果。

### 影响
当前 CombatState 永不被结算反向修改；之后创建的第一个 CombatState 必须读取结算后的新状态。该边界需要 large-delta、10 / 30 / 60 FPS 和 same-seed 测试锁定。

---

## D-022：经济资源使用独立 ResourceWallet，不并入 CharacterState

**日期：2026-08-22**  
**状态：已采纳**

### 决策
CharacterState 负责角色自身成长状态；Gold 等玩家经济资源由独立 ResourceWallet 持有。M4 第一版只正式接入 Gold，不提前实现 Equipment Essence 或 Boss Core。

### 原因
角色成长与账号 / 玩家经济资源的生命周期和扩展方向不同。将经济资源继续塞入 CharacterState 会使未来 Save、Offline、强化、商店等系统与角色属性状态耦合。

### 影响
ResourceWallet 必须与 SceneTree 解耦并具备稳定 mutation / snapshot 边界；未来 Save 应分别持久化 CharacterState 与 ResourceWallet。

---

## D-023：职业经验归属使用 encounter 开始时的 Profession Snapshot

**日期：2026-08-22**  
**状态：已采纳**

### 决策
一场战斗产生的 Profession EXP 必须发给该 encounter 开始时的 profession snapshot，而不是战斗结束时 CharacterState 当前 active profession。

### 原因
M2 已允许 normal / elite 战斗中切职业，但切换只从下一场 CombatState 生效。若当前场奖励按战斗结束时职业归属，会出现“用战士打整场、最后切法师拿法师经验”的状态穿越。

### 影响
Encounter metadata 必须保存 profession_id / level snapshot；CharacterState 需要支持在不切换 active profession 的情况下查询和更新指定 profession progression。

---

## D-024：开发验证按风险分级，不机械要求所有小改动执行全量审计与回归

**日期：2026-08-22**  
**状态：已采纳**

### 决策
测试与 Review 成本必须和修改风险匹配。UI 文案、布局尺寸、非规则展示等低风险改动只做针对性验证 / 必要 smoke；中风险领域逻辑执行相关 unit / integration tests；Session、snapshot、RNG、结算时机等高风险边界执行对应跨系统回归；里程碑 Finalization 再做完整正式回归。

### 原因
对所有微小改动机械重复完整审计和全量回归会显著拖慢迭代，同时并不会等比例提高质量。真正需要重回归的是可能改变游戏状态、确定性或跨系统契约的修改。

### 影响
后续 ChatGPT / Codex 不得把“完整审计 + 全量回归”作为每次改动的固定仪式；必须根据改动风险选择验证范围，并在里程碑收尾阶段集中执行完整回归。

---

## D-025：突破需求是实际消费，超额修为保留，永久根基不回退

**日期：2026-08-22**  
**状态：已采纳**

### 决策
小层突破与大境界突破成功时，必须实际扣除本次所需修为；超出需求的修为继续保留。大境界突破同时消费配置要求的 Boss Core。突破只重置当前境界层的 `level` 与 `current_exp`，不得删除已经沉淀的 foundation、Profession progression、Equipment 等长期成长。

### 原因
如果修为只作为门槛而不消费，玩家可以在某一层长期囤积修为并连续穿透后续多个境界层，破坏 Balance v0.1.1“每一层都是中期成长阶段”的节奏；如果突破清除永久根基，又会违背长期成长与 D-010。

### 影响
M5 Breakthrough transaction 必须把 cultivation spend 与大境界 material spend 原子化；成功后 `cultivation_after = cultivation_before - requirement`，并将下一层等级重置为正式最小等级、当前经验清零。

---

## D-026：突破准备度是派生视图，不新增第四种持久化成长资源

**日期：2026-08-22**  
**状态：已采纳**

### 决策
Alpha v0.1 的 Breakthrough Readiness 由当前等级、修为和所需材料完成度实时派生，范围 0～100%；不在 CharacterState 或 ResourceWallet 中保存、累积或消费独立 `breakthrough_readiness`。

### 原因
当前正式突破已经有 Lv.100、Cultivation 与 Boss Core 三类明确门槛。此时再增加一条需要单独挂机的准备度资源，会重复制造 grind，并引入获得速度、离线结算、重置规则等一整套尚无必要的新经济。

### 影响
Readiness 必须 deterministic、0 RNG，并与具体 blocker 同时展示；只有所有 required component 都满足时才能为 100%。未来如试玩证明需要独立准备系统，必须另行设计并记录新的结构性决策。

---

## D-027：Boss Core 是确定性首通成长材料，不进入 Equipment Loot RNG

**日期：2026-08-22**  
**状态：已采纳**

### 决策
Boss Core 定义为 stackable progression material。Alpha 首轮由指定关键 Boss 的 first progression clear 固定发放，并由大境界突破消费。Boss Core 不属于 EquipmentInstance，不进入 LootGenerator，不使用 Combat / Session / Loot RNG。其玩家资源所有权由 ResourceWallet 的材料能力承载。

### 原因
Boss Core 是大境界资格材料而不是随机装备。若把它并入 M3 Loot 链，会把确定性长期进度与装备随机流耦合，并可能因新增 roll 改变已冻结的 Loot RNG 序列。

### 影响
M5 扩展现有 Reward Settlement，使关键 Boss Core 与 Character EXP / Cultivation / Gold / Profession EXP 一起通过原子 reward plan/commit；重复刷取已通关 Boss 不重复获得 Core。Stage 与 Core 的映射必须数据驱动。

---

## D-028：active battle 中的突破只登记意图，并在下一 encounter preflight 前提交

**日期：2026-08-22**  
**状态：已采纳**

### 决策
玩家在 active battle 中发起突破时不得立即修改 CharacterState，只登记幂等的 pending breakthrough intent。上一 encounter 的 CombatResult、M4 Reward Settlement、Stage progression 与既有 intermission / revive 流程先按原规则完成；真正突破在下一 encounter preflight 之前的最后一个长期状态安全边界重新校验并原子提交。

### 原因
立即突破会让进行中的旧 CombatState 与已经改变的长期境界并存，并可能让 M4 奖励结算在错误层级上解释。反过来，如果把可选突破塞进战斗奖励事务，又会让一次突破失败反向影响已经合法获得的奖励或关卡进度。

### 影响
当前 CombatState 永远不受突破反向修改；large delta 也不得越过 pending boundary 先创建下一场。正常资格不足只拒绝突破、不 technical stop；已通过资格后发生内部 mutation / rollback 一致性错误时必须阻止创建下一 encounter，但不得撤销此前已经合法完成的 battle reward / stage progression。

---

## D-029：槽位强化使用独立 Equipment Progression State，不把 EquipmentInstance 或 CharacterState 作为正式强化真相源

**日期：2026-08-22**  
**状态：已采纳**

### 决策
M6 正式新增独立 `SlotEnhancementState`，作为八个装备槽强化等级的唯一 production truth。强化继续绑定槽位而非 EquipmentInstance。历史 `CharacterState.slot_enhancement_levels` 从 M6 起仅作为 legacy placeholder 保留，不参与 production 读取，不与新状态双向同步，也不允许形成第二套可独立修改的强化真相源。

### 原因
M3 已将 Inventory 与 Loadout 从 CharacterState 分离，槽位强化属于 Equipment progression 而不是角色本体属性。若继续把正式强化塞回 CharacterState，会重新耦合 Equipment、未来 Save / Offline 与角色成长；若同时维护 CharacterState 与独立状态，又会制造同步漂移。

### 影响
EquipmentStatAggregator、EquipmentComparisonService、Main UI、Debug 与未来 Save 必须以 `SlotEnhancementState` 为正式输入。M5 breakthrough 不拥有、不重置该状态；换装或卸装也不得影响其等级。

---

## D-030：装备分解是 0 RNG 的原子所有权转换，成功后 Equipment 消失并由 ResourceWallet 获得 Equipment Essence

**日期：2026-08-22**  
**状态：已采纳**

### 决策
装备分解定义为 `EquipmentInventory ownership → Equipment Essence ownership` 的 deterministic transaction。单件与批量分解都必须 all-or-nothing：成功时目标 EquipmentInstance 从 Inventory 消失并按 rarity 配置精确增加 Equipment Essence；任何 ownership、配置、Wallet 或 commit 失败都必须保持 / 恢复调用前状态。

### 原因
分解跨越 EquipmentInventory 与 ResourceWallet 两个长期状态域。若先删装备再加资源，或逐件提交 batch，会出现不可接受的部分提交、资源重复或装备丢失风险。

### 影响
UI 不得直接删除 Inventory item 再调用 Wallet。M6 必须通过正式 EquipmentSalvageService 或等价事务 gateway；分解不得消耗 Combat / Session / Loot RNG。自动分解失败时优先保留装备，不回滚已合法战斗、掉落或关卡进度。

---

## D-031：M6 自动分解采用保守安全策略，不以 BattlePower 代替 Build 判断

**日期：2026-08-22**  
**状态：已采纳**

### 决策
M6 Auto Salvage V1 仅处理本次新掉落且可确定被当前同槽装备支配的 Common：当前槽必须已有装备，candidate 的全部正式 main stat 均不得高于当前装备。slot 为空、任一 main stat 更高、状态无法确定，或 rarity 为 Rare / Epic / Legendary 时一律保留。M6 不实现基于 BattlePower 的“智能垃圾判定”。

### 原因
D-004 已明确 BattlePower 只是参考值；Rare+ 装备存在 affix / Build 价值，当前项目又尚未冻结完整 Equipment Recommendation / Build Candidate 算法。此时扩大自动分解范围可能永久删除玩家真正需要的装备。

### 影响
Auto Salvage 必须发生在完整 Loot / Equipment 生成并进入 Inventory 之后，只评估本批新增 instance，不扫描历史 Inventory，不改变 Loot RNG consumption。未来 Rare / low ItemLevel / collection / Build candidate 规则必须通过新的正式设计扩展。

---

## D-032：高境界功能解锁使用统一数据驱动 Feature Unlock Resolver

**日期：2026-08-22**  
**状态：已采纳**

### 决策
从 M6 起，槽位强化、自动分解以及未来第二技能、职业专精、Legendary Rule 等 realm-gated feature 通过统一数据定义 + Feature Unlock Resolver 查询；`global_layer` 继续作为境界权威。业务系统、UI 与 Debug 不得分别硬编码 `major_realm` / realm 名称判断。

### 原因
GDD 已定义多个大境界功能解锁。如果每个功能各写一套境界 if/else，未来新增境界、调整解锁层或 Debug 构造状态时会产生漂移。M5 已确立 global_layer + resolver 的单一境界映射原则，功能解锁应延续同一架构。

### 影响
M6 首批正式 feature key 为 `slot_enhancement` 与 `auto_salvage`，最低要求均为炼体境一层对应 global layer。Production、UI 与 Debug 共用同一 resolver；后续 feature 可复用，但不得因为 resolver 已存在就视为对应玩法已实现。

---

## D-033：Progression Target 与 Farming Selection 正式拆分，current Stage 收窄为 runtime encounter Stage

**日期：2026-08-23**
**状态：已采纳**

### 决策
`highest_cleared_stage` 继续作为 first-clear progression truth，`highest_stable_normal_stage` 继续作为系统维护的默认安全普通挂机关；玩家偏好使用独立 `selected_farming_stage_number`，在线意图使用 `online_activity_mode = progression / farming`。Alpha 线性 `progression_target_stage` 只由 `highest_cleared_stage + 1` 派生，不持久化。`current_stage_number` 从 M8 起只表示当前 / 下一 encounter 的 runtime Stage，不再承担长期推进或挂机偏好真相。

下一 encounter boundary 固定先完成当前 encounter fact、Reward / Stage progression 并固定不可变 Loot eligibility / metadata，再完成 timer；随后按 pending breakthrough → 显式 M8 route → challenge failure / Boss fallback / scheduled route → target validation → no-RNG pre-flight → seed allocation / accepted start 的顺序处理。实际 Loot ownership 继续由既有 Main post-advance pipeline 在同帧 Save 前完成；M8 不增加 Session↔Main acknowledgement。Large delta 不得越过 pending intent。

### 原因
一个字段同时表示历史进度、挂机偏好与当前 encounter 会让 Save、Boss fallback、Offline 和 active-battle routing 相互覆盖。明确三类生命周期后，玩家选关不再篡改历史，Session 仍可保持 encounter snapshot 与 seed 边界。

### 影响
M8 request validation / no-op 为 0 RNG；active battle 只登记下一 encounter route。Stage 50 complete + progression mode 保留既有 final Stage terminal repeat，但不产生 Stage 51，也不把 final Boss 变成可手动选择的 farming stage。

---

## D-034：M8 手动挂机只允许已通关 Normal，并与 Boss fallback 共用严格 resolver

**日期：2026-08-23**
**状态：已采纳**

### 决策
M8 V1 的正数 `selected_farming_stage_number` 必须存在、已经正式通关且为 Normal；Elite / Boss 不可手动选择。字段为 0 时才自动使用 `highest_stable_normal_stage`。非法 positive selection 是 persistence consistency failure，不能静默回退。Boss 三连败 fallback、玩家手动前往挂机以及从 farming challenge 失败后的恢复都使用同一 resolved farming 语义；合法显式选择优先于自动 highest stable normal。

### 原因
Normal-only 保持首版产品边界清晰，并避免把 Boss first-clear / Core 与重复挂机混淆。严格 resolver 防止损坏或迁移错误被悄悄解释成玩家没有做过的选择。

### 影响
手动 farming victory 继续获得 repeat-clear Character EXP、Cultivation、Gold、encounter profession EXP、Loot 与 Safe Auto Salvage，但 `first_progression_clear = false`，不推进历史、不发 Boss Core。从 farming 发起的 Normal / Elite / Boss progression challenge 失败后恢复此前 resolved farming stage；自然 progression 的普通 / Elite 失败仍按既有 revive → retry。

---

## D-035：Save v2 只在既有 progression object 中增加 M8 长期导航状态，并采用 narrow v1→v2 migration

**日期：2026-08-23**
**状态：已采纳**

### 决策
Save v1 保持 strict exact-field schema，不原地增字段。Save v2 顶层对象保持 `save_version / saved_at_unix / character / progression / wallet / equipment / gameplay_settings`，不新增独立 `navigation` object。v2 `progression` exact fields 为：

```text
highest_cleared_stage
highest_stable_normal_stage
progression_complete
selected_farming_stage_number
online_activity_mode
```

`current_stage_number` 不进入 v2。M8 只实现 v1→v2 定向 migration：先按声明版本 exact decode / validate，再生成 migration plan、validate v2、构造 restore plan、对 live runtime snapshot 后 apply；apply / final validation 失败必须 rollback。Migration / Load 不写文件，完整 startup 成功后的第一次正式 Save 才写 v2。

### 原因
独立 navigation object 会在当前只有五个相关字段时增加不必要层级，并提高产生第二套 progression truth 的风险。定向 migration 足以处理 M8，通用框架会扩大实现与回滚面。

### 影响
v1 默认迁移 selection 0；仅既有合法 Boss fallback 保存形态迁移为 farming，其余为 progression。Stage 50 complete 迁移为 progression 并重建 final Stage terminal repeat；new game 重建 Stage 1；已有 clear 但 stable normal 为 0 的状态 migration consistency failure。Primary v2 invalid 时可以恢复合法 backup v1 并迁移。任何 migration failure 都保持 persistence disabled；apply failure 必须 rollback，rollback failure 进入 safety stop，primary / backup 原文件均不被覆盖。

---

## D-036：显式 Farming Selection 同时作用于 Online / Offline，M7 Offline settlement 规则继续冻结

**日期：2026-08-23**
**状态：已采纳**

### 决策
Online 与 Offline 共用同一严格 farming resolver：正数显式选择优先，0 才使用 `highest_stable_normal_stage`。M8 只改变 Offline farming-stage source，不改变 7-day cap、1800 秒 chunks、representative Combat、estimated victories、Reward / Equipment Loot / Safe Auto Salvage、RNG isolation、startup immediate Save、duplicate prevention、rollback 或 monotonic anchor。

### 原因
玩家已经明确选择的安全普通关不应只在线生效，否则 Offline Summary 与玩家意图相互矛盾。复用 M7 settlement 则避免选关功能扩张为新的 Offline 模拟系统。

### 影响
v1 migration 的 selection 为 0，因此旧玩家默认 Offline 行为与 M7 完全一致。非法 persisted selection 必须在 Load / settlement 前失败，不能静默改刷其它 Stage。

---

## D-037：Office / FPS / Static Presentation 属于独立 Client Settings，不属于 gameplay Save truth

**日期：2026-08-23**
**状态：已采纳**

### 决策
Office mode、60 / 30 / 10 presentation FPS 与 static presentation 使用独立本机 Client Settings（Alpha 推荐 `user://settings.cfg`）。默认值为 office off、60 FPS、static off；合法值为两个 bool 与 FPS 枚举 60 / 30 / 10。文件缺失或任一字段损坏时整组回安全默认，且只有玩家明确修改后才写设置文件。

### 原因
这些值描述设备与展示偏好，不是角色成长或玩法导航事实。把它们放进 Save v2 会污染 gameplay schema，也会让跨设备 / 未来多存档语义变得不清晰。

### 影响
Client Settings 读写失败不得破坏、禁用或改写 gameplay Save；设置读取 / 切换 0 gameplay RNG，不改变 Combat / Session simulation、Reward、Loot 或 Offline correctness。F10 只切 presentation。

---

## D-038：Boss 特殊机制使用 Stage 数据引用与独立 mechanic runtime，并在 CombatEngine 时间轴上确定性执行

**日期：2026-08-25**

**状态：已采纳**

### 决策
M10 使用独立 `boss_mechanics.json` 保存 Boss mechanic 行为类型、参数与中文描述；Boss Stage 只通过 `boss_mechanic_id` 引用。正式链路为 `Stage → boss_mechanic_id → BossMechanicRepository → BossMechanic Registry / Runtime → CombatEngine`。Registry 只依据 resolved mechanic config / type 选择 strategy，production business code 不得按 Stage number 决定 Boss 行为。

Boss mechanic mutable state 只属于当前 battle，进入 CombatEngine simulation timeline。同时间戳正式 priority 为 `boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`。Mechanic 可以影响 effective enemy ATK / DEF、Boss incoming player damage，并在 player-origin critical damage packet 经统一 `_deal_damage()` 结算后接收 hook；不得建立第二套 Boss damage settlement。

五种正式 mechanic 均为 0 RNG。Boss mechanic config / mapping / dependency 必须在 BattleSessionController 分配 battle seed 前完成 preflight。Active mechanic state 不进入 Session 长期状态或 Save v2，Offline 继续只结算 resolved Normal Stage，不模拟 Boss mechanic。

### 原因
Stage number 是内容顺序，不是行为类型。把五个 Boss 写成 CombatEngine / Session / UI 的 Stage 特判会耦合内容 identity、规则实现与展示，并使后续换序、复用、validation 和测试产生漂移。将配置解析与 battle-local runtime 分离，可在保留现有事件时间轴、统一伤害结算、Session seed 边界和 UI 单向投影的同时，为当前五种机制提供最小可扩展边界。

### 影响
M10-01 必须建立独立配置、Repository、cross-config validation、五个 Boss Stage mapping 与 snapshot plumbing；M10-02～M10-03 再实现 timed / reactive runtime。`CombatEngine.get_state()` 提供 detached boss mechanic snapshot，CombatEvent stream 使用稳定的 `boss_mechanic` 事件契约，UI / CombatLog 只消费正式 config 与 snapshot。M10 不升级 Save schema、不改变 Offline contract，也不顺带实现 Boss Score、第二技能、职业被动、Legendary Rule、套装或其它后续系统。

---

## D-039：M11 采用单一合并大版本与风险匹配评审预算

**日期：2026-08-25**
**状态：已采纳**

### 决策
M11 将修炼、灵根 / 功法、药园 / 炼丹、职业双技能和 Legendary 装备作为一个产品里程碑，共用一次 Save v3 和最终集成；内部 Batch 不升级为独立里程碑。正式 Independent Review 最多两次，测试按 D-024 风险匹配。

### 原因
这些系统共同构成长线 Build 扩展，并共享长期状态、Save 与最终集成边界。将内部 Batch 误写为独立里程碑会重复状态收口和评审成本。

### 影响
Batch A～E 只作为 M11 内部实施边界；每批保持可运行，M11 overall 只在最终集成和正式评审后收口。

---

## D-040：CultivationDomainState 独立拥有修炼长期事实并与单一 elapsed 结算

**日期：2026-08-25**
**状态：已采纳**

### 决策
CharacterState 继续拥有修为 / 境界 / foundation；CultivationDomainState 拥有 path、功法、聚灵阵、灵根、药园、永久丹服用计数；ResourceWallet 拥有可堆叠药材 / 丹药。Offline 与在线不新增第二时间戳，M11 新长期成长不反向修改 active CombatState。

### 原因
修炼域需要独立 ownership，避免 CharacterState 膨胀或产生多套 Wallet / 时间真相；active battle 必须继续消费 encounter-start snapshot。

### 影响
Save / restore / rollback 分别覆盖 Character、Cultivation 与 Wallet；后续时间推进复用单一 elapsed 结算，不保存 battle-local 状态。

---

## D-041：Save v3 一次扩展长期事实并冻结历史 validator schema

**日期：2026-08-25**
**状态：已采纳**

### 决策
Save v3 一次增加 cultivation / collection、Equipment rule / lock、M11 materials 与 Rare Auto Salvage setting。v1 / v2 historical validation 使用冻结历史 resource schema，不能用 current expanded resources 重新解释旧档；migration 继续 exact decode / plan / rollback。

### 原因
未来可变的 current resources 不能改变已经发布的历史 Save 合法性；M11 的一组新增长期事实应在同一 schema version 内保持 exact contract。

### 影响
正式支持链固定为 v3 direct、v2→v3、v1→v2→v3；migration / Load 不写盘，apply / final validation failure 完整 rollback，rollback failure 进入既有 safety stop。

---

## D-042：玩家职业能力使用 typed multi-skill / passive runtime，并进入既有 Combat timeline

**日期：2026-08-25**
**状态：已采纳**

### 决策
第二技能、passive、temporary player effects 使用最小 typed registry / runtime，不按 profession id 在 CombatEngine 四处散落特判，也不创建万能 Effect Engine。正式 timestamp 在 M10 相对顺序中插入 `player_effect`；所有外部长久成长在 encounter start snapshot。

### 原因
职业能力需要稳定的 typed ownership 与时间顺序，但当前范围不足以支持通用 Effect Engine。

### 影响
该 runtime 留到 M11 对应后续 Batch 实现；Batch A 只保留 data / persistence 边界，不提前修改 Combat timeline。

---

## D-043：Legendary Rule 属于 EquipmentInstance 永久事实，筑基激活且同名不叠加

**日期：2026-08-25**
**状态：已采纳**

### 决策
每件 Legendary 永久拥有一个 Rule；旧档以冻结 FNV-1a 确定性 migration；Rule 保存 / 图鉴与激活门槛分离，筑基一层后进入 Runtime；同名已装备 Rule 只生成一个 active rule runtime。Rule generation 使用 Loot RNG，Rule combat effect 只按各自声明消费 Combat RNG。

### 原因
Rule identity 是装备长期事实，不能在 Load 或 encounter start 重掷；图鉴发现、装备持有与战斗激活是不同生命周期。

### 影响
Batch A 负责合法 Rule identity、lock、collection 与 Save；战斗激活、同名去重和各 Rule combat effect 留到后续正式 Batch。
