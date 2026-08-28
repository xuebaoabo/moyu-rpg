# Project Status

## 当前阶段

- 项目：摸鱼修炼录 / Moyu RPG
- 当前里程碑：M11 — 修炼、功法与长期 Build 扩展
- 当前阶段：M11 Batch E — Implementation Complete / Human Acceptance + Independent Review #2 Pending
- 状态：M0～M10 Completed / Approved；M11 Design Frozen；Batch A Completed / Approved；Batch B Completed / Accepted；Batch C Completed / Accepted；Batch D Completed / Accepted；Batch E implementation complete，等待人工验收与 Independent Review #2
- 正式规格：`docs/M11_CULTIVATION_BUILD_SPEC_V0.1.0.md`
- GitHub Issue：#13 `M11: 修炼、功法与长期 Build 扩展` Open；#12 `M10: Boss 特殊机制与阶段挑战闭环` Closed / Completed
- 完成状态：M10-05 Completed / Approved；M10 overall Completed / Approved；M11 Batch A Completed / Approved，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；M11 Batch B Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review PASS，Human Acceptance PASS；M11 Batch C Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS；M11 Batch D Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`
- GDD 当前结构基线：v0.2.0
- 数值基线：既有 `docs/BALANCE_V0.1.1.md` + M11 正式规格第 6～9 节；当前 data bundle `0.2.0`
- M8 架构 / 产品决策：`docs/DECISIONS.md` D-033～D-037
- M10 Boss mechanic 架构决策：`docs/DECISIONS.md` D-038
- M11 修炼 / Save v3 / 职业能力 / Legendary Rule 架构决策：`docs/DECISIONS.md` D-039～D-043
- M10-01 final checkpoint：`f3212c952057d713e85d70f42bc19e66dbb56732`；Independent Re-review Approved
- M10-02 final checkpoint：`d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved
- M10-03 final checkpoint：`b65180f9a4c95a5e2af54b12960d297565d4dcb2`；Independent Review Approved
- M10-04 final checkpoint：`da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved
- M10 Final Validation checkpoint：`98a9c42dff34a28961f2c4d89a9d0d762a288af8`；M10-05 / M10 overall Completed / Approved
- M9 Final Validation checkpoint：`a6219c4b843f880371e8512b591e02b10fd3ea5d`
- M8 正式规格基线 checkpoint：`1cbf9237a237cb785f1ead83ecd4b232c041c82c`
- M5 最终实现 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`
- M5 最终完整测试基线：Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures
- M6-01 checkpoint：`8475f378292adb48e4ab6094a9b9b924a9b4e8a2`
- M6-01 风险匹配验证：14 suites / 2323 assertions / 0 failures；补充 Repository / EquipmentGenerator 复跑 352 assertions / 0 failures
- M6-02 主实现 checkpoint：`da99820a80e13e49b5bcebffca21c0f81e474c6a`
- M6-02 Review 修复 checkpoint：`3e624dc758eb2040a33c1074fa2138338b1a3449`
- M6-02 风险匹配验证：10 suites / 2043 assertions / 0 failures；Review 修复复跑 4 suites / 410 assertions / 0 failures
- M6-03 checkpoint：`8f8fe69f1f42d3980d408018074f651991b04716`
- M6-03 风险匹配验证：5 suites / 364 assertions / 0 failures
- M6-04 checkpoint：`32c75bb3ca3de965e3d051f7054285aafb6f8ebd`
- M6-04 风险匹配验证：16 suites / 3511 assertions / 0 failures；10 / 30 / 60 FPS、same-seed、large-delta、M4 Reward / M5 Breakthrough Session 与 Main initialization PASS
- M6-05 checkpoint：`37379ae9eb76da8fa0d1942ca2b3a62f70f10129`
- M6-05 风险匹配验证：14 suites / 1502 assertions / 0 failures；Safe Common policy、settings / feature gate、newly-collected pipeline、Salvage failure、same-seed / Loot / Session RNG isolation 与 Main production smoke PASS
- M6-06 主 checkpoint：`5eae941b959a219f65d3301de45a544d89baee2e`
- M6-06 Review fix checkpoint：`e5f7496ce2307ca151566c20a5be9287b090dceb`
- M6-07 Finalization 当前验证：Godot 4.7.2 / 57 suites / 9240 assertions / 0 failures；50 / 50 formal acceptance、rarity visual addendum、10 / 30 / 60 FPS、same-seed、large-delta、RNG isolation、1000-victory Loot soak + 200-batch / 600-item M6 Salvage ownership soak 与 Main production smoke 均 PASS
- M6 正式最低 acceptance：基础规格 50 项 + rarity visual addendum 验证要求
- M7 设计基线 checkpoint：`705e43893b1e0978324dec94e517e2ba205aa7ce`
- M7-01 主实现 checkpoint：`dff2cc842d38ad296f8219181b9feb49a76d6390`
- M7-01 Review 修复 / 最终 checkpoint：`5b5eb76e191d0fe1a6669c5310c5f6d6d7c061db`
- M7-01 最终风险匹配验证：Godot 4.7.2 / 12 suites / 1162 assertions / 0 failures
- M7-02 主实现 checkpoint：`f5b0ff98038e5eb176b5edf2c4f9e946296df118`
- M7-02 Review 修复 / 最终 checkpoint：`67c06ac88e4ec36d99bfd53cf1acc0e78282f132`
- M7-02 最终定向验证：Godot 4.7.2 / 3 suites / 335 assertions / 0 failures
- M7-03 主实现 checkpoint：`89e0fb41316108df55d958d842c3278b2142bd48`
- M7-03 Review 修复 / 最终 checkpoint：`7d765d3a6f4f59b145b50d01c8516bb3bd67fa35`
- M7-03 最终风险匹配验证：Godot 4.7.2 / 5 suites / 1311 assertions / 0 failures
- M7-04 implementation / Finalization checkpoint：`4e21b2d5612717ed30ff04b11edf35a5d0f8c708`
- M7 Finalization 最终验证：Godot 4.7.2 / 54 suites / 6896 assertions / 0 failures；M7 Save / Offline / UI acceptance 10 / 1529、M0～M6 筛选后的普通 functional / integration regression 44 / 5367，Production Main headless smoke PASS
- M8-01 当前验证：Godot 4.7.2 / 58 suites / 7049 assertions / 0 failures；M8-01 targeted 4 / 149、M7 Save / Offline / UI acceptance 10 / 1532、M0～M6 普通 functional / integration regression 44 / 5368
- M8-02A implementation checkpoint：`421c5eaea9b20278c68ec21c6059fe0bb0a0b323`
- M8-02A 当前验证：Godot 4.7.2 / 9 suites / 2428 assertions / 0 failures；M8-02A targeted 1 / 137、Session routing / Boss fallback / determinism 4 / 2142、M8-01 Save targeted 4 / 149
- M8-02B 当前验证：Godot 4.7.2；M8-02B targeted 1 suite / 240 assertions / 0 failures；相关 regression 10 suites / 2642 assertions / 0 failures；ordinary full regression 60 suites / 7426 assertions / 0 failures（M8 acceptance 6 / 526、M7 acceptance 10 / 1532、M0～M6 functional / integration 44 / 5368）；未运行 M8-07 soak / FPS matrix
- M8-02B Code Review Fix 当前验证：M8-02B targeted 1 suite / 291 assertions / 0 failures；M8-02A targeted 1 / 137；Session routing / Boss / breakthrough / determinism 4 / 2142；相关合计 5 suites / 2279 assertions / 0 failures。未扩大验证范围，未重复运行 ordinary full regression
- M8-03 implementation checkpoint：`700c30ed4ec8ab259664a03cdc4a8d3953808bb7`
- M8-03 最终验证：Godot 4.7.2；targeted 1 suite / 74 assertions / 0 failures；OfflineService / Main Offline startup、rollback、duplicate prevention / v1→v2 migration related regression 3 suites / 359 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-07 soak 或 FPS matrix
- M8-04 implementation checkpoint：`b1d1f286f5361889ce5f59a45ac15826c5a06cf5`
- M8-04 Code Review Fix checkpoint：`4a32173122aab1b718854459b2fb77cc43295d99`
- M8-04 最终验证：Godot 4.7.2；初始实现 targeted 1 suite / 67 assertions / 0 failures、related regression 4 suites / 902 assertions / 0 failures；Code Review Fix targeted 1 suite / 96 assertions / 0 failures、related regression 2 suites / 397 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-07 soak 或 FPS matrix
- M8-06B implementation checkpoint：`fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`
- M8-06B Code Review Fix checkpoint：`f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`
- M8-06B Code Review Fix 验证：targeted 1 suite / 143 assertions / 0 failures；Main UI 与 M8-06A Office UI directly related regression 2 suites / 398 assertions / 0 failures；未发现跨系统影响，未扩大到 BattleSession determinism、M6 Auto Salvage、M8-05、ordinary full regression 或任何 M8-07 验证
- M8-07 Finalization 验证：Godot 4.7.2；M8 final acceptance 13 suites / 2696 assertions / 0 failures；M8 ordinary functional / integration regression 49 suites / 6360 assertions / 0 failures；Production Main final smoke PASS（35 assertions / 0 failures）
- M8-07 Finalization checkpoint：`410cf159e6c130e1f44e08939ef664dfa7918c31`；Independent Final Review：Approved；未要求 production runtime fix、第二次 Finalization Fix、additional ordinary regression 或 historical heavy soak
- Post-M8 UI Hotfix 根因：正式 1280×720 下 Normal RootVBox combined minimum 为 `1090×876`，含 MainMargin 后为 `1126×904`，超过 viewport；FarmingPanel / ControlsPanel 与底部操作因此越界
- Post-M8 UI Hotfix 布局结果：删除冗余 Main Title；MainMargin 上下 14→8、RootVBox separation 10→6；CombatLog minimum 250→120 且保留 vertical expand/fill；Farming targets 合并为一行 `FarmingSummary`；仅小幅压缩 Player / Stats / Farming 纯 spacing
- Post-M8 UI Hotfix 最终测量：representative Fake Main RootVBox `1090×667`、MainMargin `1126×683`；正式 Production Main 在 1280×720 为 RootVBox `1090×696`、MainMargin `1126×712`，ControlsPanel bottom 712；1280×800 / 1920×1080 的 Content / CombatLog 继续自然扩展
- Post-M8 UI Hotfix 验证：targeted 1 suite / 126 assertions / 0 failures；Main UI full regression + M8-06A Office UI directly related regression 2 suites / 398 assertions / 0 failures；正式 Main isolated runtime layout check PASS。未扩大到 M8 final acceptance、ordinary regression、Production Main final smoke、Save / Offline / determinism 或 historical soak
- Independent Review Changes Requested：第一版 steady-state Production Main 的 MainMargin 为 712，只有约 8px 余量；原 targeted 未覆盖 FarmingHint、ProfessionChangeHint、BottleneckHint、Normal Static major event 或 runtime feedback，提示出现后实测 MainMargin 为 740 / 741、ControlsPanel bottom 722 / 722.5，重新溢出 720p
- Code Review Fix 仅继续压缩纯 spacing：PresentationMargin top/bottom 7→4、ControlsMargin 8→5、PlayerVBox / PlayerGrid separation 3→2、BattleMargin top/bottom 12→8、StatsGrid v_separation 8→7；CombatLog minimum 保持 120 并保留 vertical expand/fill，第一版 Hotfix 结构与全部 feedback 语义不变
- Code Review Fix 动态几何：FarmingHint RootVBox/MainMargin `1090×702 / 1126×718`；ProfessionChangeHint、BottleneckHint、Normal Static major event、RuntimeError 均为 `1090×703 / 1126×719`；ControlsPanel bottom 均为 712。正式 Production Main steady-state 为 `1090×674 / 1126×690`，正式职业切换提示为 `1090×703 / 1126×719`
- Code Review Fix 验证：targeted 1 suite / 353 assertions / 0 failures；directly related regression 2 suites / 398 assertions / 0 failures；正式 Production Main 1280×720 default / profession hint 与 1280×800 / 1920×1080 expand isolated runtime check PASS。未修改 `main_controller.gd` 或 gameplay/runtime semantics，未扩大验证范围
- Post-M8 UI Hotfix final：implementation checkpoint `1c0b41f28a077ab86ea575c4a0b67375b212f26a`；Code Review Fix checkpoint `a87a5e2a3d9b37ce3852f1be6277bac68777d2a9`；Independent re-review **Approved**；Issue #10 Closed / Completed。
- M9-01 新增独立、UI 无关的 `EquipmentEvaluationService` / `EquipmentEvaluationResult`，消费既有 detached `EquipmentComparisonService` preview、正式 `CombatMath` 与 `SkillRepository` primary skill / burn status；不真实换装，不接触 EquipmentPanel、Save、Auto Salvage 或 recommendation classifier。
- M9-01 GeneralOutputIndex 输出 Basic / Direct Primary Skill / Burn steady-state / Penetration breakdown。APS、CRIT、HASTE、PEN、BattlePower 与 EHP 均复用正式 CombatMath 语义；Warrior / Ranger / Mage 的 coefficient、hit_count、cooldown 与 burn source 均来自 `skills.json` / SkillRepository，不按 profession id 硬编码公式分支。
- M9-01 Build trait 输出 current / preview、absolute delta、multiplier relative delta 与 runtime relevance；Crit Heal 保留独立 absolute delta。Boss / Full HP / Low HP / Crit Heal 不进入 GeneralOutputIndex，Crit Heal 不进入 EHP。异常非空槽零基线返回 null percent sentinel + stable error；空槽保留 sentinel 与填槽 metadata 供 M9-02 优先处理。
- M9-01 新增最小 `equipment_evaluation.json` policy 数据与 BalanceRepository / BalanceValidator 接线；2 / 5 / 8 / 10 / 15% 与 Crit Heal 0.0025 只集中保存，M9-01 不执行四档分类。
- M9-01 验证：targeted 3 suites / 971 assertions / 0 failures；Equipment Comparison / Aggregator / StatCalculator / CombatMath / SkillRepository / combat effects directly related regression 7 suites / 464 assertions / 0 failures。未运行 M8 Finalization、historical soak、完整 FPS matrix 或普通全量回归。
- M9-02 新增纯 `EquipmentRecommendationClassifier` / `EquipmentRecommendationResult`，只消费 M9-01 `EquipmentEvaluationResult` 与正式 `equipment_evaluation` policy。固定按空槽 → Strong → Build Candidate → Clear Downgrade → Sidegrade 分类，并返回稳定、去重的结构化 reason codes；invalid evaluation 不伪造四档结论。
- M9-02 Build trait 只使用 M9-01 的 `preview_relevant`：Basic / Skill / Burn 使用 Strong 阈值，Boss / Full HP / Low HP 使用 Conditional Build 阈值，Crit Heal 使用 absolute delta。Classifier 不重算 FinalCombatStats、BattlePower、GeneralOutputIndex 或 EHP，不接触 UI、Save、ownership mutation 或 RNG。
- M9-02 验证：targeted 1 suite / 117 assertions / 0 failures；M9-01 Evaluation + equipment evaluation balance config / validator 直接回归 3 suites / 971 assertions / 0 failures。真实 Comparison → Evaluation → Classification 用例确认 BattlePower 下降但职业相关 Basic Attack trait +13% 时仍为 Build Candidate。按 D-024 未扩大到 M8 Finalization、historical soak、完整 FPS matrix 或普通全量回归。
- M9-03：Completed / Approved；final approved checkpoint `4bcd74960ce1eba830e3f8aaec5a7bccfc32e559`。Equipment Decision UI、常驻品质一键分解与 recommendation read-only 边界已收口。
- M9-04：Completed / Approved；M9 Final Validation checkpoint `a6219c4b843f880371e8512b591e02b10fd3ea5d`。Save v2 recommendation re-derive、one-click salvage integration、RNG / ownership / schema 边界已完成最终验收。
- M9 overall：Completed / Approved；GitHub Issue #11 Closed / Completed。
- M10-01 实现验证：Godot 4.7.2；targeted + directly-related 6 suites / 1870 assertions / 0 failures；因 EnemyFactory 新 dependency 对既有 Boss route 构成真实跨系统风险，补跑 Session routing / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures；Godot headless editor production script parse PASS。未运行 M8 / M9 Finalization、historical soak 或无关 UI tests。
- M10-01 Independent Review Fix：补齐 `tools/m1_battle_demo.gd` 与五个 Boss-capable 历史 Session fixture 的正式 `BossMechanicRepository` dependency wiring；demo Stage 1 / Stage 10 均正常完成旧 CombatEngine battle，M10-01 targeted 6 suites / 1870 assertions / 0 failures，direct-caller regression 4 suites + M8-07 gameplay subset / 684 assertions / 0 failures。`combat_runtime.json` 五级 priority 与 CombatEngine behavior 未修改。
- M10-01：Completed / Approved；final checkpoint `f3212c952057d713e85d70f42bc19e66dbb56732`；Independent Re-review Approved。
- M10-02 实现验证：Godot 4.7.2；M10-02 targeted + directly-related 5 suites / 1487 assertions / 0 failures；Session progression / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures；M8-02B Boss routing targeted 1 suite / 291 assertions / 0 failures；Godot headless editor production script parse PASS。未运行 M8 / M9 Finalization、historical soak、Equipment UI、Save / Offline full matrix。
- M10-02：Completed / Approved；final checkpoint `d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved。
- M10-03 实现验证：Godot 4.7.2；M10-03 targeted + directly-related 5 suites / 948 assertions / 0 failures；M10-02 repository / validator regression 5 suites / 1486 assertions / 0 failures；Session progression / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures；M8-02B Boss routing 1 suite / 291 assertions / 0 failures；Godot headless editor production script parse PASS。未运行 M8 / M9 Finalization、historical soak、Equipment UI、Save / Offline full matrix。
- M10-04：Completed / Approved；final checkpoint `da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved。
- M10-05 Final Validation：新增正式五 Boss integration fingerprint、同 Engine / Session encounter reset、Boss retry / fallback / challenge return、Stage 50 completion / terminal repeat、RNG isolation、Normal / Elite、Save v2、Offline 与真实 CombatEvent → Formatter 验收。`tests/m10_05_test_runner.gd` 为 10 suites / 1722 assertions / 0 failures；Godot 4.7.2 headless editor production parse 与隔离 Production Main smoke 35 assertions / 0 failures 均 PASS。未修改 production code、balance、scene、Save schema、Offline semantics 或 M10 Spec。
- M11 Batch A：新增正式 cultivation / alchemy data contract、独立 CultivationDomainState / CollectionState、11-material ResourceWallet、Equipment Legendary Rule / lock 长期事实、两项 gameplay settings 与 strict Save v3。历史 v1 / v2 validator 固定使用 legacy 4-resource schema；v1→v2→v3 与 v2→v3 均为定向 migration，旧 Legendary 使用 UTF-8 FNV-1a 32-bit 确定 Rule。Independent Review #1 两项 finding 已修复：Rule discovery 移至共享正式 Inventory acquisition boundary，永久丹 Save cap 改为逐丹读取 alchemy config。Batch A 已 Completed / Approved，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`。
- M11 Batch B：持续在线修炼、同一 Offline elapsed 洞府结算、功法 / 灵根 / 聚灵阵 / 传承装配、药园 / 炼丹 / 丹药事务、Cultivation contribution、encounter-start profession EXP multiplier snapshot 与 DebugPanel 人工验收桥已落地。Batch B targeted + 直接相关回归为 17 suites / 7743 assertions / 0 failures；现已 Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review PASS，Human Acceptance PASS。
- M11 Batch C：三职业均已扩展为 FeatureUnlockResolver 控制的 primary + secondary；CombatEngine 使用独立 cooldown、正式 player_effect priority、职业被动 runtime 与 encounter-start snapshot，Online / Offline representative combat 共用同一套规则。M9 Evaluation / Recommendation 增加只读、确定性的 `profession_passive_synergy` / `secondary_skill_synergy` reason，不改既有数值分类。现已 Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS。
- M11 Batch D：Legendary active-set、8 条 Rule Combat Runtime 与高级装备管理均已实现。任意品质可手动 lock / unlock，locked item 在单件、品质批量与 Auto Salvage 路径均受硬保护；Rare clear-downgrade 只处理正式 acquisition handoff 中 unlocked、valid 且分类明确为 `clear_downgrade` 的新掉落，Epic / Legendary 永不自动分解。Legendary Evaluation 可解释 sealed / active、duplicate 与同名 Rule 不叠加。Batch D 已 Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`。
- M11 Batch E：Main 常驻修炼摘要、正式三页洞府、职业被动 / 双技能 / battle-local stack / buff / debuff 展示、Legendary Rule 图鉴与装备管理最终入口已接入既有 production state / service。1280×720 Main 与 Cave modal 均有明确 layout smoke；Batch E targeted 为 8 suites / 775 assertions / 0 failures，Post-M8 responsive UI 477 assertions 与 Equipment UI 432 assertions 均 PASS。当前为 Implementation Complete / Human Acceptance + Independent Review #2 Pending；Issue #13 保持 Open。

## 已完成里程碑

- M0：Completed / Approved / merged
- M1：Completed / Approved / merged
- M2：Completed / Approved / Frozen
- M3：Completed / Approved / merged
- M4：Completed / Approved / merged
- M5：Completed / Approved / merged
- M6：Completed / Approved / merged
- M7：Completed / Approved / merged
- M8：Completed / Approved
- M9：Completed / Approved
- M10：Completed / Approved

### M4 最终完成状态

- M4-01 — Reward 数据契约：Review Approved / merged
  - checkpoint：`b5c054be303675e2d453460d7907a6c52230e327`
  - 38 suites / 6178 assertions / 0 failures
- M4-02 — Character Growth：Review Approved / merged
  - checkpoint：`204d5e27da4d04dd3fe9ef79f52cc726b96de0a7`
  - Character EXP / multi-level / Foundation / Lv.maximum overflow → Cultivation
  - 39 suites / 6335 assertions / 0 failures
- M4-03 — Profession Growth + ResourceWallet：Review Approved / merged
  - checkpoint：`1fc1dd9b22aef0e14e42eaef3c1bedd2f8c9460e`
  - Profession EXP / multi-level / Lv.30 cap / milestone / ResourceWallet
  - 41 suites / 6470 assertions / 0 failures
- M4-04 — Reward Settlement：Review Approved / merged
  - checkpoint：`15d171d7e1d330d1825d7e946d73312ca11975e8`
  - BattleRewardResolver / BattleRewardSettlementService / RewardSettlementResult
  - Character / Profession preview + Wallet preflight
  - 跨 Character / Profession / Wallet 原子 settlement 与 rollback
  - 43 suites / 6641 assertions / 0 failures
- M4-05 — Session Integration：Review Approved / merged
  - checkpoint：`394751ac65146b94782736bcad4b4b7d425ec6b6`
  - synchronous victory settlement / encounter profession snapshot
  - settlement failure → technical stop
  - next encounter re-snapshot / large-delta / FPS / same-seed
  - Reward 0 RNG / M3 Loot isolation
  - 44 suites / 6818 assertions / 0 failures
- M4-06 — Main UI：Review Approved / merged
  - checkpoint：`6ec1705af4359bd6dbe5bbd7ff054d9e918c7c65`
  - Character / Profession EXP requirement、Cultivation requirement、Gold
  - Last Reward / aggregated Growth Feedback / MAX display
  - M4 technical-stop 中文文案
  - 44 suites / 6863 assertions / 0 failures
- M4-07 — Finalization：Review Approved / merged
  - checkpoint：`77956446e39bebb40473f48261e6c8a5f506d2ce`
  - 30 / 30 M4 acceptance PASS
  - deterministic / 10-30-60 FPS / same-seed / large-delta PASS
  - snapshot / profession ownership / settlement atomicity PASS
  - Reward 0 RNG / M3 Loot isolation / Main production smoke PASS
  - 44 suites / 6878 assertions / 0 failures

M4 正式成长闭环：

`战斗胜利 → Character EXP / Cultivation / Gold / Profession EXP → Character / Profession Growth → Foundation / Milestone → UI Feedback → 下一 encounter 使用新的成长状态`

M4 已冻结，不因后续里程碑重写 CombatEngine、Reward timing、Profession snapshot 或 M3 Equipment Loot 边界。

## M5 最终完成状态

M5 正式主题：**境界突破与突破材料闭环**。

正式闭环：

`战斗 / M4 成长 → Lv.100 + Cultivation → Breakthrough Evaluation → 玩家主动突破 → 小层消费修为 / 大境界消费修为 + Boss Core → CharacterState 原子推进 global layer → Lv.1 / EXP reset → 永久成长保留 → 下一 encounter 使用新层状态`

Boss Core 闭环：

`关键 Boss first progression clear → deterministic Boss Core → ResourceWallet → 大境界突破消费`

M5-01～M5-07 已全部 Code Review Approved / merged：

- M5-01 checkpoint：`698f267893ccc9cf6993af29ebc88e30aff8d1d5`
- M5-02 checkpoint：`afc8c504790d734bf1b14f0b66033d1ed1089518`
- M5-03 checkpoint：`011049254870660a65053ab941ff9c7145ecbdc0`
- M5-04 checkpoint：`ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
- M5-05 checkpoint：`ce42b6646f92a5893fae9e276863e03eca9ee1b2`
- M5-06 checkpoint：`bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- M5-07 checkpoint：`2e18b4101145c7f6d2007324c02b3bfedf201c54`

最终验收：

- 38 / 38 M5 acceptance PASS。
- Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures。
- Reward Settlement Gold + Core 原子性、Major Character + Wallet 回滚、pending boundary、technical-stop 语义全部通过。
- 10 / 30 / 60 FPS、same-seed、large-delta、M3 Loot RNG isolation 全部通过。
- 正式 UI 中文显示与 Debug 高层验证入口通过。
- Main production smoke PASS。

## M6 Design Review 结论

M6 正式主题：**装备精华、分解与槽位强化闭环**。

目标闭环：

`战斗掉落 → Inventory → 手动分解 / 安全自动分解 → Equipment Essence → Gold + Equipment Essence → 槽位永久强化 → 装备主属性提高 → 下一 encounter 使用强化后属性 → 更高效战斗与后续掉落`

已冻结关键规则：

- Equipment Essence 使用既有 ResourceWallet，不新增独立 EssenceWallet。
- Common / Rare / Epic / Legendary 分解收益分别为 1 / 3 / 12 / 50 Equipment Essence，数据驱动。
- Common / Rare / Epic / Legendary 装备名称颜色分别为 `#C8C8C8` / `#4DA3FF` / `#B56CFF` / `#FFB347`，rarity visual metadata 数据驱动；M6-06 再正式接入 UI。
- 手动分解在基础 Inventory 管理层可用；Epic / Legendary UI 二次确认。
- Batch salvage all-or-nothing；任何失败都必须恢复 Inventory / Wallet，不能部分提交。
- 槽位强化绑定 slot，不绑定 EquipmentInstance。
- M6 正式新增独立 `SlotEnhancementState`；历史 `CharacterState.slot_enhancement_levels` 只保留为 legacy placeholder，不作为 production truth，也不做双向同步。
- 强化 +0～+50；每级 main stat +2%，每 +10 额外 +5%。
- `GoldCost = floor(100 × 1.18^N)`；`EssenceCost = ceil(2 × 1.12^N)`，N 为当前等级。
- 100% 成功、0 RNG、无失败 / 掉级 / 碎装。
- SlotEnhanceMultiplier 只放大 Equipment main_stats，不放大 ordinary affix。
- Gold + Essence + SlotEnhancementState 必须原子提交。
- active battle 可进行强化，但当前 CombatState 不变，下一 encounter 生效。
- 炼体境正式解锁 `slot_enhancement` 与 `auto_salvage`；通过统一数据驱动 Feature Unlock Resolver 判定。
- Auto Salvage V1 仅处理本次新掉落、确定被当前同槽装备支配的 Common。
- Rare / Epic / Legendary 在 M6 V1 永不自动分解。
- Auto Salvage 必须位于完整 Loot 生成并进入 Inventory 之后，不改变 LootGenerator / EquipmentGenerator RNG consumption。
- 自动分解失败时装备保留、Essence 不增加，不回滚已合法完成的 battle reward / loot / stage progression。
- M6 不实现 Save / Load、Offline、完整智能推荐、Boss mechanics、第二技能、职业专精、Legendary Rule Affix、套装等后续系统。

## M6 实施状态

- M6-01 — Equipment Progression Data Contract：**Code Review Approved / merged**
  - checkpoint：`8475f378292adb48e4ab6094a9b9b924a9b4e8a2`
  - `equipment_essence` 已进入 ResourceWallet material 契约。
  - rarity salvage yield 与 display color 已迁移 / 建立为 Equipment rarity 单一数据真相源。
  - `SlotEnhancementState`、`AutoSalvageSettings`、`FeatureUnlockResolver` 已建立。
  - `CharacterState.slot_enhancement_levels` 仅保留 legacy placeholder；新状态不做双向同步。
  - 定向及共享回归：14 suites / 2323 assertions / 0 failures；补充 Repository / EquipmentGenerator 复跑 352 assertions / 0 failures。
  - Code Review 未发现阻塞问题；未提前实现 M6-02～M6-06。
- M6-02 — Manual Salvage + Equipment Essence：**Code Review Approved / merged**
  - 主实现 checkpoint：`da99820a80e13e49b5bcebffca21c0f81e474c6a`
  - Review 修复 checkpoint：`3e624dc758eb2040a33c1074fa2138338b1a3449`
  - `EquipmentSalvageService` / `EquipmentSalvageResult` 已建立；single 复用 batch 正式规则。
  - rarity yield 完全读取 EquipmentRepository；手动分解全程 0 RNG。
  - Inventory ownership + ResourceWallet Equipment Essence 使用完整 preflight、commit、final validation 与 rollback。
  - Review 补强 ordered Inventory 与 id lookup 双结构一致性，避免 stale lookup 部分提交被误判为 success。
  - 主实现风险匹配回归：10 suites / 2043 assertions / 0 failures；Review 修复：4 suites / 410 assertions / 0 failures。
  - 未提前实现 M6-03～M6-06。
- M6-03 — Slot Enhancement Transaction：**Code Review Approved / merged**
  - checkpoint：`8f8fe69f1f42d3980d408018074f651991b04716`
  - `SlotEnhancementMath`、`SlotEnhancementEvaluation`、`SlotEnhancementResult`、`SlotEnhancementService` 已建立。
  - Feature gate 复用 `FeatureUnlockResolver` + `CharacterState.global_layer`；不读取 legacy enhancement placeholder。
  - Gold + Equipment Essence 使用一次 Wallet atomic delta，并与 `SlotEnhancementState` 进行完整 preflight / commit / final validation / rollback。
  - 允许空槽强化；+0～+50、成本 / multiplier、资源不足、cap、failure injection、0 RNG 均有定向验证。
  - 风险匹配回归：5 suites / 364 assertions / 0 failures；`git diff --check` PASS。
  - 未提前实现 M6-04～M6-06。
- M6-04 — Stats / Comparison / Encounter Integration：**Code Review Approved / merged**
  - checkpoint：`32c75bb3ca3de965e3d051f7054285aafb6f8ebd`
  - `EquipmentStatAggregator` 已通过正式 `SlotEnhancementMath` 对各 slot 的 Equipment main_stats 应用倍率；ordinary Affix 保持 M3 语义。
  - EquipmentComparisonService current / detached preview 与 BattleSessionController encounter preflight 共用同一 production `SlotEnhancementState`。
  - MainController 持有唯一 production `SlotEnhancementState` 并共享给 Aggregator / Comparison / Session。
  - active battle 强化不修改当前 CombatState / CombatEngine / result / events；下一 encounter 重新读取最新长期强化状态。
  - enhancement state 缺失、缺槽、越界或共享状态不一致时在 seed 分配前按 invalid equipment preflight 失败。
  - 风险匹配回归：16 suites / 3511 assertions / 0 failures；10 / 30 / 60 FPS、same-seed、large-delta、M4 Reward / M5 Breakthrough Session 与 Main initialization PASS。
  - Code Review 未发现阻塞问题；未提前实现 M6-05～M6-06。
- M6-05 — Safe Auto Salvage V1：**Code Review Approved / merged**
  - checkpoint：`37379ae9eb76da8fa0d1942ca2b3a62f70f10129`
  - `SafeCommonAutoSalvagePolicy` 只比较本次新入库 Common 与当前同槽已装备物品的 raw main_stats；空槽、任一更高属性、Rare+ 与任何不确定状态均保留。
  - `AutoSalvageService` 通过 `FeatureUnlockResolver` + `CharacterState.global_layer` 控制 `AutoSalvageSettings.safe_common_enabled`，每次执行重新检查 feature 与 setting。
  - `LootInventoryCollector` 仅在完整 `LootResult` 成功写入 Inventory 后按掉落顺序交接 newly-collected instance ids；不会把历史 Inventory 当作自动分解候选来源。
  - 符合 policy 的目标逐件复用正式 `EquipmentSalvageService.salvage_one()`；单件失败保留装备、不给 Essence、不中止后续目标，也不回滚既有 battle / reward / Loot / Stage 状态。
  - Auto Salvage feedback 与原 Loot collection error 分离；`rollback_failed` technical diagnostic 保留给上层，不触发 Session technical stop。
  - 风险匹配回归：14 suites / 1502 assertions / 0 failures；same-seed EquipmentInstance 序列、Loot / Session / Combat RNG isolation、ownership / Salvage 与 Main production smoke PASS。
  - Code Review 未发现阻塞问题；未修改 CombatEngine、LootGenerator / EquipmentGenerator RNG 算法；未提前实现 M6-06。
- M6-06 — Main UI + Debug：**Code Review Approved / merged**
  - 主 checkpoint：`5eae941b959a219f65d3301de45a544d89baee2e`
  - Review fix checkpoint：`e5f7496ce2307ca151566c20a5be9287b090dceb`
  - Main 正式显示 data-driven `equipment_essence`；EquipmentPanel 单件 / batch 手动分解分别复用 `salvage_one()` / `salvage_batch()`，Epic / Legendary 由 UI 执行二次确认。
  - Main 创建一份正式 `SlotEnhancementService`，与 Aggregator / Comparison / Session 共用同一 `SlotEnhancementState`；八槽（含空槽）通过 Evaluation 展示并由正式 Service 强化。
  - Safe Common toggle 复用 `AutoSalvageService` + FeatureUnlockResolver；最近 success / failure-kept-item feedback 与 Loot failure / Session stop 分离。
  - Inventory / Loadout / detail / high-quality confirmation 的装备身份色读取 EquipmentRepository `display_color`；属性与 Comparison delta 不使用 rarity color。
  - 既有 DebugPanel 已扩展 Equipment Essence、八槽 +9 / +10 / +49 / +50、feature locked / unlocked、四品质生成、safe / keep Common 与正式 Auto Salvage setting fixtures。
  - Review 修复正式接入 ItemList `multi_selected(index, selected)`，并让 Debug Safe / Keep Common fixture 通过 production AutoSalvageService 执行。
- M6-07 — Finalization：**Code Review Approved / merged**
  - M6 正式 50 / 50 acceptance PASS；rarity visual addendum PASS。
  - 完整统一入口：Godot 4.7.2 / 57 suites / 9240 assertions / 0 failures。
  - 新增跨 battle → reward / loot → auto salvage → intermission → next encounter 的标准化 Finalization 回归；10 / 30 / 60 FPS、same-seed 与 single large-delta 均 PASS，并覆盖 active-battle enhancement 的 next-encounter snapshot。
  - RNG final audit PASS：Manual / Auto Salvage、Enhancement、Evaluation / Comparison、Debug M6 fixtures 均 0 正式 RNG；Auto Salvage ON / OFF EquipmentInstance 与 Loot consumption 一致；Combat / Session seed sequence 保持。
  - 既有 1000-victory Loot soak PASS；扩展 200 个 guaranteed multi-drop batches / 600 generated items 的 M6 ownership soak，覆盖 newly-collected one-shot handoff、manual / auto salvage、stale lookup、survivor order、Inventory / Loadout 互斥、formal yield 累计与 deterministic replay。
  - Main production headless smoke PASS；无脚本解析、scene/node path 或 runtime initialization error。

完整范围、错误语义、事务规则与 50 项最低 acceptance 以 `docs/M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md` 为准；rarity display color 与 M6-06 视觉要求以 `docs/M6_RARITY_VISUAL_ADDENDUM_V0.1.0.md` 为准。

## M7 最终完成状态

- M7-01 — Save Data Contract + Local Persistence Core：**Code Review Approved / merged**
  - 主实现 checkpoint：`dff2cc842d38ad296f8219181b9feb49a76d6390`
  - Review 修复 / 最终 checkpoint：`5b5eb76e191d0fe1a6669c5310c5f6d6d7c061db`
  - Save v1 codec / validator、明确长期事实契约与 JSON-safe integer 边界已建立。
  - Character / progression / ResourceWallet / Inventory / Loadout / SlotEnhancement / AutoSalvage snapshot + restore 已建立。
  - Equipment 完整实例事实只存一次，Inventory / Loadout 使用互斥 ownership refs；重复 ID、悬空 / 错槽 / 无 owner 引用均拒绝。
  - production Equipment ID 已使用独立长期单调 serial，与 Session event / battle counter 解耦且 0 RNG。
  - `user://save.json`、verified temp replacement、上一份有效 `save.bak`、primary invalid backup fallback 与中断 replacement 恢复已建立。
  - restore 在完整 validation 后才应用，并对中途失败执行 Save 专用跨领域 rollback；未建设通用 transaction framework。
  - 最终定向验证：12 suites / 1162 assertions / 0 failures。
- M7-02 — Runtime Save / Load Integration：**Code Review Approved / merged**
  - production Main 在正式 balance / repository / domain runtime 就绪后调用既有 SaveService；无主档进入 new game，合法主档或有效 backup 恢复全部长期事实，Load 本身不重写文件或推进 `saved_at_unix`。
  - 主档与 backup 均不可用或版本不支持且无 fallback 时进入初始化安全失败，保持 persistence disabled；退出与周期路径不会把旧文件静默覆盖成新游戏。
  - BattleSessionController 仅公开 progression snapshot / restore delegation；启动 Session 始终为全新 idle / paused，无 active CombatEngine、CombatState、HP / CD、Boss streak、pending intent、last result 或旧 timer / event / RNG cursor。
  - 成功的 Reward settlement、Equip / Unequip、Manual / actual Auto Salvage、Slot Enhancement、Settings change、Profession change 与 Breakthrough commit 进入同一简单 dirty / deferred save；victory 一帧先完成 Reward → Loot → Inventory → Auto Salvage 再保存。
  - 正常退出执行最后保存；60 秒默认、可配置的低频周期保存提供兜底。磁盘失败不回滚 gameplay transaction，保留明确 persistence error 与 dirty 状态供后续操作 / 周期保存重试。
  - 主实现 checkpoint：`f5b0ff98038e5eb176b5edf2c4f9e946296df118`；Boss fallback review fix / final checkpoint：`67c06ac88e4ec36d99bfd53cf1acc0e78282f132`。
  - 最终定向验证：3 suites / 335 assertions / 0 failures，覆盖 new game、startup restore / backup / unsafe-save failure、跨领域 round-trip、active-battle safe restart、各 autosave trigger、no-op / rejection、coalescing、victory pipeline、failure retry、periodic、normal exit 与 Boss fallback Load 语义。
- M7-03 — Offline Reward Settlement：**Code Review Approved / merged**
  - 新增数据驱动 `offline.json` 与 Balance validation：最多 604800 秒，固定 1800 秒 bounded chunks；7 天最多 336 场代表 CombatEngine 和 336 次 Loot opportunities，不按 estimated victories 逐场模拟。
  - 每个 chunk 使用恢复后的 Character / active Profession / Equipment / SlotEnhancement 最终属性和正式 Stage / Enemy / Skill / CombatEngine 数据；代表 victory 按 battle duration + encounter transition 估算胜场，聚合 Character EXP / Cultivation / Gold / active Profession EXP 后再进入下一 chunk。
  - Farming stage 只接受已持久化、已通关、存在于 StageRepository 且类型为 normal 的 `highest_stable_normal_stage`；Offline 不推进 Stage、不首杀 Boss、不发 Boss Core / first-clear reward、不自动突破。
  - 完整有效 chunk 最多一次正式 normal Loot roll，复用 LootGenerator / EquipmentGenerator / persistent Equipment serial / InventoryCollector；生成后按保存的 Safe Common setting 走既有 AutoSalvageService，Equipment Essence 只来自真实成功分解。
  - Offline Combat / Loot 使用从原 Save anchor 与 farming stage 派生的独立 deterministic streams，彼此隔离且不读取 / 推进 production Session / Combat / root Loot RNG。
  - Main startup 在 Load/restore 后、UI / 正常交互前执行 Offline；正数 elapsed 成功后立即 Save 并消费区间。aggregate / ownership / immediate Save 失败时用 SaveService snapshot 恢复全部长期状态、禁用 persistence 并阻止 gameplay startup。
  - `saved_at_unix` 使用最近成功 Save anchor 保证单调；clock rollback 结算 0，后续 deferred / periodic / exit Save 不会写回更小时间。
  - 保留结构化 startup Offline result 供 M7-04 只读展示；该 result 不进入 Save truth。
  - 主实现 checkpoint：`89e0fb41316108df55d958d842c3278b2142bd48`；no-farming-stage review fix / final checkpoint：`7d765d3a6f4f59b145b50d01c8516bb3bd67fa35`。
  - 最终风险匹配验证：5 suites / 1311 assertions / 0 failures；包含 Balance、OfflineService、Main Offline integration 与既有 M7-02 Main Save integration 直接回归。
- M7-04 — Offline Summary UI + Finalization：**Code Review Approved / merged**
  - implementation / Finalization checkpoint：`4e21b2d5612717ed30ff04b11edf35a5d0f8c708`。
  - 新增独立只读 Offline Summary：只消费 `get_startup_offline_result()` 的副本；正数 settled elapsed 显示一次，new game / zero elapsed / startup failure 不显示，no-farming-stage 与 7-day cap 显示明确说明。
  - 摘要显示离线时长、挂机普通关、Character EXP、Cultivation、Gold、active Profession EXP、装备生成 / 保留 / 自动分解数量与 Equipment Essence；不显示 chunks、estimated victories、Loot opportunities、RNG 或 Save anchor。
  - “继续修炼”只关闭窗口；不会调用 OfflineService、修改长期状态 / Session / ownership 或触发 Save，同一 Main 实例不重复展示。
  - Main 顶部 startup persistence feedback 区分“新游戏”“本地存档已加载”“主存档异常，已从备份存档恢复”和中性 clock rollback 说明；initialization / persistence failure 继续使用现有错误路径且不被普通摘要遮盖。
  - Finalization：M7 Save / Offline / UI acceptance 10 suites / 1529 assertions / 0 failures；M0～M6 筛选后的普通 functional / integration regression 44 suites / 5367 assertions / 0 failures；总计 54 suites / 6896 assertions / 0 failures。Production Main headless smoke 覆盖 no-save、exit Save、合法 Save restore、positive Offline、UI scene 与退出 anchor，PASS。
  - M7 Final Code Review Approved；M7 正式状态为 Completed / Approved / merged。

## M8 Design / M8-00 状态

M8 正式主题：**挂机控制与办公模式闭环**。

- M8 Design Review：Approved / Final。
- 正式规格：`docs/M8_FARMING_OFFICE_MODE_SPEC_V0.1.0.md`。
- GitHub Issue #9：Open。
- M8-00 Truth Source Sync + Architecture Review：Completed / Approved。
- M8-01：Completed / Approved；已实现并通过 Code Review 的长期 Progression / Farming state、Save v2 exact validation、v1→v2 narrow migration、version-aware primary / backup recovery 与 transactional restore。
- M8-02A：Completed / Approved；Code Review 无 blocker，已实现 farming selection、go farming、continue progression 的 0-RNG 请求入口，runtime-only pending route 与长期 selection / mode change events；未应用 next-encounter route。
- M8-02B：Completed / Approved；已实现 pending explicit route 的 next-encounter 应用、farming-origin progression challenge return、统一 resolved farming Boss fallback、legacy `continue_challenge()` 桥接、large-delta / pre-flight / seed 顺序与 runtime-only return context Save / rollback 边界；Review Fix 修正 final Stage 合法 stale progression route terminal repeat 与 legacy mirror 被 explicit route 覆盖后的清理 / compatibility event 判定。
- M8-02：Completed / Approved；GitHub Issue #9 保持 Open，M8-02 checkbox 由人工同步为已勾选。
- M8-03：Completed / Approved；implementation checkpoint `700c30ed4ec8ab259664a03cdc4a8d3953808bb7`。`OfflineService` 已复用正式 `FarmingStageResolver` 与完整 progression snapshot，显式已通关 Normal selection 优先于 highest stable 且不受 online mode 影响；selection 0 保持 M7 highest stable 行为；非法 positive selection 在 RNG / Combat 前失败；合法 no-clear state 以正 elapsed / 零收益完成。Production Main 既有 Load → restore → Offline → immediate Save 链路已验证保留 selection、消费 anchor 且重启不重复结算，无需修改 Main。
- M8-04：Completed / Approved；implementation checkpoint `b1d1f286f5361889ce5f59a45ac15826c5a06cf5`；Code Review Fix checkpoint `4a32173122aab1b718854459b2fb77cc43295d99`。Main 独立紧凑 FarmingPanel、长期 progression truth、正式 StageRepository / UITextCatalog、`FarmingStageResolver`、Normal-only selection 与正式 Session API 转发均已确认；active battle selection 仅在 response `pending_route_changed` 为 true 时声明本场后生效，preference-only selection 不误报 route，pending route 消费 / 替换后 next-encounter feedback 失效，普通 transient feedback 不永久残留，新的 Normal / Elite progression defeat 可显示挂机建议。Session routing implementation 未修改。
- M8-05：Completed / Approved；implementation checkpoint `a79cc36d878b297b9e03b39d7aa389fb653a1fce`。Code Review 确认独立 `ClientSettingsService` 与 `PresentationRuntimeAdapter`：正式路径 `user://settings.cfg`，`[presentation]` 只含 office / FPS / static 三个正式字段，唯一 defaults 为 false / 60 / false；missing file 合法且不创建，任一 parse / section / field / type / FPS enum 非法时严格整组 fallback，fallback 不修文件，unknown keys 不进入正式 snapshot。
- M8-05 显式有效修改才保存；invalid FPS 不改 runtime / 文件；save failure 为非致命错误，当前进程 presentation 设置可继续生效且不禁用 gameplay persistence。Production adapter 只写 `Engine.max_fps`；Main `Session.advance(delta)` 与 simulation pipeline 未修改，static 仅为 runtime flag。F10 只响应非 echo press，不依赖 InputMap 或 `project.godot`。Client Settings 不进入 Save v2、不触发 gameplay Save dirty，也不影响 Character / progression / wallet / equipment / gameplay RNG。M8-06 office 可视 UI / low-refresh presentation 尚未实现。
- M8-06 内部正式拆分：M8-06A — Office Mode UI + Presentation Controls；M8-06B — Low-Refresh / Static Presentation Scheduler。
- M8-06A：Completed / Approved；implementation checkpoint `3b4dbbb133267c698a29e9311b06ff19e6044c79`。Code Review 确认 PresentationPanel 在 Normal / Office 均可见；visible office toggle 与 F10 共用正式 `office_mode_enabled` truth；controls 程序同步受 refresh guard 保护。FPS Option 使用正式 int metadata，并继续通过 Main setter → `PresentationRuntimeAdapter` → `Engine.max_fps`；Static Presentation 在 M8-06A 仍只更新正式 Client Settings runtime flag；Client Settings save failure 保持非致命。
- OfficePanel 只承担紧凑 presentation projection。office=false 时 Content / FarmingPanel / ControlsPanel 可见且 OfficePanel 隐藏；office=true 时反向切换；StartupPersistenceStatus / TechnicalReason / RuntimeError 不因 Office layout 隐藏。Office activity 使用 `online_activity_mode`，location 使用实际 `current_stage_number` + 正式 region；progression target 复用 M8-04 derived helper 且 completion 不生成 Stage 51；farming target 复用 `FarmingStageResolver`。Character / Wallet / Equipment Essence、最近 CombatResult、last reward settlement 与既有 growth formatter 均读取正式 runtime state，瞬时结果使用“瞬杀”语义。
- Office major event 使用独立 runtime-only cursor + 最近一条中文摘要，不写 Save、不修改 Session events，也未新增长期 statistics / history / analytics subsystem。Office / FPS / static 操作不触发 gameplay Save dirty，不改变 Character / progression / wallet / equipment / Combat / RNG；Session routing 与 Save schema 均未修改。
- M8-06B：Completed / Approved；implementation checkpoint `fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`；Code Review Fix checkpoint `f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`。MainController 以 runtime-only accumulator / force-refresh flag 实现 automatic full presentation scheduler：Normal non-static 每 frame，Office non-static 每 0.5 秒，Static 每 2.0 秒且覆盖 Office；60 / 30 / 10 target FPS 只控制 `Engine.max_fps`，不参与 UI cadence。一次 `_process()` 最多一次 full visual refresh，large delta 不补画；office / static 有效变化立即 full refresh 并重置 accumulator，FPS 有效变化只重置 accumulator；`refresh_from_session()` 继续表示立即完整刷新。
- Main `_process(delta)` 每 frame 仍保持 Session.advance(delta) → Loot runtime → Session Save events → periodic Save → Combat event drain → presentation observation → conditional visual refresh；`Session.advance(delta)` 收到原始 delta，Loot / Save / Combat event pipeline 不被 throttle，没有 `Engine.time_scale`、SceneTree pause、physics tick 修改或第二套 simulation loop。Session major events 与 Main runtime / persistence errors 每 frame 观察并 force same-frame refresh，event stream 与 gameplay Save dirty 语义不变。
- CombatEvent 永远 drain / format 并更新 capped 100 的 `_visible_log_lines`；Office 或 Static 只冻结 CombatLog RichTextLabel 重写，返回 Normal non-static 后一次性 flush 最新 bounded buffer，explicit clear 始终同步清 buffer / visual / dirty。新装备提示只在 Loot collection → final Inventory ownership → Safe Auto Salvage → Save dirty 完成后，以 `EquipmentInventory.has_item()` 观察当前 batch 最终 retained ids；全部已自动分解时不提示，不改变 ownership / Auto Salvage / RNG / Save。
- Code Review Fix 在共享 RootVBox 增加 `StaticMajorEventValue`：只在 office=false + static=true 且已有重大事件时显示，复用现有 `_office_major_event_text`、event cursor 与事件映射；Office 模式继续只显示 `OfficeMajorEventValue`，不显示重复 surface，也不通过展示整个 OfficePanel 解决。Session major event 与最终 retained equipment 在 Normal + Static 的 forced refresh 当 frame 可见，fully auto-salvaged 不误报；scheduler、CombatLog 与 gameplay pipeline 未修改。
- M8-06B 未新增长期 history、statistics、analytics、Save 字段或 gameplay RNG。当前 Main / Office 无 AnimationPlayer、Tween 或其它实际持续非必要动画，因此未建立 speculative animation framework；现阶段的 static low-refresh 与 CombatLog visual freeze 已覆盖实际高频 presentation 工作。
- M8-06 overall：Completed / Approved。正式完成 Office Mode UI、Presentation controls、独立 FPS / Static settings、紧凑 Office summary、low-refresh scheduler、CombatLog visual throttling、重大事件 immediate visibility、retained-equipment visibility 与 simulation / presentation isolation。
- M8-07：Completed / Approved；M8 overall：Completed / Approved。Finalization checkpoint `410cf159e6c130e1f44e08939ef664dfa7918c31` 已获 Independent Final Review Approved。新增独立 13-suite M8 final acceptance runner、49-suite ordinary regression runner、cross-contract finalization suite 与两阶段 Production Main smoke；未修改 production runtime。
- Final matrix 以两层证据完成：实际 `BattleSessionController` 在 60 / 30 / 10 FPS 与 same-seed replay 下的 Session、Stage progression、routing、battle serial / seed、CombatResult、Character、Reward / Wallet 与 Session RNG fingerprint 一致；Main 12-cell Normal / Office / Static × 60 / 30 / 10 presentation matrix 证明 settings 只影响外层 FPS、projection 与 redraw cadence，原始 delta 与逐 frame gameplay pipeline 不变。Static precedence 与 large-delta 每 process 最多一次 visual refresh PASS。
- Farming final acceptance 已覆盖 cleared Normal-only explicit selection、selection 0 的 highest stable resolution、safe next-encounter boundary、last legal route wins、rejection / no-op 0 RNG、farming challenge return、Boss 三连败 fallback 与 explicit route precedence。Online / Offline 对 explicit Stage 7 与 automatic Stage 8 使用同一 resolver，非法 persisted positive selection 均硬失败且不静默 fallback。
- Save final acceptance 已覆盖 exact Save v2 shape、v1→v2 narrow migration、primary / backup、persistence validation、transactional restore / apply failure rollback，以及 Client Settings 与 gameplay Save 隔离；Office / FPS / static 不进入 Save v2，损坏 settings 整组 fallback 不改变 gameplay document。
- `test_main_loot_runtime.gd` 仅现代化旧 FakeRuntimeSession 的 M8 state / farming routing request contract，原 Loot、ownership 与 RNG assertions 未删除或放宽；`test_equipment_session_integration.gd` 仅为两处 Production Main fixture 增加隔离的 Save / backup / temp / backup temp / Client Settings 路径与 artifact cleanup。未修改 scripts / scenes / data / Save schema / gameplay RNG。
- 按 D-024 已完成当前里程碑广覆盖 acceptance 与 ordinary regression；未运行历史 `test_equipment_loot_soak.gd`、`test_m6_finalization.gd`，也未新增 generic long soak。正式验证未发现 ownership leak、RNG drift、unbounded state 或 accumulated routing corruption，Final Review 未要求扩大验证范围。
- Progression / Farming truth 已拆分；manual farming 只允许已通关 Normal。
- Save v2 精确 shape 已冻结：不新增 navigation object；v2 progression 只保存 highest clear、highest stable normal、completion、selected farming 与 online mode，不保存 `current_stage_number`。
- v1→v2 narrow migration、primary / backup recovery、apply / rollback 与首次 v2 写入时机已冻结；不建设通用 migration framework。
- next-encounter boundary 已冻结为：完成当前 encounter fact、Reward / Stage progression 并固定 Loot metadata → timer → pending breakthrough → explicit routing → outcome-derived routing → target validation → pre-flight → seed allocation / accepted start；实际 Loot ownership 继续由既有 Main post-advance pipeline 在同帧 Save 前完成。
- Online / Offline 共用严格 resolved farming selection；M7 Offline settlement / RNG / Save anchor 规则不变。
- Office / 60-30-10 FPS / static presentation 属于独立 Client Settings，不进入 gameplay Save。

## M9 最终完成状态

- M9-00～M9-04：Completed / Approved。
- M9 overall：Completed / Approved。
- Final Validation checkpoint：`a6219c4b843f880371e8512b591e02b10fd3ea5d`。
- GitHub Issue #11：Closed / Completed。
- Recommendation 继续是 runtime 派生、read-only、0 RNG 且不进入 Save v2；一键分解仍只由玩家显式操作触发。

## M10 Design Freeze / M10-00 状态

- 正式主题：**Boss 特殊机制与阶段挑战闭环**。
- 正式规格：`docs/M10_BOSS_MECHANICS_SPEC_V0.1.0.md`。
- 架构决策：D-038。
- M10-00：Completed / Approved。
- M10-01：Completed / Approved；final checkpoint `f3212c952057d713e85d70f42bc19e66dbb56732`；Independent Re-review Approved。
- M10-02：Completed / Approved；final checkpoint `d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved。
- M10-03：Completed / Approved；final checkpoint `b65180f9a4c95a5e2af54b12960d297565d4dcb2`；Independent Review Approved。
- M10-04：Completed / Approved；final checkpoint `da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved。
- M10-05：Completed / Approved；final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`。
- M10 overall：Completed / Approved；GitHub Issue #12 Closed / Completed。
- M11 Batch A：Completed / Approved；Independent Review #1 Approved；checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；GitHub Issue #13 保持 Open。
- M11 Batch B：Completed / Accepted；checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`；Quick Risk Review PASS；Human Acceptance PASS。
- M11 Batch C：Completed / Accepted；checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`；Quick Risk Review PASS。
- M11 Batch D：Completed / Accepted；checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`。
- M11 Batch E：Implementation Complete / Human Acceptance + Independent Review #2 Pending。
- M10-01 已落地 `boss_mechanics.json`、五个 Boss Stage mapping、`BossMechanicRepository`、BalanceValidator cross-config validation、Enemy / Combat detached snapshot 与 Session pre-seed dependency validation。M10-02 已落地 type-driven registry、battle-local runtime、六级 simulation priority，以及黑风头目、腐化树王、遗迹守卫三个 timed mechanic。M10-03 已将 Stage 40 / 50 从 deferred no-op 升级为正式 Hunter shared-expiry DEF stack 与 Warden periodic shield window，并通过统一 post-critical / incoming-damage hook 接入现有 damage settlement。M10-04 已让 Main UI 与 CombatLogFormatter 只消费 resolved mechanic config、detached runtime snapshot 与正式 CombatEvent，完成五种 Boss presentation；Normal / Elite 保持隐藏。
- 五个 Boss 通过 `Stage → boss_mechanic_id → BossMechanicRepository → resolved config → Enemy / Combat snapshot` 完成数据接入；禁止 Stage-number behavior hardcode。
- Boss mechanics 在 CombatEngine simulation timeline 中 0 RNG 运行，`boss_mechanic` 同时间戳 priority 位于 `status_tick` 前；Save v2 与 Offline contract 不变。

## 当前下一步

M0～M10 与 Post-M8 UI Hotfix 均为 **Completed / Approved**。M10-05 / M10 overall final checkpoint 为 `98a9c42dff34a28961f2c4d89a9d0d762a288af8`，Issue #12 Closed / Completed。M11 已 Design Frozen；Batch A 为 **Completed / Approved**，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Batch B 为 **Completed / Accepted**，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review / Human Acceptance 均 PASS；Batch C 为 **Completed / Accepted**，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS；Batch D 为 **Completed / Accepted**，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`；Batch E 已 Implementation Complete，等待 Human Acceptance 与 Independent Review #2；Issue #13 保持 Open。

## 验证策略

M10-01 使用 `tests/m10_01_test_runner.gd` 完成 targeted + directly-related validation：6 suites / 1870 assertions / 0 failures，并通过 Godot headless editor production script parse。覆盖数据加载、五类参数与 Stage cross-config、detached Enemy / Combat snapshot、Boss pre-seed technical failure 0 seed consumption、valid Boss、Normal encounter 与单场 Boss Debug Batch 数据接线。初始实现按真实风险补跑 Session routing / Boss fallback / determinism 4 suites / 2142 assertions / 0 failures；Independent Review Fix 再验证 demo Stage 1 / Stage 10、四个 Boss-capable caller suite 与 M8-07 gameplay subset，合计 684 assertions / 0 failures。未机械扩大到 M8 / M9 Finalization、historical soak 或无关 UI tests。M10-05 再按真实跨系统风险完成 Final Validation。

M10-02 使用 `tests/m10_02_test_runner.gd` 完成 targeted + directly-related validation：5 suites / 1487 assertions / 0 failures。覆盖 registry type dispatch / fresh runtime、六级 priority validator、Normal / deferred no-op、三种 timed mechanic exact boundary / same-timestamp / event / detached state / reset / internal-event guard、basic / skill / status / critical damage hook、heal cap、0 RNG、large delta、run-to-completion、same-seed 与 10 / 30 / 60 FPS。Session progression / Boss fallback / determinism regression 4 suites / 2142 assertions / 0 failures，M8-02B Boss routing 1 suite / 291 assertions / 0 failures；未扩大到无关历史 Finalization / soak / UI / Save / Offline full matrix。

M10-03 使用 `tests/m10_03_test_runner.gd` 完成 targeted + directly-related validation：5 suites / 948 assertions / 0 failures。覆盖 type-only registry dispatch、critical fact 显式传递、`critical_hit → damage_dealt → stack event`、multi-hit 同时间戳旧 / 新 DEF、player-origin critical status tick、fatal packet stop、shared 2 秒 refresh / exact expiry、max 5 + refresh-only、Warden `[20,25)` / `[40,45)`、basic / skill / status incoming modifier、formal Stage 40 / 50 pipeline、battle reset、detached state/event、0 mechanic RNG、large delta、same-seed、run-to-completion 与 10 / 30 / 60 FPS。M10-02 repository / validator regression 5 suites / 1486 assertions / 0 failures；Session routing / Boss fallback / determinism 4 suites / 2142 assertions / 0 failures；M8-02B Boss routing 1 suite / 291 assertions / 0 failures。未扩大到无关历史 Finalization、soak、UI、Save 或 Offline full matrix。

M10-04 使用 `tests/m10_04_test_runner.gd` 完成 targeted presentation validation：3 suites / 517 assertions / 0 failures；Post-M8 响应式布局直接回归 1 suite / 477 assertions / 0 failures；Godot 4.7.2 headless editor production scene / script parse PASS。覆盖五种 runtime projection、正式 description / display name、Normal / Elite hide、Boss stale cleanup、八种 mechanic action 中文日志、malformed action fallback、detached/no-mutation，以及 1600×900 默认与 1280×720 缩放边界。未修改 CombatEngine、Boss runtime、balance、CombatEvent production、RNG、Save v2 或 Offline semantics。

M10-05 使用 `tests/m10_05_test_runner.gd` 完成 final integration validation：10 suites / 1722 assertions / 0 failures。新增套件通过正式 StageRepository → BossMechanicRepository → EnemyFactory → CombatEngine 链路覆盖五 Boss mapping / registry / event / result，建立五 Boss same-seed、run-to-completion、10 / 30 / 60 FPS、large-delta 统一 fingerprint；验证同一 CombatEngine 五种 runtime reset、真实 Session 的 Stage 10 retry / 三败 fallback / challenge return fresh state，以及同一 Session 的 Stage 50 first completion / terminal repeat fresh shield schedule。Runner 同时复用 M10-01～M10-04、Session progression / routing、Save v2 exact schema 与 OfflineService direct suites；production Stage-number behavior audit、Save / Offline mechanic-state audit、out-of-scope audit、Godot headless editor parse 与隔离 Production Main smoke 35 assertions / 0 failures 均 PASS。未运行无关 M6 / M8 / M9 Finalization 或 historical soak。
