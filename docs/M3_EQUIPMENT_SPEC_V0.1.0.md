# 《摸鱼修炼录》M3 装备闭环规格文档

版本：v0.1.0  
状态：Design Review Approved / Implementation In Progress

---

# 1. M3 目标

M3 实现第一版装备闭环：

自动战斗 → 获得装备 → 查看装备 → 比较属性 → 手动穿戴 → 属性提升 → 下一场战斗。

目标：建立长期可扩展装备系统基础，不在本阶段实现复杂 RPG 装备机制。

---

# 2. 架构原则

## 2.1 CombatEngine 职责保持不变

CombatEngine 只负责单场战斗。

不负责：

- 装备
- 背包
- 掉落
- 奖励
- 穿戴

装备属性流程：

CharacterState（foundation / profession progress）

+

EquipmentLoadout

↓

StatCalculator

↓

FinalCombatStats

↓

CombatState Snapshot

↓

CombatEngine

## 2.2 装备变化边界

装备变化只影响下一场战斗。

流程：

EquipmentLoadout 更新

↓

下一次 encounter 创建新的最终属性与 CombatState

↓

CombatEngine 使用新的属性快照

禁止战斗过程中修改已经创建的 CombatState。

M3-04 本身不修改 BattleSessionController / CombatEngine，也不通过 Session 状态禁止 equip / unequip；当前战斗因为使用独立 snapshot 而保持不变，M3-05 再正式接入下一场属性计算。

## 2.3 CharacterState 边界

EquipmentLoadout 是独立装备领域对象，不把新的装备运行时继续塞入 CharacterState。

当前 CharacterState 中历史 `equipped_items` / `slot_enhancement_levels` 占位字段暂时保留；新的装备模型不得依赖 `CharacterState.equipped_items`。其迁移或废弃在后续属性接入阶段单独处理。

---

# 3. M3 范围

## 包含

- EquipmentTemplate
- EquipmentInstance
- EquipmentSlot
- EquipmentRarity
- Affix
- EquipmentGenerator
- LootGenerator（最小版本）
- EquipmentInventory
- EquipmentManager
- EquipmentLoadout
- StatCalculator 装备属性接入
- 基础装备 UI
- Debug 装备生成
- 自动化测试

## 不包含

- 装备强化
- 宝石
- 洗练
- 套装
- 传奇规则词条及其战斗效果
- 制作系统
- 自动分解
- 自动换装
- 复杂掉落表
- Boss 专属掉落
- Boss 首杀特殊掉落规则
- Legendary pity / 传奇保底
- M3 Inventory 容量限制
- 溢出箱 / 邮件箱
- 装备销毁 / 分解

说明：M3 仍保留 Legendary / 传奇作为正式装备品质，但不实现 Legendary Rule Affix。

---

# 4. 装备领域模型

## 4.1 EquipmentTemplate

静态装备定义。

包含：

- id
- name
- slot
- 基础属性定义
- `affix_pool_id: String`

`affix_pool_id` 是稳定的词条池 ID 引用。Template 不复制整套具体词条定义。

## 4.2 EquipmentInstance

玩家实际拥有装备。

包含：

- instance_id
- template_id
- item_level
- rarity
- main_stats
- affixes

装备实例必须保存已经确定的主属性和词条 roll 结果，不允许只保存 seed 并在读取时重新随机生成。

M3 中实例只允许处于以下所有权状态之一：

Generated / pending Loot → Inventory → Equipped → Inventory

M3 不实现 Removed / Salvaged 的正式运行时流程。

## 4.3 EquipmentSlot

Alpha v0.1 正式八个槽位必须与 GDD / Balance 一致：

- Weapon / `weapon` / 武器
- Helmet / `helmet` / 头盔
- Chest / `chest` / 胸甲
- Gloves / `gloves` / 护手
- Boots / `boots` / 鞋子
- Necklace / `necklace` / 项链
- Ring / `ring` / 戒指
- Talisman / `talisman` / 护符

Belt / 腰带属于后续版本，不属于当前 Alpha 八槽。

## 4.4 EquipmentRarity

Alpha v0.1 正式四个品质必须与 GDD / Balance 一致：

- Common / `common` / 普通
- Rare / `rare` / 稀有
- Epic / `epic` / 史诗
- Legendary / `legendary` / 传奇

M3 不新增 Uncommon。

Legendary 品质本身属于 M3 装备领域模型；传奇规则词条及其特殊战斗逻辑不属于 M3 范围。

---

# 5. Loot 与 RNG

Loot 属于应用层，不属于 CombatEngine。

目标流程：

CombatEngine

↓

CombatResult / Session `battle_finished`

↓

SessionLootBridge / Loot application layer

↓

LootGenerator

↓

EquipmentGenerator

↓

LootResult

↓

M3-04 Inventory application layer

↓

EquipmentInventory

随机系统必须隔离：

- Session RNG
- Combat RNG
- Loot seed stream / per-victory Loot RNG

Loot 系统不得消费 Combat RNG 或 Session RNG。

## 5.1 M3-03 最小 Loot 范围

M3-03 只实现足以跑通装备获得链路的基础掉落：

- 仅 victory 产生 Loot；defeat / timeout 不产生装备
- normal 使用 `loot.json` 的基础 equipment drop chance
- elite / boss 使用 `loot.json` 的基础 guaranteed equipment count
- 品质使用 `loot.json` 的基础 `quality_weights`
- ItemLevel 直接使用当前 `stages.json` / StageRepository 的 `item_level_min` ～ `item_level_max`
- 装备 Template / 槽位从正式 EquipmentRepository 的可用 Template 中等概率选择
- 最终调用 M3-02 EquipmentGenerator 生成固定 EquipmentInstance

M3-03 暂不实现：

- elite `quality_upward_rerolls`
- `boss_first_kill`
- `legendary_pity_drop_count`
- salvage / 自动分解相关规则

M3-03 不写入 Inventory；生成结果以独立 LootResult / pending results 输出。

## 5.2 Loot RNG 语义

Loot 使用与 Session RNG / Combat RNG 完全独立的 root loot seed stream。

每个合法 victory 在 preflight 后恰好分配 1 个不回滚、不复用的 `loot_seed`，随后创建该 victory 独立 Loot RNG，并完成：

- normal 掉落判定
- Template / 槽位选择
- ItemLevel roll
- Rarity roll
- M3-02 EquipmentGenerator 的 Affix / value roll

同一 victory 内增加或减少随机 roll，不得改变后续 victory 的 loot_seed。

Defeat / timeout 不分配 loot_seed。

seed allocation 前发现的非法 stage、非法配置、缺失依赖等 preflight failure 不得消耗 root loot seed。

LootResult 至少记录：

- source session event sequence
- battle_serial
- stage_number
- enemy_type_id
- loot_seed
- drops

应用层对 Session event stream 使用增量 cursor；同一 battle_finished 不得重复生成 Loot。

instance_id 与 Loot 数值 RNG 解耦。

---

# 6. 装备生成

M3-02 EquipmentGenerator 输入：

- 已确定的 ItemLevel
- EquipmentTemplate
- 已确定的 Rarity
- 调用方提供的 instance_id
- 注入的 Loot RNG

输出：EquipmentInstance。

EquipmentGenerator 负责：

- 主属性
- 普通随机词条
- 词条 Tier
- 词条最终数值

EquipmentGenerator 不负责抽取 Rarity，也不读取 `loot.json` 品质权重。

主属性、品质倍率、词条数量与 Tier 必须复用 `equipment.json`、`equipment_slots.json`、`affixes.json` 与最新 Balance。

Legendary 在 M3-02 使用正式品质倍率并生成 4 个普通 Affix；M3 暂不生成 `legendary_rules`。

---

# 7. M3-04 Inventory / EquipmentLoadout / EquipmentManager

## 7.1 EquipmentInventory

M3-04 正式选择：**Inventory 暂时无容量上限**。

原因：M3 目标是验证 Loot → Inventory → 手动穿戴 → Loadout，不提前引入容量、溢出、自动分解或邮件箱系统。

规则：

- 只保存未穿戴 EquipmentInstance。
- 按获得顺序稳定保存。
- `instance_id` 必须非空且唯一。
- 相同 `instance_id` 不得重复加入。
- M3 不提供删除、销毁、分解 API。
- API 仍应返回明确成功 / 失败，方便未来加入容量限制时保持调用方兼容。
- 查询返回不得允许调用方绕过领域 API 直接破坏 Inventory 内部所有权。

LootResult 写入 Inventory 时必须先完整 preflight：

- LootResult 成功且 drops 合法
- 所有 drop 都是合法 EquipmentInstance
- batch 内 instance_id 无重复
- 与当前 Inventory / Loadout 现有 instance_id 无冲突

任一检查失败时整批拒绝，禁止部分插入。

## 7.2 EquipmentLoadout

EquipmentLoadout 是独立领域对象。

固定包含正式八槽：

- weapon
- helmet
- chest
- gloves
- boots
- necklace
- ring
- talisman

规则：

- 每槽 0 或 1 件 EquipmentInstance。
- 装备的 Template slot 必须与目标槽一致。
- Inventory 与 Loadout 的实例所有权互斥。
- Loadout 不依赖 CharacterState.equipped_items。
- M3-04 不负责 StatCalculator 汇总；M3-05 再消费 Loadout。

## 7.3 EquipmentManager

EquipmentManager 是 equip / unequip 的唯一穿戴变更入口。

### Equip

输入：Inventory 中某个 instance_id。

流程：

1. 完整校验 inventory、loadout、item 与 slot。
2. 读取目标槽当前旧装备。
3. 从 Inventory 移出新装备。
4. 若有旧装备，旧装备追加回 Inventory 尾部。
5. 将新装备放入目标 Loadout slot。

整个过程必须具有原子语义：

- 成功时所有权完整转移。
- 失败时 Inventory / Loadout 均保持调用前状态。
- 不允许复制或丢失 EquipmentInstance。

### Unequip

输入：正式 slot id。

流程：

1. 校验 slot 与当前装备。
2. 从 Loadout 移出装备。
3. 将装备追加回 Inventory 尾部。

空槽 unequip 返回明确失败，不修改状态。

## 7.4 Loot → Inventory 接入

SessionLootBridge 继续只负责 Session event → LootResult。

M3-04 增加独立 Inventory application layer / collector（具体类名遵循现有代码风格），职责为：

- 接收或 drain 已生成的 LootResult
- 对成功 LootResult 做 batch preflight
- 将 drops 原子写入 EquipmentInventory
- 不监听 CombatEngine
- 不修改 BattleSessionController
- 不修改 CombatState
- 不消耗任何 RNG

EquipmentManager 不负责监听 Session event。

## 7.5 战斗期间换装

M3-04 不增加“战斗中禁止换装”的领域限制。

即使 active battle 期间 Inventory / Loadout 发生变化：

- 当前 CombatState 不变
- 当前 CombatEngine 不变
- 当前战斗结果不被回写影响

M3-05 将 EquipmentLoadout 接入下一次 encounter 的 StatCalculator / CombatState snapshot。

---

# 8. 属性计算

M3-05 的最终属性来源为：

- CharacterState 中的永久 foundation 与当前 profession 信息
- EquipmentLoadout

由 StatCalculator 输出 FinalCombatStats。

不引入额外 `ProfessionState` 运行时真相源；职业信息继续遵循当前 CharacterState / professions config 架构。

CombatEngine 不感知装备来源。

---

# 9. UI 范围

包含：

- 装备列表
- 装备详情
- 当前穿戴
- 属性变化比较

不包含：

- 自动推荐装备
- 自动换装
- 高级筛选
- 自动整理
- 背包容量 / 溢出 UI

---

# 10. Debug 与测试

Debug 支持：

- 指定模板
- 指定 ItemLevel
- 指定品质
- 指定 seed

核心测试要求：

- 同 seed 装备生成一致
- Loot RNG 不影响 Combat RNG / Session RNG
- LootResult 不重复结算
- Inventory acquisition order 稳定
- duplicate instance_id 拒绝且 batch 不部分写入
- Inventory / Loadout ownership 互斥
- equip / swap / unequip 原子
- slot mismatch 拒绝且状态不变
- active battle 当前 CombatState 不因 Loadout 修改而变化
- M3-05 后装备变化只影响下一场 CombatState
- M2 确定性测试继续通过

---

# 11. 实施拆分

## M3-01
装备基础数据模型 — Review Approved / merged into main

## M3-02
装备生成与 Affix 系统 — Review Approved / merged into main

## M3-03
最小 Loot 流程接入 — Review Approved / merged into main

正式 checkpoint：`a86199dfd380deea383cdf7d39d1fc02a3d3e778`

## M3-04
Inventory、EquipmentLoadout 与 EquipmentManager — 当前阶段

## M3-05
属性计算与战斗接入

## M3-06
基础装备 UI

## M3-07
Debug、测试与回归
