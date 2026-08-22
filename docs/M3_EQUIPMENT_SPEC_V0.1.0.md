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

EquipmentStatAggregator

↓

StatCalculator

↓

FinalCombatStats

↓

CombatState Snapshot

↓

CombatEngine

CombatEngine 可以消费已经规范化的最终战斗属性与通用战斗 modifier，但不得读取 EquipmentInstance、EquipmentLoadout、AffixRepository 或具体装备词条 ID。

## 2.2 装备变化边界

装备变化只影响下一场战斗。

EquipmentLoadout 更新后，不修改已经创建的 CombatState。下一次 encounter preflight 重新聚合装备并创建新的 FinalCombatStats / CombatState snapshot。

M3-05 必须保证装备聚合与属性校验发生在 battle seed 分配之前；装备数据非法导致 preflight failure 时，不消耗 Session RNG / battle seed。

## 2.3 CharacterState 边界

EquipmentLoadout 是独立装备领域对象，不把新的装备运行时继续塞入 CharacterState。

当前 CharacterState 中历史 `equipped_items` / `slot_enhancement_levels` 占位字段暂时保留；新的装备模型不得依赖 `CharacterState.equipped_items`。

M3-05 不新增独立 ProfessionState。职业运行时真相继续来自 CharacterState + professions config。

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
- EquipmentStatAggregator
- StatCalculator 装备属性接入
- 15 个正式普通 Affix 的战斗效果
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

说明：M3 保留 Legendary / 传奇作为正式装备品质，但不生成或执行 Legendary Rule Affix。

---

# 4. 装备领域模型

## 4.1 EquipmentTemplate

静态装备定义，包含 id、name、slot、基础属性定义与 `affix_pool_id: String`。

## 4.2 EquipmentInstance

玩家实际拥有装备，包含：

- instance_id
- template_id
- item_level
- rarity
- main_stats
- affixes

EquipmentInstance 保存已经确定的主属性和词条 roll 结果，不允许只保存 seed 并在读取时重新随机生成。

M3 中实例所有权链：

Generated / pending Loot → Inventory → Equipped → Inventory

M3 不实现 Removed / Salvaged 正式运行时流程。

## 4.3 EquipmentSlot

Alpha v0.1 正式八槽：

- Weapon / `weapon` / 武器
- Helmet / `helmet` / 头盔
- Chest / `chest` / 胸甲
- Gloves / `gloves` / 护手
- Boots / `boots` / 鞋子
- Necklace / `necklace` / 项链
- Ring / `ring` / 戒指
- Talisman / `talisman` / 护符

Belt / 腰带属于后续版本。

## 4.4 EquipmentRarity

正式四品质：Common、Rare、Epic、Legendary。M3 不新增 Uncommon。

Legendary 在 M3 只拥有正式主属性倍率和 4 个普通 Affix，不实现 Legendary Rule Affix。

---

# 5. Loot 与 RNG

Loot 属于应用层，不属于 CombatEngine。

CombatResult / Session `battle_finished` → SessionLootBridge → LootGenerator → EquipmentGenerator → LootResult → LootInventoryCollector → EquipmentInventory。

随机系统隔离：

- Session RNG
- Combat RNG
- root Loot seed stream / per-victory Loot RNG

Loot 系统不得消费 Combat RNG 或 Session RNG。

## 5.1 M3-03 最小 Loot

- 仅 victory 产生 Loot；defeat / timeout 不产生装备。
- normal 使用 `loot.json` 基础 equipment drop chance。
- elite / boss 使用基础 guaranteed equipment count。
- 品质使用基础 quality_weights。
- ItemLevel 使用 stages.json / StageRepository 的 item_level_min ～ item_level_max。
- Template 从正式八槽稳定池中等概率选择。
- 暂不执行 elite upward reroll、boss_first_kill、legendary pity、salvage。

## 5.2 Loot RNG

每个合法 victory 在完整 preflight 后恰好分配 1 个 loot_seed，再创建该 victory 独立 Loot RNG。本场所有掉落与普通 Affix roll 使用该 RNG；本场额外随机次数不得改变后续 victory 的 loot_seed。

Defeat / timeout 与 seed 前 preflight failure 不分配 loot_seed。

instance_id 与 Loot 数值 RNG 解耦。

---

# 6. 装备生成

M3-02 EquipmentGenerator 输入：已确定 ItemLevel、EquipmentTemplate、已确定 Rarity、调用方 instance_id、注入 Loot RNG。

输出固定 EquipmentInstance。

EquipmentGenerator 负责主属性、普通随机词条、Tier 和最终 value；不负责品质权重抽取。

主属性、品质倍率、词条数量与 Tier 必须复用正式 Balance。M3 不生成 legendary_rules。

---

# 7. M3-04 Inventory / EquipmentLoadout / EquipmentManager

## 7.1 EquipmentInventory

M3 Inventory 暂时无容量上限，只保存未穿戴 EquipmentInstance，按获得顺序稳定保存。

- instance_id 非空唯一。
- 不提供删除、销毁、分解。
- LootResult 批量写入先完整校验，任一 drop 非法时整批拒绝。
- 查询不能暴露可绕过领域 API 破坏内部所有权的容器。

## 7.2 EquipmentLoadout

固定正式八槽，每槽 0 或 1 件。装备 Template slot 必须与所在槽一致。

Inventory 与 Loadout 所有权互斥，Loadout 不依赖 CharacterState.equipped_items。

## 7.3 EquipmentManager

EquipmentManager 是 equip / unequip 唯一正式变更入口。

换装采用原子交换：新装备离开 Inventory，旧装备返回 Inventory 尾部，新装备进入 Loadout。失败时 Inventory / Loadout 完整恢复调用前状态。

卸下装备返回 Inventory 尾部。空槽卸下失败且状态不变。

## 7.4 Loot → Inventory

LootInventoryCollector 只消费已生成 LootResult，做 batch preflight 后原子写入 EquipmentInventory；不监听 CombatEngine、不修改 Session、不消耗 RNG。

## 7.5 战斗期间换装

M3 不增加“战斗中禁止换装”规则。active battle 期间 Loadout 可以变化，但当前 CombatState 与当前 CombatResult 不变；新的装备状态只在下一次 encounter preflight 生效。

---

# 8. M3-05 属性计算与战斗接入

M3-05 正式选择：**方案 B——15 个正式普通 Affix 全部生效。**

只继续排除 Legendary Rule Affix。不得让玩家获得“已经显示但没有实际效果”的普通词条。

## 8.1 EquipmentStatAggregator

新增独立 EquipmentStatAggregator，位于 equipment domain。

职责：

- 读取 EquipmentLoadout。
- 通过 EquipmentRepository 校验 Template / slot。
- 通过 AffixRepository 校验普通 Affix ID、value_kind、Tier 与机制参数。
- 聚合 EquipmentInstance 已保存的 main_stats 和普通 Affix value。
- 输出规范化 equipment contribution，供 StatCalculator 使用。
- 不消耗 RNG。

EquipmentStatAggregator 不直接修改 CharacterState、CombatState 或 CombatEngine。

CombatEngine 内禁止按 `attack_percent`、`boss_damage`、`crit_heal` 等装备 Affix ID 写条件分支；CombatEngine 只消费规范化后的 final stat / combat modifier 字段。

## 8.2 EquipmentInstance 校验

进入 battle preflight 前，所有已穿戴装备至少验证：

- 是合法 EquipmentInstance。
- instance_id / template_id 非空。
- Template 存在且 Template slot 与 Loadout slot 一致。
- ItemLevel 合法。
- Rarity 合法。
- main_stats 只包含受支持数值并且值为有限非负数字。
- affix_id 来自正式普通 AffixRepository，不允许 legendary rule。
- 同一 EquipmentInstance 普通 affix_id 不重复。
- affix 的 value_kind 与 Repository 定义一致。
- tier_id 必须与该 ItemLevel 的正式 Tier 一致。
- value 为有限非负数字。
- `low_hp_damage.activation_hp_ratio`、`crit_heal.internal_cooldown_seconds` 等机制参数从正式 AffixRepository 读取，不从装备实例自行发明。

M3-05 不重新按 ItemLevel / Rarity 计算 main_stats；EquipmentInstance 中 M3-02 已固定保存的 main_stats 是实例真相源。

非法装备导致 encounter preflight failure，且必须发生在 battle seed 分配之前。

## 8.3 StatCalculator 计算顺序

最终属性按以下顺序计算：

1. 从 CharacterState foundation 建立 HP / ATK / DEF；从 core_stats initial_stats 建立 APS、CRIT、CDMG、PEN、HASTE、技能/灼烧倍率等基础值。
2. 累加所有已穿戴装备 main_stats 中的 flat HP / ATK / DEF；此阶段不取整。
3. 聚合同类装备百分比词条；同类多个普通 Affix 先做加法合并。
4. 应用装备基础属性百分比：
   - attack_percent：`ATK × (1 + Σattack_percent)`
   - hp_percent：`HP × (1 + Σhp_percent)`
   - defense_percent：`DEF × (1 + Σdefense_percent)`
   - attack_speed_percent：`APS × (1 + Σattack_speed_percent)`
5. 应用装备直接加法属性：
   - crit_rate：CRIT 直接加 Σvalue
   - crit_damage：crit_damage_multiplier 直接加 Σvalue
   - penetration_flat：PEN 直接加 Σvalue
   - haste：HASTE 直接加 Σvalue
6. 建立装备伤害倍率：
   - basic_attack_damage_multiplier = `1 + Σbasic_attack_damage`
   - skill_damage_multiplier 乘以 `1 + Σskill_damage`
   - burn_damage_multiplier 乘以 `1 + Σburn_damage`
   - boss_damage_multiplier = `1 + Σboss_damage`
   - full_hp_damage_multiplier = `1 + Σfull_hp_damage`
   - low_hp_damage_multiplier = `1 + Σlow_hp_damage`
7. crit_heal_max_hp_ratio = Σcrit_heal value。
8. 最后按现有正式顺序应用 profession base_modifiers，再按 milestone 顺序应用职业修正。

因此职业乘法修正作用于“foundation + 装备 main stat + 装备基础百分比”之后的当前属性。例如战士 HP ×1.18 会作用于装备提供的生命。

不同伤害类别 multiplier 之间采用乘法组合；只有同一 Affix ID 的多个装备 value 先求和。

不在 StatCalculator 阶段提前应用 CombatMath caps。CRIT / APS / HASTE 等仍由既有 CombatMath 在正式使用点执行现有 cap。

## 8.4 15 个普通 Affix 的正式效果

M3-05 必须支持：

1. `attack_percent`：提高最终职业修正前的 ATK 基础。
2. `hp_percent`：提高最终职业修正前的 HP 基础。
3. `defense_percent`：提高最终职业修正前的 DEF 基础。
4. `crit_rate`：增加 crit_rate。
5. `crit_damage`：增加 crit_damage_multiplier。
6. `attack_speed_percent`：提高 APS 基础。
7. `penetration_flat`：增加 penetration。
8. `haste`：增加 haste。
9. `basic_attack_damage`：只乘玩家普通攻击伤害。
10. `skill_damage`：进入现有 skill_damage_multiplier；继续按现有 status 配置影响火球技能与灼烧来源快照。
11. `boss_damage`：当当前敌人 enemy_type_id == `boss` 时，乘玩家全部伤害包，包括普攻、技能与 status tick。
12. `burn_damage`：进入现有 burn_damage_multiplier，只影响使用该 multiplier 的灼烧 status 伤害。
13. `full_hp_damage`：每个玩家伤害包产生时判断；若 `current_hp >= max_hp`，乘该伤害包。
14. `low_hp_damage`：每个玩家伤害包产生时判断；若 `current_hp < max_hp × activation_hp_ratio`，乘该伤害包。正式 activation_hp_ratio 当前来自 affixes.json，为 0.4；必须严格使用 `< 40%`，不是 `<= 40%`。
15. `crit_heal`：玩家产生暴击时恢复 `max_hp × Σcrit_heal`，多个该词条比例相加；所有 crit_heal 共享 affixes.json 的正式 0.5 秒内部冷却；治疗不超过 max_hp；不消耗 RNG。

full_hp_damage / low_hp_damage 对普攻、技能和灼烧 tick 都按伤害包实际执行时的玩家当前 HP 判断，不在装备生成时或 status 施加时永久锁定条件结果。

boss_damage、full_hp_damage、low_hp_damage 与 attack-kind 专属倍率可同时满足时相乘。

## 8.5 CombatState Snapshot

FinalCombatStats 至少需要让 CombatState snapshot 固定保存本场实际需要的规范化字段：

- hp
- atk
- def
- aps
- crit_rate
- crit_damage_multiplier
- penetration
- haste
- basic_attack_damage_multiplier
- skill_damage_multiplier
- burn_damage_multiplier
- boss_damage_multiplier
- full_hp_damage_multiplier
- low_hp_damage_multiplier
- low_hp_damage_activation_ratio
- crit_heal_max_hp_ratio
- crit_heal_internal_cooldown_seconds
- profession_parameters

CombatState 可以维护本场 crit_heal 的 runtime ready time / cooldown state，但该状态每场重新初始化，不得写回 CharacterState 或 EquipmentInstance。

## 8.6 BattleSessionController 接入

BattleSessionController 的 encounter preflight 在调用 Session RNG `next_seed()` 之前完成：

EquipmentLoadout → EquipmentStatAggregator → StatCalculator → player_stats 校验。

如果装备依赖或聚合结果非法：

- 进入明确 technical stop / invalid equipment 类错误。
- 不消耗 battle seed。
- 不修改当前已存在的 CombatState。

为了保持 M0/M1/M2 旧测试和无装备调用路径兼容，空 EquipmentLoadout 必须产生零装备 contribution，并得到与 M2 裸装备路径完全相同的 FinalCombatStats。

active battle 期间发生 equip / unequip：当前 CombatState 不重新计算；下一次 encounter preflight 才读取最新 Loadout。

## 8.7 Main runtime 装配

正式 Main runtime 在 M3-05 建立并持有至少：

- EquipmentRepository
- AffixRepository
- EquipmentLoadout
- EquipmentStatAggregator

并把 Loadout / Aggregator 以依赖方式提供给 BattleSessionController。

M3-05 不要求实现装备 UI，也不要求 MainController 在本阶段提供手动装备按钮；M3-06 再接 EquipmentInventory / EquipmentManager / UI。

MainController 若显示当前最终属性或 BattlePower，必须使用与 Session encounter preflight 相同的 EquipmentStatAggregator + StatCalculator 规则，避免“界面属性”和“下一场战斗属性”两套算法。

## 8.8 BattlePower

继续使用现有 CombatMath.battle_power() 正式公式。

M3-05 不修改 battle power 权重，不把 basic_attack_damage、skill_damage、boss_damage、burn_damage、full_hp_damage、low_hp_damage、crit_heal 额外塞入 BattlePower 公式。

BattlePower 仍然只是参考值，符合 D-004。

## 8.9 RNG 与确定性

EquipmentStatAggregator / StatCalculator / 伤害 modifier / crit_heal 均不得新增随机调用。

装备可能改变 APS、CRIT、战斗长度，因此一场战斗实际执行的 Combat RNG 次数可以自然变化；但同一 Loadout + 同一 battle seed 必须继续 deterministic replay。

装备系统不得改变 Session RNG 的 battle seed 分配规则。

---

# 9. UI 范围

M3-06 包含装备列表、装备详情、当前穿戴、属性变化比较。

不包含自动推荐、自动换装、高级筛选、自动整理、背包容量 / 溢出 UI。

---

# 10. Debug 与测试

Debug 支持指定模板、ItemLevel、品质和 seed。

核心测试要求：

- 同 seed 装备生成一致。
- Loot RNG 不影响 Combat RNG / Session RNG。
- Inventory / Loadout ownership 互斥。
- equip / swap / unequip 原子。
- empty Loadout 与 M2 FinalCombatStats 完全一致。
- main_stats / 普通 Affix 聚合顺序正确且不提前取整。
- 15 个普通 Affix 全部具有实际效果。
- 同类 Affix value 先相加；不同类别 multiplier 正确组合。
- boss_damage 只对 Boss 生效。
- full_hp_damage / low_hp_damage 按每个伤害包当前 HP 判断，40% 边界正确。
- crit_heal 多词条求和、共享 0.5 秒 ICD、治疗封顶、不消耗 RNG。
- Legendary Rule Affix 仍不生效。
- active battle 换装不改变当前 CombatState / CombatResult。
- 下一场 encounter 使用最新 Loadout。
- invalid equipment preflight 不消费 battle seed。
- 同 Loadout + 同 seed replay deterministic。
- CombatMath battle_power 公式保持不变。
- M0/M1/M2/M3-01～M3-04 全回归继续通过。

---

# 11. 实施拆分

## M3-01
装备基础数据模型 — Approved / merged into main

## M3-02
装备生成与 Affix 系统 — Approved / merged into main

## M3-03
最小 Loot 流程接入 — Approved / merged into main

M3-01～M3-03 checkpoint：`a86199dfd380deea383cdf7d39d1fc02a3d3e778`

## M3-04
Inventory、EquipmentLoadout、EquipmentManager、LootInventoryCollector — Review Approved / merged into main

M3-04 checkpoint：`8bf23c4a638f8892af56b02bcbb6340336ffe0ba`

## M3-05
属性计算与战斗接入 — Design locked，当前下一实现阶段

## M3-06
基础装备 UI

## M3-07
Debug、测试与回归
