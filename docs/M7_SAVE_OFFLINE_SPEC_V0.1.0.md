# 《摸鱼修炼录》M7 本地存档与离线收益闭环规格

**版本：v0.1.0**  
**状态：Design Review Approved / Final**  
**日期：2026-08-23**  
**技术基线：Godot 4.7.x + GDScript**  
**前置里程碑：M0～M6 Completed / Approved；M2 Frozen；M3～M6 merged**

---

## 1. M7 目标

M7 在 M0～M6 已完成的长期成长、关卡推进、奖励、装备、分解与槽位强化之上，第一次建立可跨进程持续存在的玩家进度，并完成 Alpha v0.1 的 7 天离线基础收益闭环。

目标闭环：

**在线成长 → 自动保存 → 退出游戏 → 重新启动 → 安全恢复长期状态 → 按最高稳定关卡结算离线基础收益（最多 7 天）→ 立即保存 → 继续自动战斗。**

M7 的重点是：当前长期状态不丢失、损坏存档有基础恢复、离线收益不首次突破 Boss、同一段离线时间不能重复领取。

M7 不实现战斗断点恢复、云存档、多存档、防作弊或复杂迁移框架。

---

## 2. 核心原则

### 2.1 当前需求优先，未来扩展兼容

M7 建立必要的持久化边界：版本号、正式存档结构、基础校验、备份、Offline 时间锚点与独立 Save/Offline 服务。

这些边界必须允许以后增加新长期字段与显式版本迁移，但 M7 不提前实现当前没有实际需求的通用迁移框架、多槽管理、云同步、加密、防篡改或战斗 checkpoint 系统。

### 2.2 只保存长期事实，不保存运行现场

Save 保存玩家已经获得且跨启动仍应存在的长期事实。

以下运行现场不得作为 M7 v1 存档真相：

- 当前 CombatState / EnemyState / 当前 HP；
- 技能 CD、DOT、status duration、战斗时间轴与 CombatEvent；
- Session phase、pause、intermission/revive timer；
- Boss 连败计数、pending challenge、pending breakthrough；
- last CombatResult / RewardSettlement / BreakthroughResult；
- technical stop / UI feedback / session event log；
- Session / Combat / Loot RNG 内部状态。

战斗中发生的长期状态修改（例如换装、强化）仍可保存；当前正在进行的 encounter 不保存，Load 后从完整新 encounter 开始。

### 2.3 Save v1 是明确数据契约，不直接 dump 整个 runtime

M7 使用版本化 JSON：

```text
user://save.json
user://save.bak
```

顶层必须至少包含：

```text
save_version = 1
saved_at_unix
character
progression
wallet
equipment
gameplay_settings
```

SaveService 负责从正式领域对象构造明确 Dictionary，并在 Load 时解析/验证。不得把 Node、Resource、整个 BattleSessionState 或整个 runtime 对象直接序列化为存档。

### 2.4 Load 先验证，再修改 live state

Load 不需要建设通用 transaction framework，但必须避免“加载到一半失败导致 live state 半新半旧”。

实现要求：先完整解析并验证存档数据，构造可恢复的领域数据；只有关键字段、引用关系和领域约束均通过后，才应用到 live runtime。失败时保持当前 live state 未被部分污染。

### 2.5 Offline 使用独立快速结算，不恢复在线 Session

Offline 不是把退出时的 BattleSession 接着跑，也不恢复 RNG cursor。

Offline 只使用：

- 成功 Load 的长期状态；
- `saved_at_unix`；
- 当前系统时间；
- 已保存的最高稳定普通关；
- 现有正式战斗/奖励数据源与成长服务。

Offline 不修改首次 Boss 通关历史，不推进未通关 Boss。

---

## 3. Save v1 正式内容

### 3.1 Character

保存：

- `level`
- `current_exp`
- `global_layer`
- `cultivation`
- `foundation_hp`
- `foundation_atk`
- `foundation_def`
- `profession_id`
- 所有职业的 `profession_progress`

不把以下重复/派生/legacy 字段作为 Save v1 权威：

- `major_realm`
- `minor_layer`
- 当前职业重复缓存的 `profession_level / profession_exp`
- `CharacterState.equipped_items`
- `CharacterState.slot_enhancement_levels`

Load 后由 `global_layer` 重新得到正式境界显示；当前职业 level/exp 从 `profession_progress` 恢复；槽位强化只恢复到独立 `SlotEnhancementState`。

### 3.2 Progression

保存 BattleSession 中真正需要跨启动保留的关卡进度：

- `current_stage_number`
- `highest_cleared_stage`
- `highest_stable_normal_stage`
- `progression_complete`

Load 后创建新的 Session 运行现场：

- `phase = idle`
- `is_paused = true`
- Boss 连败、pending intent、session time、battle serial、event sequence 等全部重新开始。

如果保存时正在打 Boss，Load 后只恢复到该关卡，Boss 以完整新 encounter 重新开始。

`highest_cleared_stage` 必须继续保证 Boss/Stage 首通判定不会因重启被重置。

### 3.3 ResourceWallet

保存：

- Gold
- 当前正式 `resources.json` 中的 stackable materials，包括 Boss Core、Equipment Essence 等。

Load 必须拒绝负数、溢出值和不合法资源结构；未知资源 ID 的处理按 v1 明确失败，不静默吞掉。

### 3.4 Equipment

保存每个已存在 EquipmentInstance 的完整已生成事实：

- `instance_id`
- `template_id`
- `item_level`
- `rarity`
- `main_stats`
- `affixes`

Load 不重新 roll 已有装备。

Save v1 分别保存：

- Inventory 中的装备与顺序；
- Loadout 每个正式 slot 中的装备或 null；
- 八槽 `SlotEnhancementState`；
- `next_equipment_instance_serial`。

Inventory 与 Loadout 中所有 `instance_id` 必须全局唯一；Load 不允许同一 EquipmentInstance 同时出现在两个 owner 中。

M7 将生产装备实例 ID 从 Session event/battle counter 解耦，使用独立长期单调序号生成新 ID；该序号进入 Save。此序号只解决 Equipment identity 唯一性，不承担通用实体 ID 系统职责，也不消耗 gameplay RNG。

### 3.5 Gameplay Settings

保存当前正式存在且会影响玩法的长期设置：

- `AutoSalvageSettings.safe_common_enabled`

M7 不为了未来假设提前设计通用 Settings 存档体系；以后真正加入音量、静态模式等长期设置时再扩展 v2/vNext 字段。

### 3.6 Metadata / 时间锚点

M7 v1 使用：

- `save_version = 1`
- `saved_at_unix`

`saved_at_unix` 同时作为：

- 存档时间；
- Offline 计算起点。

M7 不同时维护第二套 `last_exit_time`，避免两个时间真相源。正常退出会执行最后一次保存；异常退出时，最近一次成功自动保存时间即为可恢复进度与 Offline 的共同锚点。

---

## 4. 文件写入与备份

### 4.1 正常保存

SaveService 使用临时写入后替换正式文件的方式，避免直接覆盖过程中留下半个 JSON。

目标语义：

1. 构造并校验 Save Dictionary；
2. 写入临时文件；
3. 写入成功后保留上一份有效 `save.json` 为 `save.bak`；
4. 用新文件替换 `save.json`；
5. 成功后才更新内存中的“最近保存成功”反馈。

具体临时文件名可以由实现确定，不进入长期外部契约。

### 4.2 Load fallback

启动 Load 顺序：

1. 尝试 `save.json`；
2. 主档不存在时：视为新游戏；
3. 主档存在但无法解析/验证时：尝试 `save.bak`；
4. backup 可用：从 backup 恢复并明确返回 recovered-from-backup 状态；
5. 两者均不可用：不得把损坏数据部分写入 live state，应返回明确 Load failure，由 Main 进入安全的新游戏/错误反馈流程。

M7 不实现存档历史列表和手动选择 backup。

---

## 5. Save 触发规则

M7 以自动保存为正式玩家流程，不要求玩家手动管理存档。

至少在以下长期状态成功提交后触发保存：

- Battle reward 正式结算后；
- 装备穿戴/卸下成功后；
- 手动/自动分解正式改变 Inventory/Wallet 后；
- 槽位强化成功后；
- 职业切换成功后；
- 突破成功后；
- 正常退出时。

同时增加低频周期性兜底自动保存，具体秒数使用一个简单可配置值。

同一帧或短时间内多个长期修改允许合并为一次 deferred save，避免无意义高频磁盘写入；不需要建设复杂 save queue framework。

战斗中允许触发保存，但 Save 内容仍只包含长期状态；当前 encounter 不进入文件。

M7 不提供正式“Load 当前存档”战斗中按钮，也不提供多槽手动 Save UI。

---

## 6. Offline V1

### 6.1 时间

```text
offline_seconds = clamp(now_unix - saved_at_unix, 0, 7 days)
```

- 系统时间早于/等于 `saved_at_unix`：Offline = 0，不处罚玩家；
- 超过 7 天：只按 7 天结算；
- M7 不实现系统时钟防作弊。

可设置一个很小的 Offline UI 展示阈值；低于阈值可不弹面板，但不需要为此建立复杂状态。

### 6.2 Farming Stage

Offline 只使用保存的 `highest_stable_normal_stage` 作为 farming target，并验证它仍是当前 StageRepository 中合法且已通关的普通关。

- 不离线挑战未通关 Boss；
- 不提升 `highest_cleared_stage`；
- 不产生 Boss first-clear；
- 不产生 Boss Core 首通收益。

### 6.3 Offline 基础收益范围

M7 Offline V1 结算“完整基础成长收益”：

- 角色经验；
- 修为；
- Gold；
- 当前职业经验。

M7 Offline V1 **不生成装备 Loot**。装备掉落属于独立随机产出，若按 7 天逐场生成会带来大量 Inventory/保留策略问题；当前 GDD/D-006 要求的是完整基础收益与稳定关卡结算，M7 先完成确定性的基础成长闭环。未来如果正式加入 Offline Loot，应在既有 OfflineService 上扩展，不改变 Save v1 的核心长期状态边界。

Offline 不自动突破境界；达到当前层上限后继续遵守现有 CharacterProgressionService 的正式 cap/overflow 规则，突破仍由玩家回来后主动触发。

### 6.4 快速结算

Offline 不逐帧运行，也不要求为 7 天逐场构造完整在线 Session。

实现应复用现有战斗/Stage/Reward 数据源，使用有限次数的快速战斗估算或等价的确定性快速结算来得到稳定关卡的有效刷取速率，再按离线时长聚合基础收益。

允许按固定时间 chunk（例如 1 小时）重新评估玩家成长后的刷取速率，最大 7 天时次数仍有严格上限；具体 chunk 大小可在 M7-03 实现时基于代码复用选择简单方案，但不得引入逐帧 Offline Session 或数万次无必要完整 UI/Session 循环。

Offline 使用独立确定性随机来源（如确实需要 Combat 估算 RNG），不得读取/推进在线 Session、Combat 或 Loot RNG 状态。

### 6.5 防重复结算

成功 Load 后：

1. 根据旧 `saved_at_unix` 计算 Offline；
2. 计算并应用一次 Offline reward；
3. 更新长期状态；
4. 立即执行一次正式 Save，写入新的 `saved_at_unix`；
5. 再进入正常在线流程。

若 Offline 计算/应用失败，不得推进 Offline 时间锚点并假装成功。

同一份已成功结算并重新保存的存档再次 Load 时，不得重复领取上一段 Offline 收益。

---

## 7. Save v1 基础校验

M7 使用明确、直接的领域校验，不建设通用 Schema framework。

至少校验：

- JSON 顶层结构正确；
- `save_version == 1`；
- 必需 section 存在；
- Character 数值范围与 profession/global_layer 合法；
- Wallet 数量合法；
- Stage progression 引用合法且基本一致；
- Equipment template/rarity/slot/主属性结构合法；
- `instance_id` 非空且 Inventory + Loadout 全局唯一；
- SlotEnhancementState 八槽完整、等级合法；
- AutoSalvageSettings 合法；
- `next_equipment_instance_serial` 合法；
- `saved_at_unix` 是可接受数值。

M7 不做 checksum/signature/加密防篡改。

未知 `save_version` 返回 unsupported-version，不猜测加载。

---

## 8. 实施拆分

### M7-01 — Save Data Contract + Local Persistence Core

目标：建立 Save v1 数据契约、领域 snapshot/restore 必要接口、Equipment 长期 ID 序号、JSON 文件读写与 backup fallback。

包含：

- SaveService/Save codec；
- Save v1 Dictionary；
- Character/Wallet/Inventory/Loadout/SlotEnhancement/AutoSalvage/progression snapshot + restore 所需最小接口；
- `next_equipment_instance_serial`；
- `save.json` / temp / `save.bak`；
- 基础 validator；
- serializer round-trip、非法数据、backup fallback 单元测试。

不包含：Main 自动保存接线、启动自动 Load、Offline、Offline UI。

验证：只跑 M7-01 直接单测与受改动领域的必要回归；不跑 FPS、Loot soak、全 M0～M6 regression。

### M7-02 — Runtime Save / Load Integration

目标：Main 正式接入启动 Load、自动保存与安全 Session 恢复。

包含：

- 启动 Load/new-game；
- 长期状态恢复；
- Session 只恢复 progression，运行现场重建为 idle；
- 战斗中保存不恢复当前 encounter；
- 长期状态关键提交后的 autosave；
- 正常退出 save；
- 周期性兜底 save；
- Save → Load → Save round-trip integration。

验证：Save/Load integration、跨领域 ownership、一致性、坏档/backup、active-battle save→load 安全边界。只跑直接相关历史回归，不做全量 Finalization regression。

### M7-03 — Offline Base Reward Settlement

目标：完成最多 7 天、最高稳定普通关的 Offline 基础成长结算。

包含：

- Offline elapsed time；
- 7 day cap / clock rollback；
- stable normal stage 校验；
- 快速结算；
- character exp / cultivation / gold / active profession exp；
- 不首杀 Boss、不推进关卡、不发 Boss Core；
- 成功结算后立即 save；
- 同一离线区间不可重复领取；
- Debug/test 可注入 clock，禁止测试依赖真实等待。

验证：OfflineService 单元/集成、0/短时/多小时/7天+/时钟回拨、重复 Load、不推进 Boss、职业与角色成长。仅在 Offline 实际调用 CombatEngine 快速估算时，补相关确定性测试；不机械跑 FPS/Loot soak。

### M7-04 — UI + Finalization

目标：补齐玩家可见反馈并完成 M7 最终验收。

包含：

- 简单保存/恢复状态反馈（不做复杂存档管理页）；
- Offline summary panel；
- backup recovery 可理解反馈；
- 正式验收与文档状态同步。

Finalization 才执行：

- M7 acceptance；
- Save → Load → Save round-trip；
- corrupt/incomplete/unsupported version；
- backup recovery；
- Inventory/Loadout/SlotEnhancement/Wallet/Character 跨领域恢复；
- Offline 0～7 天与防重复结算；
- M0～M6 必要历史全回归；
- Main production headless smoke；
- 只有当 M7 真实修改了 Combat/Session timing 或 RNG consumption 时，才补对应 FPS / same-seed / large-delta / RNG isolation；
- M7 不实现 Offline Loot，因此不因“Finalization”机械追加 Loot soak。

---

## 9. 明确不包含

- 多存档槽；
- 云存档/跨设备同步；
- 存档加密、防作弊、签名、checksum；
- 通用 migration framework；
- v1 以外版本迁移实现；
- 战斗中断点恢复；
- Session/Combat/Loot RNG cursor 持久化；
- Boss 连败/pending intent 持久化；
- Offline 首次击败 Boss；
- Offline Stage progression；
- Offline Boss Core；
- Offline Equipment Loot；
- Offline 自动突破；
- 手动存档槽管理页面；
- 云备份；
- 新 Boss mechanics、第二主动技能、职业专精、Legendary Rule Affix 等非 M7 内容。

---

## 10. M7 完成标准

M7 完成后必须满足：

1. 关闭并重新启动游戏后，M0～M6 正式长期成长状态正确恢复；
2. 正常游戏不再因进程退出丢失长期进度；
3. 主档损坏时可从上一份有效 backup 恢复；
4. 非法/不支持存档不会部分污染 live state；
5. 战斗中保存后 Load 不恢复半场 CombatState，而是从安全完整 encounter 边界继续；
6. 最多 7 天 Offline 基础收益正确结算；
7. Offline 不首次击败 Boss、不推进未通关 Boss、不发 Boss Core；
8. 同一段 Offline 收益成功提交后不能重复领取；
9. EquipmentInstance 在重启后仍保持同一实例内容和全局唯一 identity；
10. M0～M6 正式行为没有因 M7 持久化/Offline 接入产生已知回归。
