# 《摸鱼修炼录》M3 装备闭环规格文档

版本：v0.1.0  
状态：Design Review Approved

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

BattleSession 创建新的 CombatState

↓

CombatEngine 使用新的属性快照

禁止战斗过程中修改 CombatState。

## 2.3 CharacterState 边界

EquipmentLoadout 是独立装备领域对象，不把新的装备运行时继续塞入 CharacterState。

当前 CharacterState 中历史 `equipped_items` / `slot_enhancement_levels` 占位字段在 M3-01 暂时保留；新的装备模型不得依赖 `CharacterState.equipped_items`。其迁移或废弃方案在后续 EquipmentLoadout / 属性接入阶段单独处理。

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

`affix_pool_id` 是稳定的词条池 ID 引用。Template 不复制整套具体词条定义。正式 Affix Pool 数据与解析在 M3-02 实现。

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

生命周期：

Generated → Inventory → Equipped → Unequipped → Removed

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

Legendary 品质本身属于 M3 装备领域模型；传奇规则词条及其特殊战斗逻辑不属于 M3 本阶段范围。

---

# 5. Loot 与 RNG

Loot 属于应用层，不属于 CombatEngine。

目标流程：

CombatEngine

↓

CombatResult / Session `battle_finished`

↓

Reward / Loot application layer

↓

LootGenerator

↓

EquipmentGenerator

↓

后续 M3-04 Inventory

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
- ItemLevel 直接使用当前 `stages.json` / StageRepository 的 `item_level_min` ～ `item_level_max` 运行时真相，不在 LootGenerator 中重新套 Stage offset 公式
- 装备 Template / 槽位从正式 EquipmentRepository 的可用 Template 中等概率选择；M3 不引入额外 slot weight
- 最终调用 M3-02 EquipmentGenerator 生成固定 EquipmentInstance

M3-03 暂不实现以下已存在于完整 Alpha GDD / `loot.json` 中的高级掉落规则：

- elite `quality_upward_rerolls`
- `boss_first_kill`
- `legendary_pity_drop_count`
- salvage / 自动分解相关规则

这些字段保留为后续 Alpha 阶段能力，不得因为 M3 最小闭环而删除或改写正式 Balance 数据。

M3-03 本身不写入 Inventory；生成结果先以独立 LootResult / pending drops 形式输出，M3-04 再负责持有和装备管理。

## 5.2 Loot RNG 语义

Loot 使用与 Session RNG / Combat RNG 完全独立的 root loot seed stream。

每个合法 victory 在完成所有不应消耗 RNG 的 preflight 后，恰好从 root loot seed stream 分配 1 个不回滚、不复用的 `loot_seed`。随后创建该 victory 独立的 Loot RNG，并用它完成：

- normal 掉落判定
- Template / 槽位选择
- ItemLevel roll
- Rarity roll
- M3-02 EquipmentGenerator 的 Affix / value roll

同一 victory 内增加或减少随机 roll，不得改变后续 victory 的 loot_seed；因此未来扩展某场掉落细节时，不应污染后续战斗的 Loot 随机序列。

Defeat / timeout 不分配 loot_seed。

任何在 seed allocation 之前发现的非法 stage、非法配置、缺失依赖等 preflight failure 都不得消耗 root loot seed。

LootResult 必须记录足够的来源元数据，至少包括：

- source session event sequence
- battle_serial
- stage_number
- enemy_type_id
- loot_seed
- drops

应用层对 Session event stream 采用增量 cursor，重复处理同一批事件不得重复生成 Loot；一次大 `advance(delta)` 跨多场 battle 时也不得漏掉任何 `battle_finished`。

instance_id 的生成必须与 Loot 数值 RNG 解耦；M3-03 通过调用方注入的 instance_id factory 或等价机制生成身份，不得额外消费该 victory 的 Loot RNG 来生成 ID。

---

# 6. 装备生成

M3-02 的 EquipmentGenerator 输入：

- 已确定的 ItemLevel
- EquipmentTemplate
- 已确定的 Rarity
- 调用方提供的 instance_id
- 注入的 Loot RNG

输出：

- EquipmentInstance

EquipmentGenerator 负责生成：

- 主属性
- 普通随机词条
- 词条 Tier
- 词条最终数值

EquipmentGenerator 不负责抽取 Rarity，也不读取 `loot.json` 的品质权重。

主属性、品质倍率、词条数量与 Tier 必须优先复用并对齐现有 `equipment.json`、`equipment_slots.json`、`affixes.json` 与最新 Balance 基线，不得另造与正式数值冲突的品质、槽位或词条体系。

Legendary 在 M3-02 使用正式品质倍率并生成 4 个普通 Affix；M3 暂不生成 `legendary_rules`，也不实现传奇规则词条的战斗效果。

EquipmentInstance 保存最终 roll 结果；instance_id 与装备数值 RNG 解耦，不得因为生成对象身份改变装备属性随机序列。

---

# 7. 属性计算

最终属性由：

CharacterState

+

ProfessionState

+

EquipmentLoadout

共同计算。

StatCalculator 输出 FinalCombatStats。

CombatEngine 不感知装备来源。

---

# 8. UI 范围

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

---

# 9. Debug 与测试

Debug 支持：

- 指定模板
- 指定 ItemLevel
- 指定品质
- 指定 seed

测试要求：

- 同 seed 装备生成一致
- Loot RNG 不影响 Combat RNG
- 装备正确进入 StatCalculator
- 装备变化只影响下一场 CombatState
- EquipmentSlot / EquipmentRarity 与正式 Balance ID 一致
- M2 确定性测试继续通过

---

# 10. 实施拆分

## M3-01
装备基础数据模型

## M3-02
装备生成与 Affix 系统

## M3-03
最小 Loot 流程接入

## M3-04
Inventory 与 EquipmentManager

## M3-05
属性计算与战斗接入

## M3-06
基础装备 UI

## M3-07
Debug、测试与回归
