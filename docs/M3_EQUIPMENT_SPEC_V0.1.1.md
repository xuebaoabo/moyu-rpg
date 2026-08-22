# 《摸鱼修炼录》M3 装备闭环规格文档

版本：v0.1.1  
状态：Design Review Approved / M3-06 Implementation Pending

本版本继承并取代 `M3_EQUIPMENT_SPEC_V0.1.0.md` 作为 M3 当前正式规格。M3-01～M3-05 已批准规则保持不变；v0.1.1 主要冻结 M3-06 基础装备 UI 与正式 Main runtime Loot → Inventory 接线规则。

---

# 1. M3 目标

M3 实现第一版装备闭环：

自动战斗 → 获得装备 → 查看装备 → 比较属性 → 手动穿戴 → 属性提升 → 下一场战斗。

目标是建立长期可扩展的装备系统基础，不在 M3 提前实现强化、宝石、洗练、套装、自动分解、自动换装或 Legendary Rule Affix 等后续系统。

---

# 2. 架构原则

## 2.1 CombatEngine 职责保持不变

CombatEngine 只负责单场战斗，不负责装备、背包、掉落、奖励或穿戴。

正式装备属性流程：

`CharacterState（foundation / profession progress） + EquipmentLoadout`

→ `EquipmentStatAggregator`

→ `StatCalculator`

→ `FinalCombatStats`

→ `CombatState Snapshot`

→ `CombatEngine`

CombatEngine 可以消费规范化后的最终战斗属性与通用 combat modifier，但不得读取 `EquipmentInstance`、`EquipmentLoadout`、`AffixRepository` 或具体 Affix ID。

## 2.2 装备变化边界

装备变化只影响下一场战斗。

`EquipmentLoadout` 更新后，不修改已经创建的 `CombatState`。下一次 encounter preflight 重新读取当前 Loadout、聚合装备并创建新的 `FinalCombatStats / CombatState` snapshot。

装备聚合与属性校验必须发生在 battle seed 分配之前；装备非法导致 preflight failure 时，不消耗 Session RNG / battle seed。

## 2.3 CharacterState 边界

`EquipmentLoadout` 是独立装备领域对象，不把新的装备运行时继续塞入 `CharacterState`。

历史 `CharacterState.equipped_items` / `slot_enhancement_levels` 占位字段暂时保留；新的装备模型不得依赖 `CharacterState.equipped_items`。

M3 不新增独立 `ProfessionState`。职业运行时真相继续来自 `CharacterState + professions config`。

## 2.4 UI 不成为规则真相源

UI 只读取领域对象和应用层结果，并通过正式 mutation gateway 发起操作。

- UI 不直接修改 `EquipmentInventory` 内部容器。
- UI 不直接修改 `EquipmentLoadout`。
- 正式 equip / swap / unequip 只能通过 `EquipmentManager`。
- UI 预览不得修改真实 Inventory、Loadout、CharacterState、CombatState 或任何 RNG 状态。

---

# 3. M3 范围

## 3.1 包含

- `EquipmentTemplate`
- `EquipmentInstance`
- `EquipmentSlot`
- `EquipmentRarity`
- `Affix`
- `EquipmentGenerator`
- 最小 `LootGenerator`
- `SessionLootBridge`
- `LootInventoryCollector`
- `EquipmentInventory`
- `EquipmentManager`
- `EquipmentLoadout`
- `EquipmentStatAggregator`
- `StatCalculator` 装备属性接入
- 15 个正式 ordinary Affix 的战斗效果
- `EquipmentComparisonService`
- 基础装备 UI
- 正式 Main runtime Loot → Inventory → EquipmentManager 接线
- Debug 装备生成
- 自动化测试

## 3.2 不包含

- 装备强化
- 宝石
- 洗练
- 套装
- Legendary Rule Affix 及其战斗效果
- 制作系统
- 自动分解
- 手动分解 / 装备销毁
- 自动换装
- 自动推荐 / 装备评分
- 复杂掉落表
- Boss 专属掉落
- Boss 首杀特殊掉落规则
- Legendary pity / 传奇保底
- Elite quality upward reroll
- M3 Inventory 容量限制
- 溢出箱 / 邮件箱
- 收藏 / 锁定
- 搜索
- 高级筛选 / 高级排序
- 拖拽换装
- 高级 Tooltip

M3 保留 Legendary / 传奇作为正式品质，但 Legendary 在 M3 只具有正式主属性倍率和 4 个 ordinary Affix，不生成或执行 Legendary Rule Affix。

---

# 4. 装备领域模型

## 4.1 EquipmentTemplate

静态装备定义，包含：`id`、`name`、`slot`、基础属性定义、`affix_pool_id`。

Alpha v0.1 当前每个正式槽位对应一个基础 Template，中文名称来自正式 Balance / Repository。

## 4.2 EquipmentInstance

玩家实际拥有装备，包含：

- `instance_id`
- `template_id`
- `item_level`
- `rarity`
- `main_stats`
- `affixes`

`EquipmentInstance` 保存已经确定的主属性与 Affix roll 结果，不允许只保存 seed 后在读取时重新随机生成。

M3 实例所有权链：

`Generated / pending Loot → Inventory → Equipped → Inventory`

M3 不实现 `Removed / Salvaged` 正式运行时流程。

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

Belt / 腰带、第二戒指属于后续版本。

## 4.4 EquipmentRarity

正式四品质：

- Common / `common` / 普通
- Rare / `rare` / 稀有
- Epic / `epic` / 史诗
- Legendary / `legendary` / 传奇

M3 不新增 Uncommon。

---

# 5. Loot 与 RNG

Loot 属于应用层，不属于 CombatEngine。

正式链路：

`Session battle_finished`

→ `SessionLootBridge`

→ `LootGenerator`

→ `EquipmentGenerator`

→ `LootResult`

→ `LootInventoryCollector`

→ `EquipmentInventory`

随机系统继续隔离：

- Session RNG
- Combat RNG
- root Loot seed stream
- per-victory Loot RNG

Loot 系统不得消费 Combat RNG 或 Session RNG。

## 5.1 M3 最小 Loot

- 仅 victory 产生 Loot；defeat / timeout 不产生装备。
- normal 使用 `loot.json` 基础 `equipment_drop_chance`。
- elite / boss 使用基础 `guaranteed_equipment_count`。
- 品质使用基础 `quality_weights`。
- ItemLevel 使用 `stages.json / StageRepository` 已物化的 `item_level_min ～ item_level_max`。
- Template 从正式八槽稳定池中等概率选择。
- M3 不执行 elite upward reroll、boss_first_kill、legendary pity、salvage。

## 5.2 Loot RNG

每个合法 victory 在完整 preflight 后恰好分配 1 个 `loot_seed`，再创建该 victory 独立 Loot RNG。本场全部装备掉落与普通 Affix roll 使用该 RNG；本场额外随机次数不得改变后续 victory 的 `loot_seed`。

Defeat / timeout 与 seed 前 preflight failure 不分配 `loot_seed`。

`instance_id` 与 Loot 数值 RNG 解耦。

## 5.3 M3-06 正式 Main runtime 接线

M3-06 正式 Main runtime 必须在 M3-05 已有装备依赖基础上进一步持有并串接至少：

- `LootRepository`
- `EquipmentGenerator`
- `EquipmentInventory`
- `EquipmentManager`
- 独立 root Loot seed stream
- `LootGenerator`
- `SessionLootBridge`
- `LootInventoryCollector`

Main 每次推进 Session 后，按应用层顺序处理：

`BattleSessionController.advance(delta)`

→ `SessionLootBridge.process()`

→ `LootInventoryCollector.process()`

→ 刷新 Inventory / Equipment UI。

不得重新实现第二套 Loot 逻辑。

Production root Loot seed stream 必须与 Session RNG / Combat RNG 是不同对象；测试必须可注入固定 Loot seed 以验证确定性。

Production `instance_id_factory` 必须产生非空、唯一、稳定的实例 ID，且不消耗 Loot / Combat / Session RNG。允许使用 session event sequence、battle serial、stage number、drop index 等稳定输入构造 ID。

重复调用 Main 的 frame/process 路径不得重复消费已经处理过的 `battle_finished`，不得造成重复 Loot 或重复 Inventory 写入。

---

# 6. 装备生成

`EquipmentGenerator` 输入：已确定 ItemLevel、EquipmentTemplate、已确定 Rarity、调用方 instance_id、注入 Loot RNG。

输出固定 `EquipmentInstance`。

`EquipmentGenerator` 负责主属性、ordinary Affix、Tier 与最终 value；不负责品质权重抽取。

主属性、品质倍率、Affix 数量与 Tier 必须复用正式 Balance。M3 不生成 `legendary_rules`。

---

# 7. Inventory / EquipmentLoadout / EquipmentManager

## 7.1 EquipmentInventory

M3 Inventory 暂时无容量上限，只保存未穿戴 `EquipmentInstance`，按获得顺序稳定保存。

- `instance_id` 非空唯一。
- 不提供删除、销毁、分解。
- LootResult 批量写入先完整校验，任一 drop 非法时整批拒绝。
- 查询不能暴露可绕过领域 API 破坏内部所有权的容器。

## 7.2 EquipmentLoadout

固定正式八槽，每槽 0 或 1 件。装备 Template slot 必须与所在槽一致。

Inventory 与 Loadout 所有权互斥，Loadout 不依赖 `CharacterState.equipped_items`。

## 7.3 EquipmentManager

`EquipmentManager` 是 equip / swap / unequip 唯一正式变更入口。

换装采用原子交换：

1. 新装备离开 Inventory。
2. 旧装备返回 Inventory 尾部。
3. 新装备进入 Loadout。

任一步失败，Inventory / Loadout 完整恢复调用前状态。

卸下装备返回 Inventory 尾部。空槽卸下失败且状态不变。

## 7.4 Loot → Inventory

`LootInventoryCollector` 只消费已生成的 `LootResult`，完整 batch preflight 后原子写入 `EquipmentInventory`；不监听 CombatEngine、不修改 Session、不消耗 RNG。

## 7.5 战斗期间换装

M3 不增加“战斗中禁止换装”规则。

active battle 期间 Loadout 可以变化，但当前 `CombatState / CombatResult` 不变；新的装备状态只在下一次 encounter preflight 生效。

---

# 8. M3-05 属性计算与战斗接入（已 Review Approved）

M3-05 正式采用方案 B：15 个正式 ordinary Affix 全部生效，只继续排除 Legendary Rule Affix。

## 8.1 EquipmentStatAggregator

`EquipmentStatAggregator` 位于 equipment domain，职责：

- 读取 EquipmentLoadout。
- 通过 EquipmentRepository 校验 Template / slot。
- 通过 AffixRepository 校验 ordinary Affix ID、value_kind、Tier 与机制参数。
- 聚合 EquipmentInstance 已保存的 `main_stats` 和 ordinary Affix value。
- 输出规范化 equipment contribution，供 StatCalculator 使用。
- 不消耗 RNG。

不得在 CombatEngine 内按 `attack_percent`、`boss_damage`、`crit_heal` 等 Affix ID 写条件分支。

## 8.2 EquipmentInstance battle preflight 校验

已穿戴装备至少验证：

- 合法 `EquipmentInstance`。
- `instance_id / template_id` 非空。
- Template 存在且 slot 匹配。
- ItemLevel 合法并存在唯一正式 Tier。
- Rarity 合法。
- `main_stats` 只包含支持字段，且值为有限非负数字。
- ordinary `affix_id` 存在；Legendary Rule Affix 拒绝。
- 同一实例 Affix ID 不重复。
- `value_kind` 与 Repository 一致。
- `tier_id` 与 ItemLevel Tier 一致。
- value 为有限非负数字。
- low-HP threshold / crit-heal ICD 等机制参数来自 AffixRepository。

M3 不按 ItemLevel / Rarity 重算已有 EquipmentInstance 的 `main_stats`；实例已保存值是真相源。

非法装备在 battle seed 分配前失败。

## 8.3 StatCalculator 正式计算顺序

1. foundation 建立 HP / ATK / DEF；core_stats initial 建立 APS / CRIT / CDMG / PEN / HASTE / 技能与灼烧基础倍率。
2. 累加全部已穿戴装备保存的 flat HP / ATK / DEF，不取整。
3. 同类装备百分比 Affix value 先相加。
4. 应用：
   - `ATK *= 1 + Σattack_percent`
   - `HP *= 1 + Σhp_percent`
   - `DEF *= 1 + Σdefense_percent`
   - `APS *= 1 + Σattack_speed_percent`
5. 加法：
   - `crit_rate += Σcrit_rate`
   - `crit_damage_multiplier += Σcrit_damage`
   - `penetration += Σpenetration_flat`
   - `haste += Σhaste`
6. 建立伤害 / build modifier：
   - `basic_attack_damage_multiplier = 1 + Σbasic_attack_damage`
   - `skill_damage_multiplier *= 1 + Σskill_damage`
   - `burn_damage_multiplier *= 1 + Σburn_damage`
   - `boss_damage_multiplier = 1 + Σboss_damage`
   - `full_hp_damage_multiplier = 1 + Σfull_hp_damage`
   - `low_hp_damage_multiplier = 1 + Σlow_hp_damage`
7. `crit_heal_max_hp_ratio = Σcrit_heal`
8. 最后按既有正式顺序应用 profession `base_modifiers`，再应用 milestones。

因此职业倍率作用于 foundation + gear flat + gear percentage 后的属性。

不同 multiplier 类别之间乘法组合；同一 Affix ID 的多个 value 先求和。

StatCalculator 不提前应用 CombatMath caps，不提前取整。

## 8.4 15 个 ordinary Affix 正式效果

1. `attack_percent`：提高职业修正前 ATK 基础。
2. `hp_percent`：提高职业修正前 HP 基础。
3. `defense_percent`：提高职业修正前 DEF 基础。
4. `crit_rate`：增加 crit_rate。
5. `crit_damage`：增加 crit_damage_multiplier。
6. `attack_speed_percent`：提高 APS 基础。
7. `penetration_flat`：增加 penetration。
8. `haste`：增加 haste。
9. `basic_attack_damage`：只乘玩家直接普攻。
10. `skill_damage`：进入现有 skill_damage_multiplier，并继续按既有 status 配置参与灼烧 source snapshot。
11. `boss_damage`：enemy_type_id == `boss` 时乘玩家全部伤害包，包括普攻、技能、status tick。
12. `burn_damage`：只影响使用 burn_damage_multiplier 的灼烧 status 伤害。
13. `full_hp_damage`：每个玩家伤害包执行开始时判断 `current_hp >= max_hp`。
14. `low_hp_damage`：每个玩家伤害包执行开始时判断 `current_hp < max_hp × activation_hp_ratio`；当前正式阈值 0.4，严格 `< 40%`。
15. `crit_heal`：玩家成功暴击时恢复 `max_hp × Σcrit_heal`；全部 crit_heal 共享 affixes.json 正式 0.5 秒 ICD；治疗不超过 max_hp；不消耗 RNG。

full/low HP 条件按 packet 开始时 HP 判断。同 packet 的 crit-heal 不允许追溯改变本 packet 条件；下一 packet 读取治疗后的 HP。

## 8.5 CombatState Snapshot

FinalCombatStats / CombatState 至少保留：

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

crit-heal runtime ready time 每场重新初始化，不写回 CharacterState / EquipmentInstance。

## 8.6 Session 接入

encounter preflight 在 Session RNG `next_seed()` 前完成：

`EquipmentLoadout → EquipmentStatAggregator → StatCalculator → player_stats validation`

两项装备依赖都省略时保持 M2 legacy 路径；只提供其中一项视为 invalid equipment dependency。

空 Loadout 必须与 M2 裸装备路径得到完全相同的 FinalCombatStats / seed / result / events。

每次 encounter 都重新读取 Loadout，不跨 encounter 缓存 FinalCombatStats。

## 8.7 BattlePower

继续使用既有 `CombatMath.battle_power()`。

不为 `basic_attack_damage / skill_damage / boss_damage / burn_damage / full_hp_damage / low_hp_damage / crit_heal` 添加特殊 BattlePower 权重。

BattlePower 只是参考值，符合 D-004。

---

# 9. M3-06 基础装备 UI（Design Review Approved）

M3-06 的目标不是单独画静态界面，而是让正式运行时真正跑通：

`auto battle → Loot → Inventory → inspect/compare → manual equip → next encounter stronger`

## 9.1 UI 形态

采用独立装备覆盖面板，不向现有“玩家 / 当前战斗 / 战斗统计”三栏主界面硬塞第四栏。

主界面 Controls 增加“装备”入口。打开后显示覆盖面板，关闭后回到原三栏战斗界面。

装备面板打开本身不新增暂停规则；Session / auto battle 按当前状态继续推进。新掉落可在面板打开期间进入 Inventory 并刷新列表。

推荐布局：

- 左：背包装备列表。
- 中：选中装备详情 + 与同槽当前装备比较 + 操作按钮。
- 右：当前八槽穿戴。
- 底部：战斗中换装“下一场生效”提示。

## 9.2 背包列表

领域层 `EquipmentInventory` 继续按获得顺序稳定保存。

UI 默认按“最新获得在最上方”反向展示，仅改变 view 顺序，不修改 Inventory 内部顺序，也不重新插入 / 排序领域对象。

装备条目至少显示：

- 品质中文名；品质不能只靠颜色表达。
- Template / 槽位中文名。
- ItemLevel。

品质颜色可以作为辅助表现，但不是规则真相源。

如果面板已选中某个 `instance_id`，新 Loot 到来时尽量保持当前选中项，不因列表头部插入新装备而强制跳选；选中对象已离开 Inventory 时再选择合理 fallback 或清空。

空背包必须有明确空状态。

## 9.3 当前穿戴

右侧固定显示八个正式槽位，即使为空也必须显示槽位。

每槽显示槽位中文名与当前装备简要信息；空槽显示明确空状态。

点击已穿戴装备时，中间详情显示该装备并提供“卸下”。卸下必须调用 `EquipmentManager.unequip(slot)`，不得由 UI 直接移动对象。

## 9.4 装备详情

选中 Inventory 候选装备时，中间详情至少显示：

- 品质中文名。
- Template / 槽位中文名。
- ItemLevel。
- 该实例保存的 main_stats。
- 该实例全部 ordinary Affix 的正式中文名与值。

Affix 显示名称优先来自 `AffixRepository / affixes.json` 的正式 `display_name_zh`，不得在多个 UI 文件维护第二套 Affix 名字真相源。

ratio / max_hp_ratio 类型以百分比可读形式显示；flat 类型按数值显示。显示格式可以取适当小数，但不得改变实例保存值或战斗计算值。

## 9.5 EquipmentComparisonService

M3-06 新增纯比较服务 `EquipmentComparisonService`。

职责：给定当前 CharacterState、当前 EquipmentLoadout、候选 EquipmentInstance 与正式 repositories/calculators，计算如果把该候选替换到对应槽位后的预览。

比较服务必须：

- 不修改真实 Inventory。
- 不修改真实 EquipmentLoadout。
- 不调用真实 EquipmentManager 完成 preview。
- 不修改 CharacterState。
- 不修改当前 CombatState / Session。
- 不消耗任何 RNG。
- 使用与正式 Session 相同的 `EquipmentStatAggregator + StatCalculator` 计算链。
- 使用既有 `CombatMath.battle_power()` 计算 current / preview BattlePower。

允许比较服务构造 detached temporary Loadout snapshot 来完成 hypothetical replacement，但 temporary Loadout 不得泄漏为正式所有权对象。

输出至少包含：

- 当前同槽装备（可为空）。
- 候选装备。
- `current_final_stats`。
- `preview_final_stats`。
- 规范化 stat / build deltas。
- `current_battle_power`。
- `preview_battle_power`。
- `battle_power_delta`。

## 9.6 比较显示

核心最终属性固定提供比较：

- HP
- ATK
- DEF
- APS
- CRIT
- CDMG
- PEN
- HASTE

比较值基于完整 hypothetical `FinalCombatStats`，不是简单“候选装备 main stat - 当前装备 main stat”。这样职业 base modifier / milestone 对装备的后续修正会正确反映在 UI。

Build 属性比较至少支持：

- 普攻伤害
- 技能伤害
- 灼烧伤害
- Boss 伤害
- 满生命伤害
- 低生命伤害
- 暴击回血

Build 区域可优先显示发生变化的项目；装备详情仍显示该装备本身全部 Affix。

Damage multiplier 字段显示为玩家可读的 bonus percentage，例如 multiplier 1.08 显示 `+8%`；`crit_heal_max_hp_ratio` 显示为最大生命百分比。

## 9.7 BattlePower 比较

显示：

`当前配置战斗力 → 预览战斗力` 与 delta。

必须同时明确：

“战斗力仅供参考，部分构筑词条不计入战斗力。”

M3-06 不新增装备评分，不把 build-only Affix 偷偷加入 CombatMath BattlePower 公式，不依据 BattlePower 自动判断“更好装备”。

## 9.8 Equip / swap

Inventory 候选装备的正式操作按钮调用：

`EquipmentManager.equip(instance_id)`。

如果对应槽为空，执行 equip；已有装备则走 M3-04 原子 swap。成功后刷新 Inventory、Loadout、详情、比较与主界面当前配置 FinalCombatStats / BattlePower。

真实换装不能复用 preview temporary Loadout 代替 EquipmentManager。

## 9.9 active battle 换装提示

active battle 期间允许 equip / unequip。

成功后 UI 明确提示：

“已换装，将从下一场战斗开始生效。”

装备面板底部常驻或在 active battle 时明显显示：

“战斗中换装仅影响下一场战斗。”

当前已经创建的 CombatState 不得因为 UI refresh 或换装而重算。

## 9.10 主界面 BattlePower 语义

Main 现有 BattlePower 显示代表“当前 Loadout 配置”的战斗力，而不代表 active battle 中已经冻结的旧 CombatState。

M3-06 将主界面标签语义明确为“当前配置战斗力”或等价中文表达。

战斗中换装后，当前配置 BattlePower 可以立即变化，但当前战斗 snapshot 不变；UI 必须通过“下一场生效”提示消除歧义。

## 9.11 UI 刷新与错误边界

- Loot collector 成功写入 Inventory 后，打开的 EquipmentPanel 必须可看到新装备。
- UI refresh 不得消费 RNG。
- UI refresh 不得重放 Loot。
- UI refresh 不得直接改变 loadout ownership。
- compare failure / invalid equipment 不得造成部分 mutation。
- runtime Loot / Inventory processing error 不允许静默造成部分状态；应保留现有原子性并提供可诊断错误信息。

---

# 10. Debug 与测试

Debug 继续支持指定 Template、ItemLevel、Rarity 与 seed 的装备生成；M3-06 不提前实现 M3-07 的完整 Debug 收尾。

M3-06 在现有 32 suites / 5529 assertions / 0 failures 基线上至少增加并验证：

## 10.1 Loot → Inventory runtime

- 正式 Main 能构造完整 Loot / Inventory / EquipmentManager 依赖。
- root Loot seed stream 与 Session RNG / Combat RNG 对象隔离。
- victory 可通过 SessionLootBridge → LootGenerator → LootInventoryCollector 进入 Inventory。
- defeat / timeout 不产生 Inventory 装备。
- bridge cursor 跨 frame 幂等，不重复处理同一 victory。
- Inventory batch 写入保持原子。
- instance ID factory 不消耗数值 RNG。

## 10.2 Inventory / UI

- Inventory 内部获得顺序不因 UI 最新优先展示而变化。
- 最新装备在 UI 列表顶部。
- 空背包 / 空槽 UI 正常。
- new drop 刷新不错误修改 Loadout。
- 已选 instance 存在时新掉落不强制破坏选择。

## 10.3 Comparison

- Preview 不修改 Inventory / Loadout / CharacterState / Session / CombatState。
- Preview 消耗 0 RNG。
- Preview 使用与 Session 相同的 Aggregator + StatCalculator。
- flat / percentage / profession order 正确反映到 FinalCombatStats delta。
- current / preview BattlePower 使用既有 CombatMath 公式。
- build-only Affix 可出现在比较中，但不改变 BattlePower 公式。
- current slot 为空时 preview 正确。

## 10.4 Equip / unequip / battle snapshot

- UI equip 只能经 EquipmentManager。
- UI unequip 只能经 EquipmentManager。
- swap 后 old item 返回 Inventory，new item 进入 Loadout，ownership 互斥。
- active battle 换装后当前 CombatState / CombatResult 不变。
- 下一 encounter 使用最新 Loadout。
- active battle UI 显示“下一场生效”语义。
- 主界面当前配置 BattlePower 与当前 Loadout 一致。

## 10.5 回归

- M0 / M1 / M2 / M3-01～M3-05 全部测试继续通过。
- 10 / 30 / 60 FPS deterministic 保持。
- large-delta Session progression 保持。
- `git diff --check` 通过。
- Main Scene headless smoke 通过。

---

# 11. 实施拆分与 checkpoint

## M3-01

装备基础数据模型 — Approved / merged into main。

## M3-02

装备生成与 Affix 系统 — Approved / merged into main。

## M3-03

最小 Loot 流程 — Approved / merged into main。

M3-01～M3-03 checkpoint：`a86199dfd380deea383cdf7d39d1fc02a3d3e778`

## M3-04

Inventory / EquipmentLoadout / EquipmentManager / LootInventoryCollector — Approved / merged into main。

M3-04 checkpoint：`8bf23c4a638f8892af56b02bcbb6340336ffe0ba`

## M3-05

属性计算与战斗接入 — Review Approved / merged into main。

M3-05 checkpoint：`b1aef92101adfb615dbb81d6aaef1ffc744be80f`

正式测试基线：32 suites / 5529 assertions / 0 failures；Main Scene headless smoke 通过；`git diff --check` 通过。

## M3-06

基础装备 UI + 正式 Main Loot / Inventory / EquipmentManager 接线 — **Design Review Approved / 当前实现阶段**。

锁定决策：

1. 独立装备覆盖面板，不破坏现有三栏主界面。
2. Inventory 保持获得顺序，UI 最新掉落优先展示。
3. 比较基于完整 hypothetical FinalCombatStats。
4. 新增纯 `EquipmentComparisonService`，preview 不修改真实状态、不消耗 RNG。
5. active battle 允许换装，并明确“下一场战斗生效”。
6. M3-06 同时把现有 Loot → Inventory → EquipmentManager 正式接入 Main runtime。

## M3-07

Debug、测试与最终回归 — 未开始。
