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

---

## 2.2 装备变化边界

装备变化只影响下一场战斗。

流程：

EquipmentLoadout 更新

↓

BattleSession 创建新的 CombatState

↓

CombatEngine 使用新的属性快照

禁止战斗过程中修改 CombatState。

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
- 传奇词条
- 制作系统
- 自动分解
- 自动换装
- 复杂掉落表
- Boss 专属掉落

---

# 4. 装备领域模型

## EquipmentTemplate

静态装备定义。

包含：

- id
- name
- slot
- 基础属性定义
- 可用词条池

---

## EquipmentInstance

玩家实际拥有装备。

包含：

- instance_id
- template_id
- item_level
- rarity
- main_stats
- affixes

装备属性必须固定保存，不允许通过 seed 重新随机恢复。

生命周期：

Generated → Inventory → Equipped → Unequipped → Removed

---

## EquipmentSlot

首版八个槽位：

- Weapon
- Helmet
- Chest
- Gloves
- Belt
- Boots
- Ring
- Accessory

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

装备生成只能消耗 Loot RNG。

---

# 6. 装备生成

输入：

- ItemLevel
- EquipmentTemplate
- Loot RNG

输出：

EquipmentInstance

生成内容：

- 品质
- 主属性
- 随机词条
- 词条数值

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
