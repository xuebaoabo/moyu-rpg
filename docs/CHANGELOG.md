# 《摸鱼修炼录》设计变更日志

> 记录所有已经正式进入项目设计的改动。日期使用 Asia/Singapore 时区。

## M11 Batch E — 最终正式 UI 与 Production Wiring — 2026-08-28

### Implementation Complete / Human Acceptance + Independent Review #2 Pending

- Main 正式加入常驻修炼摘要与“洞府”入口，展示方向、修为/分钟、当前参悟与进度、聚灵阵和三地块成熟进度。洞府固定为修炼、功法／灵根、药园／炼丹三页；方向、参悟、聚灵阵、灵根、传承装配、作物、炼制与丹药操作全部调用既有 `CultivationGameplayService` / `AlchemyService`，UI 不复制公式、资格判断或事务。药园维持正式自动收获语义并显示 Wallet 结果。
- Battle / Profession 区域展示当前职业被动、primary / secondary、正式解锁条件，以及 active battle 的被动 stack、player buff 和 status debuff 剩余时间。只投影 encounter-start CombatState，不创建第二套 battle runtime。
- EquipmentPanel 增加 Rule 图鉴入口，按 CollectionState 显示 8 条 Rule 的发现状态与 sealed / active gate，并明确同名 Rule 不叠加；补齐 `legendary_rule_synergy` 中文 Evaluation reason。既有 lock、single / rarity batch / Auto Salvage 硬保护、Rare clear-downgrade setting / feedback 继续走 Batch D 正式路径。
- 正式 1280×720 layout smoke 为 Main minimum `1126×708`、Cave modal `1256×696`，三页均使用可滚动操作面；更高分辨率自然扩展。Batch E targeted 为 8 suites / 775 assertions / 0 failures；Post-M8 responsive UI 477 assertions、Equipment UI 432 assertions、Godot production parse / startup smoke 均 PASS。
- Batch D 已 Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`。Batch E 当前等待 Human Acceptance 与 Independent Review #2；Issue #13 保持 Open，M11 overall 未标记 Approved。

## M11 Batch D — 高级装备管理 — 2026-08-27

### Completed / Accepted — checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`

- 新增正式 Equipment lock / unlock 服务与现有 EquipmentPanel 最小操作入口；任意品质均可锁定，Equip / Unequip 与 Save v3 保留同一 `locked` 长期事实。single salvage、品质 batch salvage 与 Auto Salvage 均把 locked item 作为硬保护；品质 batch 先筛选品质、再跳过 locked，并反馈实际分解数与因锁定跳过数。
- 接通 `rare_clear_downgrade_enabled` 正式设置与 acquisition handoff：只有新掉落、Rare、unlocked、Evaluation valid 且 classification 精确为 `clear_downgrade` 的装备会自动分解；历史 Inventory 不重扫，Epic / Legendary 永不进入 Auto Salvage。Online 与 Offline acquisition 继续复用同一 collector / Auto Salvage 路径。
- Equipment Evaluation / Recommendation 新增 `legendary_rule_synergy`，明确 sealed / active、duplicate 与同名 Rule 不叠加；Rule 型 Legendary 不会仅因通用数值较低而被判定为确定性 clear downgrade。Collection discovery 仍只增不减，分解、Equip / Unequip 与 Load 均不回退。
- Batch D targeted 为 10 suites / 1189 assertions / 0 failures；补充 M9 Evaluation / Decision UI 直接回归为 4 suites / 1232 assertions / 0 failures，Main / Offline / Save v3 直接回归为 17 suites / 7754 assertions / 0 failures，Godot production parse / startup smoke PASS。Batch D 已 Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`；Issue #13 保持 Open。

## M11 Batch D — Legendary Rule Combat Runtime — 2026-08-26

### Combat Runtime Implementation Complete / Equipment Management Pending

- 新增 battle-local `LegendaryRuleRuntime`，严格从 encounter-start 已冻结 active Rule definitions 读取参数，完整实现 burn tick 暴击、暴击共享 ICD 冷却缩减、普攻 follow-up、低血暴伤、技能强化普攻、Boss 开场增伤、五次普攻强化技能与 burn 自然结束爆炸。
- 所有实际玩家伤害继续复用既有 damage / crit / crit heal / Ranger Hunting Rhythm / Boss critical hook / cooldown / status 路径；follow-up 与 explosion 不建立第二套伤害系统。burn application / refresh 快照 CRIT / CDMG，Mage Mana Surge 与多 packet / burn 使用同一 cast-start multiplier。
- BattleSession 与 Offline 在 seed 前取得的 deterministic active set 现在同时携带 detached 正式 Rule 参数；CombatState 仍只冻结 active Rule IDs，Save v3 与 EquipmentInstance 长期 identity 均不改变。
- 新增 8 条 Rule 的直接边界与组合测试，并通过 Batch C、Session / Offline、Save v3、Equipment Evaluation、五 Boss timed / critical hook 直接相关回归。高级装备管理、Rare clear-downgrade Auto Salvage 与最终 UI 尚未实现；Batch D 尚未 Completed / Accepted，Issue #13 保持 Open。

## M11 Batch D — Legendary Rule 激活基础设施 — 2026-08-26

### Internal Subtask Implementation Complete / D2 Pending

- 新增窄职责 `LegendaryRuleActiveSetResolver`：Rule identity 继续永久属于 EquipmentInstance；`legendary_rule` feature 未解锁时保持 sealed，解锁后仅从当前 Loadout 解析，Inventory 不参与。重复 Rule ID 只激活一次，结果按正式 affix Rule 配置顺序输出，不依赖 slot Dictionary iteration order。
- BattleSession 在 battle seed 分配前完成无 RNG Rule preflight，并将 detached active set 同时冻结到 encounter metadata 与 CombatState；active battle 中修改长期 layer / Loadout 不回写当前快照，下一 encounter 才重新解析。Offline representative combat 通过同一 resolver、同一 CombatEngine 参数接收 active set。
- 定向验证为 5 suites / 636 assertions / 0 failures，覆盖 layer 27 / 28 gate、Inventory 隔离、重复去重、顺序确定性、pre-seed failure、跨 encounter 快照、Offline 共用、CombatState detached copy、Production Main resolver wiring，以及 Batch C 双技能 / 三职业被动、BattleSession 与 Offline 直接回归。八条 Legendary Rule 战斗效果、高级装备管理、Auto Salvage 改造与最终 UI 均未实现；Batch D 尚未 Completed / Accepted，Issue #13 保持 Open。

## M11 Batch C — 三职业被动与双技能 — 2026-08-26

### Completed / Accepted — checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`

- Quick Risk Review PASS。

- `skills.json` 为三职业各增加一项正式 secondary，并为全部主动技能建立 typed behavior / cast priority contract；`combat_runtime.json` 增加位于 Boss mechanic 与 status 之间的 `player_effect` priority。FeatureUnlockResolver 在 global layer 19 解锁 secondary，BattleSession、Offline 与 Debug batch simulation 共用同一 ActiveSkillResolver。
- CombatEngine 以每技能独立 `next_ready_at` 运行 primary + secondary；同 timestamp 先按 cast priority、再按 skill ID 确定排序。战吼、弱点标记、奥术增幅与越战越勇、猎杀节奏、法力涌动均为 battle-local、0 RNG；HASTE 只影响 cast 时新计算的 cooldown，Ranger 只响应已结算且非致命的 authoritative critical packet，Mage 遵守 start consume → damage → completion gain。
- Online encounter 冻结完整技能 / 职业被动 / Profession EXP 快照，active battle 中的长期成长只影响下一场；Offline representative combat 将完整正式技能集合交给同一 CombatEngine，不维护第二套职业战斗规则。M9 Equipment Evaluation / Recommendation 仅增加 `profession_passive_synergy` / `secondary_skill_synergy` 解释 reason，原数值指标、阈值与分类顺序不变。
- Batch C targeted 与直接相关回归为 15 suites / 2710 assertions / 0 failures，覆盖数据 contract、双技能时间线、三职业被动、五 Boss、Session / Offline、M9 Evaluation、Debug batch simulation 与 Production Main startup / Save v3 smoke。未实现 Batch D Legendary Rule combat runtime 或 Batch E 正式洞府 UI；Issue #13 保持 Open。

## M11 Batch B — 修炼、功法、灵根、药园与炼丹 — 2026-08-25

### Completed / Accepted — checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`

- Quick Risk Review PASS；Human Acceptance PASS。

- 新增窄职责 `CultivationRules`、持续时间结算、玩法 action、Cultivation contribution 与炼丹 / 丹药服务；在线以真实 delta 和 runtime-only fractional remainder 推进修为与当前功法，药园按总 elapsed O(1) 结算成熟周期，所有跨 Character / CultivationDomainState / ResourceWallet 变更均先 plan / preflight 并在失败时回滚。
- 三路径、聚灵阵、八本功法自动升级与 cap bank、五行灵根 / 重置 / 资格、两传承槽、三地块 / 作物、四配方和四丹药均只读取 M11 正式 balance；永久丹各自读取 `maximum_consumptions_per_major_realm`，不修改 foundation。
- `StatCalculator` 在 Equipment contribution 后、Profession modifier 前应用唯一 detached Cultivation contribution；BattleSession 在 encounter preflight 冻结 contribution 与 profession EXP multiplier，胜利结算使用冻结倍率。Offline representative combat 读取 Save 时已有 contribution，再以同一 `settled_offline_seconds` 一次结算修炼 / 参悟 / 药园；任一洞府结算或 immediate Save 失败均由 Main 启动事务回滚整个 Offline 前长期状态。
- DebugPanel 新增最小 M11 命令桥与只读状态快照，调用正式 production service，供 path / study / array / roots / inheritance / garden / craft / pill / advance 及最终属性人工验收；未建设 Batch E 洞府正式 UI。
- `tests/m11_batch_b_test_runner.gd` 执行 Batch B targeted 与 StatCalculator、BattleSession reward snapshot、Offline / startup summary、Equipment comparison / evaluation、Save v3、Main startup / DebugPanel bridge 直接相关回归：17 suites / 7743 assertions / 0 failures。未进入 Batch C 职业双技能、Batch D Legendary combat rule 或 Batch E 正式洞府 UI；Issue #13 保持 Open。

## M11 Batch A — 数据、长期状态与 Save v3 — 2026-08-25

### Completed / Approved — Independent Review #1 Approved

- 新增正式 `cultivation_domain.json` / `alchemy.json`，扩展 progression feature gates 与 ResourceWallet material contract；balance bundle 升至 `0.2.0`。本批只接入数据与长期状态，不实现修炼推进、功法成长、药园时间、炼丹、职业双技能、Legendary combat effect 或 M11 UI。
- 新增独立 `CultivationDomainState` 与 `CollectionState`；EquipmentInstance 持久化 `legendary_rule_id / locked`，gameplay settings 持久化 `safe_common_enabled / rare_clear_downgrade_enabled`。新 Legendary 在普通 affix 完成后恰好使用一次 per-item Loot RNG 等权选择 Rule 并默认 locked；只有通过共享 `LootInventoryCollector` 正式取得 Inventory ownership 后才写入 Collection，生成失败、LootResult 失败或 ownership 拒绝均不产生 ghost discovery；非 Legendary 不消费 Rule roll。
- SaveService 正式写入 strict exact-field Save v3。v1 / v2 historical validator 永久固定 legacy 4-resource schema；显式支持 v1→v2→v3、v2→v3 与 v3 direct restore。旧 Legendary 以 UTF-8 FNV-1a 32-bit 确定性分配 Rule，migration 0 RNG 且不写盘。
- restore transaction 已覆盖 cultivation、collection、扩展 Wallet、Equipment Rule / lock、两项 settings 与 serial / ownership；apply / final validation failure 完整 rollback，rollback failure 继续返回既有 safety-stop signal。invalid primary + valid backup v1 / v2 / v3 均保持只在内存迁移的恢复语义。
- Independent Review #1 指出的 discovery acquisition boundary 与 permanent-pill Save cap 已完成修复；Save v3 按 `alchemy.json` 中每种永久丹独立的 `maximum_consumptions_per_major_realm` 校验累计上限。`tests/m11_batch_a_test_runner.gd` 执行 19 个定向 / 直接相关 suite、2472 assertions / 0 failures；Batch A 已 Completed / Approved，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`，Issue #13 保持 Open。

### M10 final status sync

- M10-05 与 M10 overall 已 Completed / Approved；Issue #12 Closed / Completed；final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`。

## M10 Integration / Final Validation — 2026-08-25

### M10-05 — Completed / Approved

- 新增 `tests/test_m10_05_final_validation.gd` 与统一入口 `tests/m10_05_test_runner.gd`。通过正式 StageRepository → BossMechanicRepository → EnemyFactory → CombatEngine 链路逐一验证 Stage 10 / 20 / 30 / 40 / 50 的 display name、mechanic id / type、type-driven runtime、正式 mechanic event / state 与 CombatResult。
- 五个正式 Boss 均建立 same-seed replay、run-to-completion、10 / 30 / 60 FPS stepped 与 single large-delta 的 normalized integration fingerprint；同一 CombatEngine 重开 encounter 时 Black Wind stack、Tree schedule、Guardian phase、Hunter stack / expiry 与 Warden shield / schedule 均回到 battle-start truth。
- 真实 BattleSession 覆盖 Stage 10 mechanic 已变化后的 retry fresh state、三连败 fallback 到正式稳定 Normal、Normal 无 mechanic、challenge return 后 fresh Boss，以及 Stage 50 首通 progression / reward settlement / 禁止 Stage 51 和同一 Session terminal repeat 的 fresh `[20,25)` shield schedule。
- Final runner 复用 M10-01～M10-04、BattleSession progression / M8-02B routing、Save v2 exact schema 与 OfflineService direct regression：10 suites / 1722 assertions / 0 failures。真实 CombatEngine `boss_mechanic` event 经正式 config 进入 CombatLogFormatter / Presenter，中文反馈可发现；invalid pre-seed、same-timestamp packet ordering、direct / skill / basic / status modifier 与 UI projection 继续由被复用 suite 验收。
- production Stage-number / Boss-name behavior audit、Save / Offline mechanic-state audit 与 M10 out-of-scope audit 均未发现新增实现；Godot 4.7.2 headless editor production parse 与隔离 Production Main smoke 35 assertions / 0 failures 均 PASS。未修改 production code、balance、scene、Save schema、Offline semantics 或 M10 Spec。
- M10-05 与 M10 overall 最终已 Completed / Approved；Issue #12 Closed / Completed；final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`。

### M10-04 Independent Review Approved

- M10-04 已 Completed / Approved；final checkpoint `da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved。

## M10 Boss Presentation — 2026-08-25

### M10-04 — Implementation Complete / Review Pending

- 在既有 BattlePanel / BattleVBox 内增加默认隐藏的紧凑 `BossMechanicSection`，包含 Boss header、正式 mechanic description 与当前 runtime state 三行。新增纯 `BossMechanicPresenter`，只消费 Stage fallback、active enemy detached snapshot 与 `combat_state["boss_mechanic"]`；不按 Stage number 分支，不累计 timer / stack / shield，不修改输入。Normal / Elite、technical stop 与不完整 / 不匹配 contract 均隐藏并清空旧文本。
- 五种 current-state projection 分别显示 Black Wind stack / ATK、Tree King 持续再生、Guardian fortified / overload、Hunter stack / DEF、Warden shield on/off；百分比只从 runtime multiplier 格式化。Boss 名称来自 `enemy_display_name_zh`（Stage 仅作正式 fallback），静态说明来自 resolved mechanic `description_zh`，未复制五份 UI 描述常量。
- `CombatLogFormatter` constructor 增加默认空字典的可选 `boss_mechanics_config`，production 注入正式 config 并建立 mechanic id → 中文名称映射。既有 `boss_mechanic` event 的 stack / heal / phase / refresh / clear / shield actions 均使用 payload 结果输出中文；未知 / malformed action 使用“机制名：状态更新”，真正未知 event type 仍保持原 fallback。formatter 不修改 event / payload / envelope。
- Boss section 使用紧凑字号与 autowrap；可见时 CombatLog 最小高度从 Normal / Elite 的 120px 收敛为仍可显示约三行的 72px，离开 Boss 立即恢复。默认 1600×900 与缩放 1280×720 的 Boss 布局均为 MainMargin `1126×725` / RootVBox `1090×709`，section、三栏与底部 controls 无明显 clipping / overlap。
- 新增 `tests/m10_04_test_runner.gd` 与 presentation suite：3 suites / 517 assertions / 0 failures；Post-M8 响应式布局直接回归 1 suite / 477 assertions / 0 failures；Godot 4.7.2 headless editor production scene / scripts parse PASS。当前 `project.godot` 正式默认 logical viewport 为 1600×900，既有陈旧的 1280×720 default 断言已同步；1280×720 继续作为明确缩放边界验证。
- CombatEngine、五个 Boss runtime、`boss_mechanics.json`、`combat_runtime.json`、BalanceValidator、CombatEvent production、RNG、Save v2、Offline 与 Equipment Evaluation 均未修改；M10 Spec 未修改。Issue #12 保持 Open；M10-05 Not Started。

### M10-03 Independent Review Approved

- M10-03 已 Completed / Approved；final checkpoint `b65180f9a4c95a5e2af54b12960d297565d4dcb2`；Independent Review Approved。

## M10 Reactive / Protection Mechanics — 2026-08-25

### M10-03 — Implementation Complete / Review Pending

- 将 `post_critical_defense_stack` 与 `periodic_damage_reduction_window` 从 M10-02 deferred no-op 升级为正式 battle-local strategy；Registry 继续只按 resolved mechanic type dispatch，不读取 Stage number。M10-02 的 Black Wind、Tree King 与 Ruins Guardian strategy、六级 priority、balance config 与 Validator 均保持不变。
- CombatEngine 的既有 critical resolution 现在显式返回 `{damage, was_critical}`，保留原 critical roll、`critical_hit`、Crit Heal 与 damage 数值语义。player basic / skill / critical status packet 继续先走 outgoing → critical → Boss incoming modifier → 唯一 `_deal_damage()`；只有 packet 结算后且 battle 仍在运行时，统一 post-damage hook 才把既有 `was_critical` fact 交给 Hunter。fatal packet 不继续更新 runtime 或在 `battle_ended` 后发 mechanic event。
- 深渊猎手以 battle-start Base DEF 线性叠加每层 10%、最多 5 层；触发 packet 使用旧 DEF，同 timestamp 后续 hit 立即使用新 DEF。所有层共享 2 秒 expiry，新 crit 刷新整个 schedule，5 层时使用 `stacks_refreshed` 而不产生第 6 层；精确 expiry 以 `boss_mechanic` priority 发 `stacks_cleared` 并先于同 timestamp player damage 恢复 Base DEF。
- 深渊看守从无盾状态开始，runtime 逐 transition 调度 t=20 activate、t=25 expire、t=40 activate、t=45 expire；large delta 保留全部中间事件。盾 active 时复用既有 incoming-damage hook 令 player basic / skill / status damage ×0.30；不修改 DEF、不建立 shield HP 或第二套 damage settlement。
- `boss_mechanic` event 延续稳定 id/type/action payload；Hunter stack / refresh 带 stacks、effective DEF multiplier 与 shared `expires_at`，expiry 恢复 1.0；Warden activation / expiration 带 shield state 与 incoming multiplier。`get_state()["boss_mechanic"]` 继续 detached，每次 `start_battle()` 建立 fresh stack / expiry / shield / schedule；两个 mechanic 自身均不访问 RNG。
- 新增 `tests/m10_03_test_runner.gd`：targeted + directly-related 5 suites / 948 assertions / 0 failures；M10-02 repository / validator regression 5 suites / 1486 assertions / 0 failures；Session progression / Boss fallback / determinism 4 suites / 2142 assertions / 0 failures；M8-02B Boss routing 1 suite / 291 assertions / 0 failures；Godot 4.7.2 headless editor production parse PASS。覆盖 multi-hit packet 数值 / event ordering、critical status、fatal stop、shared expiry / cap / refresh、Warden exact boundary / 三类 damage、formal Stage 40 / 50、reset、detachment、0 mechanic RNG、same-seed、run-to-completion、large delta 与 10 / 30 / 60 FPS。
- Save v2、Offline semantics、UI、CombatLogFormatter、Equipment Evaluation、M10 Spec、`combat_runtime.json` 与 boss balance data 均未修改；Issue #12 保持 Open。M10-04 Not Started。

### M10-02 Independent Review Approved

- M10-02 已 Completed / Approved；final checkpoint `d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved。

## M10 Timed Boss Mechanic Runtime — 2026-08-25

### M10-02 — Implementation Complete / Review Pending

- 新增最小 `BossMechanicRegistry`、battle-local runtime contract 与三种 timed strategy；Registry 只按 resolved mechanic `type` 选择 strategy，不读取 Stage number。每次 `CombatEngine.start_battle()` 建立 fresh runtime，`get_state()["boss_mechanic"]` 返回 detached snapshot；Normal / Elite 返回空字典，Stage 40 / 50 返回 deferred no-op identity，不产生 Hunter stack、Warden shield或 scheduled transition。
- `combat_runtime.json` 与 BalanceValidator 正式升级为六级顺序：`boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`。Boss transition 进入 `_next_scheduled_time()` / `_process_current_timestamp()` 与既有 internal-event safety，large delta 逐 boundary 执行，不依赖 FPS、SceneTree Timer、Main `_process()`、animation 或 UI。
- 黑风头目在 t=10/20/30…基于 battle-start Base ATK 线性增加 5% stack，并先于同 timestamp enemy attack 生效；腐化树王从 t=1 起每秒请求 MaxHP×0.008 healing，满血仍发 tick 且 effective=0，HP clamp 到 MaxHP；遗迹守卫在 `[0,15)` 使用 Base DEF×1.50，精确 t=15 切 overload，随后 Base DEF + player incoming damage×1.30。
- Enemy base ATK / DEF 与 resolved config 保持不变。CombatEngine 通过 runtime hook 查询 effective ATK / DEF；player basic / direct skill / status tick 均按 existing outgoing → critical → Boss incoming modifier → existing `_deal_damage()` 结算。树王 healing 使用小型统一 HP apply helper；三种 transition 均输出稳定 `boss_mechanic` CombatEvent，时间权威仅为 `CombatEvent.sim_time`。
- 新增 `tests/m10_02_test_runner.gd`：targeted + directly-related 5 suites / 1487 assertions / 0 failures；Session progression / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures；M8-02B Boss routing targeted 1 suite / 291 assertions / 0 failures；Godot 4.7.2 headless editor production parse PASS。覆盖 exact boundary、large delta、run-to-completion、same-seed、10 / 30 / 60 FPS、detached state / event、battle reset、0 RNG 与 M10-03 deferred boundary。
- Save v2、Offline semantics、UI、CombatLogFormatter、Equipment Evaluation 与 M10 Spec 均未修改；Issue #12 保持 Open。M10-03 Not Started。

### M10-01 Independent Re-review Approved

- M10-01 已 Completed / Approved；final checkpoint `f3212c952057d713e85d70f42bc19e66dbb56732`；Independent Re-review Approved。

## M10 Boss Mechanic Data Contract — 2026-08-25

### M10-01 Independent Review Fix — Complete / Re-review Pending

- 修复 EnemyFactory 新增 Boss mechanic dependency 后的旧 caller compatibility：`tools/m1_battle_demo.gd` 现在从正式 `boss_mechanics` config 构造 `BossMechanicRepository` 并注入 EnemyFactory，不解析 Stage number、不复制 mechanic 参数；默认 Stage 1 与 `--stage=10` 均能完成原有 CombatEngine battle。
- 全量审计 `tools/`、`scripts/`、`tests/` 与 `tests/support/` 的 EnemyFactory 直接构造点；为奖励、职业 Boss 限制、M8-02A / M8-02B Boss routing 及会跨越 Boss Stage 的 M8-07 gameplay fixture 注入同一正式 repository。明确只构造 Normal / synthetic non-Boss 或 Offline resolved Normal 的 caller 保持原状。
- 验证：M10-01 targeted 6 suites / 1870 assertions / 0 failures；direct-caller regression 4 suites + M8-07 gameplay subset / 684 assertions / 0 failures。`combat_runtime.json` 保持既有五级 priority，CombatEngine 未新增 Boss behavior、scheduler、event、modifier 或 UI；M10-02 仍为 Not Started。

### M10-01 — Implementation Complete / Review Pending

- 新增 `data/balance/boss_mechanics.json` 与只读 `BossMechanicRepository`。五类 mechanic 的 id、type、中文名称 / 描述及冻结参数由独立 balance config 提供；Repository 只按 id 返回 detached config，不维护 runtime state、不访问 Stage number、RNG、Save、Session 或 UI。
- Stage 10 / 20 / 30 / 40 / 50 分别映射黑风头目 / 腐化树王 / 遗迹守卫 / 深渊猎手 / 深渊看守及其唯一 `boss_mechanic_id`；Normal / Elite 不携带 mechanic field。BalanceRepository 正式加载新 config，BalanceValidator 校验 root / base fields、允许 type、finite 参数与范围，并以 `enemy_type_id` + data reference 完成 Boss / non-Boss cross-config validation。
- EnemyFactory 通过注入的 repository resolve mechanic；EnemyState 与 CombatState 携带 `enemy_display_name_zh`、`boss_mechanic_id` 与 detached `boss_mechanic` config。Main Session 与既有 Debug Batch Simulation 均接收同一正式 config，Boss debug selection 不退化。CombatEngine 只透传 snapshot，未修改 HP / ATK / DEF / damage、scheduler、crit hook、incoming modifier、CombatEvent 或 same-timestamp priority。
- BattleSessionController 在 `session_rng.next_seed()` 前解析并核对 Stage reference、resolved id / type 与 Enemy snapshot；缺失、未知、非法或不一致 dependency 进入稳定 `invalid_boss_mechanic` technical stop，0 seed、0 start attempt、0 battle。Normal / Elite 不要求 mechanic，原 encounter path 保持。
- 新增 `tests/m10_01_test_runner.gd`；targeted + directly-related 6 suites / 1870 assertions / 0 failures，并通过 Godot 4.7.2 headless editor production script parse。验证覆盖五份正式配置、duplicate / type / missing / finite / range、Stage mapping、detached snapshot、Combat no-behavior、Session pre-seed 0-consumption 与单场 Boss Debug Batch 数据接线。EnemyFactory 新 dependency 对既有 Boss progression / fallback 构成真实跨系统风险，因此补跑 Session routing / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures；未扩大到 M8 / M9 Finalization、historical soak 或无关 UI tests。
- Save v2、Offline semantics 与 `combat_runtime.json` 既有五级 priority 均未修改；M10-02 尚未开始。GitHub Issue #12 保持 Open，当前状态为 **Implementation Complete / Review Pending**。

## M10 Boss Mechanics Design Freeze — 2026-08-25

### M10-00 Design Freeze + Truth Source Sync — Completed / Approved

- 新增正式规格 `docs/M10_BOSS_MECHANICS_SPEC_V0.1.0.md`，冻结 M10 主题为“Boss 特殊机制与阶段挑战闭环”，并将 M10-01～M10-05 的数据契约、timed runtime、reactive / protection、presentation 与 final validation 范围正式拆分；当前交接入口为 M10-01，尚未开始实现。
- 冻结独立 `boss_mechanics.json` + Boss Stage `boss_mechanic_id` 引用架构，以及 `Stage → BossMechanicRepository → Registry / Runtime → CombatEngine` 链路。新增 D-038；禁止 production code 按 Stage 10 / 20 / 30 / 40 / 50 选择 Boss behavior。
- 冻结五个 Boss 的精确 trigger、phase、stack、shared expiry、shield window 与 heal cap 语义；同时间戳 priority 更新为 `boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`。Incoming modifier 继续进入既有 `_deal_damage()` 前，深渊猎手只在触发 crit packet 完成后增加 DEF stack。
- 冻结 mechanic battle-local state、detached CombatState snapshot、稳定 `boss_mechanic` CombatEvent + 中文 UI / CombatLog projection、0 RNG 与 pre-seed preflight。Save v2 不变，Offline 继续只结算 resolved Normal Stage；M10 不实现 Boss Score、第二技能、职业被动、Legendary Rule、套装、闭关或其它排除系统。
- 同步 M9 最终权威状态：M9-00～M9-04 与 M9 overall 均为 Completed / Approved；Final Validation checkpoint `a6219c4b843f880371e8512b591e02b10fd3ea5d`；GitHub Issue #11 Closed / Completed。
- 本阶段只修改正式长期文档；未修改 production code、tests、scenes 或 balance JSON。按 D-024 与 `docs/CHATGPT_WORKFLOW_RULES.md` 不运行 Godot regression，只执行文档交叉核对、diff / whitespace 与范围检查。

## EquipmentPanel UI / Interaction Adjustment — 2026-08-25

- 删除旧“批量选择分解”开关、“分解已选装备”按钮、Inventory 多选模式及全部 batch selection state / signal / public API。正式手动入口保留单件分解与按品质一键分解；单件 Epic / Legendary 继续确认，一键分解 Epic / Legendary 继续立即执行。
- 按品质一键分解移至左侧背包列表下方，采用两列品质 selector + 独占一行按钮；目标、默认值、runtime 生命周期、完整 Inventory 边界与单次 `salvage_batch()` 语义不变，Safe Common Auto Salvage 保持独立。
- 默认游戏窗口由 `1280×720` 调整为可自由缩放的 `1600×900`；Main UI 继续依靠全屏锚点、Container size flags 与三栏 stretch ratio 自然使用新增空间，额外高度优先进入主内容和 CombatLog，不改变 Office Mode、Static Presentation、Farming 或 Controls 结构。
- Equipment modal 根据 viewport 动态使用可用空间：四周预留 24 px，目标限制在 `1240×620`～`1560×860`。正式布局改为“背包 / 装备详情 / 装备比较 / 当前穿戴”四栏同时可见；删除 `TabContainer`，详情与比较均使用无滚动条独立面板并保留完整正式信息。Inventory / Loadout minimum 为 340 / 240 px，Detail / Comparison minimum 为 280 / 330 px，并以 0.9 / 1.2 stretch ratio 吸收剩余宽度。未修改 EquipmentSalvageService、Evaluation、Classifier、Save、RNG 或 gameplay。
- 本次按要求不新增、不运行自动化测试；只执行节点 / `@onready` / removed-reference / scene-script 静态检查与 Godot 基础解析检查。

## M9 Final Validation — 2026-08-25

### M9-04 Integration / Final Validation — Implementation Complete / Review Pending

- 新增 M9-04 最终 integration suite：通过正式 `SaveService.save_runtime() → load_data() → restore_data()` 的隔离文件 round-trip，在全新 runtime 对象上重建 Comparison / Evaluation / Classifier 并重新派生同一 candidate；classification、reason、BattlePower、GeneralOutputIndex 与 EHP 保持一致，结果对象不是从 Save 恢复。正式 document 保持 `save_version = 2`，递归检查无 recommendation、Evaluation、classification、reason、attention filter、one-click selector 或 rarity selector 字段。
- 新增正式 EquipmentPanel one-click 事务验收。计数网关仅记录调用并原样委托真实 `EquipmentSalvageService`：完整 Inventory 中 Common + Rare 由一次 `salvage_batch()` 原子移除并一次性增加 4 Equipment Essence；未选 Epic、Loadout、Character、Slot Enhancement、Session、Combat 与 Safe Common Auto Salvage setting 保持不变，Session / Combat / Loot RNG 均为 0 call，UI 显示 2 件与 4 精华反馈。正式 Wallet preflight failure 保持 Inventory / Wallet 原状、只发出一次 batch request 且 UI 不显示成功。
- 最终静态审计确认 recommendation classification 只用于 EquipmentPanel 展示与“值得关注”筛选；没有 Auto Equip、recommendation-driven salvage 或 Smart Auto Salvage 路径。玩家显式装备按钮仍是唯一 M9 换装入口；one-click 只由 OneClickSalvageButton 触发，单件 Epic / Legendary confirmation 与原 M6 Safe Common Auto Salvage 保持独立；旧手选批量入口后续已删除。
- M9-04 targeted：1 suite / 65 assertions / 0 failures。M9-01 / M9-02 / M9-03 targeted：5 suites / 1379 assertions / 0 failures；Equipment UI：1 suite / 504 assertions / 0 failures；EquipmentSalvageService / EquipmentManager / Comparison / Slot Enhancement：4 suites / 453 assertions / 0 failures；Save v2 schema / persistence / restore 与 Safe Auto Salvage：5 suites / 295 assertions / 0 failures。按 D-024 未运行 M8 Finalization、historical soak、loot heavy soak、完整 FPS matrix 或无关普通全量回归。
- 正式状态：**M9-00～M9-03 Completed / Approved**；**M9-04 Implementation Complete / Review Pending**；**M9 overall Final Independent Review Pending**。M9-03 final approved checkpoint：`4bcd74960ce1eba830e3f8aaec5a7bccfc32e559`；GitHub Issue #11 保持 Open，不提前标记 M9 overall Approved。

## M9 v0.1.3 — 2026-08-24

### M9-03 Equipment Decision UI — Implementation Complete / Review Pending

- `MainController` 正式创建并注入 `EquipmentEvaluationService` 与 `EquipmentRecommendationClassifier`；`EquipmentPanel` 每次 refresh 以当前 Character / profession / Loadout / Slot Enhancement / Inventory 上下文短生命周期派生 recommendation，不持久化结果。Inventory 四档 badge、invalid 状态、只看 Strong + Build 的“值得关注”筛选以及候选详情中的 BattlePower / 通用输出 / 生存 ratio 与前 2 个 classifier reason 已接入。
- 新增常驻 Common / Rare / Epic / Legendary 一键分解 selector，runtime 初值固定为 true / false / false / false；refresh、开关面板、换装、强化、职业切换与分解后均不重置，也不进入 Save 或 Client Settings。按钮只在至少一个选中品质且完整 Inventory 存在匹配项时启用。
- 一键分解严格从完整 `EquipmentInventory.get_items()` 构造 `selected rarity × Inventory` 的 frozen instance IDs，并只调用一次 `EquipmentSalvageService.salvage_batch(ids)`；不读取 visible rows、值得关注 filter、selection 或 recommendation，不扫描 Loadout，不复用单件 ConfirmationDialog。Epic / Legendary 一键分解立即执行；单件高品质确认与 Safe Common Auto Salvage 保持原语义，旧手选批量入口后续已删除。
- M9-03 targeted：1 suite / 259 assertions / 0 failures；Equipment UI regression（含正式 Main composition、当时的手选批量确认、强化与 Safe Common Auto Salvage）：1 suite / 504 assertions / 0 failures；SalvageService / EquipmentManager / Comparison / SlotEnhancement directly-related regression：4 suites / 453 assertions / 0 failures。该阶段原 1280×720 scene 验收属于历史结果；EquipmentPanel 后续已改为面向更大 viewport 的自适应布局。
- M9-02 classifier regression：1 suite / 149 assertions / 0 failures；M9-01 evaluation regression：3 suites / 971 assertions / 0 failures。按 D-024 未运行 M8 Finalization、historical soak、完整 FPS matrix 或无关普通全量回归。
- 正式状态：**M9-00～M9-02 Completed / Approved**；**M9-03 Implementation Complete / Review Pending**；M9-04 Not Started。M9-02 final approved checkpoint：`c55d34f48a0dcdf8e1b5268436962633008d1695`；GitHub Issue #11 保持 Open，本次不提前开始 M9-04。

### M9-02 Independent Review Fix — Completed / Approved

- 修复 Classifier 在真实 `preview / current - 1` 派生值上可能漏判数学精确边界的问题。所有 Noise、Meaningful、Downgrade Major、Strong、Direct / Conditional Build 与 Crit Heal 分类比较统一经过 `1e-9` implementation-only numerical tolerance helper；正式 balance threshold 不变，`0.14999` 仍不满足 15%。
- 新增正式 EquipmentComparison → EquipmentEvaluation → RecommendationClassifier 集成回归：同核心能力的 candidate 增加 `full_hp_damage = 0.15`，M9-01 实际派生值虽因 IEEE-754 略低于 0.15，仍稳定得到 `build_candidate` + `full_hp_build`。M9-02 targeted 更新为 1 suite / 149 assertions / 0 failures；M9-01 targeted regression 保持 3 suites / 971 assertions / 0 failures。
- Independent re-review 已完成且无 blocker；final approved checkpoint：`c55d34f48a0dcdf8e1b5268436962633008d1695`。

### M9-02 Build Candidate Classification — Completed / Approved

- 新增纯 `EquipmentRecommendationClassifier`，形成 `EquipmentEvaluationResult → EquipmentRecommendationClassifier → EquipmentRecommendationResult` 单向链路。Classifier 不重新计算 FinalCombatStats、BattlePower、GeneralOutputIndex 或 EHP，不读取 UI，不执行真实换装，不修改 Inventory / Loadout / Character / Combat / Save / Session state，也不消费 RNG。
- 四档策略固定按空槽 → `strong_recommendation` → `build_candidate` → `clear_downgrade` → `sidegrade` 判断。invalid evaluation 返回无效 recommendation、空 classification、`evaluation_unavailable` 与上游 error / diagnostic；空槽优先返回 Strong + `fills_empty_slot`，允许 core percent sentinel 为 null。
- 全部阈值直接读取 `data/balance/equipment_evaluation.json` 的 fractional ratio。Strong、core tradeoff、保守 clear downgrade 与 exact-threshold 边界均按正式 `>=` / `<=` 实现，没有 UI 或 classifier 内第二套 2 / 5 / 8 / 10 / 15 数值。
- Build trait 分类只消费 M9-01 的 preview relevance：Basic Attack / Skill / Burn 达 10%，Boss / Full HP / Low HP 达 15%，Crit Heal preview relevant 且 absolute delta 达 0.0025。Warrior / Ranger 的 preview-irrelevant burn 与 preview CRIT 为 0 的 Crit Heal 不触发 Build reason。
- `EquipmentRecommendationResult` 只保存 recommendation validity、classification、稳定去重 reason codes、上游 evaluation 诊断和 candidate / current / slot / profession identity，不复制整套 evaluation metrics，不包含 auto-equip、auto-salvage、safe-to-salvage 或 Boss Score 字段。
- 新增 `tests/m9_02_test_runner.gd`：1 suite / 117 assertions / 0 failures，覆盖四档顺序、精确阈值、relevance、Crit Heal preview gate、reason priority / noise / 去重、determinism、EvaluationResult / Character / Inventory / Loadout / CombatState no mutation、Session / Combat / Loot 0 RNG 与超范围字段隔离。真实 Comparison → Evaluation → Classification 用例确认 BattlePower 下降但职业相关 Basic Attack trait +13% 时仍为 Build Candidate，而非 Clear Downgrade。
- 直接相关 `tests/m9_01_test_runner.gd`：3 suites / 971 assertions / 0 failures，覆盖 M9-01 Evaluation Core、equipment evaluation config repository 与 validator。按 D-024 未运行 M8 Finalization、historical soak、完整 FPS matrix 或普通全量回归。
- implementation checkpoint：`dc6ab0ca750fdf503eae3452fab7b3107b15210c`；最终 Independent re-review 已 Approved，正式状态为 **Completed / Approved**。

### M9-01 Equipment Evaluation Core — Completed / Approved

- 新增 UI 无关、只读的 `EquipmentEvaluationService` 与结构化 `EquipmentEvaluationResult`。正式入口消费 `EquipmentComparisonService.preview()` 的 detached current / preview FinalCombatStats 与 BattlePower，不真实 equip / unequip，不修改 Inventory、Loadout、CharacterState、现有 CombatState、Wallet、Save 或 Session state。
- GeneralOutputIndex 按正式 BasicPerSecond + DirectSkillPerSecond + BurnPerSecond 后乘 PenetrationFactor 实现，并返回 component breakdown。APS / CRIT cap、HASTE cooldown、PEN scale、BattlePower 与 EHP 均复用 `CombatMath`；`CombatMath` 仅新增可复用 `capped_crit_rate()` / `penetration_factor()` 入口，既有 offense / BattlePower 语义不变。
- 当前 profession primary skill 通过正式 `SkillRepository` 解析。Warrior 重斩、Ranger 连射 `damage_coefficient × hit_count`、Mage Fireball 直接伤害均来自 `skills.json`；Mage burn 根据 skill 的 `status_on_hit` 与正式 duration / interval / coefficient / source / multiplier / refresh 规则派生，Warrior / Ranger 不按职业名特判，而是因没有 burn source 自然得到零 burn contribution 与 irrelevant burn trait。
- Build trait 数据覆盖 Basic Attack、Skill、Burn、Boss、Full HP、Low HP 与 Crit Heal 的 current / preview / absolute delta / relative delta / relevance；Crit Heal 单独保留 absolute ratio delta。Boss / Full HP / Low HP / Crit Heal 不进入 GeneralOutputIndex，Crit Heal 不进入 EHP。非空槽异常零基线返回 stable `undefined_percent_delta` + null metric sentinel，不产生 NaN / Inf 或伪造百分比；空槽保留填槽 metadata 与 null sentinel 供 M9-02 优先规则使用。
- 新增最小 `data/balance/equipment_evaluation.json`，集中保存 metric epsilon、2 / 5 / 8 / 10 / 15% 与 Crit Heal 0.0025；接入 BalanceRepository / BalanceValidator。M9-01 不读取这些阈值执行四档推荐分类，未新增 reason priority、UI、Save schema 或玩家长期状态。
- 新增 `tests/m9_01_test_runner.gd`：3 suites / 971 assertions / 0 failures；覆盖确定性、no mutation、0 RNG、三职业 primary skill、Ranger hit_count、Mage burn、HASTE / APS / CRIT cap、PEN scale、Build modifier / relevance、conditional trait 隔离、BattlePower / EHP 一致性、finite output、零基线 sentinel 与无 classification 输出。
- 直接相关 `tests/m9_01_related_test_runner.gd`：7 suites / 464 assertions / 0 failures，覆盖 EquipmentComparison、EquipmentStatAggregator、Equipment StatCalculator、StatCalculator、CombatMath、SkillRepository 与 Equipment combat effects。按 D-024 未运行 M8 Finalization、historical heavy soak、完整 FPS matrix 或普通全量回归。
- Independent Review 已完成且无 blocker；implementation checkpoint：`a9412b2c627d7bbb858a982fd1e7482f0b7999a7`。正式状态：**M9-00～M9-01 Completed / Approved**。

## Post-M8 UI Hotfix — 2026-08-24

### Dynamic feedback layout Code Review Fix — Final Review Approved / Completed

- Independent Review 确认第一版 steady-state Production Main 虽已降至 RootVBox `1090×696` / MainMargin `1126×712`，但正式 720 px viewport 只剩 8 px；原 targeted 未覆盖动态 feedback rows。旧布局在 FarmingHint 显示时为 `1090×724` / `1126×740`，其余代表性 ProfessionChangeHint、BottleneckHint、StaticMajorEventValue 或 RuntimeError 状态为 `1090×725` / `1126×741`，ControlsPanel bottom 达到 722～722.5。
- Review Fix 只继续压缩 Scene 的纯视觉空间：PresentationMargin top/bottom 7→4、ControlsMargin top/bottom 8→5、PlayerVBox / PlayerGrid separation 3→2、BattleMargin top/bottom 12→8、StatsGrid v_separation 8→7。BattleVBox / BattleGrid 与 StatsMargin 未修改；CombatLog minimum 保持 120，vertical expand/fill contract 保持。
- 新增真实 controller pathway 的 dynamic geometry acceptance。1280×720 下 FarmingHint 为 RootVBox `1090×702` / MainMargin `1126×718`；ProfessionChangeHint、BottleneckHint、Normal + Static major event 与 RuntimeError 均为 `1090×703` / `1126×719`；所有代表状态的 ControlsPanel bottom 均为 712，Farming 与底部核心 controls 完整位于 viewport。
- 更新后的 targeted 为 1 suite / 353 assertions / 0 failures；Main UI full regression + M8-06A Office UI directly related regression 为 2 suites / 398 assertions / 0 failures。isolated Production Main runtime check：steady-state `1090×674` / `1126×690`，实际职业切换提示 `1090×703` / `1126×719`；1280×800 与 1920×1080 下 Content / CombatLog 继续 expand。
- 未修改 `scripts/main/main_controller.gd`、`project.godot` 或 gameplay/runtime semantics；按 D-024 未扩大至 M8 final acceptance、49-suite ordinary regression、Production Main final smoke、BattleSession / Offline / Save 或 historical heavy soak。
- 最终 checkpoint：implementation `1c0b41f28a077ab86ea575c4a0b67375b212f26a`；Code Review Fix `a87a5e2a3d9b37ce3852f1be6277bac68777d2a9`；Independent re-review **Approved**；GitHub Issue #10 **Closed / Completed**。Post-M8 UI Hotfix 正式状态为 **Completed / Approved**；M8 保持 Completed / Approved；M9 Not Started。
- 流程纠偏：小 Hotfix / 小 UI / 小 Bug 默认只进行“一次完整分析冻结 → 1 次 Codex 实现/测试/必要文档 → Push → independent review”；只有 Review 发现真实 blocker 才允许第二次 Codex。不得仅为了 `Review Pending → Approved` 再调用 Codex或制造额外实现轮次；本 Hotfix 第二次 Codex 是第一轮验收遗漏 dynamic feedback 高度导致的前置分析漏项，不作为正常流程模板。

### 1280×720 Main layout clipping — Implementation Complete / Review Pending

- GitHub Issue #10；Design Frozen；当前 **Implementation Complete / Review Pending**。M0～M8 保持 Completed / Approved，Issue #9 Closed / Completed；M9 Not Started。
- 根因是正式 1280×720 下 Normal RootVBox combined minimum `1090×876`、含 MainMargin `1126×904`，超过 viewport；顶部被挤压，Farming / Controls 与底部操作越界。未通过提高 `project.godot` 默认窗口尺寸、隐藏正式信息、缩小字体或按钮解决。
- Scene hotfix 删除冗余 Main Title；MainMargin top/bottom 14→8、RootVBox separation 10→6；CombatLog minimum 250→120 且保留 vertical expand/fill；推进目标与当前挂机合并到一行 `FarmingSummary`；另仅将 PlayerMargin top/bottom 12→8、PlayerVBox / PlayerGrid separation 5→3、StatsVBox separation 8→6、FarmingMargin top/bottom 8→6。
- 修复后 representative Fake Main RootVBox 为 `1090×667`、MainMargin 为 `1126×683`。正式 Production Main 在 1280×720 为 RootVBox `1090×696`、MainMargin `1126×712`，ControlsPanel bottom 712；1280×800 / 1920×1080 的 Content / CombatLog 分别扩展到 549 / 222 与 829 / 502，保留自然 expand 行为。
- 新增 `tests/post_m8_ui_hotfix_test_runner.gd` 与 `test_main_ui.gd` 的 Post-M8 geometry acceptance：targeted 1 suite / 126 assertions / 0 failures。Main UI full regression + M8-06A Office UI directly related regression 2 suites / 398 assertions / 0 failures；isolated Production Main runtime layout check PASS。
- 未修改 `scripts/main/main_controller.gd` 或任何 gameplay/runtime semantics；未修改或提交 `project.godot`。按 D-024 未扩大到 M8 final acceptance、49-suite ordinary regression、Production Main final smoke、BattleSession / Offline / Save 或 historical heavy soak。Issue #10 保持 Open / Review Pending，等待 independent review；Codex 不修改 Issue。

## M8 v0.1.0 — 2026-08-24

### M8-07 Final Review Approved / M8 Completed / Approved

- 正式状态：**M8-07 Completed / Approved**；**M8 overall Completed / Approved**；M8-00～M8-06 保持 Completed / Approved。M8-07 Finalization checkpoint：`410cf159e6c130e1f44e08939ef664dfa7918c31`；Independent Final Review：Approved。
- Final Review 未要求 production runtime fix、第二次 Finalization Fix、additional ordinary regression 或 historical heavy soak。Godot 4.7.2 最终证据保持：M8 final acceptance 13 suites / 2696 assertions / 0 failures；ordinary functional / integration regression 49 suites / 6360 assertions / 0 failures；Production Main final smoke PASS（35 assertions / 0 failures）。
- Final matrix 的 gameplay determinism 使用实际 `BattleSessionController` 验证 60 / 30 / 10 FPS、same-seed replay 与 large delta；Main presentation harness 只验证 Normal non-static / Office non-static / Normal Static / Office Static × 60 / 30 / 10 的 boundary isolation，不将 Fake Session 描述为实际 gameplay determinism。
- Production smoke 实际实例化 `scenes/main/main.tscn`，使用 isolated Save / backup / temp / Client Settings，覆盖 new game defaults false / 60 / false、Office + 10 FPS + Static、`Engine.max_fps == 10`、presentation 不 dirty gameplay Save、normal exit / restart restore 与 Office + Static 下真实 Session gameplay；结束恢复 FPS 并清理 artifacts。
- 第一次 ordinary regression 暴露 `test_equipment_session_integration.gd` 的旧 Production Main fixture 未隔离 persistence path；测试曾触碰本机真实 `user://save.json` / `user://save.bak` 并推进 Save anchor。该问题属于 test fixture isolation defect，不是 production M8 Save runtime defect；运行前没有备份，因此未进行猜测性恢复，也不声称玩家原 Save 已恢复。
- 最终 test-only 修复为两处 equipment-session fixture 在 Main 加入 SceneTree 前注入独立 Save / backup / temp / backup temp / Client Settings path 并清理 artifacts；当前 committed fixture 不再依赖玩家默认 persistence path。`test_main_loot_runtime.gd` 仅补 M8 state fields / farming routing request contract，原 Loot / ownership / RNG assertions 未删除或放宽；production runtime 未修改。
- 按 D-024 未运行历史 `test_equipment_loot_soak.gd`、`test_m6_finalization.gd` 或新的 generic long soak；正式验证未发现 ownership leak、RNG drift、unbounded state 或 accumulated routing corruption。M9 Not Started。
- Issue #9 在本次 final status-close push 后应勾选 M8-07、完成全部 checklist 并关闭为 Completed；Codex 不修改 Issue，用户 Push 后由 ChatGPT 核对远端并同步。

### M8-07 Finalization Complete / Review Pending

- 新增独立 `m8_07_test_runner.gd`、`m8_07_regression_runner.gd`、cross-contract finalization suite 与隔离的两阶段 Production Main smoke；未改写历史 `test_runner.gd`，未修改 production runtime。
- Final acceptance：13 suites / 2696 assertions / 0 failures；覆盖 Save v2 / v1→v2、primary / backup / rollback、farming routing / Offline、Client Settings、真实 BattleSession 10 / 30 / 60 same-seed / large-delta，以及 Normal / Office / Static × FPS 的 12-cell presentation boundary。
- Ordinary functional / integration regression：49 suites / 6360 assertions / 0 failures。`test_main_loot_runtime` 只补旧 FakeRuntimeSession 的 M8 state / request contract，原 Loot / RNG / ownership assertions不变；equipment-session Production Main fixture 改为隔离 Save / Client Settings 路径，避免读取或覆盖玩家真实文件。
- Production Main final smoke：PASS（35 assertions / 0 failures）；覆盖 isolated new game、default Client Settings、Office + 10 FPS + Static 显式保存、normal exit Save、restart restore、`Engine.max_fps` 与短 gameplay flow，并恢复测试前 FPS。
- Online / Offline farming consistency、Boss fallback、farming reward semantics、Save migration / recovery / transactional rollback 与 Client Settings / gameplay Save isolation均 PASS。未运行历史 equipment Loot soak、M6 finalization或新增 generic long soak。
- 正式状态：**M8-07 Finalization Complete / Review Pending**；**M8 overall Finalization Complete / Review Pending**。M8-00～M8-06 保持 Completed / Approved；Issue #9 保持 Open、M8-07 unchecked，Codex 不修改 Issue；不开始 M9。

### M8-06B Code Review Approved / M8-06 Completed / Approved

- 正式状态：**M8-06A Completed / Approved**；**M8-06B Completed / Approved**；**M8-06 overall Completed / Approved**；**M8-07 Not Started**。
- M8-06B implementation checkpoint：`fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`；Code Review Fix checkpoint：`f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`。
- Code Review 最终确认 automatic cadence、逐 frame gameplay pipeline、CombatLog bounded buffer / visual freeze、major-event / error bypass、final-ownership retained-equipment 提示与 Normal + Static 共享重大事件 surface 均符合正式契约；scheduler、CombatLog 与 gameplay state / Save / RNG 隔离保持成立。
- 最终验证基线：implementation targeted 1 suite / 115 assertions / 0 failures、directly related regression 7 suites / 1925 assertions / 0 failures；Review Fix targeted 1 suite / 143 assertions / 0 failures、directly related regression 2 suites / 398 assertions / 0 failures。未运行 ordinary full regression 或任何 M8-07 validation。
- Issue #9 保持 Open；Codex 不修改 Issue。用户 Push 本次 status-close commit 后，由 ChatGPT 核对远端并勾选 M8-06，M8-07 保持未勾选。

### M8-06B Code Review Fix Complete / Review Pending

- 修复 Normal + Static 下重大 Session event 与 retained-equipment event 缺少正式可见 surface：在共享 RootVBox 新增低干扰 `StaticMajorEventValue`，仅在 office=false + static=true 且已有事件时显示；Office 模式继续只显示 `OfficeMajorEventValue`，OfficePanel 仍只由 `office_mode_enabled` 控制。
- 两个 surface 复用现有 `_office_major_event_text`、独立 runtime-only cursor 与同一事件映射；未新增 observer、history 或 retained-equipment state。Session major event 与最终 retained equipment 在 forced refresh 当 frame 可见，fully auto-salvaged 不误报“获得新装备”。
- scheduler interval / accumulator / force-refresh、CombatLog freeze / resume 与逐 frame gameplay pipeline 均未修改；Session / Save / Loot / Auto Salvage / RNG 边界保持不变。M8-06B implementation checkpoint：`fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`。
- 验证：更新后的 targeted 1 suite / 143 assertions / 0 failures；Main UI 与 M8-06A Office UI directly related regression 2 suites / 398 assertions / 0 failures。未发现跨系统影响，按 D-024 未扩大到 BattleSession determinism、M6 Auto Salvage、M8-05、ordinary full regression 或任何 M8-07 验证。
- 正式状态：**M8-06A Completed / Approved**；**M8-06B Code Review Fix Complete / Review Pending**；**M8-06 overall Code Review Fix Complete / Review Pending**；**M8-07 Not Started**。Issue #9 保持 Open 且本次不修改，M8-06 / M8-07 checkbox 均保持未勾选；不开始 M8-07。

### M8-06B Low-Refresh / Static Presentation Scheduler — Implementation Complete / Review Pending

- MainController 新增最小 runtime-only presentation accumulator / force-refresh scheduler：Normal non-static 每 frame，Office non-static 0.5 秒，Static 2.0 秒且覆盖 Office；target FPS 只控制 `Engine.max_fps`，不决定 cadence。large delta 每 process 最多一次 full visual refresh；office / static 有效变化立即刷新，FPS 有效变化重置 accumulator；`refresh_from_session()` 仍为立即完整刷新。
- `_process(delta)` 每 frame继续执行 Session.advance(raw delta) → Loot → Session Save events → periodic Save → CombatEvent drain → presentation observation，再条件 visual refresh。重大 Session event、Main runtime / persistence error force same-frame refresh；不跳 gameplay pipeline、不修改 delta、event stream、Save dirty、gameplay state 或 RNG。
- CombatEvent 始终 drain / format 到 capped 100 buffer；Office / Static 冻结 CombatLog visual text，返回 Normal non-static 后一次 flush 最新 buffer，explicit clear 始终同步清 buffer / visual / dirty。最终 retained equipment 只在 Auto Salvage 与 Save dirty 顺序完成后按 `EquipmentInventory.has_item()` 观察；保留时显示“获得新装备 ×N”，全部已自动分解时不提示，0 mutation / 0 RNG。
- 未新增 history / statistics / analytics / Save 字段。当前 Main / Office 无 AnimationPlayer、Tween 或实际持续非必要动画，因此未建立 speculative animation framework。
- 验证：M8-06B targeted 1 suite / 115 assertions / 0 failures；Main UI / process、M8-06A、M8-05、CombatLog、BattleSession 10 / 30 / 60 determinism、M6 Auto Salvage ownership / RNG isolation directly related regression 7 suites / 1925 assertions / 0 failures。未发现跨系统影响，未运行 ordinary full regression、M8-07 final FPS matrix、soak 或 Production Main final smoke。
- 正式状态：**M8-06A Completed / Approved**；**M8-06B Implementation Complete / Review Pending**；**M8-06 overall Implementation Complete / Review Pending**；**M8-07 Not Started**。Issue #9 保持 Open 且本次不修改，M8-06 / M8-07 checkbox 均保持未勾选；不开始 M8-07。

### M8-06A Code Review Approved

- 正式状态：**M8-06A Completed / Approved**；implementation checkpoint：`3b4dbbb133267c698a29e9311b06ff19e6044c79`。**M8-06B Not Started**；**M8-06 overall In Progress**；**M8-07 Not Started**。
- Review 确认 PresentationPanel 始终可见，visible toggle / F10 共用 `office_mode_enabled` truth，controls 同步有 refresh guard；FPS Option 使用 int metadata 并经 Main setter → `PresentationRuntimeAdapter` → `Engine.max_fps`，static 仍只更新 Client Settings runtime flag，保存失败保持非致命。OfficePanel 只做紧凑 projection，Normal / Office visibility 与关键 persistence / technical / runtime error 可见性符合契约。
- Office activity / location / progression / farming / Character / Wallet / Equipment Essence / efficiency / reward / growth 均使用正式 runtime truth 与既有 resolver / formatter；progression complete 不生成 Stage 51，instant result 使用“瞬杀”。重大事件只保留独立 runtime-only cursor + 最近一条中文摘要，不写 Save、不修改 Session events，不新增长期 statistics / history / analytics。
- Office / FPS / static 不触发 gameplay Save dirty，不改变 Character / progression / wallet / equipment / Combat / RNG；Session routing 与 Save schema 未修改。Main pipeline 仍为 Session.advance(delta) → Loot runtime → Session Save events → periodic Save → Combat events → presentation refresh；delta 未修改，没有 `Engine.time_scale`、SceneTree pause 或第二套 simulation loop。
- M8-06B 仍冻结 low-refresh scheduler、presentation refresh accumulator、Office / Static refresh interval、CombatLog redraw throttling、static CombatLog visual freeze、major-event immediate presentation bypass 与 non-essential animation suppression。最终验证：targeted 1 suite / 138 assertions / 0 failures；directly related regression 4 suites / 499 assertions / 0 failures。未发现跨系统影响；未运行 ordinary full regression、M8-06B scheduler tests、M8-07 final FPS matrix 或 M8-07 soak。
- Issue #9 保持 Open；M8-06 checkbox 因 M8-06B 尚未完成而保持未勾选，M8-07 同样未勾选。Codex 不修改 Issue，待用户 Push 后由 ChatGPT 同步。

### M8-06A Office Mode UI + Presentation Controls — Implementation Complete / Review Pending

- M8-06 正式拆分为 M8-06A Office Mode UI + Presentation Controls 与 M8-06B Low-Refresh / Static Presentation Scheduler；当前 M8-06 overall In Progress，M8-06B / M8-07 Not Started。
- Main 新增始终可见的 PresentationPanel：办公模式 toggle、使用 int metadata 的 60 / 30 / 10 FPS Option、静态显示 toggle、非致命保存 feedback 与 F10 hint。Visible toggle 与 F10 共用 `office_mode_enabled`，程序同步有 refresh guard；FPS / static 继续只调用 M8-05 正式 Client Settings/Main 入口。
- 新增紧凑 OfficePanel：推进 / 挂机状态、当前实际区域 / Stage、derived progression target、resolved farming target、角色 / 资源、最近战斗效率 / settlement / growth 与突破可用。Normal / Office 只切 presentation layout，关键 persistence / technical / runtime error 保持可见。
- 重大事件只保存独立 runtime-only event cursor + 最近一条中文摘要，覆盖 defeat、stage clear、progression complete、level / milestone、breakthrough、Boss fallback、challenge return、mode change 与 technical stop；不新增长期 statistics / history / Save 字段。
- M8-06A 保持现有逐帧 presentation refresh 与 `_process()` pipeline；未实现 refresh accumulator、CombatLog throttling、animation scheduler 或 static bypass。验证：targeted 1 suite / 138 assertions / 0 failures；directly related regression 4 suites / 499 assertions / 0 failures。未运行 ordinary full regression、M8-06B scheduler tests、M8-07 final FPS matrix 或 soak。
- 正式状态：**M8-06A Implementation Complete / Review Pending**；**M8-06B Not Started**；**M8-06 overall In Progress**；**M8-07 Not Started**。Issue #9 保持 Open 且本次不修改，M8-06 checkbox 仍未勾选；不开始 M8-06B。

### M8-05 Code Review Approved

- 正式状态：**M8-05 Completed / Approved**；**M8-06 Not Started**。Implementation checkpoint：`a79cc36d878b297b9e03b39d7aa389fb653a1fce`。
- Review 确认独立 `ClientSettingsService`、`user://settings.cfg` 三字段与唯一 false / 60 / false defaults；missing file 不创建，任一正式配置非法时整组 fallback 且不修文件，unknown keys 不进入 snapshot；只有显式有效修改才保存，invalid FPS 不改 runtime / 文件，save failure 非致命且不禁用 gameplay persistence。
- Production adapter 只写 `Engine.max_fps`；Main `Session.advance(delta)` / simulation pipeline 未修改，static 仅为 runtime flag，F10 只响应非 echo press 且不依赖 InputMap / `project.godot`。Client Settings 不进入 Save v2、不触发 gameplay Save dirty，不影响 Character / progression / wallet / equipment / gameplay RNG；M8-06 可视 UI / low-refresh presentation 未实现。
- 最终验证：targeted 2 suites / 143 assertions / 0 failures；Main UI / process、BattleSession determinism 10 / 30 / 60、Save v2 schema directly related regression 3 suites / 1587 assertions / 0 failures。未发现跨系统影响，未运行 ordinary full regression、M8-07 final FPS matrix 或 soak。
- Issue #9 保持 Open；M8-05 checkbox 应勾选，M8-06～M8-07 保持未勾选。Codex 不修改 Issue，待用户 Push 后由 ChatGPT 同步。

### M8-05 Client Settings + FPS / Static Runtime Control — Implementation Complete / Review Pending

- 新增独立 `ClientSettingsService`：正式路径 `user://settings.cfg`，唯一完整默认值为 office off / 60 FPS / static off；缺失文件合法且不创建，任一正式字段损坏时严格整组 fallback，unknown keys 不进入正式 snapshot。
- 只有显式有效修改才写独立 ConfigFile；非法 FPS 拒绝且不改 runtime / 文件。保存失败保留当前进程 presentation 修改并报告非致命错误，不禁用 gameplay persistence、不进入 Session technical stop，也不触碰 gameplay Save。
- 新增可注入 `PresentationRuntimeAdapter`；Production 只写 `Engine.max_fps`，Main 的 `Session.advance(delta)` 与既有 Loot / Save / Combat pipeline 未修改。Static Presentation 当前只建立 runtime flag，不暂停 simulation。
- F10 直接响应 `InputEventKey` press，忽略 release / echo，只切换 office mode；未修改 `project.godot`，未实现 M8-06 可视办公模式或低刷新策略。
- 验证：Client Settings + Main integration targeted 2 suites / 143 assertions / 0 failures；Main UI / process、BattleSession determinism 10 / 30 / 60、Save v2 schema related regression 3 suites / 1587 assertions / 0 failures。未发现跨系统影响，未运行 ordinary full regression、M8-07 final FPS matrix 或 soak。
- 正式状态：**M8-05 Implementation Complete / Review Pending**；**M8-06 Not Started**。未 push，未修改 GitHub Issue #9，不开始 M8-06。

### M8-04 Code Review Approved

- 正式状态：**M8-04 Completed / Approved**；**M8-05 Not Started**。
- implementation checkpoint：`b1d1f286f5361889ce5f59a45ac15826c5a06cf5`；Code Review Fix checkpoint：`4a32173122aab1b718854459b2fb77cc43295d99`。
- 最终验证基线：初始实现 targeted 1 suite / 67 assertions / 0 failures、related regression 4 suites / 902 assertions / 0 failures；Code Review Fix targeted 1 suite / 96 assertions / 0 failures、related regression 2 suites / 397 assertions / 0 failures。未发现跨系统影响，未运行 ordinary full regression、M8-07 soak 或 FPS matrix。
- Review 确认 selection 只在 `pending_route_changed` 为 true 时声明 next-encounter，preference-only selection 不误报，pending route 消费 / 替换后旧提示失效，普通 transient feedback 不永久残留，新的 Normal / Elite progression defeat 可显示挂机建议；Session routing implementation 未修改。
- Issue #9 保持 Open；M8-04 checkbox 应勾选，M8-05～M8-07 保持未勾选。Codex 不修改 Issue，待用户 Push 后由 ChatGPT 同步。

### M8-04 Code Review Fix — Complete / Review Pending

- Active battle 中修改 farming selection 时，只有正式 Session response 的 `pending_route_changed` 为 true 才显示“挂机目标已更新，本场结束后生效”；仅修改长期 preference 时继续显示普通更新反馈。
- FarmingHint 改为 Main transient / state-aware feedback：next-encounter 文案绑定 response pending route，普通反馈绑定 Session event sequence；route 被替换 / 消费或出现新的合法 progression defeat 后旧反馈失效，挂机建议不再被永久遮挡。
- Session routing、Save schema、Combat / Reward / Loot / RNG 均未修改。验证：targeted 1 suite / 96 assertions / 0 failures；Main UI + M8-02A related regression 2 suites / 397 assertions / 0 failures。未运行 ordinary full regression、M8-07 soak 或 FPS matrix。
- 正式状态：**M8-04 Code Review Fix Complete / Review Pending**；**M8-05 Not Started**。未 push，未修改 GitHub Issue #9，不开始 M8-05。

### M8-04 Minimal Farming UI — Implementation Complete / Review Pending

- Main 在主要 Content 与底部 ControlsPanel 之间新增独立紧凑 FarmingPanel，显示长期 progression target 与通过正式 `FarmingStageResolver` 得出的 current farming target；progression complete 明确显示第 50 关，不生成 Stage 51。
- FarmingStageOption 只提供自动项与已通关 Normal，使用正式 Stage number metadata；候选集合或 selection 未变化时不重建列表。
- 选择、前往挂机与“继续推进”分别只调用 `request_farming_selection()`、`request_go_farming()`、`request_continue_progression()`；正式 Main UI 不再调用 legacy `continue_challenge()`，Session routing implementation 未修改，Save 继续由既有 dirty-event observer 驱动。
- Active battle accepted route 显示本场结束后生效；自然 progression 的 Normal / Elite defeat 只显示轻量挂机建议，不自动切换、不增加失败计数。
- 验证：M8-04 targeted 1 suite / 67 assertions / 0 failures；Main UI、M8-02A、M8-02B next-encounter / last-intent、Main Save integration related regression 4 suites / 902 assertions / 0 failures。未发现跨系统影响，因此未运行 ordinary full regression；未运行 M8-07 soak 或 FPS matrix。
- 正式状态：**M8-04 Implementation Complete / Review Pending**；**M8-05 Not Started**。Issue #9 保持 Open 且本次不修改；不开始 M8-05。

### M8-03 Code Review Approved

- 正式状态：**M8-03 Completed / Approved**；**M8-04 Not Started**。
- implementation checkpoint：`700c30ed4ec8ab259664a03cdc4a8d3953808bb7`。
- 验证：M8-03 targeted 1 suite / 74 assertions / 0 failures；related regression 3 suites / 359 assertions / 0 failures。未发现跨系统影响，因此未运行 ordinary full regression；未运行 M8-07 soak 或 FPS matrix。
- Issue #9 保持 Open；M8-03 checkbox 应勾选，M8-04～M8-07 保持未勾选。Codex 不修改 Issue，待用户 Push 后由 ChatGPT 同步。

### M8-03 Offline Farming Selection Integration — Implementation Complete / Review Pending

- `OfflineService` 的 farming-stage source 改为复用正式 `FarmingStageResolver` 与完整 progression snapshot：合法 positive selection 优先于 highest stable 且与 online mode 无关；selection 0 保持 M7 automatic highest stable 行为；合法 new-game no-clear state 以正 elapsed、零收益、零 representative Combat 完成。
- 非法未通关 / Elite / Boss positive selection 继续统一返回 `invalid_farming_stage`，不 fallback、不修改 selection / progression，并在 Offline RNG、representative Combat 与 Loot RNG 创建前失败。
- M7 Offline 的 7-day cap、bounded chunks、Reward / Loot / Safe Auto Salvage、RNG isolation、no progression、startup immediate Save / rollback / duplicate prevention 与 monotonic anchor 契约保持不变；Save v2 schema 与 v1→v2 migration 未修改。
- Production Main 已经向 OfflineService 提供完整 progression snapshot，既有 startup 顺序满足 M8-03，因此未修改 Main；定向验证覆盖显式 selection 与 stable 不同、immediate Save 保留 selection / online mode、同时间重启不重复结算。
- 验证：M8-03 targeted 1 suite / 74 assertions / 0 failures；OfflineService、Main Offline startup / rollback / duplicate prevention、v1→v2 selected=0 migration related regression 3 suites / 359 assertions / 0 failures。未发现跨系统影响，因此未运行 ordinary full regression；未运行 M8-07 soak 或 FPS matrix。
- 正式状态：**M8-03 Implementation Complete / Review Pending**；**M8-04 Not Started**。Issue #9 保持 Open 且本次不修改；等待人工 Review，不开始 M8-04。

### M8-02 Code Review Approved

- 正式状态：**M8-02A Completed / Approved**；**M8-02B Completed / Approved**；**M8-02 Completed / Approved**；**M8-03 Not Started**。
- implementation checkpoint：`84c0bfd01f0108c37a01990d4a3d48e6e38e3836`；Code Review Fix checkpoint：`6589c503e9b88026f70fc315ea8e8f0ec33303f3`。
- M8-02B 原实现验证：targeted 1 suite / 240 assertions / 0 failures；related regression 10 suites / 2642 assertions / 0 failures；ordinary full regression 60 suites / 7426 assertions / 0 failures。
- Code Review Fix 验证：M8-02B targeted 1 suite / 291 assertions / 0 failures；related regression 5 suites / 2279 assertions / 0 failures；未发现跨系统影响，因此未重复运行 full regression。
- Issue #9 保持 Open；M8-02 checkbox 由人工同步为已勾选，M8-03～M8-07 保持未勾选。本次只同步正式文档，不修改 runtime 或 GitHub Issue。

### M8-02B Code Review Fix Complete / Review Pending

- 修复 active final Stage 50 中合法 `request_continue_progression()` 在当前胜利使 `progression_complete=true` 后被误判为 routing corruption：只有 route request 早于正式 completion、当前 victory 已排定 final terminal repeat 的 stale route 会被消费为 Stage 50；不创建 Stage 51 或 active challenge return，其他 complete-state progression route 仍为 technical failure。
- 修复 legacy `pending_challenge_stage` mirror 覆盖：正式 `pending_route` 被替换时立即清除 mirror；`continue_challenge()` 不再被不匹配的 stale mirror 阻止；只有 mirror 与当前 progression route target 精确匹配时才产生 `challenge_applied`，farming override 不再产生 false compatibility event。
- M8-02B targeted：1 suite / 291 assertions / 0 failures；M8-02A targeted：1 / 137；Session routing / Boss / breakthrough / determinism：4 / 2142；相关验证合计 5 suites / 2279 assertions / 0 failures。
- 限定验证未暴露跨系统影响，因此未重复运行已通过的 ordinary full regression 60 suites / 7426 assertions / 0 failures；未运行 M8-07 soak 或 FPS matrix。
- 正式状态：**M8-02B Code Review Fix Complete / Review Pending**；**M8-02 Review Pending**；**M8-03 Not Started**。Issue #9 保持 Open，M8-02 checkbox 不勾选。

### M8-02B Next-Encounter Farming Routing + Boss Fallback Compatibility — Implementation Complete / Review Pending

- 正式状态：**M8-02B Implementation Complete / Review Pending**；**M8-02 Review Pending**；**M8-03 Not Started**。Issue #9 保持 Open，M8-02 checkbox 不勾选。
- `BattleSessionController` 在正式 next-encounter boundary 消费最后一个合法 explicit route；顺序保持 current encounter / Reward / progression fact → timer → pending breakthrough → explicit route → challenge return / Boss fallback / scheduled route → target validation → no-RNG pre-flight → seed allocation → CombatEngine accepted 后递增 battle serial。
- farming route 在 boundary 使用当前长期状态重新严格调用 `FarmingStageResolver`：正 selection 必须仍为存在、已通关 Normal；0 使用当前 highest stable Normal；不一致进入稳定 technical failure，不静默 fallback。显式 farming 覆盖尚未开始的 Normal / Elite / Boss retry、Boss threshold fallback 与 scheduled progression advance。
- progression route 在 boundary 重新派生 `highest_cleared_stage + 1`，不把过期 request-time target 当错误；Normal / Elite / Boss 均合法。从 farming 发起时，把捕获的 return Stage 转入 runtime-only active progression challenge context。
- farming-origin progression challenge 胜利后清除 context 并继续自然 progression；Normal / Elite / Boss 失败均在完整 revive 后直接返回捕获的 farming Stage，不等待 Boss 三连败。新的合法 explicit route 可覆盖尚未开始的 challenge return 且不会泄漏旧 context。
- 自然 progression Boss 三连败仍生效，但 fallback target 改由统一 resolver 在 boundary 解析；显式 selected Normal 优先，否则使用 highest stable Normal。fallback 不修改 highest clear / stable / selection，并通过正式 `online_activity_mode_changed` event 进入 farming，使 Main deferred Save observer 标记 dirty。
- legacy `continue_challenge()` 最小桥接到唯一 progression pending route truth，同时保留旧 pending mirror / events 兼容，不建立第二套长期 navigation state。
- `BattleSessionState` 新增 runtime-only `active_progression_challenge_return = {challenge_stage_number, return_farming_stage_number}`；不进入 `progression_snapshot()` 或 Save v2，Load 清空，Save restore rollback snapshot 精确覆盖。Save v2 exact schema 未修改。
- RNG / determinism：request、resolver、route apply、challenge return 与 Boss fallback 均 0 RNG；最终 target pre-flight 失败或 pending breakthrough technical failure 均不分配 seed；large delta 与分段 advance 的 route、seed consumption 和 replay state 一致。
- 验证：M8-02B targeted 1 suite / 240 assertions / 0 failures；相关 regression 10 suites / 2642 assertions / 0 failures（M8-02A 1 / 137、Session / Boss / breakthrough / determinism + Main persistence 5 / 2356、M8-01 Save 4 / 149）。
- ordinary full regression：60 suites / 7426 assertions / 0 failures（M8 acceptance 6 / 526、M7 acceptance 10 / 1532、M0～M6 functional / integration 44 / 5368）。按范围未运行 M8-07 长时间 soak 或 FPS matrix。
- 未实现 Offline selected farming、Farming UI、Office / FPS / static presentation 或任何 M8-03～M8-07 内容。

### M8-02A Code Review Approved

- 正式状态：**M8-02A Completed / Approved**；**M8-02B Not Started**。M8-02 整体未标记 Completed，Issue #9 保持 Open 且 M8-02 checkbox 不勾选。
- Code Review 结论为 Approved，无 blocker；本次只同步文档与 Issue 状态，不修改 runtime。
- implementation checkpoint：`421c5eaea9b20278c68ec21c6059fe0bb0a0b323`。
- 验证基线：M8-02A targeted 1 suite / 137 assertions / 0 failures；Session routing / Boss fallback / determinism 4 suites / 2142 assertions / 0 failures；M8-01 Save targeted 4 suites / 149 assertions / 0 failures；合计 9 suites / 2428 assertions / 0 failures。

#### Implementation summary

- `BattleSessionController` 新增 `request_farming_selection()`、`request_go_farming()` 与 `request_continue_progression()`；selection 0 表示自动，正数严格复用已通关 Normal validation，Elite / Boss / 未通关 / 不存在 Stage 均为 gameplay rejection。
- `BattleSessionState` 新增 runtime-only `pending_route`。只保留最后一次合法显式 route；selection change 仅在当前已为 farming mode 时登记新的 farming target，单独改 selection 不会把 progression mode 切成 farming。
- pending route 精确保存 route kind、target Stage 与 continue progression 请求前捕获的 resolved farming return Stage；M8-02A 只捕获上下文，不应用 next-encounter route，也未实现 challenge failure restore 或 Boss fallback precedence。
- 合法 selection / activity mode 改变分别产生 `farming_selection_changed` / `online_activity_mode_changed` 长期事件，Main 既有 deferred Save observer 可识别；rejection、no-op 与纯 runtime route 不产生长期 dirty change。
- 所有请求均不调用 pre-flight、不分配 Session seed、不创建 CombatEngine、不改变 battle serial、active CombatState 或 encounter metadata；pending route 不进入 progression snapshot / Save v2，Load 后清空。
- 未修改 Save v2 schema、OfflineService、UI scene、Office / FPS / static presentation；M8-02B Not Started，M8-02 整体未标记 Completed，Issue #9 保持 Open 且 M8-02 checkbox 不勾选。
- D-024 验证：M8-02A targeted 1 suite / 137 assertions / 0 failures；Session routing / Boss fallback / determinism 4 suites / 2142 assertions / 0 failures；M8-01 Save targeted 4 suites / 149 assertions / 0 failures；合计 9 suites / 2428 assertions / 0 failures。未运行全量 regression。
- 当前状态：**M8-02A Completed / Approved**；**M8-02B Not Started**。

### M8-01 Farming / Progression State Contract + Save v2 — Completed / Approved

- `BattleSessionState` 新增长期 `selected_farming_stage_number` / `online_activity_mode`；正式 progression snapshot 移除 `current_stage_number`，Load 通过长期事实重建全新安全 runtime Stage。
- 新增纯 `FarmingStageResolver`，严格验证显式 / 自动 Normal farming source，并统一派生 new game、progression、farming 与 Stage 50 terminal repeat 的 restore target；未接入 M8-02 在线选关或 M8-03 Offline override。
- 新增独立 strict `SaveV2Validator`；顶层 exact fields 沿用 v1，progression exact fields 为 highest clear、highest stable normal、completion、selected farming 与 online mode。Character / Wallet / Equipment / gameplay settings 继续复用冻结的 v1 严格规则，`SaveV1Validator` 历史 schema 未修改。
- 新增专用 `SaveV1ToV2Migrator`：合法 v1 先完整验证，selection 固定为 0；只有明确旧 Boss fallback 形态派生 farming，其余为 progression；Stage 50、new game、cleared > 0 + stable 0 consistency failure 均按 M8-00 契约处理。
- `SaveService` 改为 version-aware：v1 exact validate → in-memory migration → v2 validate，或直接 v2 validate；unsupported version 失败。写入永远构建并验证 Save v2。
- Primary / backup 各自按声明版本验证；支持 invalid v2 primary + valid v1 backup recovery。Load / migration / recovery 0 文件写入；第一次后续正式 Save 才写 v2，并把原合法 v1 primary 原字节保存为 backup。
- Restore 继续执行 normalized v2 restore plan → live snapshot → apply → final build / commit mismatch → rollback；Session rollback 面扩展到 current Stage、phase / timer、Boss / pending 状态、event stream 与 Controller transient references，避免跨领域 apply failure 留下半恢复。
- 旧 v1 Boss fallback migration 恢复到 resolved stable Normal，并保留现有 `continue_challenge()` 兼容；本阶段未实现 manual farming request、pending route、general continue progression、challenge-failure restore 或新 routing precedence。
- `OfflineService`、UI、Client Settings、Office / FPS / static presentation 均未修改；M8-02 尚未开始。
- Code Review：Approved；implementation checkpoint：`8cc9d74f652232726d463ab872af67664ee680bb`。
- 最终验证基线：M8-01 targeted 4 suites / 149 assertions / 0 failures；M7 Save / Offline / UI acceptance 10 suites / 1532 assertions / 0 failures；M0～M6 functional / integration 44 suites / 5368 assertions / 0 failures；总计 58 suites / 7049 assertions / 0 failures。按 D-024，本次纯状态同步不重新运行 Godot regression，也未提前执行 M8-07 长时间 soak / FPS matrix。
- 当前状态：**M8-01 Completed / Approved**；GitHub Issue #9 保持 Open，M8-01 checkbox 已勾选；M8-02 Not Started。

### M8-00 Truth Source Sync + Architecture Review Completed / Approved

- M0～M7 状态核对为 Completed / Approved / merged；GitHub Issue #8 已 Closed / Completed。M8 Design Review 为 Approved / Final，GitHub Issue #9 保持 Open。
- M8 正式规格基线为 `1cbf9237a237cb785f1ead83ecd4b232c041c82c`；本次在同一 `M8_FARMING_OFFICE_MODE_SPEC_V0.1.0.md` 中补齐已预留的 M8-00 精确架构契约，不改变已批准产品范围，因此不升级规格版本。
- Progression / Farming 正式拆分：highest clear 保存历史 first-clear，highest stable normal 由系统维护，progression target 由 highest clear + 1 派生，selection 与 online mode 独立保存，`current_stage_number` 收窄为 runtime encounter Stage。
- M8 V1 manual farming 只允许已通关 Normal；显式选择优先于自动 highest stable normal，非法 persisted positive selection 不允许静默 fallback。
- Farming victory 保持 repeat-clear Character EXP / Cultivation / Gold / Profession EXP / Loot / Safe Auto Salvage；不产生 first progression clear、Boss Core，不推进或倒退任何历史 / 解锁。
- 自然 progression 的 Normal / Elite defeat 不新增 N 连败自动 fallback；从 farming 发起的 Normal / Elite / Boss progression challenge 失败后恢复此前 resolved farming stage。
- 既有 Boss 三连败 fallback 保留并改用统一 resolved farming resolver；fallback 进入明确 farming mode，从 farming 再挑战 Boss 失败不需要重新累计三次。
- Save v2 精确 shape 已冻结：顶层沿用 v1 exact fields，不新增 navigation object；v2 progression exact fields 为 highest cleared、highest stable normal、progression complete、selected farming stage 与 online activity mode；`current_stage_number` 从 v2 移除。
- v1→v2 narrow migration 已冻结：版本对应 exact validation → migration plan → validate v2 → restore plan → live snapshot / apply / final validation / rollback；不建设通用 migration framework。
- Migration edge cases 已冻结：Stage 50 complete 重建 final Stage terminal repeat；new game 重建 progression Stage 1；已有 clear 但 stable normal 为 0 则 migration consistency failure；primary v2 invalid 可恢复合法 backup v1 并 migration。
- Load / migration 本身不写文件；完整 startup 成功后的第一次既有 Save trigger 才写 v2。Failure 禁用 persistence、禁止静默 new game，并保持 primary / backup 原文件不被覆盖。
- next-encounter boundary 已冻结：当前 encounter fact、Reward / Stage progression 与 immutable Loot metadata → timer → pending breakthrough → explicit M8 route → challenge-failure / Boss fallback / scheduled route → target validation → no-RNG pre-flight → seed allocation / accepted start。实际 Loot ownership 延续既有 Main post-advance pipeline 并在同帧 Save 前完成；Rejected selection / no-op 本身 0 RNG，large delta 不得越过 pending intent。
- Online / Offline 共用严格 farming resolver；M8 只改变 Offline farming-stage source。M7 的 7-day cap、1800 秒 chunks、representative Combat、Reward / Loot / Safe Auto Salvage、RNG isolation、startup immediate Save、duplicate prevention、rollback 与 monotonic anchor 全部保持冻结。
- Client Settings 契约冻结为独立 `user://settings.cfg`：office off、60 FPS、static off；合法 FPS 为 60 / 30 / 10。损坏配置整组回默认，不影响 gameplay Save、RNG 或 simulation correctness。
- `DECISIONS.md` 新增 D-033～D-037；`PROJECT_GDD.md` 升级为 v0.1.7，并移除已经由 M7 完成的 Save JSON Schema / Offline 快速结算“待定”债务。
- M8-00 仅修改正式文档，未修改 CombatEngine、BattleSessionController、SaveService / OfflineService runtime、Main / UI runtime 或任何测试。按 D-024 不运行 Godot regression；验证限定为文档 / Issue / Spec 交叉核对、`git diff --check` 与 `git status -sb`。
- 当前状态：M8-00 Completed / Approved；M8 runtime Not Started；M8-01～M8-07 均未开始。

## M7 v0.1.1 — 2026-08-23

### M7 Final Code Review / Finalization Approved

- M7-01～M7-04 已全部 Code Review Approved / merged；M7 正式状态更新为 Completed / Approved / merged。
- 最终 checkpoint：M7-01 `5b5eb76e191d0fe1a6669c5310c5f6d6d7c061db`；M7-02 `67c06ac88e4ec36d99bfd53cf1acc0e78282f132`；M7-03 `7d765d3a6f4f59b145b50d01c8516bb3bd67fa35`；M7-04 implementation / Finalization `4e21b2d5612717ed30ff04b11edf35a5d0f8c708`。
- 最终验证：M7 Save / Offline / UI acceptance 10 suites / 1529 assertions / 0 failures；M0～M6 筛选后的普通 functional / integration regression 44 suites / 5367 assertions / 0 failures；合计 54 suites / 6896 assertions / 0 failures；Production Main headless smoke PASS。
- 按 D-024，M7 未修改 Combat / Session timing、production gameplay RNG consumption 或 online Loot algorithm，因此未重复 10/30/60 FPS 大型 audit、全套 same-seed、single large-delta audit、1000-victory Loot soak、M6 200-batch ownership soak 或额外 RNG audit。
- GitHub Issue #8 已记录 M7 Final Code Review Approved；Issue 由项目流程在最终文档 commit push 后关闭。本次不定义或启动尚未 Design Review 的下一里程碑。

### M7-04 implementation complete / Final Code Review pending

- 新增独立 `OfflineSummaryDialog`：只读取 Main 已结算的 startup Offline result 副本；`success && settled_offline_seconds > 0` 时在完整启动后显示一次。new game、zero elapsed 与 startup technical failure 不显示普通摘要。
- 摘要显示人类可读离线时长、挂机普通关、Character EXP、Cultivation、Gold、active Profession EXP、装备生成 / 保留 / 自动分解数量与 Equipment Essence；7-day cap 与合法 no-farming-stage 使用明确玩家说明，不暴露 chunks、estimated victories、Loot opportunities、RNG 或 Save anchor。
- “继续修炼”只关闭窗口；UI 不持有 OfflineService，不重新 settlement / 发奖 / Save，不修改 Character、Wallet、Equipment ownership 或 Session，同一 Main 不重复展示。
- Main 顶部新增轻量 startup persistence feedback，明确区分 new game、正常 primary Load、backup recovery 与中性 clock rollback；既有 initialization / runtime persistence error 路径保持不变，失败不会被普通 Offline popup 遮盖。
- M7 acceptance：Godot 4.7.2 / 10 suites / 1529 assertions / 0 failures；覆盖 Save contract / fallback / safe restore、Main save/offline integration、UI lifecycle 与 production Main smoke。
- M0～M6 普通 functional / integration regression：44 suites / 5367 assertions / 0 failures；总计 54 suites / 6896 assertions / 0 failures。M7-04 未修改 Combat / Session timing、production gameplay RNG 或 online Loot algorithm，因此未重复 10/30/60 FPS、全套 same-seed、single large-delta、1000-victory Loot soak、M6 200-batch ownership soak 或额外 RNG audit。
- 当前仅为 M7 Finalization candidate；最终 GitHub diff Code Review 前不得标记 M7 Approved / Completed，也不关闭 Issue #8。

### M7-03 Code Review Approved / merged

- M7-03 主实现 checkpoint 为 `89e0fb41316108df55d958d842c3278b2142bd48`，no-farming-stage Review fix / final checkpoint 为 `7d765d3a6f4f59b145b50d01c8516bb3bd67fa35`。
- 最终风险匹配验证：Godot 4.7.2 / 5 suites / 1311 assertions / 0 failures。

### M7-03 Code Review follow-up — no-farming-stage startup fix

- 修正合法初始 progression 的 Offline 启动语义：`highest_cleared_stage == 0 && highest_stable_normal_stage == 0` 现在表示尚无可刷取关卡，positive elapsed 成功返回 0 chunks / 0 rewards / 0 Loot，不创建代表战斗，也不默认刷取 Stage 1。
- Main 继续复用现有 positive elapsed immediate Save，消费该区间并推进单调 `saved_at_unix` anchor；再次启动不会重复处理。已经存在 clear 却没有 stable stage，以及 positive stable stage 未通关、不存在或非 normal，仍按 `invalid_farming_stage` 处理。
- 新增 OfflineService 与 production Main 直接回归，覆盖 new game → no battle clear → normal exit first Save → positive elapsed restart → immediate Save → second restart no duplicate；未修改 chunk、Loot、RNG、Auto Salvage、rollback 或 Save 架构，未实现 M7-04 UI。
- D-024 定向 runner：Godot 4.7.2 / 5 suites / 1311 assertions / 0 failures；其中 OfflineService 147 assertions、Main Offline integration 146 assertions。

### M7-03 implementation complete / awaiting Code Review

- 新增 `M7_SAVE_OFFLINE_SPEC_V0.1.1.md` 并取代 v0.1.0 成为 M7 当前正式规格；v0.1.0 保留为历史基线。v0.1.1 纠正旧规格中“Offline 不生成 Equipment Loot”的陈旧表述。
- Offline 正式收益范围统一为 Character EXP、Cultivation、Gold、当前 active Profession EXP、bounded Equipment Loot，以及 Safe Auto Salvage 实际产生的 Equipment Essence；不发 Boss Core、不产生 first-clear reward、不推进 Stage、不首次击败 Boss、不自动突破。
- GDD 升级为 v0.1.6：§26 补齐 Character EXP，并明确 M7 直接使用已持久化且经验证的 `highest_stable_normal_stage`；最近 30 场胜率 / 剩余 HP 算法保留为后续升级方向，不在 M7 建设历史统计系统。
- 正式冻结 1800 秒 bounded chunk、7 天最多 336 chunks / Loot opportunities、独立 Offline Combat / Loot RNG、startup immediate Save / rollback、单调 `saved_at_unix` anchor 与结构化 Offline result 契约。
- 新增数据驱动 `offline.json` 并接入 BalanceRepository / BalanceValidator：Offline 最多 604800 秒，按最多 1800 秒一个 chunk 处理；真实 7-day 定向用例只创建 336 场代表 CombatEngine。
- 新增独立 OfflineService：每个 chunk 以当前长期 Character / active Profession / Equipment / SlotEnhancement 最终属性运行正式 Stage / Enemy / Skill / CombatEngine representative battle，按 battle duration + encounter transition 估算胜场，并通过 BattleRewardResolver、CharacterProgressionService 与 ResourceWallet 聚合提交基础成长。
- 每个完整且 estimated victories > 0 的 chunk 最多执行一次正式 normal LootGenerator opportunity；Equipment 使用持久化 serial，先进入 Inventory ownership，再按保存的 Safe Common setting 调用 AutoSalvageService。Equipment Essence 只来自真实成功分解；安全保留装备的 Auto Salvage failure 不回滚整段 Offline。
- Offline Combat seed stream、Offline root Loot seed stream 与 production Session / Combat / root Loot RNG 完全隔离；fixed snapshot + saved_at / now 的结果与 Equipment roll 可复现，不持久化 Offline RNG cursor。
- production Main 在 Load/restore 后、正常 UI / interaction 前结算 Offline；正数 elapsed 即使 0 victories 也立即 Save 消费时间。aggregate / Loot ownership / immediate Save 失败时使用既有 SaveService snapshot 恢复全部长期状态并进入安全启动失败。
- Main 新增最近成功 Save anchor 单调保护：clock rollback 时 Offline=0，deferred / periodic / exit Save 均使用 `max(now, last_successful_anchor)`；成功后才更新 anchor。
- 保留结构化 startup Offline result 供 M7-04 展示；本阶段没有 Offline popup / summary UI。
- D-024 风险匹配 runner：Godot 4.7.2 / 5 suites / 1247 assertions / 0 failures，覆盖 Offline time/chunk/cap、farming stage、aggregate growth、Lv cap overflow、Loot/serial/Auto Salvage、RNG isolation、startup immediate Save / restart、防重复、rollback、clock anchor、Balance contract 与既有 M7-02 Main Save integration。
- 未运行 M0～M6 全历史回归、FPS、全套 same-seed、large-delta、历史 Loot soak、M6 ownership soak 或无关 RNG audit；M7-03 未修改 CombatEngine / Session timing 或已有 gameplay RNG consumption。

### M7-02 Code Review Approved / merged

- M7-02 主实现 checkpoint 为 `f5b0ff98038e5eb176b5edf2c4f9e946296df118`，Boss fallback Load review fix / final checkpoint 为 `67c06ac88e4ec36d99bfd53cf1acc0e78282f132`。
- Load 后根据正式 StageRepository 与长期 progression snapshot 重建最小 Boss fallback runtime 语义；不持久化旧 failure count、pending challenge、Combat/Session state 或 RNG。
- 最终 M7-02 定向验证：Godot 4.7.2 / 3 suites / 335 assertions / 0 failures。

## M7 v0.1.0 — 2026-08-23

### M7-02 implementation complete / awaiting Code Review

- production Main 在 balance、repositories 与全部正式领域 runtime 就绪后复用 M7-01 SaveService：无主档进入 new game，合法主档恢复长期状态，主档损坏时沿用 backup fallback；Load 不立即重写文件，也不推进已加载的 `saved_at_unix`。
- Main 通过 BattleSessionController 的明确 progression snapshot / restore delegation 接入 Save runtime，不访问私有 Session state。启动只恢复长期 progression；Session 保持新的 idle / paused 状态，无 active CombatEngine、CombatState、HP / cooldown、Boss streak、pending intent、last result 或旧 timer / event / RNG cursor。
- 主档与 backup 都不可用，或 unsupported version 无合法 fallback 时，Main 进入初始化安全失败并禁用 persistence，保留原文件，避免 exit / periodic save 把旧档静默覆盖成新游戏。
- 新增简单 dirty / deferred autosave：成功的 Reward settlement、Equip / Unequip、Manual Salvage、实际 Auto Salvage、Slot Enhancement、AutoSalvageSettings change、Profession change 与 Breakthrough commit 触发；rejection / no-op 不触发。同一批变化合并，victory 严格在 Reward → Loot → Inventory → Auto Salvage 完成后保存。
- 正常退出执行最终保存；默认 60 秒、可配置的低频周期保存提供兜底。Save 失败只记录 persistence error 并保留 dirty 状态供后续重试，不回滚已经正式提交的 gameplay transaction。
- 新增 M7-02 production Main 定向集成测试；Godot 4.7.2 风险匹配 runner 结果为 3 suites / 311 assertions / 0 failures，覆盖 startup / backup / safe failure、全领域恢复、round-trip、active-battle safe restart、autosave triggers / no-op / coalescing、完整 victory pipeline、Save failure retry、periodic 与 normal exit。
- 未实现 Offline elapsed / settlement、Offline Loot、Offline UI、combat checkpoint 或 RNG persistence；未修改 Combat / Session timing 与 gameplay RNG consumption。

### M7-01 Code Review Approved / merged

- M7-01 主实现 checkpoint 为 `dff2cc842d38ad296f8219181b9feb49a76d6390`，Review 修复 / 最终 checkpoint 为 `5b5eb76e191d0fe1a6669c5310c5f6d6d7c061db`。
- Review 修复后 Save validator 不再用当前 affix generation value range 否定历史已生成 roll；仍保留正式 affix / tier 引用、value_kind 与 finite numeric 等结构 / 运行安全校验，Load 保持原值且不重新 roll。
- M7-01 最终风险匹配验证：Godot 4.7.2 / 12 suites / 1162 assertions / 0 failures。

### M7-01 implementation complete / awaiting Code Review

- 建立明确的 Save v1 Dictionary / JSON 契约：`save_version = 1`、`saved_at_unix`、Character 长期事实、Stage progression、ResourceWallet、Equipment、八槽强化与 Safe Common setting；不保存 Combat / Session 运行现场或任何 RNG state。
- Character 仅以 `global_layer` 与完整 `profession_progress` 为存档真相；Load 时派生 realm / minor layer 与当前职业缓存。`CharacterState.slot_enhancement_levels`、`equipped_items` 等 legacy / duplicate truth 不进入 v1。
- Equipment 使用完整实例事实表 + Inventory 有序 ownership refs + 八槽 Loadout refs；validator 拒绝重复 instance fact、重复 ownership、悬空引用、错误槽位、无人持有实例与可能碰撞的 next serial。Load 直接重建已生成事实，不调用 EquipmentGenerator 或 gameplay RNG。
- 新增独立长期单调 `EquipmentInstanceSerial`，Main production Loot ID 从 Session event / battle counter 解耦为 `equipment-N`；序号消耗不使用 RNG，并作为 Save v1 长期事实持久化。
- 新增领域 snapshot / restore 边界与 Save 专用完整验证后提交 / 失败回滚；非法文档或中途 restore failure 不留下跨 Character / Wallet / Inventory / Loadout / SlotEnhancement / Settings 的半恢复状态。
- 新增 `user://save.json` 临时文件验证写入、上一份有效 `save.json` → `save.bak` 轮换、主档 parse / validation failure backup fallback，以及中断 replacement 的旧主档恢复；主档不存在仍明确返回 new-game。
- D-024 风险匹配验证：Godot 4.7.2 / 12 suites / 1156 assertions / 0 failures，覆盖 codec、validator、Save → decode → restore → encode、corrupt / incomplete / unsupported version、backup fallback、ownership / duplicate ID / illegal reference、restore rollback，以及直接受影响的 Character / Wallet / Equipment / Loot / Main ID 路径。
- 未接入 Main startup Load、autosave、exit / periodic save；未实现 Offline、Offline UI、多存档、云存档、加密、防作弊、checksum、通用 migration 或 combat checkpoint。

## M6 v0.1.0 — 2026-08-23

### M6-07 implementation complete / awaiting Code Review

- M6 正式 Acceptance Matrix 逐项验证 1～50，结果 50 / 50 PASS；rarity visual addendum 的四品质 data contract、UI 名称色、文字身份与 Comparison delta 隔离全部 PASS。
- 新增 M6 Finalization 整链回归，覆盖 battle → reward / loot → auto salvage → intermission → next encounter 以及 active-battle slot enhancement 边界；标准化 Combat / Session / Character / Wallet / Inventory / Loadout / SlotEnhancement / Stage 与 RNG 记录在 10 / 30 / 60 FPS、same-seed、single large-delta 下保持一致。
- 扩展既有 Loot soak：保留 1000-victory 基线，并新增 200 个 guaranteed multi-drop batches / 600 generated items 的 M6 ownership 验证；newly-collected handoff、Auto / Manual Salvage、stale lookup、survivor order、Inventory / Loadout 互斥、formal Essence yield 与 deterministic replay 均 PASS。
- RNG final audit PASS：Manual / Auto Salvage、Slot Enhancement、Evaluation / Comparison 与 Debug M6 fixtures 不消费正式 Combat / Session / Loot RNG；Auto Salvage ON / OFF 不改变 EquipmentInstance 或 Loot RNG consumption；M6 不改变 Combat / Session seed sequence。
- Godot 4.7.2 完整统一入口：57 suites / 9240 assertions / 0 failures；Main production headless smoke PASS。未发现需要修改 production 的 M6 缺陷；未开始 M7、Save / Load 或 Offline。

### M6-06 Code Review Approved / merged

- M6-06 Main UI + Debug 已完成并通过 Code Review；主 checkpoint 为 `5eae941b959a219f65d3301de45a544d89baee2e`，Review fix checkpoint 为 `e5f7496ce2307ca151566c20a5be9287b090dceb`。
- Review fix 正式接入 EquipmentPanel ItemList `multi_selected(index, selected)`，并让 Debug Safe / Keep Common fixture 通过 production AutoSalvageService 执行；M6 当前进入 M6-07 Finalization。

### M6-06 implementation complete / awaiting Code Review

- Main 玩家资源区正式显示 `equipment_essence`，资源名读取 `resources` data，余额读取共享 `ResourceWallet`；分解与强化成功后同步刷新 Gold / Equipment Essence。
- 现有 EquipmentPanel 已接入正式 Manual Salvage：单件调用 `EquipmentSalvageService.salvage_one()`，批量调用 `salvage_batch()` 并保持 all-or-nothing；Epic / Legendary 单件或任意高品质 batch 由 UI 二次确认，取消 0 mutation。
- Main 新建并持有一份正式 `SlotEnhancementService`，复用 production EquipmentRepository、FeatureUnlockResolver、CharacterState、SlotEnhancementState 与 ResourceWallet；八槽含空槽均只展示 Evaluation 并只通过 `enhance(slot)` 提交。
- Safe Common toggle 只调用 `AutoSalvageService.request_safe_common_enabled()`，通过 `global_layer` + FeatureUnlockResolver 展示炼体境解锁要求；开关不扫描历史 Inventory，最近 auto-salvage success / failure-kept-item feedback 与 Loot error / Session technical stop 分离。
- Inventory、Loadout、detail 与高品质确认中的装备身份色读取 EquipmentRepository rarity `display_color`；四品质文本标识继续保留，ordinary stat / Affix / Comparison delta 不使用 rarity color。
- 现有 DebugPanel 新增共享 live Equipment Essence、八槽强化 snapshot / legal level、+9 / +10 / +49 / +50、feature locked / unlocked、safe / keep Common 与正式 Auto Salvage setting fixtures；继续复用 production Wallet / State / Resolver / Service / Inventory / Loadout，0 Combat / Session / Loot RNG。
- Godot 4.7.2 当前测试入口通过：56 suites / 8950 assertions / 0 failures；Main production headless smoke PASS。未开始 M6-07、Save / Load 或 Offline。

### M6-05 Code Review Approved / merged

- M6-05 Safe Auto Salvage V1 已完成并通过 Code Review，checkpoint 为 `37379ae9eb76da8fa0d1942ca2b3a62f70f10129`；M6 当前进入 M6-06 Main UI + Debug。

### M6-05 implementation complete / awaiting Code Review

- 新增纯 deterministic `SafeCommonAutoSalvagePolicy`：只对本次新入库、Inventory ownership 确定的 Common 比较同槽已装备物品的 raw `main_stats`；所有正式主属性均不高于已装备物品才允许自动分解，空槽、任一更高属性、Rare+ 或任何不确定状态一律保留。
- 新增 `AutoSalvageService`、settings / processing Result：启用请求与每次 runtime 执行均复用 `FeatureUnlockResolver`，以 `CharacterState.global_layer` 和 `auto_salvage` feature id 为权威；production 默认仍为关闭。
- `LootInventoryCollector` 仅在完整 LootResult 成功写入 Inventory 后产生按原掉落顺序的 newly-collected ids handoff；Auto Salvage 不扫描历史 Inventory，也不在 Generator 内跳过装备生成。
- 符合 policy 的目标逐件调用正式 `EquipmentSalvageService.salvage_one()`；单件失败保留装备、不给 Essence、不中断其它新掉落，不回滚既有 battle / reward / Loot / Stage progression；`rollback_failed` diagnostic 原样保留。
- Main production runtime 持有一份 AutoSalvageSettings、正式 FeatureUnlockResolver、Safe Common policy、EquipmentSalvageService 与 AutoSalvageService，并在 Loot → Inventory 后置阶段消费 handoff；feedback 与原 Loot collection error 分离，不触发 Session technical stop。
- D-024 风险匹配验证通过：14 suites / 1502 assertions / 0 failures；same-seed EquipmentInstance 序列、Loot / Session / Combat RNG isolation、Loot soak、Inventory / EquipmentManager ownership、ResourceWallet / Salvage transaction 与 Main production smoke 均 PASS。
- 未修改 CombatEngine、LootGenerator / EquipmentGenerator RNG 算法；未实现 M6-06 UI / Debug。

### M6-04 Code Review Approved / merged

- M6-04 Stats / Comparison / Encounter Integration 已完成并通过 Code Review，checkpoint 为 `32c75bb3ca3de965e3d051f7054285aafb6f8ebd`。
- M6 当前进入 M6-05 Safe Auto Salvage V1；M6-05 Review Approved 前不进入 M6-06。

## M6 v0.1.0 — 2026-08-22

### M6-04 implementation complete / awaiting Code Review

- `EquipmentStatAggregator` 已正式绑定独立 `SlotEnhancementState`，每次聚合重新验证八槽 snapshot / lookup 与正式等级范围，并通过既有 `SlotEnhancementMath` + `EquipmentRepository.get_enhancement_config()` 计算倍率。
- 每件已装备物品只对 `EquipmentInstance.main_stats` 应用当前 slot multiplier；ordinary Affix 继续按 M3 既有语义独立聚合，+0 与 M3 flat-stat 基线一致，空槽强化不产生虚构属性。
- `EquipmentComparisonService` 的 current Loadout 与 detached preview Loadout 共用同一 SlotEnhancementState snapshot；Comparison 不修改真实 Loadout / enhancement state，也不消耗 RNG。
- Main production runtime 只创建一份 `SlotEnhancementState`，并将同一对象接入 EquipmentStatAggregator、EquipmentComparisonService 与 BattleSessionController encounter preflight；未读取 `CharacterState.slot_enhancement_levels` legacy placeholder。
- active battle 中正式 SlotEnhancementService 事务只提交长期 enhancement state；当前 CombatState / CombatEngine / battle result / combat event stream 不变，之后每场 encounter preflight 重新读取最新状态。
- enhancement state 缺失、缺槽、越界或与 Aggregator 不一致时按既有 invalid equipment preflight 边界失败，并在 battle seed 分配前进入 technical stop。
- D-024 高风险定向验证通过：16 suites / 3511 assertions / 0 failures，覆盖 M3 属性 / Comparison / Session、M4 Reward Session、M5 Breakthrough Session、10 / 30 / 60 FPS、same-seed、large-delta 与 Main initialization。
- 未修改 CombatEngine、LootGenerator、Reward Settlement 或 RNG consumption；未提前实现 M6-05～M6-06。

### M6-03 Code Review Approved / merged

- M6-03 Slot Enhancement Transaction 已完成并通过 Code Review，checkpoint 为 `8f8fe69f1f42d3980d408018074f651991b04716`。
- `SlotEnhancementMath`、`SlotEnhancementEvaluation`、`SlotEnhancementResult` 与 `SlotEnhancementService` 已建立；成本 / multiplier 数据驱动，Feature gate 使用 FeatureUnlockResolver + CharacterState.global_layer。
- Gold + Equipment Essence 通过一次 Wallet atomic delta 与独立 SlotEnhancementState 完成 preflight / commit / final validation / rollback；允许空槽强化，全程 0 RNG。
- D-024 风险匹配验证通过：5 suites / 364 assertions / 0 failures；`git diff --check` PASS。
- M6 当前进入 M6-04 Stats / Comparison / Encounter Integration；M6-04 Review Approved 前不进入 M6-05。

### M6-02 Code Review Approved / merged

- M6-02 Manual Salvage + Equipment Essence 已完成并通过 Code Review；主实现 checkpoint 为 `da99820a80e13e49b5bcebffca21c0f81e474c6a`，Review 修复 checkpoint 为 `3e624dc758eb2040a33c1074fa2138338b1a3449`。
- `EquipmentSalvageService` / `EquipmentSalvageResult` 已建立，single 与 batch 共用正式 all-or-nothing transaction 语义，rarity yield 完全读取 EquipmentRepository，分解全程 0 RNG。
- Inventory ownership → ResourceWallet Equipment Essence 使用完整 preflight、commit、final validation 与 rollback；成功保持 survivor 顺序，失败恢复 ordered storage、id lookup 与完整 Wallet。
- Review 修复补强 ordered Inventory 与 `_items_by_id` lookup 的一致性校验，避免 stale lookup 部分提交被误判为 success。
- D-024 风险匹配验证通过：主实现 10 suites / 2043 assertions / 0 failures；Review 修复 4 suites / 410 assertions / 0 failures；`git diff --check` PASS。
- M6 当前进入 M6-03 Slot Enhancement Transaction；M6-03 Review Approved 前不进入 M6-04。

### M6-01 Code Review Approved / merged

- M6-01 Equipment Progression Data Contract 已完成并通过 Code Review，checkpoint 为 `8475f378292adb48e4ab6094a9b9b924a9b4e8a2`。
- `equipment_essence` 已进入正式 ResourceWallet material 契约；rarity salvage yield 已迁移为 Equipment quality 单一数据真相源。
- Common / Rare / Epic / Legendary 已建立正式数据驱动 display color、Repository 与 Validator 契约；正式 UI 着色仍保留到 M6-06。
- 独立 `SlotEnhancementState`、`AutoSalvageSettings` 与数据驱动 `FeatureUnlockResolver` 已建立；`CharacterState.slot_enhancement_levels` 仅保留为 legacy placeholder。
- D-024 风险匹配验证通过：14 suites / 2323 assertions / 0 failures；补充 Repository / EquipmentGenerator 复跑 352 assertions / 0 failures；`git diff --check` PASS。
- 本节记录 M6-01 Review 完成时的阶段状态；M6-02 现已 Code Review Approved / merged。

### M6 Design Review Approved / Final

- 新增 `M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md`，正式定义 M6“装备精华、分解与槽位强化闭环”。
- M6 正式闭环为：战斗掉落 → Inventory → 手动分解 / 安全自动分解 → Equipment Essence → Gold + Equipment Essence → 槽位永久强化 → 装备主属性提高 → 下一 encounter 使用强化后属性 → 更高效战斗与后续掉落。
- Equipment Essence 正式作为 `equipment_essence` stackable material 使用既有 ResourceWallet，不新增 EssenceWallet，也不并入 CharacterState。
- Common / Rare / Epic / Legendary 的正式分解收益冻结为 1 / 3 / 12 / 50 Equipment Essence，并要求数据驱动。
- 手动分解作为基础 Inventory 管理能力可在炼体境前使用；已装备物品必须先卸下回 Inventory；Epic / Legendary 正式 UI 需要二次确认。
- 单件 / 批量分解定义为 0 RNG 的 `EquipmentInventory ownership → ResourceWallet Equipment Essence` 原子事务；batch 任一 ownership、duplicate、配置、Wallet overflow 或 commit 条件失败时必须整批保持 / 恢复调用前状态。
- M6 正式新增独立 `SlotEnhancementState` 作为八槽强化等级唯一 production truth；历史 `CharacterState.slot_enhancement_levels` 从 M6 起仅为 legacy placeholder，不参与 production 读取，也不与新状态双向同步。
- 槽位强化继续绑定 slot 而非 EquipmentInstance，允许空槽强化，范围 +0～+50。
- 强化倍率冻结为 `1 + 0.02 × EnhanceLevel + 0.05 × floor(EnhanceLevel / 10)`，只作用于 EquipmentInstance 已生成的 main_stats，不放大 ordinary affix。
- 从当前等级 N 升到 N+1 的成本冻结为 `GoldCost = floor(100 × 1.18^N)` 与 `EssenceCost = ceil(2 × 1.12^N)`。
- 强化 100% 成功、0 RNG、无失败 / 掉级 / 碎装；Gold + Equipment Essence + SlotEnhancementState level increment 必须作为一个逻辑原子事务提交。
- active battle 中可以完成槽位强化，但当前 CombatState snapshot 不变；强化后的属性从下一 encounter preflight 开始生效。
- 从 M6 起正式建立统一数据驱动 Feature Unlock Resolver，`global_layer` 继续作为境界权威；`slot_enhancement` 与 `auto_salvage` 均在炼体境一层解锁。
- Auto Salvage V1 采用保守安全策略：只处理本次新掉落、完整进入 Inventory、当前同槽已有装备、且全部 raw main stat 均不高于当前装备的 Common；slot 为空、任一主属性更高、状态无法确定或 rarity 为 Rare / Epic / Legendary 时一律保留。
- Auto Salvage 必须发生在完整 Loot / Equipment 生成并写入 Inventory 之后，不改变 LootGenerator / EquipmentGenerator RNG consumption；开关 Auto Salvage 时同 seed 必须生成相同 EquipmentInstance 序列。
- 自动分解失败时优先保留装备，Equipment Essence 不增加，不回滚已合法完成的 battle reward、Loot 或 Stage progression，也不因此自动停止整个 BattleSession。
- `DECISIONS.md` 新增 D-029～D-032：独立 Slot Enhancement state、Salvage 原子所有权转换、Safe Auto Salvage V1、统一 Feature Unlock Resolver。
- `PROJECT_GDD.md` 升级为 v0.1.5，正式同步 M6 的炼体境功能解锁、Auto Salvage V1、Equipment Essence / Salvage 与 Slot Enhancement 规则。
- GitHub tracking Issue #7 `M6: 装备精华、分解与槽位强化闭环` 已创建并保持 Open。
- M6 实施拆分冻结为 M6-01 Equipment Progression Data Contract、M6-02 Manual Salvage + Equipment Essence、M6-03 Slot Enhancement Transaction、M6-04 Stats / Comparison / Encounter Integration、M6-05 Safe Auto Salvage V1、M6-06 Main UI + Debug、M6-07 Finalization。
- M6 正式最低 acceptance 冻结为 50 项；实现阶段可以增加细化测试，不得删除规格中的产品 / 架构语义。
- M6 明确不实现 Save / Load、Offline、完整智能装备评分 / 推荐、Rare+ 自动分解、收藏 / 锁定、Boss mechanics、第二技能、职业专精、Legendary Rule Affix、套装、洗练 / 宝石 / 制作、强化失败机制等后续系统。
- 本节记录 M6 Design Review 时的设计基线；当前 runtime 已开始，M6-01 已 Code Review Approved / merged，下一阶段为 M6-02。

## M5 v0.1.0 — 2026-08-22

### M5 Completed / Closeout

- M5-01～M5-07 已全部 Code Review Approved / merged，GitHub Issue #6 已 Closed / completed。
- M5 最终实现 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`。
- M5 最终测试基线：Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures。
- M5 38 / 38 acceptance PASS；小层 / 大境界 / Alpha cap、Cultivation 与 Boss Core 精确消费、Foundation / Profession / Equipment / Stage progression 保留均通过。
- Stage 10 / 20 / 30 deterministic Boss Core、repeat Boss 不重复 Core、Gold + Core Reward Settlement 原子性、Major Character + Wallet rollback 与 gameplay rejection 零消费均通过。
- active battle pending intent、boundary re-evaluation、scheduled / fallback / continue-challenge ordering、technical-stop 与 next encounter 新 layer snapshot 均通过。
- 10 / 30 / 60 FPS、same-seed replay、large-delta、Combat / Session / Loot RNG isolation、M2 Session、M3 Loot / Equipment、M4 Reward / Growth 回归与 Main production smoke 全部通过。
- M5 正式 UI 使用中文展示层，不直接泄漏 breakthrough realm / resource / blocker / technical internal ID；Debug 可构造高层 / Cultivation / Core 验证状态而不压缩正式 Balance。
- M5 正式冻结；后续如实现装备强化、自动分解、第二技能、职业专精、Legendary / Set、Save / Load、Offline 等内容，必须进入新的里程碑 Design Review，不作为 M5 maintenance 顺带扩张。

### M5 Design Review Approved / Final

- 新增 `M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md`，正式定义 M5“境界突破与突破材料闭环”。
- M5 正式闭环为：战斗 / M4 成长 → 当前层 Lv.100 + Cultivation → Breakthrough Evaluation → 玩家主动突破 → 小层消费修为 / 大境界消费修为 + Boss Core → global layer 推进 → Lv.1 / current EXP reset → 永久成长保留 → 下一 encounter 使用新层状态。
- 小层突破与大境界突破同属 M5，但按 M5-01～M5-07 分阶段实现，不一次性扩张为整套高境界系统。
- `global_layer` 冻结为正式境界层映射权威；production / Debug 必须复用同一数据驱动 Realm / Global Layer resolver。
- 突破修为需求正式定义为“实际消费”而不仅是资格门槛；成功后精确扣除本次需求，超额修为保留。
- 突破后只重置当前层 `level / current_exp`；permanent foundation、Profession progression、Equipment / Loadout、Stage progression 等长期成长不得回退。
- Breakthrough Readiness 正式定义为 Level / Cultivation / required materials 完成度的 derived view，不新增持久化准备度资源；`is_eligible == true` 与 readiness 100% 必须等价。
- Boss Core 正式定义为 deterministic stackable progression material，不属于 Equipment Loot，不进入 LootGenerator，不消耗 Combat / Session / Loot RNG。
- Alpha 首轮 Core mapping：Stage 10 / 20 / 30 Boss first progression clear 分别固定提供进入炼体 / 聚气 / 筑基所需 Core；重复击杀已正式通关 Boss 不重复获得，映射必须数据驱动。
- Boss Core grant 作为 M4 Reward Settlement 的 M5 扩展，与 Character / Profession / Gold 等本场奖励保持原子提交；境界突破本身仍是独立玩家操作，不并入 victory settlement。
- ResourceWallet 在 M5 需要通用 stackable materials 与 all-or-nothing resource delta；正式跨资源事务不得通过顺序 `add_gold()` / `add_material()` 或多个 spend 调用模拟原子性。
- active battle 中 eligible 突破只登记幂等 pending intent，不改变当前 CombatState；真正提交前必须重新 Evaluate。
- timer 结束后的固定顺序冻结为：pending breakthrough → 既有 scheduled / fallback / continue-challenge boundary → next encounter preflight；large delta 不得越过突破边界先创建旧状态下一场。
- 正常资格不足仅 gameplay rejection，不进入 technical stop；内部 transaction commit / rollback 一致性错误才阻止下一 encounter，且不得反向撤销此前已合法完成的 battle reward / stage progression。
- 筑基九层为当前 Alpha realm cap，不伪造下一境界、不消费修为或材料。
- M5 明确不实现装备强化、自动分解、闭关、Offline、Save / Load、Boss mechanics、第二技能、职业专精、Legendary Rule Affix、套装等后续系统。
- `DECISIONS.md` 新增 D-025～D-028：突破资源消费、Readiness 派生语义、Boss Core 确定性材料边界、active battle pending breakthrough 安全边界。
- `PROJECT_GDD.md` 升级为 v0.1.4，正式同步突破消费、派生准备度、Boss Core 与 encounter-boundary 规则。
- GitHub tracking Issue #6 `M5: 境界突破与突破材料闭环` 已创建并保持 Open。
- M5 实施拆分冻结为 M5-01 Realm / Breakthrough Data Contract、M5-02 Minor Layer Breakthrough、M5-03 Boss Core Reward + ResourceWallet Materials、M5-04 Major Realm Breakthrough、M5-05 Session Boundary Integration、M5-06 Main UI + Debug、M5-07 Finalization。
- 当前状态：M5 Design Review Approved / Final；runtime 尚未开始实现；下一步为 M5-01。

## M4 v0.1.0 — 2026-08-22

### M4 Completed / Closeout

- M4-01～M4-07 已全部 Review Approved / merged，GitHub Issue #5 已 Closed / completed。
- M4 最终实现 checkpoint：`77956446e39bebb40473f48261e6c8a5f506d2ce`。
- M4 最终测试基线：Godot 4.7.2 / 44 suites / 6878 assertions / 0 failures。
- M4 30 / 30 acceptance PASS；deterministic、10 / 30 / 60 FPS、same-seed、large-delta、snapshot、profession ownership、settlement atomicity、Reward 0 RNG、M3 Loot isolation 与 Main production smoke 均通过。
- M4 正式冻结；后续 M5 只在已批准 Reward / Progression 边界上扩展 Boss Core material grant，不重写 M4 settlement timing、Profession snapshot 或 CombatEngine 职责。

### M4 Design Review Approved / Final

- Alpha playtest 已确认：当前战斗胜利不增加角色经验、修为、金币或职业经验；该现象不是 bug，而是奖励 / 成长系统尚未实现。
- 新增 `M4_REWARD_PROGRESSION_SPEC_V0.1.0.md`，正式定义 M4“战斗奖励与角色成长闭环”。
- M4 正式闭环为：Victory → Character EXP / Cultivation / Gold / Profession EXP → Character / Profession Growth → Foundation / Milestone → UI Feedback → 下一 encounter 使用新成长状态。
- CombatEngine 继续只负责单场战斗，不读取或修改长期奖励 / 成长状态。
- Reward / Progression 必须在当前 encounter 结束、下一 encounter preflight 前同步 settlement；不得在 `Session.advance()` 返回后由 MainController 事后补发，否则 large-delta 下可能让下一场继续使用旧状态。
- Stage materialized reward 继续作为 runtime 基础奖励真相源；M4 增加每关 `profession_exp_reward`，运行时不得重复套用 Normal / Elite / Boss EXP / Gold / Cultivation multiplier。
- Boss first progression clear 在 M4 只落地 Character EXP +100%；暂不实现 Boss Core、First Kill Epic+ Loot 或其他 Boss 首杀特殊奖励。
- Character EXP 支持单笔连续多级升级；每级继续永久沉淀 HP +6、ATK +1.5、DEF +0.45。
- 当前境界层达到 Lv.100 后，剩余 Character EXP 按正式 70% 且 `floor` 转 Cultivation；M4 只累积 Cultivation，不实现境界突破。
- 新增独立 `ResourceWallet` 设计边界，M4 第一版只正式接入 Gold；经济资源不并入 CharacterState。
- Profession EXP 必须归属 encounter 开始时的 profession snapshot；Alpha 只实现 Profession Lv.1～30，Lv.30 后经验不 bank。
- M4 只让当前 StatCalculator 已支持的属性型 Profession milestone 正常从下一 encounter 生效；不借 M4 实现尚未存在的 Fighting Spirit / Hunting Rhythm / Mana Surge Combat runtime。
- Reward / Progression 完全 deterministic，不新增 Reward RNG，不改变 Session / Combat / Loot RNG 序列。
- M3 Equipment Loot 链继续保持独立；Growth Settlement 不合并 LootGenerator / LootInventoryCollector。
- M4 不实现 Save / Load、Offline、境界突破、装备强化、Boss mechanics、Legendary Rule Affix、Profession Combat Passive、自动分解或 Office Mode。
- M4 实施拆分冻结为 M4-01 Reward 数据契约、M4-02 Character Growth、M4-03 Profession Growth + ResourceWallet、M4-04 Reward Settlement、M4-05 Session Integration、M4-06 Main UI、M4-07 Finalization。
- `DECISIONS.md` 新增 D-020～D-024，记录 Reward / Progression 分层、encounter-boundary 同步结算、ResourceWallet、Profession snapshot 归属，以及风险分级验证策略。
- 开发验证改为按风险分级：低风险展示改动只做针对性验证 / 必要 smoke；中风险逻辑执行相关 unit / integration；Session / snapshot / RNG / settlement timing 等高风险边界执行跨系统回归；里程碑 Finalization 再执行完整正式回归。
- 本节记录 M4 Design Review 当时的设计基线；M4 后续已按上方 Closeout 完成实现并正式冻结。

## M3 v0.1.1 — 2026-08-22

### M3-05 / M3-06 checkpoint 与 M3-07 设计基线

- M3-05 属性计算与战斗接入已 Review Approved / merged；实现 checkpoint 为 `b1aef92101adfb615dbb81d6aaef1ffc744be80f`。
- `M3_EQUIPMENT_SPEC_V0.1.1.md` 取代 v0.1.0，成为 M3 当前正式规格。
- M3-06 基础装备 UI + 正式 Main Loot / Inventory runtime 接线已 Review Approved / merged；实现 checkpoint 为 `06a49a51b34b6b7cacd62862611d97c18141fbc8`。
- M3-07 正式补充规格为 `M3_M307_FINALIZATION_SPEC_V0.1.0.md`，Design Review Approved 基线为 `2b4e7095187da0cdbbe337f09208e707bf4e3226`。
- M3-07 Code Review Approved / merged；实现 checkpoint 为 `724bd6880c66353ff9e9c3c6315e450ce80ecbad`。

### M3 Completed — M3-07 Code Review Approved / merged

- 新增独立 DebugEquipmentService：每次请求使用新的独立 GameRNG(seed)，复用正式 EquipmentGenerator 生成 EquipmentInstance，并仅通过 EquipmentInventory public API 写入 live 背包；Debug 不自动装备。
- Debug instance_id 使用可读 monotonic suffix，同时检查 Inventory 与 Loadout，service 重建后仍可避开冲突，整个 ID 路径不消耗 RNG。
- Debug Panel 新增 Template、ItemLevel、Rarity、独立 seed、生成到背包与最近结果/错误区域；选项和等级范围来自 Main 已初始化的正式 Repository / Affix tier 数据。
- EquipmentPanel 八个核心最终属性改为 current → preview（delta）展示，继续直接消费 EquipmentComparisonService 的 current_final_stats / preview_final_stats / stat_deltas。
- active battle 中 equip / swap / unequip 的下一场生效提示绑定当前 battle_serial，只在后续 encounter 已实际开始时清除；一般战斗 snapshot 提示保持独立。
- 新增 1000 个 victory event 的 Loot / Inventory 应用层 soak，覆盖 normal / elite / boss 保证掉落、bridge 单次消费、cursor、重复 process 幂等、非空唯一 instance_id 与 Inventory 精确所有权。
- M3-06 no-op render、selection / scroll、active-battle snapshot、Battle B 更新回归继续通过；未重新引入每帧 ItemList clear / rebuild。
- M3-01～M3-07 已全部 Approved / merged，M3 装备闭环状态更新为 Completed。
- 完整闭环为：自动战斗 → Loot → Inventory → 查看装备 → 完整属性比较 → 手动 equip / swap / unequip → 下一 encounter 应用新装备 → Debug 装备生成 → 最终回归。
- M3 最终基线为 Godot 4.7.2、37 suites、6024 assertions、0 failures；Main Scene headless、Debug Panel / Debug Equipment smoke、10 / 30 / 60 FPS、same-seed replay、large-delta、1000-event Loot / Inventory soak 与 git diff --check 通过。
- 当前下一阶段为人工 Alpha playtest；未开始新的里程碑实现，其正式范围等待 playtest 后另行评审。

### M3-06 Review Approved 实现

- 正式 Main 加载 Loot 配置并持有既有 LootRepository、EquipmentGenerator、EquipmentInventory、EquipmentManager、独立 root Loot seed stream、LootGenerator、SessionLootBridge、LootInventoryCollector 与 EquipmentComparisonService。
- Main 每帧按 BattleSessionController.advance → SessionLootBridge.process → LootInventoryCollector.process → UI refresh 顺序工作；bridge cursor 保证重复 frame 幂等，并在 large delta 中消费全部新增 battle_finished。
- production 装备实例 ID 使用 source Session event sequence、battle serial、stage number 与 drop index 稳定构造，不消费 Session / Combat / Loot RNG。
- 新增纯 EquipmentComparisonService：当前配置和 detached hypothetical replacement 都复用 EquipmentStatAggregator + StatCalculator，BattlePower current / preview 复用既有 CombatMath.battle_power()。
- 新增独立覆盖式 EquipmentPanel，包含背包、装备详情/完整属性比较、正式八槽三栏；打开面板不暂停 Session。
- EquipmentInventory 继续按获得顺序保存；UI 只反转 get_items() 副本并按 instance_id 保持仍有效的选择。
- UI 装备详情读取 EquipmentInstance 已保存 main_stats 与 AffixRepository 正式中文名；equip / swap / unequip 只通过 EquipmentManager。
- active battle 中换装保持当前 CombatState / CombatResult 不变；主界面立即刷新“当前配置战斗力”，面板明确提示从下一场战斗生效。
- Loot bridge、Inventory collector、EquipmentManager 与 comparison 错误进入 Main / Panel 可见诊断，不扩张 CombatEngine 或 Session technical-stop 语义。
- 当前回归基线为 Godot 4.7.2、35 suites、5873 assertions、0 failures；Main Scene headless smoke、10 / 30 / 60 FPS、same-seed replay 与 large-delta 测试通过。

### M3-06 范围边界

- 未修改 Balance JSON 数值、CombatMath.battle_power()、CharacterState 所有权或 M3-04 / M3-05 已批准领域边界。
- 未实现自动装备、自动推荐、装备评分、分解、容量/overflow、强化、宝石、洗练、套装、Legendary Rule Affix、Boss 首杀特殊掉落、Legendary pity 或 Elite quality upward reroll。

## v0.1.3 — 2026-08-20

### M2 完成 — 2026-08-21

- 完成无 UI 依赖、可单元测试的 BattleSessionController / BattleSessionState，以及独立 Session RNG、每场 combat RNG、pre-flight / start-attempt seed 语义和跨 battle CombatEvent envelope bridge。
- 完成连续自动战斗、首次通关、已通关关卡重复刷取、0.5 秒 intermission、5 秒 revive、Boss 三连败 fallback、encounter-boundary continue challenge、Stage 50 completion 与 timeout technical stop。
- 完成 1280 × 720 正式 Main Scene、最小简体中文 UI、实时 HP / Stage / Session / 战斗统计显示和增量 Combat log。
- 完成 normal / elite 当前场 snapshot 不变且下一场生效的职业切换；进行中的 Boss battle 继续禁止切换。
- 完成 DebugCharacterBuilder、Debug Panel、Debug Set Stage、固定 live Session Seed，以及调用正式 CombatEngine 且与 live state / RNG 隔离的 100 / 1000 Batch Simulation。
- 完成 Session 10 / 30 / 60 FPS independence、same-seed replay、Pause / Resume、leftover delta、t=0 连续战斗、跨场 bridge 与两类 technical stop 稳定性测试。
- 最终基线为 Godot 4.7.2、20 suites、4157 assertions、0 failures；headless editor/import、Main Scene headless 与 Windows Main Scene smoke 全部通过。
- M2-00～M2-09 与各轮 Code Review 已完成并 Approved；M2 正式冻结，下一阶段为尚未开始的 M3 装备闭环设计与实现。

### 新增
- 新增 `M2_VERTICAL_SLICE_SPEC_V0.1.3.md`，作为首个 Windows / Godot 功能性可玩竖切的正式设计基线。
- 新增 `M2_IMPLEMENTATION_PLAN_V0.1.3.md`，将 M2 拆分为 M2-00～M2-09 的配置、Session、UI、Debug、测试和 smoke 任务。
- 确定在 CombatEngine 之上新增可单元测试的 BattleSessionController / BattleSessionState；CombatEngine 继续永远只负责单场战斗。
- 确定 Session 使用独立模拟时间与 `advance(delta)`，跨 battle / intermission / revive 边界必须继续消费 leftover delta。
- 确定连续胜利之间使用正 encounter transition，M2 首轮正式值为 0.5 秒，避免 t=0 瞬杀形成零时间连续战斗循环。
- 确定 5 秒 revive、同一 Boss 连败 3 次后退回 highest stable normal、fallback 后稳定重复刷取及 encounter-boundary continue challenge 规则。
- 确定首次连续通关才提高 highest cleared；已通关关卡胜利继续原 Stage；Stage 50 完成后不创建 Stage 51。
- 确定 Session RNG 与每场 combat RNG 分离；pre-flight 不消耗 seed，每个通过 pre-flight 的 start attempt 恰好分配一个不回滚、不复用的 battle seed。
- 确定 CombatEngine 增加按 sequence 的单场 CombatEvent 增量读取接口，同时保留原 `get_events()`；BattleSessionController 负责跨场 drain 与稳定 envelope bridge。
- 确定 CombatResult 增加 `termination_reason`；任何 timeout 在 Session 中都是 technical stop，不计玩家 defeat，不推动 Boss 连败、fallback、复活或关卡进度。
- 确定 profession 在 normal / elite battle 中允许切换但只从下一场 snapshot 生效，进行中的 Boss battle 禁止切换。
- 确定 Pause / Resume 冻结 CombatEngine、Session timer、session_time、RNG 与进度。
- 确定 M2 最小简体中文 Main Scene、增量 Combat log、内部英文 ID / 中文显示名分离与 t=0“瞬杀”显示规则。
- 确定仅 Debug build 可见的 DebugCharacterBuilder / Debug Panel；global layer 为权威并派生 realm / minor layer，active battle 禁止 Debug Set Stage；batch simulation 不污染 live state。
- 增加 Session 10/30/60 FPS independence、leftover delta、t=0 跨场事件安全、seed pre-flight、timeout、Boss fallback、pending continue challenge、profession snapshot、pause 和 Debug isolation 验收 fixtures。

### M2 Design Review 修正
- R1：MainController 不再维护可被替换 Engine 的 cursor。Controller 在每次 Engine 推进后及释放前 drain CombatEvent，以 battle serial / stage / seed / combat sequence envelope 写入 Session 级 queue；一次大 delta 跨多场仍不得丢事件。
- R2：active battle 内 current stage 必须与 encounter snapshot 一致。continue challenge 只登记 pending target，在当前 fallback battle 及 intermission / revive 完成后的下一 encounter 边界应用；重复点击幂等。
- R2：Debug Set Stage 正式选择方案 A，仅无 active battle 时允许；active battle 中返回 false，不修改 Stage、snapshot 或 pending request。
- R3：Encounter 创建拆为无 RNG pre-flight 与 seed allocation / start attempt。Pre-flight failure 消耗 0 seed；start rejection 保留已经消费的 1 个 seed，不回滚、不复用，battle serial 只在 start 被接受后增加。
- Session event history 在 M2 可暂存用于测试，但 UI 必须增量消费；长期 soak / 后续里程碑前需要 bounded 或流式策略。
- DebugCharacterBuilder 不接受 global layer / major realm / minor layer 冲突三元组；以 global layer 为唯一权威，通过 Progression 配置派生其余字段。

### 范围调整
- M2 不结算角色经验、职业经验、金币、修为或战斗奖励，不实现 Loot、装备、存档、离线收益、正式 Boss mechanics、第二技能、职业战斗被动、传奇词条、正式办公模式、复杂动画或角色立绘。
- `IMPLEMENTATION_PLAN_V0.1.1.md` 的 M2 内容保留为历史草案；与 v0.1.3 正式规格冲突时，以新规格为准。
- 当前 CharacterState 的 level / exp / cultivation 可以显示或由 Debug 修改，但普通 M2 战斗不发放这些资源。

### 备注
- GDD 结构版本升级为 v0.1.3；Balance 数值基线保持 `BALANCE_V0.1.1.md` / shared `balance_version = 0.1.1`，未修改 M1 战斗公式或正式成长数值。
- 0.5 秒 encounter transition 是 M2 session runtime 初始规则，后续允许根据试玩调整；任何调整必须同步设计 / 平衡变更日志。
- `boss_bottleneck_hint_seconds = 180` 只显示 Build 瓶颈提示；M1 600 秒 CombatEngine timeout 仍是技术安全上限。

## v0.1.2 — 2026-08-19

### 新增
- 新增 `M1_COMBAT_SPEC_V0.1.2.md`，作为 M1 敌人与单场自动战斗的正式设计基线。
- 确定 CombatEngine 采用事件驱动模拟时间轴，同时支持 `advance(delta)` 与 `run_to_completion()`。
- 确定 10 / 30 / 60 FPS 与快速模拟在同 seed、同输入下必须得到一致战斗结果和规范化事件序列。
- 确定战斗开始时对角色和敌人做独立属性快照；战斗进行中的外部升级、切职业或装备变化从下一场开始生效。
- 确定 CombatEngine 只负责单场战斗；奖励、掉落、自动推关、Boss 首杀、连败和 5 秒复活均由更高层系统负责。
- 确定 M1 敌人默认 APS 为 1.0/s，来自运行时配置；敌人暂不暴击、无穿透、无主动技能。
- 确定普通攻击第一发发生在 `1 / APS`，而不是 t=0；M1 第一主动技能在 t=0 Ready 并自动释放。
- 确定技能与普通攻击使用独立计时器，技能释放不推迟普通攻击。
- 确定 M1 三职业第一主动技能运行规则：战士重斩、游侠连射、法师火球术与灼烧。
- 明确火球直接伤害可暴击；灼烧不可暴击，每秒 25% 快照 ATK、持续 4 秒，并使用技能/灼烧倍率。
- 确定同源灼烧重复施加时刷新持续时间并更新来源快照，但不重置已有下一次 Tick 节奏。
- 确定同时间戳优先级：DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期。
- 确定每个 damage packet 后立即检查死亡；死亡后同时间戳未执行事件取消，不做双方同时死亡批量结算。
- 确定伤害与 HP 运行时使用浮点，DPS 使用 effective damage，不计 overkill。
- 明确 `duration_seconds <= time_epsilon` 的瞬杀场景使用 `average_dps = 0.0` 作为平均 DPS 无可定义的 sentinel；未来 UI 应显示“瞬杀”，而不是把它解释为真实的 0 DPS。
- 确定 CombatEvent / CombatResult 的最低字段与统计口径。
- 确定所有战斗随机通过可注入 GameRNG/seed；未来战斗、掉落、词条使用独立随机流。
- 增加 600 秒单场技术 timeout，避免异常配置造成无限循环。
- 增加 M1 CLI 战斗 Demo 要求，允许在无 UI 状态下查看实际战斗事件和结果。
- 增加 Golden Mini Battle、FPS Independence、RNG、技能、快照隔离、Timeout 等 M1 验收测试。

### 范围调整
- M1 不实现自动推关、连续刷怪、5 秒复活、奖励结算、掉落、UI、Boss 特殊机制、第二技能和职业战斗被动。
- 上述内容继续保留在 M2 或后续系统中，避免 CombatEngine 扩张为 God Object。

### 备注
- v0.1.2 是战斗运行时设计版本；现有数值包仍以 `BALANCE_V0.1.1.md` 为正式数值基线。
- `combat_runtime.json` 与 `skills.json` 在 M1 中继续使用当前 shared balance version 0.1.1；设计文档版本与 Balance 数据版本不是同一概念。

## v0.1.1 — 2026-08-19

### 新增
- 新增 `BALANCE_V0.1.1.md`，作为 Alpha v0.1 第一轮正式数值基线。
- 增加角色等级经验的境界层倍率：`1.65^(GlobalLayer - 1)`，避免高阶境界快速刷满 100 级。
- 确定角色每次升级永久获得 HP +6、ATK +1.5、DEF +0.45，并在境界层突破后沉淀为永久根基。
- 确定角色等级与职业属性成长解耦；职业改为提供即时属性修正、技能、被动和 Build 风格。
- 确定首版职业 Lv.1～30 的经验曲线及 Lv.10/20/30 里程碑。
- 确定小境界层修为需求曲线与前三次大境界突破修为需求。
- 确定关卡经验、金币、职业经验、修为收益公式。
- 补齐 1～50 关首轮实际 HP、ATK、DEF、经验、金币、修为和装备等级表。
- 确定普通怪 20% 装备掉落，精英保证 2 件，Boss 保证 4 件。
- 确定装备品质主属性倍率和 8 个槽位基础主属性。
- 确定 ItemLevel 1～54 的 T1～T5 词条数值范围。
- 槽位强化新增装备精华成本及装备分解精华收益。
- 确定 15 分钟、1 小时、5 小时、20 小时、25～40 小时、80～120 小时的首轮战斗力/进度目标。
- 要求开发构建提供等级、境界、关卡、装备、离线模拟和战斗统计调试入口。

### 调整
- v0.1.0 中“职业决定角色每级基础属性成长”的规则被 v0.1.1 替代，以避免境界重置变弱和切职业刷永久属性的问题。
- 50 关定位明确为前期 Alpha 验证世界，不代表游戏长期内容终点。
- 按正式怪物、奖励和敌人类型倍率公式重新生成 1～50 关初始基线，修正原表与公式不一致的数据；当前 `stages.json` 作为运行时真相源，未来人工逐关 tuning 必须记录到设计/平衡变更日志。
- 修正 50 关表中精英和 Boss 的装备等级范围：精英使用 `Stage + random(-1, +3)`，Boss 使用 `Stage + random(0, +4)`。
- 明确 BattlePower 132 是不含职业即时修正的 profession-neutral 单元测试基准。
- 将 GlobalLayer 2 / 3 的 Lv.1→Lv.100 精确累计经验修正为 12,259,041 / 20,227,449。
- 将 T5 词缀覆盖范围从 ItemLevel 41～50 扩展到 41～54；51～54 作为精英/Boss 超前掉落，不新增 T6。
- 正式确定职业修正顺序：先应用 `base_modifiers`，再按等级递增应用已解锁 milestone；同一 milestone 内按配置数组顺序执行，`add` 做加法、`multiply` 做独立乘法，因此法师 Lv.10 技能伤害倍率为 1.2075。
- 将 EffectiveHP 改为 `HP / (1 - DamageReduction)`，并与正式 80% 伤害减免上限共用同一规则；HP=100、DEF=1000 时 EffectiveHP 为 500。
- 清理 `PROJECT_GDD.md` 中职业决定永久属性成长及所有装备统一 Stage ±2 等已被 v0.1.1 替代的旧规则。
- Balance Validator 改为验证 Schema、跨配置引用及数据合法性；v0.1.1 的 50 关、8 槽、3 职业、15 词缀等精确内容量仅作为测试基线，不再硬编码于生产校验器。

### 备注
- v0.1.1 数值为首轮平衡目标，必须通过实际试玩继续校准。
- 当前结构目标仍然是半年到一年以上长线养成，不以 Alpha 内容量代表正式版生命周期。

## v0.1.0 — 2026-08-19

### 新增
- 建立项目 GDD、变更日志和决策记录。
- 确定 Windows + 简体中文 + 低美术成本 + 单机优先。
- 确定核心体验为自动战斗、装备 Build、职业成长、等级/修炼、战斗力增长。
- 确定 Alpha v0.1 核心闭环。
- 确定基础属性、伤害、防御、暴击、攻速、技能急速公式。
- 确定战斗力为参考评分，不作为实际战斗唯一判断。
- 确定“等级 Lv.1～100 + 境界层”的双成长结构。
- 确定首版 4 个大境界：凡体、炼体、聚气、筑基。
- 确定首版 3 个职业：战士、游侠、法师。
- 确定 8 个装备槽和 4 个装备品质。
- 确定普通词条、Build 词条和首批 8 个传奇规则词条。
- 确定装备强化采用“槽位永久强化”，换装不损失强化投入。
- 确定 5 个区域、50 个首版关卡。
- 确定普通怪、精英和 Boss 的首轮数值公式。
- 确定 5 个 Boss 的首版机制方向。
- 确定 7 天完整离线收益。
- 确定离线不首次击败 Boss。
- 确定办公模式、低帧率与静态 UI 模式。
- 确定版本化本地存档。
- 确定长线设计红线：无几天毕业、无唯一毕业装、新系统不整体废弃旧系统。
- 将 GitHub 仓库 `xuebaoabo/moyu-rpg` 设为项目正式真相源。

### 备注
- 所有数值均为 Alpha 首轮测试基线，后续允许平衡调整。
- 核心结构性规则的变更必须同步写入 `DECISIONS.md`。
