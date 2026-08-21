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

流程：

CombatEngine

↓

CombatResult

↓

BattleSession / Reward Layer

↓

LootGenerator

↓

EquipmentGenerator

↓

Inventory

随机系统必须隔离：

- Session RNG
- Combat RNG
- Loot RNG

装备生成只能消耗注入的 Loot RNG，不得消费 Combat RNG 或 Session RNG。

M3-03 的 LootGenerator 负责决定：

- 是否产生装备掉落
- 掉落数量
- ItemLevel
- Rarity
- Elite 品质向上重掷
- Boss 首杀最低品质 / 传奇机会
- Legendary pity

这些规则来自正式 `loot.json` / Balance，不属于 EquipmentGenerator。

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
