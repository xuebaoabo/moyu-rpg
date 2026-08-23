# 《摸鱼修炼录》M7 本地存档与离线收益闭环规格

**版本：v0.1.1**

**状态：Design Review Approved / Final**

**日期：2026-08-23**

**技术基线：Godot 4.7.x + GDScript**

**前置里程碑：M0～M6 Completed / Approved；M7-01～M7-03 Code Review Approved**

> 本规格自发布起取代 `M7_SAVE_OFFLINE_SPEC_V0.1.0.md`，成为 M7 当前正式规格。v0.1.0 保留为历史基线。v0.1.1 纠正 Offline Equipment Loot 范围，并把 M7-03 的 bounded settlement、RNG、时间锚点和失败回滚契约正式化；Save v1 数据契约不变。

---

## 1. M7 目标与边界

M7 在现有长期成长、关卡、奖励、装备、分解与槽位强化之上建立跨进程闭环：

**在线成长 → 自动保存 → 退出 → 启动恢复长期状态 → 按最高稳定普通关结算最多 7 天 Offline → 立即保存 → 进入新的安全在线 Session。**

M7 只实现单机单档本地持久化与 Alpha 首版 Offline。以下内容不属于 M7：多存档、云存档、加密、防作弊、checksum、通用 migration framework、战斗 checkpoint、Session/Combat/Loot RNG cursor 持久化、传奇保底 runtime、Offline UI 以外的复杂事件系统。

---

## 2. Save v1 正式契约

### 2.1 文件与版本

```text
user://save.json
user://save.bak
save_version = 1
```

正式文档顶层字段为：

```text
save_version
saved_at_unix
character
progression
wallet
equipment
gameplay_settings
```

SaveService 从正式领域对象构造明确 Dictionary，再编码为 JSON。禁止直接 dump Node、Resource、完整 BattleSessionState 或任意 runtime object。

### 2.2 只保存长期事实

Save v1 保存：

- Character 的 `level`、`current_exp`、`global_layer`、`cultivation`、permanent foundation、active profession 和完整 `profession_progress`；
- progression 的 `current_stage_number`、`highest_cleared_stage`、`highest_stable_normal_stage`、`progression_complete`；
- ResourceWallet 的 Gold 与正式材料；
- EquipmentInstance 已生成完整事实、Inventory 顺序、Loadout ownership、独立 Equipment instance serial；
- 独立 SlotEnhancementState；
- AutoSalvageSettings。

Save v1 不保存：

- CombatState、EnemyState、当前 HP、技能 CD、DOT/status、CombatEvent；
- Session phase/timer、Boss 连败、boss failure stage、pending challenge、pending breakthrough、last result、technical stop 与 event log；
- Session / Combat / Loot RNG state；
- Offline startup summary。

`global_layer` 是境界正式长期事实，major realm / minor layer 在 Load 时派生。`profession_progress` 是职业成长唯一完整真相，active profession 的 level/exp 缓存不得形成第二套可冲突 Save truth。`CharacterState.slot_enhancement_levels` 是 legacy placeholder，不进入正式 Save；独立 SlotEnhancementState 是唯一强化真相。

### 2.3 Equipment ownership 与历史 roll

Equipment 使用实例事实表加 ownership 引用：

- 每个 `instance_id` 全局唯一；
- 每个实例恰好由 Inventory 或一个 Loadout slot 持有；
- 禁止重复 ownership、悬空引用、无人持有实例和错误槽位引用；
- `next_equipment_instance_serial` 必须不会与已保存 ID 冲突；
- Load 直接重建已生成的 template、ItemLevel、rarity、main stats、affix id/tier/value kind/value，不调用 EquipmentGenerator，也不重新 roll；
- validator 保留正式引用、Tier/ItemLevel、value kind、finite numeric 与运行安全检查，但不得用当前 generation `value_range` 否定历史已生成 affix value，也不得把 roll range 当作防作弊。

### 2.4 安全写入、Load 与失败

Save 先写临时文件并重新 decode/validate，验证成功后替换主档；替换已有合法主档前保存为 `save.bak`。主档 parse/validation 失败时允许恢复合法 backup。

Load 必须先完整解析、验证并构造 restore plan，再应用 live domain state。应用失败必须恢复调用前状态，不留下半恢复，但不建设通用 transaction framework。

主档和 backup 均不可用时进入明确安全失败并保留原文件，禁止静默进入 new game 后用 autosave 覆盖旧档。

---

## 3. Runtime Save / Load 集成

production Main 在 balance、repositories 和正式领域 runtime 就绪后 Load/restore，再初始化正常交互与 UI。无存档进入 new game；合法主档或 backup 恢复长期状态；启动后的 Session 必须是新的 idle / paused 安全状态，不恢复任何旧 Combat/Session 现场。

长期操作成功提交后使用简单 dirty/deferred save；同一帧/同一批变化合并。正式触发点包括 victory 完整长期 pipeline、Equip/Unequip、Manual/Auto Salvage 的实际变化、Slot Enhancement、AutoSalvageSettings change、Profession change、Breakthrough、periodic fallback 与 normal exit。rejection/no-op 不保存。

victory autosave 必须在 Reward → Loot → Inventory → Auto Salvage 全部完成后，避免产生奖励已保存而同场 Loot 未保存的中间 checkpoint。普通 gameplay Save 失败不回滚已完成 gameplay transaction，应记录 persistence error 并保留重试机会。

---

## 4. Offline 时间与配置

### 4.1 时间公式

Offline 只使用成功 Load 的原始 `saved_at_unix`：

```text
raw_offline_seconds = now_unix - saved_at_unix
offline_seconds = clamp(raw_offline_seconds, 0, max_offline_seconds)
```

正式配置：

```text
max_offline_seconds = 604800
settlement_chunk_seconds = 1800
```

new game 没有时间锚点，不执行 Offline。`now <= saved_at_unix` 时结算 0；超过 7 天只结算 7 天。M7 不做系统时钟防作弊。

### 4.2 单调 Save anchor

Main 在成功 Load 后维护最近成功 Save anchor。每次正式 Save 的时间为：

```text
max(current_unix_time, last_successful_save_anchor)
```

只有 Save 成功后才更新 anchor。若系统时钟回拨到已加载 anchor 之前，Offline 为 0，后续 deferred/periodic/exit Save 也不得把 `saved_at_unix` 写回更小值。不得新增 `last_exit_time` 或第二套 Offline 时间真相。

---

## 5. Farming stage

M7 Alpha 首版直接使用已持久化的 `highest_stable_normal_stage` 作为 Offline farming stage truth。结算前必须验证：

- stage number > 0；
- stage number <= `highest_cleared_stage`；
- StageRepository 中存在；
- `enemy_type_id == "normal"`。

唯一的 no-farming-stage 合法状态是尚未通关任何关卡：`highest_cleared_stage == 0 && highest_stable_normal_stage == 0`。该状态即使存在正数 Offline elapsed 也成功结算为 0 chunks、0 rewards、0 Loot，随后仍由 Main 立即保存以消费这段 elapsed 并推进安全 Save anchor；不得默认解锁、刷取或奖励 Stage 1。

`highest_stable_normal_stage == 0` 但 `highest_cleared_stage > 0`、stable stage 大于 highest cleared、StageRepository 不存在该 positive stage，或该 stage 不是 normal，仍属于 invalid farming progression。

最近 30 场胜率与平均剩余 HP 统计是后续稳定性判定升级方向，不属于 M7；M7 不新增战斗历史或稳定性统计 Save 字段。

---

## 6. 30 分钟 bounded settlement

Offline 不逐帧运行，不创建 BattleSessionController，也不按估算胜场逐场循环。

将有效 Offline 时间依次切为最多 1800 秒的 chunks。7 天最多处理 336 chunks；最后一个不足 1800 秒的 partial chunk 仍可结算基础成长，但没有 Loot opportunity。

每个 chunk：

1. 使用当前已恢复且已包含前序 chunk 成长的 Character、active Profession、Equipment Loadout 与 SlotEnhancementState 构造正式最终属性；
2. 使用 farming stage 的 StageRepository / EnemyFactory / SkillRepository / CombatEngine 正式数据；
3. 用独立 Offline combat RNG seed 创建一场代表性 CombatEngine；
4. 调用 `run_to_completion()`；
5. 若结果为 victory，令 `cycle_seconds = battle duration + session_runtime.encounter_transition_seconds`；该值必须 finite 且 > 0；
6. `estimated_victories = floor(chunk_seconds / cycle_seconds)`；非 victory 时为 0；
7. 按估算胜场聚合并提交本 chunk 的基础成长；下一 chunk 基于成长后的状态重新估算。

禁止对 `estimated_victories` 逐场创建 CombatEngine、逐场调用 `settle_victory` 或逐场生成 Loot。代表战斗失败/超时不得伪造胜利或推进 Stage。

---

## 7. Offline 基础成长收益

正式收益范围：

- Character EXP；
- Cultivation；
- Gold；
- 当前 active profession EXP。

Offline reward context 永远使用 `first_progression_clear = false`。BattleRewardResolver 从正式 materialized stage 获取每胜奖励；不应用 Boss first-clear multiplier，不产生 first-clear materials，不发 Boss Core。

每项 `per_victory × estimated_victories` 必须 checked multiplication。聚合后复用 CharacterProgressionService 与 ResourceWallet 的正式 preview/preflight/apply 规则。多级成长、Character Lv cap、EXP overflow → Cultivation、Profession Lv cap 继续生效；Offline 不自动突破 `global_layer`。

结果摘要中的 `character_exp_gained` / `profession_exp_gained` 表示传入正式成长服务的 grant；`cultivation_gained` 表示实际总 Cultivation 增量，包含等级上限 EXP overflow 转化；Gold 表示实际 Wallet 增量。

Offline 不修改 `current_stage_number`、`highest_cleared_stage`、`highest_stable_normal_stage` 或 `progression_complete`。

---

## 8. Offline Equipment Loot

每个完整 1800 秒 chunk，只要 `estimated_victories > 0`，最多产生一次 Equipment Loot opportunity。partial chunk 没有 opportunity。因此 7 天最多 336 次 opportunity，而不是按估算胜场生成。

每次 opportunity 复用正式 LootRepository、LootGenerator、EquipmentGenerator、EquipmentInstanceSerial、EquipmentInventory 和 AutoSalvageService：

- farming stage 是 normal，继续使用当前 normal equipment drop chance、rarity weights、ItemLevel range 与 affix generation；
- 可构造仅用于本次 Offline 的 synthetic victory metadata，不写入 live BattleSessionState；
- Equipment identity 使用已持久化的独立 serial，不使用 Session event/battle counter 或 gameplay RNG；
- 生成成功的 Equipment 先完整进入 Inventory ownership；
- 不自动装备；
- production 尚未实现的 Legendary pity 不在 M7 新增或持久化。

Loot opportunity 是一次正式 normal drop roll，因此 opportunity 可以合法地产生 0 件装备。

---

## 9. Safe Auto Salvage 与 Equipment Essence

Offline 新装备进入 Inventory 后，按已保存的 AutoSalvageSettings 调用现有 AutoSalvageService：

- 只有 setting 开启且 `auto_salvage` feature 已解锁时执行；
- 只使用 M6 Safe Common V1；
- Rare/Epic/Legendary 保留；不新增评分、推荐、容量或智能规则；
- Equipment Essence 只来自真实成功 salvage，不按时间或胜场额外奖励。

Auto Salvage 技术失败但装备按现有 ownership-first 语义安全保留时，保留装备且不回滚整个 Offline。若装备丢失、ownership 不一致或 Loot generation / Inventory ownership 本身发生不可恢复技术错误，则整个 Offline settlement 失败。

---

## 10. Offline RNG

Offline 不持久化 RNG cursor。每次 settlement 的 base seed 从原始 `saved_at_unix`、farming stage 与稳定 domain tag 派生。

必须保持：

- Offline Combat RNG 与在线 Session/Combat RNG 隔离；
- Offline Loot RNG 与 production root Loot RNG 隔离；
- Offline Combat RNG 与 Offline Loot RNG 彼此隔离；
- fixed snapshot + fixed saved_at/now 得到可复现结果；
- 不修改 CombatEngine RNG 规则和已有在线 same-seed / Loot consumption。

每个 representative combat 使用由 Offline combat base stream 分配的独立 seed。所有 Offline Loot opportunities 使用独立 root Offline loot seed stream，由正式 LootGenerator 再分配 per-opportunity seed。

---

## 11. Startup、防重复与失败回滚

loaded / recovered-from-backup 的正式顺序：

1. 完整 Load/validate Save；
2. restore 长期状态并保留原始 `saved_at_unix`；
3. 用 SaveService 构造 Offline 前 in-memory 长期 snapshot；
4. 计算并应用 Offline；
5. `offline_seconds > 0` 时立即执行正式 Save，写入不小于旧 anchor 的安全当前时间；
6. Save 成功后才允许进入正常在线 runtime / UI。

`offline_seconds == 0` 不因“执行过 Offline”强制保存。`offline_seconds > 0` 即使估算胜场为 0，也要在合法 settlement 后立即保存，以消费该时间区间并防止重复累计。

若 Offline aggregate、Loot/Inventory ownership 或 post-Offline immediate Save 发生技术失败：

- 使用现有 SaveService restore 能力恢复 Offline 前全部长期状态；
- 不进入正常在线 gameplay；
- persistence 进入明确安全失败；
- 原档时间锚点不被当作已消费；
- 不建设新的通用 transaction framework。

Safe Auto Salvage 的“失败但装备已安全保留”不属于上述全局失败。

---

## 12. Startup Offline result

M7-03 保留一个内存中的结构化结果，供 M7-04 UI 使用；它不是 Save truth。至少包含：

```text
raw_offline_seconds
settled_offline_seconds
capped_to_7_days
clock_rollback
farming_stage
chunks_processed
estimated_victories
character_exp_gained
cultivation_gained
gold_gained
profession_exp_gained
loot_opportunities
equipment_generated
equipment_retained
equipment_auto_salvaged
equipment_essence_gained
success
error
```

M7-03 不实现 popup 或 summary UI。M7-04 的独立 Offline Summary 只消费该结构化结果的副本，不持有 `OfflineService` 或领域服务引用，不重新结算、不发放奖励、不修改长期状态，也不把展示状态写入 Save v1。

`success == true && settled_offline_seconds > 0` 时，Main 在完整启动成功后展示一次摘要；new game、zero elapsed 和 initialization / persistence failure 不展示普通摘要。合法 no-farming-stage 的正数 elapsed 仍展示零收益说明；clock rollback 且 settled 为 0 时只通过 startup persistence feedback 说明本次未结算。

摘要只展示离线时长、挂机关卡、Character EXP、Cultivation、Gold、active Profession EXP、装备生成 / 保留 / 自动分解数量与 Equipment Essence。7-day cap 与 no-farming-stage 使用玩家可读说明；chunks、estimated victories、Loot opportunities、RNG 与 Save anchor 不进入普通玩家文案。关闭按钮只隐藏摘要，同一 Main 实例不重复展示。

---

## 13. 验证策略

遵守 D-024。M7-04 Finalization 已执行 Save / Offline / UI acceptance、直接相关 Balance / Main / ownership 回归、筛选后的 M0～M6 普通功能与 integration regression，以及 production Main headless smoke。

Godot 4.7.2 实际结果：M7 acceptance 10 suites / 1529 assertions / 0 failures；M0～M6 普通回归 44 suites / 5367 assertions / 0 failures；合计 54 suites / 6896 assertions / 0 failures，production Main smoke 包含于 acceptance 且通过。

M7-04 未修改 CombatEngine timing、Session timing、production gameplay RNG consumption 或 online Loot algorithm，因此未机械重跑 10/30/60 FPS、全套 same-seed、single large-delta、历史 1000-victory Loot soak、M6 200-batch ownership soak 或额外 RNG audit。

---

## 14. 子阶段状态

- M7-01 — Save Data Contract + Local Persistence Core：Code Review Approved；
- M7-02 — Runtime Save / Load Integration：Code Review Approved；
- M7-03 — Offline Reward Settlement：Code Review Approved；
- M7-04 — Offline Summary UI + Finalization：implementation complete / Final Code Review pending；
- M7 当前为 Finalization candidate；不得在最终 GitHub diff Code Review 前标记 M7 Approved / Completed 或关闭 Issue #8。
