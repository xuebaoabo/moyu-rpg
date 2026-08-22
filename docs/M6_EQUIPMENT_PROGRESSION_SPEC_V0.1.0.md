# 《摸鱼修炼录》M6 装备精华、分解与槽位强化闭环规格

**版本：v0.1.0**  
**状态：Design Review Approved / Final**  
**日期：2026-08-22**  
**技术基线：Godot 4.7.x + GDScript**  
**前置里程碑：M0～M5 Completed / Approved；M2 Frozen；M3～M5 merged**

---

## 1. M6 目标

M6 在 M3 已完成的 Equipment Loot / Inventory / Loadout / Comparison 闭环、M4～M5 已完成的 ResourceWallet 与长期成长事务边界之上，建立 Alpha v0.1 第一版装备长期成长闭环：

**战斗掉落 → Inventory → 手动分解 / 安全自动分解 → Equipment Essence → Gold + Equipment Essence → 槽位永久强化 → 当前槽装备主属性提高 → 下一 encounter 使用强化后属性 → 更高效战斗与后续掉落。**

M6 同时把 GDD 中“炼体境解锁槽位强化、自动分解”第一次接入正式 runtime，但不借此提前实现完整装备评分、智能 Build 推荐、Save / Load 或 Offline。

M6 的核心产品价值不是增加一个强化按钮，而是让 M3 的随机装备产出形成稳定长期出口：

- 值得看的装备用于 Build；
- 明确淘汰的装备转化为装备精华；
- 装备精华与金币转化为不随换装消失的槽位成长；
- 后续新装备继续继承同槽强化收益。

---

## 2. 核心原则

### 2.1 强化绑定槽位，不绑定 EquipmentInstance

继续遵守 D-003。武器、头盔、胸甲等八个正式槽位拥有独立永久强化等级；更换装备、卸下装备或获得新装备都不得重置槽位强化。

EquipmentInstance 继续只保存该件装备本身已经确定的 template、ItemLevel、rarity、main_stats 与 affixes，不新增 enhancement level。

### 2.2 正式强化状态独立于 CharacterState

M3 已将 EquipmentInventory / EquipmentLoadout 建立为独立装备领域对象。M6 正式新增独立 `SlotEnhancementState` 作为八槽强化唯一 production truth。

历史 `CharacterState.slot_enhancement_levels` 暂时保留兼容，但从 M6 起定义为 legacy placeholder：

- production 强化、属性聚合、UI、Debug 不再读取它作为权威；
- 不与 `SlotEnhancementState` 做双向同步；
- 不允许形成两个可独立修改的强化真相源；
- 未来 Save / migration 另行决定如何处理 legacy 字段。

### 2.3 分解是装备所有权到资源所有权的确定性转换

装备分解必须是 0 RNG。成功分解后，被分解 EquipmentInstance 从 EquipmentInventory 正式消失，并按配置增加 Equipment Essence。

失败时必须满足 all-or-nothing：不能出现“装备已消失但精华未到账”，也不能出现“精华到账但装备仍保留”。

### 2.4 自动分解 V1 保守优先

M6 不使用 BattlePower 作为 Build 真理，不提前实现完整装备评分。

自动分解第一版只允许处理**新掉落且可确定被当前已装备物品支配的 Common 装备**。Rare / Epic / Legendary 一律不自动分解。

目标是减少最确定的垃圾，而不是替玩家做复杂 Build 决策。

### 2.5 当前 CombatState 永不被强化反向修改

active battle 中允许玩家进行槽位强化，但当前 `CombatState / CombatResult` 保持不变；强化后的属性从下一 encounter preflight 开始生效。

槽位强化不是类似 M5 breakthrough 的 encounter-boundary progression transition，不需要登记 pending enhancement intent。同步完成长期状态事务即可，快照边界自然保证当前场不变。

### 2.6 M6 不新增随机流

手动分解、自动分解、Equipment Essence、Feature Unlock、槽位强化全部 deterministic / 0 RNG。

M6 不改变：

- Session RNG
- Combat RNG
- root Loot seed stream
- per-victory Loot RNG
- EquipmentGenerator / Affix roll 的 RNG consumption

---

## 3. M6 正式范围

### 3.1 包含

- `equipment_essence` 正式 ResourceWallet material
- rarity → salvage essence yield 数据契约
- 独立 `SlotEnhancementState`
- 八槽 `+0 ～ +50` 槽位强化
- enhancement cost preview / eligibility / result
- Gold + Equipment Essence 原子消费
- 空槽允许强化
- max level / insufficient resource / locked feature gameplay rejection
- Equipment main_stats 的 SlotEnhanceMultiplier 接入
- EquipmentComparisonService 使用同一正式强化状态
- active battle 强化、下一 encounter 生效
- 手动单件分解
- 手动批量分解
- Epic / Legendary 手动分解保护确认
- Equipment → Essence 原子所有权转换
- 炼体境解锁槽位强化
- 炼体境解锁 Auto Salvage
- 数据驱动 Feature Unlock Resolver
- `AutoSalvageSettings` V1
- 新掉落 Common 的安全自动分解
- 自动分解失败时保留装备
- Main UI：Essence / Enhancement / Salvage / Auto Salvage
- Debug：Essence / slot enhancement / unlock 验证
- M2～M5 关键回归
- RNG isolation / same-seed / large-delta / FPS 回归
- Loot / Inventory / Salvage 长时间 soak

### 3.2 不包含

- Rare / Epic / Legendary 智能自动分解
- “低 ItemLevel”通用自动分解
- 完整装备评分 / 自动装备推荐
- Boss 评分
- Build 候选评分算法
- 收藏图鉴保护
- 装备锁定 / 收藏
- Inventory 容量 / overflow / 邮箱
- 搜索 / 高级筛选 / 高级排序
- Save / Load
- Offline
- 闭关
- 装备强化失败率
- 强化掉级 / 碎装
- EquipmentInstance 自身强化等级
- 宝石 / 洗练 / 制作
- Legendary Rule Affix
- 套装
- Legendary pity / Elite upward reroll
- Boss first-kill Epic+ 特殊装备 Loot
- Boss mechanics
- 第二主动技能
- Profession Combat Passive / 专精
- 新区域 / Stage 51+

---

## 4. Equipment Essence

M6 在 `resources.json` 中新增正式资源：

```text
id = equipment_essence
display_name_zh = 装备精华
kind = equipment_material
```

Equipment Essence 属于 stackable player resource，由既有 `ResourceWallet` 持有；不得新增单独 EssenceWallet，也不得塞进 CharacterState。

M5 已完成的 `ResourceWallet.can_apply_delta / apply_delta` 继续作为正式多资源 all-or-nothing gateway。

Equipment Essence：

- 数量为非负整数；
- 获取与消费 0 RNG；
- 受既有 Wallet overflow / underflow 保护；
- 与 Boss Core 共存，互不覆盖；
- 后续 Save 由 ResourceWallet snapshot 统一持久化，本里程碑不实现 Save。

---

## 5. 分解收益数据

M6 将正式分解收益绑定到 equipment rarity 数据，而不是散落在 UI / SalvageService 中。

Alpha v0.1.1 当前正式收益：

| 品质 | Equipment Essence |
|---|---:|
| Common / 普通 | 1 |
| Rare / 稀有 | 3 |
| Epic / 史诗 | 12 |
| Legendary / 传奇 | 50 |

建议在现有 `equipment.json` quality definition 中增加稳定字段，例如 `salvage_essence`。具体字段名可以在 M6-01 实现 Review 时确认，但必须满足：

- 每个正式 rarity 恰好存在一个非负整数 salvage yield；
- Repository / Validator 统一校验；
- Salvage runtime 不按 rarity 写 if/else 数字；
- 未知 rarity / 无 yield 的装备不得被分解。

---

## 6. 手动分解

### 6.1 解锁规则

手动分解作为基础 Inventory 管理能力，在 M6 正式接入后即可使用，不要求炼体境。

炼体境解锁的是：

- Slot Enhancement
- Auto Salvage

因此玩家可以在达到炼体境前主动清理垃圾并积累 Equipment Essence，为后续强化准备资源。

### 6.2 可分解对象

只允许分解 `EquipmentInventory` 中当前正式拥有的 EquipmentInstance。

不得直接分解：

- 已装备在 EquipmentLoadout 的装备；
- 不存在的 instance_id；
- 重复提交的同一 instance_id；
- 非 EquipmentInstance；
- 配置无法解析 rarity / salvage yield 的非法装备。

玩家如需分解已装备装备，必须先通过既有 EquipmentManager 卸下，使其回到 Inventory。

### 6.3 单件 / 批量事务

手动分解必须复用同一个正式 `EquipmentSalvageService`，支持单件与 batch。

Batch 语义：

1. 对全部 instance_id 做 ownership / duplicate / item validity preflight。
2. 根据正式 rarity 数据计算每件 essence 与 batch total。
3. 对 ResourceWallet 的 `equipment_essence +total` 做 overflow preflight。
4. 只有全部合法才进入 commit。
5. 成功后所有目标装备从 Inventory 消失，Equipment Essence 精确增加 total。
6. 任一目标非法、Wallet 不可提交或 commit validation 失败时，整个 batch 回到调用前状态。

批量分解不得产生部分成功列表。

### 6.4 Inventory 顺序与 rollback

成功 batch salvage 后，未分解装备保持原有相对顺序。

失败 rollback 后，Inventory 的内容与顺序必须与调用前完全一致；ResourceWallet 同样恢复。

可以扩展 EquipmentInventory 内部 transfer / restore primitive 支持该事务，但 UI 不得直接调用底层删除接口绕过 SalvageService。

### 6.5 高品质保护

M6 正式 UI 对 Epic / Legendary 手动分解提供明确二次确认。

- 单件 Epic / Legendary：确认后才调用正式 SalvageService。
- Batch 只要包含 Epic 或 Legendary：必须确认整个 batch。
- 领域服务本身不依赖 UI dialog；测试和 Debug 可以直接调用服务。

M6 不实现锁定 / 收藏系统，因此二次确认是当前高品质误操作保护。

---

## 7. 自动分解 V1

### 7.1 解锁

Auto Salvage 只有在 `auto_salvage` feature 已解锁时可以启用。Alpha 当前解锁点为炼体境一层，即进入炼体境后可用。

未解锁时：

- UI 显示解锁条件；
- 设置请求返回 gameplay rejection；
- runtime 不执行自动分解。

### 7.2 Settings

M6 新增轻量 `AutoSalvageSettings` 领域状态，第一版至少包含：

```text
safe_common_enabled: bool
```

该状态不是 UI 节点状态。未来 Save 应持久化，但 M6 不实现 Save。

M6 不提前加入 Rare / low ItemLevel / collection / Build candidate 等复杂设置字段。

### 7.3 只处理新掉落

Auto Salvage V1 只检查本次刚刚通过正式 Loot → Inventory 流程进入 Inventory 的新 EquipmentInstance。

开启自动分解不得：

- 启用时扫描并删除历史 Inventory；
- 每帧扫描整个 Inventory；
- 修改 EquipmentGenerator 的掉落结果；
- 在 Loot RNG 完成前决定“这件装备不生成”。

### 7.4 Safe Common 判定

一个新掉落装备只有同时满足以下条件才可自动分解：

1. rarity == Common；
2. 该装备已完整合法生成并进入 Inventory；
3. 对应 slot 当前存在已装备 EquipmentInstance；
4. candidate 的每个正式 main stat 都 `<=` 当前已装备物品对应 raw main stat；
5. candidate 不存在任何比当前装备更高的 main stat。

Common 按正式 rarity 契约没有 ordinary affix，因此上述 dominance 判定可以视为“确定没有带来 Build 词条价值，且主属性不优于当前装备”。

以下情况一律保留，不自动分解：

- slot 为空；
- candidate 任一 main stat 更高；
- 当前 equipped item / template / main_stats 无法合法解析；
- candidate 不是 Common；
- Feature 未解锁；
- safe_common_enabled == false；
- 任何无法确定安全性的情况。

策略原则：**不确定就保留。**

### 7.5 Auto Salvage pipeline

M6 不修改 M3 的 LootGenerator / EquipmentGenerator RNG 契约。

正式顺序：

```text
Session battle_finished
→ SessionLootBridge
→ LootGenerator / EquipmentGenerator（完整消耗既有 Loot RNG）
→ LootInventoryCollector（完整写入 Inventory）
→ AutoSalvagePolicy 只评估本次新增 instance ids
→ EquipmentSalvageService
→ Equipment Essence
```

这样 Auto Salvage 是掉落后的 deterministic ownership operation，不是 Loot roll 的一部分。

### 7.6 自动分解失败语义

自动分解是便利功能，失败时优先保护装备所有权。

如果 Salvage transaction 因 Wallet overflow、状态不一致或其它原因失败：

- 对应装备继续留在 Inventory；
- Equipment Essence 不增加；
- 不重试删除；
- 不把本场合法 LootResult 改为失败；
- 不撤销战斗奖励 / Stage progression；
- 不改变 Combat / Session / Loot RNG；
- 应产生可诊断的 M6 auto-salvage failure feedback。

M6 不因为单次自动分解失败让 BattleSession 进入 technical stop。

---

## 8. SlotEnhancementState

M6 新增独立、SceneTree-free、可单测的 `SlotEnhancementState`。

### 8.1 权威数据

Alpha 正式八槽均必须存在且初始化为 enhancement level 0：

- weapon
- helmet
- chest
- gloves
- boots
- necklace
- ring
- talisman

State 对外至少应提供稳定的：

- 查询指定 slot level；
- 全量 deep snapshot / dictionary；
- 合法 next-level mutation gateway；
- 事务 rollback 所需恢复能力或等价安全边界。

UI 不直接修改内部 Dictionary。

### 8.2 等级范围

正式范围：

```text
minimum = 0
maximum = 50
```

范围必须来自 `equipment_slots.json / enhancement` 配置，不在 service / UI 写死。

### 8.3 空槽强化

允许强化当前没有装备的槽位。

理由：玩家强化的是永久槽位，不是 EquipmentInstance。之后穿入任意合法该槽装备时自动获得当前强化倍率。

---

## 9. 槽位强化规则

### 9.1 解锁

Slot Enhancement 只有在 `slot_enhancement` feature 已解锁时可执行。Alpha 当前解锁点：炼体境一层。

未解锁只产生 gameplay rejection，不消耗 Gold / Essence、不修改 level，也不 technical stop。

### 9.2 强化倍率

继续使用 Balance v0.1.1：

```text
SlotEnhanceMultiplier
= 1
+ 0.02 × EnhanceLevel
+ 0.05 × floor(EnhanceLevel / 10)
```

例如：

- +0 → 1.00
- +1 → 1.02
- +10 → 1.25
- +20 → 1.50
- +50 → 2.25

### 9.3 只放大 main_stats

M3 EquipmentInstance 已保存生成完成的 `main_stats`。M6 属性聚合时对**已装备物品的 main_stats**应用当前 slot multiplier。

等价正式语义：

```text
enhanced_main_stat = EquipmentInstance.main_stat × SlotEnhanceMultiplier
```

强化不放大：

- ordinary affix value；
- Profession modifier；
- permanent foundation；
- Boss Core；
- 其它非装备主属性来源。

最终显示取整继续遵守现有聚合 / StatCalculator 规则，M6 不改变 M3 的中间浮点语义。

### 9.4 成本

从当前 enhancement level `N` 升级到 `N + 1` 时，使用 `N` 对应成本：

```text
GoldCost = floor(100 × 1.18^N)
EssenceCost = ceil(2 × 1.12^N)
```

成本必须来自正式配置 / math helper，不散落在 UI。

### 9.5 100% 成功

槽位强化：

- 100% 成功；
- 0 RNG；
- 无失败率；
- 无掉级；
- 无碎装；
- 无暴击强化；
- 无保底系统。

---

## 10. Enhancement transaction

M6 提供正式 `SlotEnhancementService` 或等价 gateway，UI / Main / Debug 不得自己扣 Gold、扣 Essence、再改 level。

### 10.1 Evaluation

纯查询必须至少返回：

- slot id
- current level
- next level（如存在）
- current multiplier
- next multiplier
- gold cost
- essence cost
- feature unlocked
- has enough Gold
- has enough Essence
- is at cap
- `is_eligible`
- stable blockers

Query / preview 不修改任何状态，不消耗 RNG。

### 10.2 Gameplay rejection

以下属于正常 gameplay rejection：

- feature_locked
- invalid / unknown slot（调用方输入错误可作为 invalid request）
- at_maximum
- insufficient_gold
- insufficient_equipment_essence

正常拒绝必须 0 消费、状态不变，不进入 Session technical stop。

### 10.3 原子提交

成功强化必须同时完成：

```text
ResourceWallet.gold -= gold_cost
ResourceWallet.equipment_essence -= essence_cost
SlotEnhancementState[slot] = current_level + 1
```

跨 Wallet + SlotEnhancementState 必须按一个逻辑 transaction 提交。

如果任一 mutation / final validation 失败：

- Wallet 与 SlotEnhancementState 恢复到调用前；
- 返回 technical failure result；
- 不留下部分消费 / 部分升级。

如果 rollback 自身失败，必须提供稳定 diagnostic，不能伪装成普通资源不足。

该 technical failure 只影响本次玩家强化操作；M6 不因此撤销此前合法 battle reward / loot / stage progression，也不自动把 BattleSession 切换为 technical stop。

---

## 11. Feature Unlock Resolver

M6 正式建立统一、数据驱动的高境界功能解锁查询，不允许每个系统 / UI 自己写 realm if/else。

建议扩展 `progression.json`：

```text
feature_unlocks:
  slot_enhancement -> minimum_global_layer = 炼体一层对应 global layer
  auto_salvage -> minimum_global_layer = 炼体一层对应 global layer
```

具体 JSON 结构在 M6-01 可做 schema Review，但必须满足：

- `global_layer` 继续是境界权威；
- unlock requirement 数据定义；
- resolver 根据 CharacterState.global_layer 判断；
- UI 用同一 resolver 获取是否解锁及中文要求；
- Debug 复用同一 resolver；
- 不用 `major_realm == "body_refinement"` 等散落硬编码；
- future second skill / specialization / legendary rule 可以复用该机制，但 M6 不实现这些 future feature runtime。

---

## 12. EquipmentStatAggregator / Comparison 接入

### 12.1 Aggregator

M6 扩展既有 EquipmentStatAggregator，使其输入同时能够读取：

- EquipmentLoadout
- SlotEnhancementState

每个合法 equipped item 的 main_stats 先乘该 slot enhancement multiplier，再加入 flat HP / ATK / DEF contribution；ordinary Affix 的现有聚合语义保持不变。

SlotEnhancementState 缺失、slot 缺失或 enhancement level 超出正式配置时属于 encounter preflight 可发现的非法长期状态，不能静默按 +0 猜测。

### 12.2 Comparison

EquipmentComparisonService 必须在 current 与 preview loadout 上使用同一 SlotEnhancementState。

Candidate 与当前装备属于同一 slot，因此比较时必须准确反映该槽永久强化后的最终属性；preview 仍然不得修改真实 Inventory / Loadout / SlotEnhancementState 或任何 RNG。

### 12.3 Encounter snapshot

active battle 中强化完成后：

- 当前 CombatState 不变；
- 当前 battle result / event sequence 不变；
- 下一 encounter preflight 读取新的 SlotEnhancementState；
- 新 CombatState 使用强化后的 FinalCombatStats。

10 / 30 / 60 FPS 与 large delta 下该 next-encounter 边界必须一致。

---

## 13. Main UI

M6 正式 Main 至少提供：

### 13.1 Resource

- Equipment Essence 当前数量

### 13.2 Slot Enhancement

- 八槽中文名
- 当前 enhancement level
- 当前 multiplier / 主属性增幅摘要
- next level
- Gold cost
- Essence cost
- 当前 Gold / Essence 是否满足
- 强化按钮
- +50 cap 显示
- 炼体境未解锁提示
- active battle 中成功强化后“下一场战斗生效”反馈

### 13.3 Manual Salvage

- 当前选中 Inventory 装备的分解预览
- rarity / essence yield
- 单件分解
- 批量分解入口
- Epic / Legendary 二次确认
- 成功 / 正常拒绝 / technical failure 中文反馈

### 13.4 Auto Salvage

- 炼体境未解锁状态
- `安全自动分解普通装备` 开关
- 明确说明仅处理“新掉落且主属性不优于当前装备”的 Common
- 最近自动分解数量 / Essence 摘要
- 自动分解失败时说明装备已保留

正式 UI 不显示内部 error id 作为唯一用户文案。

---

## 14. Debug

Debug build 增加最小 M6 验证能力：

- grant / set Equipment Essence；
- 查询八槽 enhancement level；
- 对指定 slot 设置合法 enhancement level 或通过正式 service 快速强化；
- 构造 feature locked / unlocked realm 状态时复用 M5 Realm resolver + M6 Feature Unlock Resolver；
- 触发安全 Common 自动分解 fixture；
- 不用 Debug 直接修改 CombatState；
- 不消耗 Combat / Session / Loot RNG。

Production build 不暴露 Debug controls。

---

## 15. 与既有系统的边界

### 15.1 M2 Session

M6 不重写自动推进、revive、Boss fallback、continue challenge、Session seed 或 technical timeout 规则。

### 15.2 M3 Equipment / Loot

M3 的 EquipmentInstance、Inventory / Loadout ownership、EquipmentManager、Loot seed isolation 继续有效。

M6 允许正式新增“Inventory → Salvaged”所有权出口，但不得破坏：

- Inventory 与 Loadout 互斥；
- instance_id 唯一；
- Loot batch deterministic；
- production instance_id 0 RNG；
- equip / swap / unequip 只能走 EquipmentManager。

### 15.3 M4 Reward / Growth

M6 不修改 victory Character EXP / Cultivation / Gold / Profession EXP settlement timing。

Gold 继续来自同一 ResourceWallet；强化消费 Gold 不属于 Battle Reward Settlement。

### 15.4 M5 Breakthrough

M6 不修改 Boss Core、Breakthrough Readiness、pending breakthrough 或境界事务。

M5 突破必须继续保留 Slot Enhancement 长期状态；由于 M6 采用独立 `SlotEnhancementState`，M5 BreakthroughService 不应拥有或重置它。

进入炼体境后 Feature Unlock Resolver 自然允许 enhancement / auto salvage，不在 breakthrough transaction 中自动执行强化或自动开启设置。

---

## 16. 错误分类

M6 操作结果至少区分：

### success

事务完成且 final validation 通过。

### gameplay rejection / invalid request

例如：

- feature locked
- at enhancement cap
- Gold / Essence 不足
- item 不在 Inventory
- duplicate salvage id
- equipped item 不能直接 salvage

状态必须保持不变。

### technical failure

例如：

- 配置 / Repository 非法
- transaction commit 后 final validation 不一致
- rollback 失败
- Inventory ownership 内部不一致
- Wallet / enhancement state 契约被破坏

玩家操作层应停止当前操作并显示诊断，但不将已完成战斗、Reward、Loot 或 Stage progression 回滚，也不因为普通 Equipment UI 操作自动停止整个 BattleSession。

---

## 17. M6 验证原则

继续遵守 D-024 风险分级。

### 17.1 低风险

UI 文案、布局、颜色等只做针对性 UI / smoke。

### 17.2 中风险

Salvage policy、Enhancement math、Feature Unlock、Settings 做领域 unit / integration。

### 17.3 高风险

以下必须做对应跨系统回归：

- Inventory ownership remove / rollback
- Wallet + SlotEnhancement atomic transaction
- EquipmentStatAggregator 接入
- next encounter snapshot
- Auto Salvage 插入 Loot pipeline
- Loot RNG isolation
- large delta / FPS consistency

### 17.4 Finalization

M6-07 再执行完整 M2～M6 正式回归与 production Main smoke。

---

## 18. M6 正式 Acceptance

M6 Finalization 至少验证以下条目全部 PASS：

1. `equipment_essence` 是合法 ResourceWallet material。
2. 四个正式 rarity 的 salvage yield 与 Balance 一致。
3. 单件 Common 分解精确 +1 Essence。
4. Rare / Epic / Legendary 分解分别精确 +3 / +12 / +50。
5. 手动分解 0 RNG。
6. 已装备物品不能直接分解。
7. 非 Inventory item 分解拒绝且状态不变。
8. batch duplicate id 整批拒绝。
9. batch 任一非法 item 整批拒绝。
10. batch salvage 成功只删除目标 item，剩余 Inventory 相对顺序不变。
11. Wallet overflow 时装备全部保留、Essence 不变。
12. salvage commit failure rollback 后 Inventory / Wallet 完整恢复。
13. Epic / Legendary UI 有明确确认保护。
14. SlotEnhancementState 八槽默认均为 +0。
15. production 不以 CharacterState legacy enhancement placeholder 为权威。
16. +0 → +1 成本使用 level 0 cost。
17. +9 → +10 与 +10 multiplier 公式正确。
18. +49 → +50 可成功。
19. +50 再强化正常拒绝且 0 消费。
20. Gold 不足 0 消费。
21. Equipment Essence 不足 0 消费。
22. feature locked 时强化 0 消费。
23. 空槽可以强化。
24. 强化 0 RNG。
25. Gold + Essence + enhancement level 原子提交。
26. transaction failure / rollback 不留下部分消费或部分等级。
27. main_stats 正确乘 SlotEnhanceMultiplier。
28. ordinary Affix 不被 SlotEnhanceMultiplier 放大。
29. EquipmentComparisonService 与真实聚合使用相同 enhancement state。
30. active battle 强化不改变当前 CombatState。
31. 下一 encounter 使用强化后的属性。
32. 炼体境前 `slot_enhancement` / `auto_salvage` 均 locked。
33. 进入炼体境后两 feature unlocked。
34. Feature Unlock 使用 global_layer + data resolver，不由 UI 硬编码 realm。
35. Auto Salvage disabled 时新 Common 正常留在 Inventory。
36. 空槽对应的新 Common 必须保留。
37. 新 Common 任一 main stat 更高时必须保留。
38. 新 Common 全部 main stat <= equipped 时可以自动分解。
39. Rare / Epic / Legendary 永不被 M6 Auto Salvage V1 自动分解。
40. Auto Salvage 只处理新掉落，不扫描历史 Inventory。
41. Auto Salvage 失败时装备保留、Essence 不增加。
42. 开关 Auto Salvage 不改变 Loot RNG sequence。
43. 同 seed 的 LootGenerator 在 Auto Salvage on/off 下生成相同 EquipmentInstance 序列。
44. Combat / Session RNG 不受 M6 操作影响。
45. M2 Session / revive / fallback / continue challenge regression PASS。
46. M3 Equipment ownership / Loot deterministic regression PASS。
47. M4 Reward / Character / Profession / Wallet regression PASS。
48. M5 Realm / Breakthrough / Boss Core regression PASS。
49. 10 / 30 / 60 FPS、same-seed、large-delta regression PASS。
50. Main production headless smoke PASS。

最终 acceptance 数量如因实现阶段新增等价细化测试而扩充，可以增加，但不得删除上述产品 / 架构语义。

---

## 19. M6 实施拆分

### M6-01 — Equipment Progression Data Contract

- `equipment_essence` resource
- rarity salvage yields
- enhancement config validation
- `SlotEnhancementState`
- `AutoSalvageSettings`
- data-driven Feature Unlock schema / resolver
- BalanceRepository / BalanceValidator 扩展
- CharacterState legacy slot enhancement 权威边界测试

### M6-02 — Manual Salvage + Equipment Essence

- EquipmentSalvageService
- single / batch preflight
- Inventory removal / rollback / ordering
- rarity yield aggregation
- Wallet Essence grant atomicity
- equipped / duplicate / invalid ownership rejection
- 0 RNG

### M6-03 — Slot Enhancement Transaction

- enhancement evaluation / blockers
- cost math / preview
- Gold + Essence + SlotEnhancementState atomic transaction
- +0～+50
- empty-slot enhancement
- feature unlock gate
- rollback / diagnostic
- 0 RNG

### M6-04 — Stats / Comparison / Encounter Integration

- EquipmentStatAggregator + SlotEnhancementState
- main_stats multiplier only
- Affix isolation
- EquipmentComparisonService alignment
- preflight validation
- active battle snapshot unchanged
- next encounter new enhancement stats
- FPS / large-delta regression

### M6-05 — Safe Auto Salvage V1

- safe Common dominance policy
- only newly collected instance ids
- post-Loot deterministic pipeline
- no historical inventory scan
- Rare+ protection
- failure keeps equipment
- Loot RNG / instance generation isolation
- soak coverage

### M6-06 — Main UI + Debug

- Essence display
- slot enhancement UI
- costs / cap / locked / next-battle feedback
- manual single / batch salvage
- Epic / Legendary confirmation
- Safe Auto Salvage toggle / feedback
- Debug Essence / enhancement / unlock / auto-salvage fixtures

### M6-07 — Finalization

- 50 项正式 acceptance
- M2～M5 regression
- RNG isolation
- 10 / 30 / 60 FPS
- same-seed
- large-delta
- Loot / Inventory / Salvage soak
- Main production headless smoke
- 文档 / handoff / Issue closeout

---

## 20. M6 完成后的正式闭环

M6 完成后，Alpha 装备长期成长主循环应达到：

```text
自动战斗
→ Equipment Loot
→ Inventory
→ 查看 / 换装
→ 明确淘汰装备手动分解
→ 炼体境后安全 Common 自动分解
→ Equipment Essence
→ Gold + Essence 槽位强化
→ 永久 Slot Enhancement
→ 当前 / 后续该槽装备主属性提高
→ 下一 encounter 使用新属性
→ 更高效战斗与后续掉落
```

M6 完成不代表整个 Alpha 完成。Save / Load、Offline、完整 Auto Salvage / Equipment Recommendation、Boss mechanics、第二技能、Legendary Rule 等仍需后续独立 Design Review。