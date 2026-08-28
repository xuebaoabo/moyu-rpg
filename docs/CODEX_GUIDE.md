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

- GDD 结构基线：v0.1.9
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
- M5 境界突破与突破材料闭环：Completed / Approved / merged
- M5 正式规格：`docs/M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md`
- M5 架构 / 产品决策：D-025～D-028
- M5 跟踪：GitHub Issue #6，Closed / completed
- M5-01：Review Approved / merged，checkpoint `698f267893ccc9cf6993af29ebc88e30aff8d1d5`
- M5-02：Review Approved / merged，checkpoint `afc8c504790d734bf1b14f0b66033d1ed1089518`
- M5-03：Review Approved / merged，checkpoint `011049254870660a65053ab941ff9c7145ecbdc0`
- M5-04：Review Approved / merged，checkpoint `ba2e411c657ebd1b69e3e4d1c07bdac0d35e8056`
- M5-05：Review Approved / merged，checkpoint `ce42b6646f92a5893fae9e276863e03eca9ee1b2`
- M5-06：Review Approved / merged，checkpoint `bc1aa2c1fe4bb4dd5cfa88357329d7d1224cbb39`
- M5-07：Review Approved / merged，checkpoint `2e18b4101145c7f6d2007324c02b3bfedf201c54`
- M5 最终测试基线：Godot 4.7.2 / 47 suites / 7715 assertions / 0 failures
- M5 38 / 38 acceptance：PASS
- M6 装备精华、分解与槽位强化闭环：Completed / Approved / merged
- M6 正式规格：`docs/M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md`
- M6 架构 / 产品决策：D-029～D-032
- M6 跟踪：GitHub Issue #7，Closed / completed
- M6 实施拆分：M6-01～M6-07 已冻结
- M6 正式最低 acceptance：50 项
- M6-01：Code Review Approved / merged，checkpoint `8475f378292adb48e4ab6094a9b9b924a9b4e8a2`
- M6-02：Code Review Approved / merged，主实现 checkpoint `da99820a80e13e49b5bcebffca21c0f81e474c6a`，Review 修复 checkpoint `3e624dc758eb2040a33c1074fa2138338b1a3449`
- M6-03：Code Review Approved / merged，checkpoint `8f8fe69f1f42d3980d408018074f651991b04716`
- M6-04：Code Review Approved / merged，checkpoint `32c75bb3ca3de965e3d051f7054285aafb6f8ebd`
- M6-05：Code Review Approved / merged，checkpoint `37379ae9eb76da8fa0d1942ca2b3a62f70f10129`
- M6-06：Code Review Approved / merged，主 checkpoint `5eae941b959a219f65d3301de45a544d89baee2e`，Review fix checkpoint `e5f7496ce2307ca151566c20a5be9287b090dceb`
- M6 最终实现 checkpoint：`791e0ab0e142c50a6aab25758530db953d596b86`
- M6 完成后独立 UI polish checkpoint：`f1d604870d8f3b3e54a93bafab4d2bf2c32fc3f5`
- M6 50 / 50 formal acceptance：PASS；rarity visual addendum：PASS
- M6-07 当前完整基线：Godot 4.7.2 / 57 suites / 9240 assertions / 0 failures；10 / 30 / 60 FPS、same-seed、large-delta、RNG isolation、soak 与 Main production smoke PASS
- M7 本地存档与离线收益闭环：Completed / Approved / merged；M7-01～M7-04 Code Review Approved / merged
- M7 正式规格：`docs/M7_SAVE_OFFLINE_SPEC_V0.1.1.md`（取代 v0.1.0；旧版保留为历史基线）
- M7 跟踪：GitHub Issue #8，Closed / Completed
- M7 设计基线 checkpoint：`705e43893b1e0978324dec94e517e2ba205aa7ce`
- M7-01：Code Review Approved / merged；主实现 checkpoint `dff2cc842d38ad296f8219181b9feb49a76d6390`，Review 修复 / 最终 checkpoint `5b5eb76e191d0fe1a6669c5310c5f6d6d7c061db`
- M7-01 最终风险匹配验证：Godot 4.7.2 / 12 suites / 1162 assertions / 0 failures
- M7-02：Code Review Approved / merged；主实现 checkpoint `f5b0ff98038e5eb176b5edf2c4f9e946296df118`，Review fix / final checkpoint `67c06ac88e4ec36d99bfd53cf1acc0e78282f132`
- M7-02 最终定向验证：Godot 4.7.2 / 3 suites / 335 assertions / 0 failures
- M7-03：Code Review Approved / merged；主实现 checkpoint `89e0fb41316108df55d958d842c3278b2142bd48`，Review fix / final checkpoint `7d765d3a6f4f59b145b50d01c8516bb3bd67fa35`；最终验证 Godot 4.7.2 / 5 suites / 1311 assertions / 0 failures
- M7-04：Code Review Approved / merged；implementation / Finalization checkpoint `4e21b2d5612717ed30ff04b11edf35a5d0f8c708`
- M7 Finalization 最终验证：Godot 4.7.2 / 54 suites / 6896 assertions / 0 failures；M7 acceptance 10 / 1529、M0～M6 筛选后的普通回归 44 / 5367，Production Main headless smoke PASS
- M8 挂机控制与办公模式闭环：Completed / Approved
- M8 正式规格：`docs/M8_FARMING_OFFICE_MODE_SPEC_V0.1.0.md`
- M8 跟踪：GitHub Issue #9，Closed / Completed
- M8 正式规格基线 checkpoint：`1cbf9237a237cb785f1ead83ecd4b232c041c82c`
- M8-00 Truth Source Sync + Architecture Review：Completed / Approved
- M8-01：Completed / Approved
- M8-02A：Completed / Approved；implementation checkpoint `421c5eaea9b20278c68ec21c6059fe0bb0a0b323`
- M8-02B：Completed / Approved；M8-02：Completed / Approved
- M8-03：Completed / Approved；implementation checkpoint `700c30ed4ec8ab259664a03cdc4a8d3953808bb7`
- M8-04：Completed / Approved；implementation checkpoint `b1d1f286f5361889ce5f59a45ac15826c5a06cf5`；Code Review Fix checkpoint `4a32173122aab1b718854459b2fb77cc43295d99`
- M8-05：Completed / Approved；implementation checkpoint `a79cc36d878b297b9e03b39d7aa389fb653a1fce`
- M8-06 拆分：M8-06A Office Mode UI + Presentation Controls；M8-06B Low-Refresh / Static Presentation Scheduler
- M8-06A：Completed / Approved；implementation checkpoint `3b4dbbb133267c698a29e9311b06ff19e6044c79`；status-close checkpoint `f5aaad4404bd4a75c198d7bc07a141ec7d64f79c`
- M8-06B：Completed / Approved；implementation checkpoint `fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`；Code Review Fix checkpoint `f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`；M8-06 overall：Completed / Approved
- M8-07：Completed / Approved；M8 overall：Completed / Approved；Finalization checkpoint `410cf159e6c130e1f44e08939ef664dfa7918c31`；Independent Final Review Approved
- M8-07 正式验证：Godot 4.7.2；final acceptance 13 suites / 2696 assertions / 0 failures；ordinary functional / integration regression 49 suites / 6360 assertions / 0 failures；Production Main final smoke PASS（35 assertions / 0 failures）
- Post-M8 UI Hotfix：Completed / Approved；Issue #10 Closed / Completed；implementation checkpoint `1c0b41f28a077ab86ea575c4a0b67375b212f26a`；Code Review Fix checkpoint `a87a5e2a3d9b37ce3852f1be6277bac68777d2a9`；Independent re-review Approved
- M9 正式规格：`docs/M9_EQUIPMENT_EVALUATION_SPEC_V0.1.0.md` + v0.1.1～v0.1.3 增量修订（冲突时以 v0.1.3 为准）
- M9 跟踪：GitHub Issue #11，Closed / Completed
- M9-00：Completed / Approved
- M9-01：Completed / Approved；implementation checkpoint `a9412b2c627d7bbb858a982fd1e7482f0b7999a7`
- M9-02：Completed / Approved；final approved checkpoint `c55d34f48a0dcdf8e1b5268436962633008d1695`
- M9-03：Completed / Approved；final approved checkpoint `4bcd74960ce1eba830e3f8aaec5a7bccfc32e559`
- M9-04：Completed / Approved；Final Validation checkpoint `a6219c4b843f880371e8512b591e02b10fd3ea5d`
- M9 overall：Completed / Approved
- M10 正式规格：`docs/M10_BOSS_MECHANICS_SPEC_V0.1.0.md`
- M10 架构决策：D-038
- M10-00 Design Freeze + Truth Source Sync：Completed / Approved
- M10-01 Boss Mechanic Data Contract：Completed / Approved；final checkpoint `f3212c952057d713e85d70f42bc19e66dbb56732`
- M10-02 Timed Boss Mechanic Runtime：Completed / Approved；final checkpoint `d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved
- M10-03 Reactive / Protection Mechanics：Completed / Approved；final checkpoint `b65180f9a4c95a5e2af54b12960d297565d4dcb2`；Independent Review Approved
- M10-04 Boss Presentation：Completed / Approved；final checkpoint `da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved
- M10-05 / M10 overall：Completed / Approved；final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`；Issue #12 Closed / Completed
- M11 正式规格：`docs/M11_CULTIVATION_BUILD_SPEC_V0.1.0.md`
- M11 架构决策：D-039～D-043
- M11 Batch A：Completed / Approved；Independent Review #1 Approved；checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Issue #13 Open
- 当前项目状态：**M0～M10 Completed / Approved；M11 Design Frozen；Batch A Completed / Approved；Batch B Completed / Accepted；Batch C Completed / Accepted；Batch D Completed / Accepted；Batch E Implementation Complete / Human Acceptance + Independent Review #2 Pending；Issue #13 Open**

新 ChatGPT / Codex 接手本项目前必须依次阅读：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/M11_CULTIVATION_BUILD_SPEC_V0.1.0.md`
4. `docs/PROJECT_GDD.md`
5. `docs/BALANCE_V0.1.1.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHANGELOG.md`
8. `docs/CHATGPT_WORKFLOW_RULES.md`
9. 当前 M11 Batch 涉及的 production code、tests 与 balance JSON

若当前任务需要核对已冻结前置边界，再按需读取：

- `docs/M9_EQUIPMENT_EVALUATION_SPEC_V0.1.0.md` + v0.1.1～v0.1.3 / GitHub Issue #11
- `docs/M5_REALM_BREAKTHROUGH_SPEC_V0.1.0.md` / GitHub Issue #6
- `docs/M4_REWARD_PROGRESSION_SPEC_V0.1.0.md` / GitHub Issue #5
- `docs/M3_EQUIPMENT_SPEC_V0.1.1.md`
- `docs/M3_M307_FINALIZATION_SPEC_V0.1.0.md`
- M2 历史规格

M2 已冻结，M3～M10 已 Completed / Approved；M7 Offline settlement 规则继续冻结。Post-M8 UI Hotfix、M9 与 M10 均已正式收口；M10 final checkpoint 为 `98a9c42dff34a28961f2c4d89a9d0d762a288af8`，Issue #12 Closed / Completed。M11 已 Design Frozen；Batch A 已 Completed / Approved，Independent Review #1 Approved，checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Batch B 已 Completed / Accepted，checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`，Quick Risk Review / Human Acceptance 均 PASS；Batch C 已 Completed / Accepted，checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`，Quick Risk Review PASS；Batch D 已 Completed / Accepted，checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`；Batch E 已 Implementation Complete，等待 Human Acceptance 与 Independent Review #2。Issue #13 保持 Open。

M8-07 正式入口为：

- `tests/m8_07_test_runner.gd`：13-suite final acceptance；
- `tests/m8_07_regression_runner.gd`：49-suite ordinary functional / integration regression；
- `tests/test_m8_07_finalization.gd`：actual BattleSession 10 / 30 / 60 same-seed / large-delta、12-cell presentation boundary、Online / Offline farming 与 Client Settings / Save cross-contract；
- `tests/test_m8_07_production_smoke.gd`：隔离 Save / backup / Client Settings 的两阶段 Production Main smoke。

Finalization 未修改 production runtime。`test_main_loot_runtime.gd` 只补 FakeRuntimeSession 的 M8 state fields 与 farming routing request contract，原 Loot / RNG / ownership assertions 未删除或放宽。

第一次 M8 ordinary regression 暴露 `test_equipment_session_integration.gd` 的旧 Production Main fixture 未隔离 persistence path；该测试运行曾触碰本机真实 `user://save.json` 与 `user://save.bak`，并推进 Save anchor。这是 test fixture isolation defect，不是 production M8 Save runtime defect。因运行前没有备份，未进行猜测性恢复，也不得声称玩家原 Save 已恢复。最终修复仅在两处 fixture 将独立 `save_path`、`backup_path`、`temporary_path`、`backup_temporary_path` 与 `client_settings_path` 于 Main 加入 SceneTree 前注入，并清理各自 test artifacts；当前 committed fixture 不再依赖玩家默认 persistence path。

Final Review 未要求 production runtime fix、第二次 Finalization Fix、additional ordinary regression 或 historical heavy soak。按 D-024 已完成 M8 广覆盖 acceptance + ordinary regression；未运行 `test_equipment_loot_soak.gd`、`test_m6_finalization.gd`，未新增 generic long soak，因为正式验证未发现 ownership leak、RNG drift、unbounded state 或 accumulated routing corruption。

Post-M8 UI Hotfix 只修复正式 1280×720 Main Normal layout。根因为旧 RootVBox combined minimum `1090×876`、含 MainMargin `1126×904`，大于 viewport；第一版修复删除冗余 Main Title，将 MainMargin top/bottom 14→8、RootVBox separation 10→6、CombatLog minimum 250→120（保留 vertical expand/fill），把 ProgressionTargetValue / CurrentFarmingValue 放入一行 `FarmingSummary`，并只小幅压缩 Player / Stats / Farming 纯 spacing。第一版正式 Production Main 为 RootVBox `1090×696` / MainMargin `1126×712`，只剩 8 px 纵向余量。

Independent Review 指出第一版 geometry acceptance 未覆盖动态 feedback rows；旧布局在单个 FarmingHint 显示时会增长至 RootVBox `1090×724` / MainMargin `1126×740`，其余代表性 ProfessionChangeHint、BottleneckHint、StaticMajorEventValue 或 RuntimeError 状态为 `1090×725` / `1126×741`，ControlsPanel bottom 达到 722～722.5。Review Fix 只进一步压缩纯视觉 spacing：PresentationMargin top/bottom 7→4、ControlsMargin top/bottom 8→5、PlayerVBox / PlayerGrid separation 3→2、BattleMargin top/bottom 12→8、StatsGrid v_separation 8→7；BattleVBox / BattleGrid、StatsMargin 均未动，CombatLog minimum 仍为 120 且保留 vertical expand/fill。

Review Fix 后，1280×720 的动态 acceptance 为：FarmingHint RootVBox `1090×702` / MainMargin `1126×718`；ProfessionChangeHint、BottleneckHint、Normal + Static major event 与 RuntimeError 均为 `1090×703` / `1126×719`；所有场景 ControlsPanel bottom 均为 712，底部核心控件完整位于 viewport。isolated Production Main runtime check 的 steady-state 为 `1090×674` / `1126×690`，实际职业切换提示为 `1090×703` / `1126×719`；1280×800 与 1920×1080 下 Content / CombatLog 继续自然扩展。

Hotfix targeted 正式入口为 `tests/post_m8_ui_hotfix_test_runner.gd`，Review Fix 结果 1 suite / 353 assertions / 0 failures；直接相关 `tests/m8_06b_review_fix_related_test_runner.gd` 为 2 suites / 398 assertions / 0 failures。未修改 `scripts/main/main_controller.gd`、`project.godot`、gameplay / Session / Save / presentation scheduler semantics，也未扩大到 M8 final acceptance、ordinary regression、Production Main final smoke、Save / Offline / determinism 或 historical soak。Independent re-review 已 Approved，Issue #10 已 Closed / Completed。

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

### 5.2 M6 装备成长硬规则

- Equipment Essence 使用既有 ResourceWallet；不新增 EssenceWallet，不并入 CharacterState。
- `SlotEnhancementState` 是八槽强化等级唯一 production truth；`CharacterState.slot_enhancement_levels` 仅 legacy placeholder，不参与正式读取，也不双向同步。
- 槽位强化绑定 slot，不绑定 EquipmentInstance；允许空槽强化。
- SlotEnhanceMultiplier 只乘 Equipment main_stats，不乘 ordinary affix、foundation 或职业修正。
- 强化 100% 成功、0 RNG；Gold + Equipment Essence + slot level increment 必须原子提交。
- active battle 中强化不反向修改当前 CombatState，下一 encounter 才使用新属性。
- 装备分解是 0 RNG 的 Inventory ownership → ResourceWallet Essence 原子事务；batch 不允许部分提交。
- Auto Salvage V1 只处理本次新掉落、确定被当前同槽装备支配的 Common；Rare / Epic / Legendary 一律保留。
- Auto Salvage 在完整 Loot / Equipment 生成并进入 Inventory 后执行，不能改变 Loot RNG consumption 或 EquipmentInstance 生成序列。
- Auto Salvage 失败时装备保留、Essence 不增加，不回滚已合法 battle reward / Loot / Stage progression。
- realm-gated feature 统一使用数据驱动 Feature Unlock Resolver，`global_layer` 是权威；M6 首批为 `slot_enhancement` 与 `auto_salvage`，均炼体境一层解锁。

### 5.3 M7 Save 硬规则

- Save v1 只保存明确长期事实；不得 dump runtime、CombatState、Session phase / timer、pending intent、last result 或任何 RNG state。
- Character 以 `global_layer` 和完整 `profession_progress` 为权威；realm / minor layer 与 active profession cache 在 Load 时派生。
- `CharacterState.slot_enhancement_levels` 继续只是 legacy placeholder；Save v1 只恢复独立 `SlotEnhancementState`。
- Equipment 保存完整已生成事实且 Load 不重新 roll；Inventory / Loadout ownership refs 全局唯一、无悬空、无重复 owner。
- production Equipment identity 使用独立长期单调 serial，不使用 gameplay RNG，也不再依赖 Session event / battle counter。
- Load 必须先完整 decode / validate，再应用 live domain；失败不得留下半恢复状态。
- 本地文件使用 `user://save.json`、verified temp replacement 与上一份有效 `save.bak`；主档 parse / validation failure 才 fallback backup。
- M7-01 的 SaveService 是唯一 persistence framework；M7-02 只在正式 domain runtime 就绪后接入 startup Load、deferred autosave、periodic 与 exit save。
- Load 不恢复 Session / Combat 现场，也不因启动成功立即改写 `saved_at_unix`；坏主档且无合法 fallback 时必须保持 persistence disabled，不能静默覆盖旧文件。
- autosave 只响应成功提交的长期变化；victory 必须完成 Reward → Loot → Inventory → Auto Salvage 后再保存，Save failure 不回滚 gameplay transaction。
- M7-02 不实现 Offline elapsed / settlement / Loot / UI；这些内容留给 M7-03 / M7-04。
- M7-03 使用 `offline.json` 的 604800 秒 cap 与 1800 秒 chunk；每个 chunk 只运行一场正式 representative CombatEngine，7 天最多 336 场，不按 estimated victories 逐场模拟。
- Offline 正式收益为 Character EXP、Cultivation、Gold、active Profession EXP、每个完整有效 chunk 最多一次 normal Equipment Loot opportunity，以及 Safe Common Auto Salvage 实际产生的 Equipment Essence；不推进 Stage、不首次击败 Boss、不发 Boss Core / first-clear reward、不自动突破。
- Offline Combat / Loot RNG 从原 `saved_at_unix` + farming stage 派生且彼此 / production RNG 隔离；Equipment identity 继续使用持久化 serial。
- loaded startup 在长期 restore 后、正常 UI / interaction 前执行 Offline；正数 elapsed 成功后立即 Save。Offline 或 immediate Save technical failure 必须通过现有 SaveService restore 回到结算前全部长期状态并阻止启动。
- Main 的最近成功 Save anchor 单调；clock rollback 时 Offline=0，之后任何正式 Save 使用 `max(now, anchor)`。startup Offline result 只保留于内存供 M7-04 UI，不能进入 Save v1。
- M7-04 Offline Summary 只能展示 `MainController.get_startup_offline_result()` 的副本；UI 不得持有 OfflineService、重新 settle、发奖、修改长期状态或触发关闭 Save。同一 Main 只展示一次，startup failure 继续走既有错误路径。

### 5.4 M8 Farming / Save v2 / Client Settings 硬规则

- `highest_cleared_stage` 是历史 first-clear truth；`highest_stable_normal_stage` 是系统维护的自动安全 Normal；玩家 selection 不得覆盖二者。
- `progression_target_stage` 在未完成时只由 `highest_cleared_stage + 1` 派生；不持久化第二套 target。
- `selected_farming_stage_number = 0` 表示自动；positive 必须存在、已通关且为 Normal。Elite / Boss 不允许手动 farming。
- `online_activity_mode` 只允许 `progression / farming`；`current_stage_number` 仅为当前 / 下一 encounter runtime Stage，不进入 Save v2。
- Farming victory 使用正常 repeat-clear Reward / Loot / Safe Auto Salvage，`first_progression_clear = false`；不得推进历史、重发 Boss Core 或倒退任何解锁。
- 自然 progression 的 Normal / Elite defeat 继续 revive → retry，不新增 N 连败 fallback；从 farming 发起的 progression challenge 失败后恢复此前 resolved farming stage。
- Boss 三连败 fallback 保留，目标使用严格 resolved farming stage 并进入 farming mode；从 farming 再挑战 Boss 的第一次失败即恢复 farming。
- Farming selection / routing request 的 gameplay rejection 与 no-op 0 RNG、无 Save dirty；非法 persisted selection 是 technical / persistence failure，不能静默 fallback。
- next-encounter boundary：完成当前 encounter fact、Reward / Stage progression 并固定 immutable Loot metadata → timer → pending breakthrough → explicit M8 route → challenge-failure / Boss fallback / scheduled route → target validation → pre-flight → seed allocation / accepted start。实际 Loot ownership 继续由既有 Main post-advance pipeline 在同帧 Save 前完成。
- Save v1 exact schema 永不原地扩展。Save v2 顶层不新增 navigation object；`progression` exact fields 为 `highest_cleared_stage / highest_stable_normal_stage / progression_complete / selected_farming_stage_number / online_activity_mode`。
- v1→v2 只做 narrow migration：版本对应 exact validation → migration plan → validate v2 → restore plan → live snapshot / apply / final validation / rollback。Load / migration 不写盘，完整 startup 后第一次正式 Save 才写 v2。
- Primary / backup 分别按声明版本验证；primary v2 invalid 可以恢复合法 backup v1 + migration。Migration failure 禁用 persistence，保留 live runtime 原状态或完整 rollback，并保持原文件不被覆盖。
- Online / Offline 共用严格 farming resolver；M8 只改变 Offline farming-stage source，M7 7-day / chunks / Reward / Loot / RNG / immediate Save / duplicate prevention / rollback / anchor 规则全部冻结。
- Office mode、60 / 30 / 10 FPS 与 static presentation 使用独立 `ClientSettingsService`，唯一默认值为 off / 60 / off；正式路径为 `user://settings.cfg`，测试路径可注入。缺失文件不写盘；解析、section、字段、类型或 FPS 枚举任一无效时整组回默认且不修文件；unknown keys 忽略。
- 只有显式有效修改才保存 Client Settings；非法 FPS 拒绝且不改 runtime / 文件。保存失败允许当前进程 presentation runtime 生效，但只报告非致命 Client Settings error，不禁用 gameplay persistence 或进入 Session technical stop。
- Production FPS adapter 只写 `Engine.max_fps`；Main 继续把实际 `delta` 原样传给 `Session.advance(delta)`。Static Presentation 在 M8-05 只是 runtime flag，不得 pause SceneTree / Session、停止 Loot / Save event processing 或改变 timestep / RNG。
- F10 直接处理 `InputEventKey`：只响应 press，release / echo 不重复；不依赖 InputMap，不修改 `project.godot`。M8-06A 实现 office 可视布局与 controls；M8-06B 才实现 low-refresh scheduler 与 animation suppression。
- M8-06A 的 PresentationPanel 在 Normal / Office 均可见；visible office toggle、FPS metadata option 与 static toggle 只调用 M8-05 正式 Main setters。程序同步 controls 必须受 refresh guard 保护，不能重复保存或重复应用 FPS。
- OfficePanel 只显示紧凑正式摘要；activity 使用 `online_activity_mode`，location 使用 `current_stage_number`，progression / farming 分别复用 M8-04 derived helper / `FarmingStageResolver`。Character / Wallet / last result / last settlement / growth feedback 不得从 Normal Label 文本反向读取。
- Office major event 只允许 bounded runtime-only cursor + 最近一条中文摘要；不得写 Save、复用 gameplay Save cursor 或建立长期 statistics。M8-06A 不得修改逐帧 refresh cadence、CombatLog redraw 或 `_process()` pipeline；M8-06B 才处理 low-refresh / static scheduler。
- M8-06A Code Review 已确认：PresentationPanel / OfficePanel visibility、关键错误可见性、controls refresh guard、FPS int metadata、Main setter → adapter → `Engine.max_fps`、static runtime-only flag、正式 Office summary truth 与“瞬杀”语义均符合契约。Presentation 操作不得触发 gameplay Save dirty 或改变 Character / progression / wallet / equipment / Combat / RNG；Session routing 与 Save schema 保持不变。
- M8-06B automatic full refresh policy 冻结为：Normal non-static 每 frame、Office non-static 0.5 秒、Static 2.0 秒且覆盖 Office；target FPS 不参与 cadence。MainController 只持有 runtime accumulator / force flag；large delta 每 process 最多一次 full refresh，`refresh_from_session()` 始终立即执行并重置 accumulator。
- `_process(delta)` 必须每 frame 保持 Session.advance(raw delta) → Loot → Session Save events → periodic Save → CombatEvent drain → presentation observation → conditional visual refresh。重大 Session event、Main runtime / persistence error bypass interval；不得改 event stream、Save dirty、gameplay state 或 RNG。
- CombatEvent 永远 drain / format 到 capped 100 buffer；Office / Static 只冻结 RichTextLabel redraw，返回 Normal non-static 时一次 flush 最新 buffer，explicit clear 必须同步清 buffer / visual / dirty。Retained-equipment event 只能在 Auto Salvage 完成后按最终 `EquipmentInventory.has_item()` 观察，不得在 final ownership 前提示、改变 ownership / Save / RNG 或建立 history。
- Normal + Static 的重大事件必须投影到 OfficePanel 外的共享 `StaticMajorEventValue`，并与 Office surface 复用同一 `_office_major_event_text` / cursor / mapping。该 surface 仅在 office=false + static=true 且有事件时可见；office=true 时只显示 `OfficeMajorEventValue`，不得展示整个 OfficePanel 来模拟 Static，也不得新增第二观察器、history 或 retained-equipment state。
- 当前 Main / Office 无实际 AnimationPlayer、Tween 或持续非必要 animation；M8-06B 未建立 speculative animation framework。M8-06 已 Completed / Approved；未收到正式 M8-07 任务时不得开始 M8-07。

### 5.5 M10 Boss Mechanic 硬规则

- 正式链路固定为 `Stage → boss_mechanic_id → BossMechanicRepository → BossMechanic Registry / Runtime → CombatEngine`。
- `boss_mechanics.json` 保存 behavior / parameters；Stage 保存 encounter identity、Boss display name 与 mechanic reference。禁止按 Stage 10 / 20 / 30 / 40 / 50 选择 behavior strategy。
- Boss mechanic mutable state 只属于当前 battle；下一 encounter 必须构造全新 state。`CombatEngine.get_state()` 只暴露 detached snapshot。
- 同时间戳顺序为 `boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`；large delta 必须逐个跨越 boundary，不漏 trigger。
- Boss incoming modifier 位于现有 outgoing modifiers / critical 之后、既有 `_deal_damage()` 之前；不得建立第二套 damage settlement。
- 深渊猎手只在当前 critical damage packet 完成后增加 DEF stack，不能反向改变触发 packet；同时间戳后续 hit 必须读取新 DEF。
- 五种 mechanic 全部 0 RNG，不得自行调用 Combat / Session / Loot RNG。
- mechanic config / mapping / dependency 必须在 Session battle seed 分配前完成 preflight；invalid preflight 不消耗 seed。
- CombatEvent 使用稳定 `boss_mechanic` type + action/state payload；UI / CombatLog 只消费 config 与 CombatState snapshot，不维护 mechanic truth。
- Save v2 不变，不保存 active mechanic state；Offline 继续只使用 resolved Normal Stage，不模拟 Boss mechanic。
- M10 不实现 Boss Score、第二技能、职业被动、Legendary Rule、套装、闭关、新境界 / 新区域 / Stage 51+、Save v3 或 Offline 稳定度系统。

## 6. 数值实现规则

以下必须配置化 / 数据化：

- 角色经验公式与境界层倍率
- 职业经验公式与里程碑
- 小层 / 大境界修为需求
- major realm 顺序、minor layer count
- required Boss Core resource id / amount
- progression resource id / 中文名
- feature unlock key / minimum global layer
- Stage first progression clear material reward
- 怪物 HP / ATK / DEF / 奖励
- Stage materialized `exp_reward / gold_reward / cultivation_reward / profession_exp_reward`
- Boss first progression clear Character EXP bonus policy
- 敌人默认 APS 等 runtime 参数
- Boss mechanic id / type / parameters、Boss Stage mapping 与中文名称 / 描述
- 技能 CD、倍率、段数、暴击、DOT 参数
- encounter transition、revive、Boss fallback threshold、Boss hint、Session transition guard
- 装备槽位 Base、品质倍率、词条 Tier、装备掉率 / 传奇保底
- 装备 rarity salvage yield
- 槽位强化等级范围、倍率、金币 / 精华成本
- 战斗力公式

不得把当前具体数值散落在 UI、Session 或 Combat 脚本。

StageRepository 的 materialized Stage 数据是 runtime 关卡奖励真相源；不得再次套 Normal / Elite / Boss EXP / Gold / Cultivation multiplier。

## 7. M1 战斗运行时硬约束

- 普攻第一发在 `1 / APS`，不是 t=0。
- 第一主动技能 t=0 Ready 并自动释放。
- 技能和普攻独立计时器。
- 同时间戳从 M10 起：Boss mechanic → DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期；无 mechanic 的 Normal / Elite 保持既有五类相对顺序。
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

## 9. M4 Reward / Progression、M5 Breakthrough 与 M6 Equipment Progression 专项规则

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

### 9.3 M6

- M6-01 已完成 data contract / state / resolver 基础并 Code Review Approved / merged。
- M6-02 已完成正式 Manual Salvage + Equipment Essence ownership transaction 并 Code Review Approved / merged。
- M6-03 已完成 Slot Enhancement transaction 并 Code Review Approved / merged。
- M6-04 已完成 EquipmentStatAggregator / Comparison / next encounter 接入并 Code Review Approved / merged。
- M6-05 已完成 Safe Common policy、settings / feature gateway 与 Loot post-Inventory pipeline，并 Code Review Approved / merged。
- M6-06 已完成 Main Equipment Essence / Manual Salvage / Slot Enhancement / Safe Auto Salvage / rarity name color UI 与 Debug fixtures，并已 Code Review Approved / merged。
- M6-07 已完成 50 项最低 acceptance、rarity visual addendum、完整 M2～M6、deterministic / FPS / large-delta、RNG isolation、soak 与 Main production smoke，并已 Code Review Approved / merged。
- M6 已完成并冻结；后续里程碑不得重写其正式 Equipment Progression 边界。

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
- M5：Realm / Breakthrough / Boss Core / ResourceWallet materials / Session boundary / Main UI / Debug，Completed
- M6：Completed / Approved / merged
- M7：Completed / Approved / merged；GitHub Issue #8 Closed / Completed
- M8：Completed / Approved；GitHub Issue #9 Closed / Completed；Finalization checkpoint `410cf159e6c130e1f44e08939ef664dfa7918c31`
- Post-M8 UI Hotfix：Completed / Approved；Issue #10 Closed / Completed；implementation checkpoint `1c0b41f28a077ab86ea575c4a0b67375b212f26a`；Code Review Fix checkpoint `a87a5e2a3d9b37ce3852f1be6277bac68777d2a9`
- M9：Completed / Approved；GitHub Issue #11 Closed / Completed；Final Validation checkpoint `a6219c4b843f880371e8512b591e02b10fd3ea5d`

当前：

- M10-00：**Completed / Approved**
- M10-01：**Completed / Approved；final checkpoint `f3212c952057d713e85d70f42bc19e66dbb56732`；Independent Re-review Approved**
- M10-02：**Completed / Approved；final checkpoint `d8fda33a6fcc029d9a1b62ea6eb5785b8d54a449`；Independent Review Approved**
- M10-03：**Completed / Approved；final checkpoint `b65180f9a4c95a5e2af54b12960d297565d4dcb2`；Independent Review Approved**
- M10-04：**Completed / Approved；final checkpoint `da0369a98fa24594543e26cd10a9840c39c40dd9`；Independent Review Approved**
- M10-05 / M10 overall：**Completed / Approved；final checkpoint `98a9c42dff34a28961f2c4d89a9d0d762a288af8`；Issue #12 Closed / Completed**
- M11 Batch A：**Completed / Approved；Independent Review #1 Approved；checkpoint `4ffcff188d59dc901ef6f1711a434f335f82bdcf`；Issue #13 Open**
- M11 Batch B：**Completed / Accepted；checkpoint `79e5628538338a3f47168dc1008177ab9cd6e439`；Quick Risk Review PASS；Human Acceptance PASS**
- M11 Batch C：**Completed / Accepted；checkpoint `26653f383dcb5949dafea86c516c09ed77d72c00`；Quick Risk Review PASS**
- M11 Batch D：**Completed / Accepted；checkpoint `996548142c8adbc7571ce5e39951470d62763c3f`**
- M11 Batch E：**Implementation Complete / Human Acceptance + Independent Review #2 Pending**

M10-04 presentation 入口为 `scripts/ui/boss_mechanic_presenter.gd`、`scripts/ui/combat_log_formatter.gd` 与 Main BattlePanel 的 `BossMechanicSection`。UI 只消费 active enemy resolved config 与 detached `combat_state["boss_mechanic"]`：Boss 名称 / description 不按 Stage number 复制，stack / multiplier / phase / shield 不由 Main 累计；Normal / Elite / invalid contract 必须隐藏并清空。CombatLogFormatter 的第二个 Boss config 参数保持默认空字典兼容旧 caller，production 传正式 config；未知 boss action 使用中文状态更新 fallback。M10-04 不修改 CombatEngine、mechanic runtime、balance、CombatEvent production、RNG、Save 或 Offline。

M10-05 final validation 入口为 `tests/m10_05_test_runner.gd` 与 `tests/test_m10_05_final_validation.gd`。新增 suite 只做跨系统验收：正式五 Boss mapping / registry / event / result 与统一 determinism fingerprint、同 Engine 五机制 reset、真实 Session retry / fallback / challenge return、同 Session Stage 50 completion / terminal repeat、mechanic RNG isolation、Normal / Elite、真实 event → Formatter / Presenter。Final runner 复用 M10-01～M10-04、Session progression / routing、Save v2 与 OfflineService 直接相关 suite；不以 historical Finalization 或 soak 代替风险匹配证据。M10-05 未修改 production code、balance、scene 或 M10 Spec。

M8-06B implementation checkpoint `fe9a5a6d3a54dc89165fc396a91fde96f43a1c37` 验证为 targeted 1 suite / 115 assertions / 0 failures 与 directly related regression 7 suites / 1925 assertions / 0 failures；Code Review Fix checkpoint `f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648` 验证为 targeted 1 suite / 143 assertions / 0 failures、Main UI / M8-06A Office UI directly related regression 2 suites / 398 assertions / 0 failures。该记录为历史子阶段验证；最终 M8 状态以上述 Completed / Approved 为准。
- M8-06A 历史 checkpoint 最终验证：targeted 1 suite / 138 assertions / 0 failures；Main UI、M8-05 Client Settings / Main integration、M8-04 Farming UI directly related regression 4 suites / 499 assertions / 0 failures。当时未运行 ordinary full regression、M8-06B scheduler tests、M8-07 final FPS matrix 或 soak；该记录不覆盖当前 M8-06B 状态。
- M8-05 Code Review 确认：独立 Client Settings、strict whole-group fallback、explicit-save / nonfatal save-failure、`Engine.max_fps` adapter、unchanged `Session.advance(delta)` pipeline、static runtime-only flag、F10 non-echo press 与 Save v2 / gameplay state / RNG 隔离均符合正式契约；M8-06 可视 UI / low-refresh presentation 未实现。
- M8-05 最终验证：Client Settings + Main integration targeted 2 suites / 143 assertions / 0 failures；Main UI / process、BattleSession determinism 10 / 30 / 60、Save v2 schema directly related regression 3 suites / 1587 assertions / 0 failures。未发现跨系统影响，未运行 ordinary full regression、M8-07 final FPS matrix 或 soak。该记录为 M8-05 当时的历史验证状态，不覆盖最终 M8 Completed / Approved。

## 13. 每次代码改动前

Codex 应先：

1. 阅读相关 Decision。
2. 阅读当前正式 Spec、Issue 和当前子阶段范围；若当前没有已批准里程碑，则停止实现并报告需要 Design Review。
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

数据字段、Validator、Repository、Result、局部 Progression / Realm / Feature Unlock resolver、ResourceWallet、SlotEnhancementState：相关 unit tests + 必要 integration + fixture / contract 检查。

### 高风险

BattleSessionController、encounter boundary、Reward settlement timing、CombatState snapshot、RNG isolation、Wallet / Breakthrough / Salvage / Enhancement atomicity、large delta：

- 直接相关 unit / integration
- deterministic / snapshot / RNG isolation regression
- 涉及 Session 时检查 10 / 30 / 60 FPS + large-delta
- 涉及 M3 共存时检查 Loot isolation

### Milestone Finalization

每个里程碑 Finalization 执行该里程碑正式 acceptance、跨系统回归、Main production smoke 与最终 Review。M5-07 已按此流程完成并通过 38 / 38 acceptance；M6-07 已通过冻结的 50 / 50 acceptance 并完成 Code Review / merge。

所有改动仍应检查 `git diff --check`、Schema、中文 ID 分离、数值与正式文档一致性；正式新规则需要同步 CHANGELOG / 状态文档。

## 15. 禁止事项

- 不扩大 / 重写已冻结 M2 或已完成 M3 / M4 / M5，除明确 maintenance。
- 不借 M6 重写 Equipment / Loot / Reward / Progression / Breakthrough 已批准边界。
- 不把单装备、单 Boss、单 Stage 逻辑散落硬编码在 UI / Session。
- 不以动画信号决定伤害、结算或突破时机。
- 不让 CombatEngine 负责奖励、掉落、最高关、复活、Character / Profession EXP、Cultivation、Gold、Boss Core、Breakthrough、Salvage 或 Enhancement。
- 不让 Main 在 Session.advance 返回后补发必须在 encounter boundary 生效的成长 / 突破。
- 不让 UI 自己计算关卡、revive、Boss fallback、成长、Readiness、breakthrough、salvage yield 或 enhancement result。
- 不在 active battle 直接改 current Stage 或 Character realm。
- 不在 pre-flight 前消耗 battle seed，不 rollback/reuse 已分配 seed。
- 不把 timeout 当玩家 defeat。
- 不为 M4 Reward / M5 Boss Core / Breakthrough / M6 Salvage / Enhancement 新增 RNG 或复用 Combat / Session / Loot RNG。
- 不把 Boss Core 塞进 Equipment Loot。
- 不把 Breakthrough Readiness 做成未批准的持久化 grind resource。
- 不让修为只检查门槛却不在成功突破时消费。
- 不顺序 add Gold、再 add Core 来假装 Reward atomicity；正式跨资源提交必须走 Wallet atomic delta。
- 不在 pending breakthrough 提交前创建下一 encounter。
- 不把 `CharacterState.slot_enhancement_levels` 恢复为 M6 production truth，也不与 `SlotEnhancementState` 做双写同步。
- 不用 BattlePower 作为 M6 Auto Salvage V1 的垃圾装备真理。
- 不自动分解 Rare / Epic / Legendary。
- 不在 Loot 完整生成之前跳过装备生成来实现 Auto Salvage。
- 不把 realm feature unlock 写成散落在 UI / Service 的 realm-name if/else。
- 不把 `current_stage_number` 写回 Save v2 或重新解释为 progression / farming 长期 truth。
- 不让手动 farming 修改 highest clear、highest stable normal、first-clear / Boss Core 历史、progression complete 或已有解锁。
- 不允许 Elite / Boss 进入 M8 V1 手动 farming selection。
- 不把非法 persisted farming selection 静默回退为 highest stable 或任意 Stage。
- 不让 M8 routing 绕过 pending breakthrough、target pre-flight 或 seed allocation 边界。
- 不建设超出 M8 需要的通用 Save migration framework，也不在 migration / restore 完成前写盘。
- 不把 Office / FPS / static presentation 写入 gameplay Save 或用于改变 simulation timestep / RNG。
- M11 Batch D 已 Completed / Accepted。Batch E 最终 UI 与 production wiring 已 Implementation Complete，等待 Human Acceptance 与 Independent Review #2；不得关闭 Issue #13，也不得把 M11 overall 标记为 Completed / Approved。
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

后续里程碑继续根据实际跨系统风险选择，不固定套用一个档位。

### 16.3 xhigh

任务需要明显更多跨系统生命周期 / 原子性 / Session 推理时使用 **xhigh**。

典型：Session / snapshot / deterministic / RNG isolation / atomicity 交织，复杂跨系统 bug，大型迁移，复杂 Code Review。

M6-04、M6-05、M6-07 很可能需要 xhigh，但应在实际提示词下发时根据实现范围再次判断。

### 16.4 max

max 只用于 xhigh 仍无法稳定解决的复杂跨系统根因、仓库级重大架构重构或关键 Final Review 高风险疑点，不因“任务重要”常驻使用。

### 16.5 档位选择责任

用户无需每次询问。ChatGPT 给实现提示词时自行判断：默认 high；需要 xhigh / max 时在可复制提示词外说明原因。不要把 reasoning effort 写进提示词正文并假装能配置模型。

### 16.6 任务规模分级与重复调用门槛

后续开发不得把所有任务机械套用完整里程碑流程。

- **小 Hotfix / 小 UI / 小 Bug**：默认流程为“ChatGPT 一次性分析并冻结完整验收 → 1 次 Codex 实现 / 测试 / 必要文档 → 用户 Push origin → ChatGPT independent review → 完成”。只有 Review 发现真实 blocker，才允许第二次 Codex Review Fix。
- **普通子里程碑**：默认“设计冻结 → 1 次 Codex → Push → Review → 必要 Fix → Approved”。Review 过程状态优先放 Issue，不要求每一步同步到多份正式 docs；文档只记录长期有效的设计、行为、契约和最终结果。
- **正式大里程碑 / 跨系统高风险任务**：只有涉及正式规格、Save / Load、Session ownership、跨系统事务、复杂时序或 Finalization 时，才使用完整严格流程；整个大里程碑最终结束时最多做一次正式状态收口，不对子里程碑机械重复 docs-only 收口。
- **禁止纯状态 Codex**：不得仅为了把 `Review Pending` 改成 `Approved`、更新无产品价值的流程文字或制造审计轨迹而再次调用 Codex。状态必须保持正确，但可由 ChatGPT 在 Review 后直接同步 Issue / 必要文档，不额外制造实现轮次。
- **再次调用前硬检查**：每次准备再次调用 Codex 前，ChatGPT 必须先判断“这次是否会产生代码、测试或长期有效的项目文档价值？”如果答案是否定的，则不得调用 Codex。
- **停止条件**：每一步先判断当前是否还有实际工作需要完成；若没有，直接结束，不制造下一步。
- Post-M8 UI Hotfix 的第二次 Codex 源于第一轮验收遗漏动态 feedback 高度，这是前置分析漏项，不作为正常流程成本模板；原计划的第三次 docs-only Codex 已取消，后续不得重复。
