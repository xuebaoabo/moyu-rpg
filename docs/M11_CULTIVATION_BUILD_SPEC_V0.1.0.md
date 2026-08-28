# 《摸鱼修炼录》M11 修真长线养成与职业构筑大版本正式规格

版本：v0.1.0  
基线日期：2026-08-25  
设计基线：`d76f0859bb33c20f6dbe1a3accc28b4ba56f1f9a`  
状态：**Design Frozen / Implementation Not Started**  
GitHub Issue：**尚未创建**

> 本规格将 `docs/ROADMAP_LONG_TERM_DESIGN_V0.2.0.md` 与 `docs/M11_MASTER_DESIGN_AND_HANDOFF_V0.1.0.md` 收敛为 M11 正式实现契约。后续模型、ChatGPT 或 Codex 不得重新拆分 M11、改回 Roguelike 或自行扩张范围。本文明确覆盖的 M11 语义、字段、ID 与初始数值优先于 Master Design 中较早的建议值；既有已 Approved production contract 仍保持有效，除非本文明确声明 M11 的增量修改。

---

# 1. M11 正式目标

M11 是一个合并大版本，不拆成 M11～M15。一次完成：

1. 洞府持续修炼、聚灵阵与基础功法；
2. 五行灵根与简化功法传承；
3. 药园与确定性炼丹；
4. 三职业战斗被动、第二主动技能与双技能调度；
5. 现有 8 条 Legendary Rule、装备锁定、最小图鉴与安全高级整理。

完成后的核心体验：

`在线 / 离线时间流逝`
→ `自动战斗 + 持续修炼 + 药园成长`
→ `修为 / 功法 / 灵根 / 药材 / 装备`
→ `长期属性与职业 Build`
→ `境界突破提高成长上限并解锁能力`
→ `挑战现有 50 关 / 5 Boss`
→ `继续长期养成`

M11 不增加新区域、Stage 51+、新大境界、职业 Lv31～100 / 专精树、套装、炼器、灵兽、道侣、大型门派经营、五行战斗伤害/抗性、物法双属性体系、真元/命中/闪避/格挡/速度/控制抗性、Roguelike、每日任务、体力、签到或大量新货币。

---

# 2. 当前真实代码冲突与正式处理

## 2.1 M10 状态文档存在已知滞后

当前 `PROJECT_STATUS.md` / GDD / CODEX_GUIDE 的 committed 文本仍保留 M10-05 Review Pending / Issue #12 Open，但 GitHub Issue #12 的最终状态已经是 Closed / Completed，M10-05 与 M10 overall Independent Review 均 Approved，最终 checkpoint 为 `98a9c42dff34a28961f2c4d89a9d0d762a288af8`。

处理：

- 不创建单独的 M10 状态 docs-only commit；
- M11 第一份实际 implementation substantive commit 顺带同步这些状态；
- 该文档漂移不是 M11 blocker。

## 2.2 Save v2 历史 Resource schema 与 M11 新资源存在真实冲突

当前 Save v1/v2 的 Wallet validator 会根据运行时 `resources.json` 要求 `wallet.materials` **exact fields**。如果 M11 先把 7 个药材/丹药 ID 加入当前 `resources.json`，再用现有 v2 validator 验证旧 v2 Save，合法旧档会因为缺少新 material key 而在迁移前失败。

正式处理：

- v1 / v2 历史 decode 必须使用冻结的 legacy resource schema，只包含历史 4 个 material ID；
- v3 validator 才使用 M11 当前完整 11 个 material ID；
- 不允许拿更新后的 current `resources.json` 直接重新解释历史 Save schema；
- v1 → v2 继续沿用已 Approved migration 语义，再进入 v2 → v3；
- 这是 Save v3 implementation 的必测边界。

冻结 legacy material ID：

```text
equipment_essence
body_refinement_core
qi_gathering_core
foundation_establishment_core
```

## 2.3 Legendary Rule 的境界解锁必须保留 GDD / D-032 语义

GDD 已把“传奇规则词条”放在筑基境功能解锁；M11 不能因为现在实现 Runtime 就提前让凡体境 Legendary Rule 生效。

正式处理：

- Legendary 装备生成时仍立即拥有并永久保存一个 Rule；
- Rule 可在 UI 中查看，未解锁时显示“筑基境一层激活”；
- 只有 `legendary_rule` feature 解锁后 Rule Runtime 才进入 encounter snapshot；
- `legendary_rule.minimum_global_layer = 28`（筑基境一层）；
- Rule 的保存、锁定、图鉴与 migration 不受该激活门槛影响。

## 2.4 Offline 不改写既有 M7 chunk 成长语义

当前 OfflineService 每 1800 秒 chunk 运行 representative combat，并会在 chunk 之间应用既有 Character / Profession / Gold 成长，因此不能把现状描述成“整段离线始终只使用 loaded-at-save 战斗属性”。

正式处理：

- 保留 M7/M8 当前 Offline combat chunk 语义不变；
- M11 新增的修炼 / 参悟 / 药园结算在既有 Offline combat settlement 完成后统一应用；
- 本次离线期间新获得的 M11 功法等级、丹药、药材不会反向影响同一次已完成的 Offline representative combat；
- 下一次在线 encounter / 下一次 Offline settlement 才读取这些新长期状态。

## 2.5 炼体与锻骨路径不能保持无区别

Master Design 中炼体 / 锻骨均为修为 100%、参悟 100%，若无额外差异会成为无意义选择。

正式处理：

- 炼体路径对 `body_tempering_art` 参悟额外 ×1.25；
- 锻骨路径对 `bone_forging_art` 参悟额外 ×1.25；
- 悟道路径对 `dao_comprehension_art` 参悟额外 ×1.25，并保留修为 ×0.90、基础参悟 ×1.20、Profession EXP ×1.20；
- 不直接按时间修改 foundation，长期差异仍通过功法等级派生。

---

# 3. 内容数量硬上限

M11 V1 固定：

- 3 个修炼方向；
- 1 个聚灵阵；
- 3 本基础功法；
- 5 本五行传承功法；
- 5 种灵根；
- 2 个传承功法装配槽；
- 3 个药园地块；
- 3 种药材；
- 4 种丹药 / 丹方；
- 3 个职业被动；
- 3 个第二主动技能；
- 现有 8 条 Legendary Rule。

实现期间不得为了“内容更完整”自行增加数量。

---

# 4. Save v3 exact schema

## 4.1 顶层 exact fields

Save v3 顶层字段必须且只能为：

```text
save_version
saved_at_unix
character
progression
wallet
equipment
cultivation
collection
gameplay_settings
```

- `save_version = 3`；
- `saved_at_unix` 保持既有非负 JSON-safe integer 语义；
- 不保存 CombatState、Session phase/timer、pending breakthrough、RNG state、battle-local Buff、passive stack、skill cooldown 或 UI 临时状态。

## 4.2 character exact fields

保持 Save v2 / v1 已冻结结构，不增加 M11 字段：

```text
level
current_exp
global_layer
cultivation
foundation_hp
foundation_atk
foundation_def
profession_id
profession_progress
```

`profession_progress` 继续 exact 包含 `warrior / ranger / mage`，每项只含：

```text
level
exp
```

## 4.3 progression exact fields

保持 Save v2 结构：

```text
highest_cleared_stage
highest_stable_normal_stage
progression_complete
selected_farming_stage_number
online_activity_mode
```

M11 不重新引入 persisted `current_stage_number`。

## 4.4 wallet exact fields

```text
gold
materials
```

v3 `materials` 必须 exact 包含以下 11 个 ID：

```text
equipment_essence
body_refinement_core
qi_gathering_core
foundation_establishment_core
spirit_gathering_herb
body_tempering_flower
insight_fruit
cultivation_pill
body_tempering_pill
bone_forging_pill
insight_pill
```

所有 material amount 为非负 JSON-safe integer。

## 4.5 equipment exact fields

保持 equipment object 字段：

```text
instances
inventory_instance_ids
loadout
slot_enhancement_levels
next_equipment_instance_serial
```

M11 v3 每个 EquipmentInstance exact fields 变为：

```text
instance_id
template_id
item_level
rarity
main_stats
affixes
legendary_rule_id
locked
```

规则：

- `locked` 为 bool；任何品质都允许玩家锁定；
- 新生成 Common / Rare / Epic 默认 `locked=false`；
- 新生成 Legendary 默认 `locked=true`；
- 非 Legendary 必须 `legendary_rule_id=""`；
- Legendary 必须且只能引用一个合法 `legendary_rule_id`；
- Load 不重新 Roll Rule；
- Inventory / Loadout ownership、instance serial 与 affix exact contract 延续 M7。

## 4.6 cultivation exact fields

```text
selected_path_id
selected_study_technique_id
spirit_gathering_array_level
techniques
spiritual_root_allocations
equipped_inheritance_technique_ids
garden_plots
pill_consumed_counts
```

### techniques exact ID dictionary

必须 exact 包含 8 个 key：

```text
body_tempering_art
bone_forging_art
dao_comprehension_art
metal_spirit_art
wood_spirit_art
water_spirit_art
fire_spirit_art
earth_spirit_art
```

每项 exact fields：

```text
level
insight
```

- 基础功法 level 最低 1；
- 传承功法 level 可为 0；
- 所有 level 不得高于当前 `global_layer`；
- 当 `level < global_layer` 时，`insight` 必须小于下一等级 requirement，否则状态应已自动升级；
- 当 `level == global_layer` 时，最多允许保存下一目标等级 requirement 的 100%，不无限囤积；
- insight 为非负 integer。

### spiritual_root_allocations exact ID dictionary

```text
metal
wood
water
fire
earth
```

每项保存“额外分配点数”，为非负 integer。

```text
sum(allocations) <= max(0, global_layer - 1)
EffectiveRootLevel = 1 + allocation
```

未使用点数不单独保存，由 `global_layer - 1 - sum(allocations)` 派生。

### equipped_inheritance_technique_ids

- exact length = 2；
- 每个元素为 `null` 或合法 inheritance technique id；
- 两个非 null ID 不得重复；
- 必须已学习（level > 0）且当前仍满足对应灵根资格。

### garden_plots

exact length = 3，数组位置就是固定 plot 1 / 2 / 3。

每项 exact fields：

```text
crop_id
progress_seconds
```

- `crop_id` 为 `null` 或 3 个合法 herb ID；
- `progress_seconds` 为有限非负 number；
- `crop_id=null` 时 progress 必须为 0；
- 未解锁地块必须为 `crop_id=null, progress_seconds=0`；
- `progress_seconds` 表示“基础周期等价值进度秒”，阈值始终是作物 `base_cycle_seconds`；灵根成长速度只改变未来 progress 的增加速度，不重缩放既有进度；
- 正常规范化状态中 `progress_seconds < base_cycle_seconds`。

### pill_consumed_counts

只保存具有永久服用上限的两种丹药：

```text
body_tempering_pill
bone_forging_pill
```

值为非负 integer，且不得超过当前境界可用累计上限。

`cultivation_pill` 与 `insight_pill` 是即时消费，不保存历史服用次数。

## 4.7 collection exact fields

```text
discovered_legendary_rule_ids
```

- Array[String]；
- 只能包含现有 8 个 Rule ID；
- 不允许重复；
- normalize 后按本规格冻结 Rule 顺序排列；
- 分解装备不会删除已发现记录。

## 4.8 gameplay_settings exact fields

```text
safe_common_enabled
rare_clear_downgrade_enabled
```

均为 bool。

M9 Equipment Panel 的手动 rarity selectors 继续只属于 runtime UI state，不进入 gameplay Save。

---

# 5. v1 / v2 → v3 migration

## 5.1 支持链

```text
v3 → v3 exact validate / restore
v2 → historical-v2 exact validate → v2_to_v3 plan → v3 validate / restore
v1 → historical-v1 exact validate → existing v1_to_v2 → historical-v2 exact validate → v2_to_v3 plan → v3 validate / restore
```

禁止建立“任意旧版本通用魔法 migration”。M11 只支持项目真实存在的 v1 / v2。

## 5.2 historical resource validation

v1 / v2 historical validators必须使用冻结 4-resource projection，不得直接复用增加了 M11 资源后的 current resource list。

v3 migration 给 7 个新增 material 全部补 0。

## 5.3 cultivation migration defaults

```text
selected_path_id = body_tempering
selected_study_technique_id = body_tempering_art
spirit_gathering_array_level = 0
```

基础功法：

```text
body_tempering_art: level 1, insight 0
bone_forging_art: level 1, insight 0
dao_comprehension_art: level 1, insight 0
```

五本传承功法：全部 `level 0, insight 0`。

灵根额外分配：全部 0；旧高层角色因此自动拥有 `global_layer - 1` 个未分配点。

装配传承槽：`[null, null]`。

药园：

```text
plot 1 = spirit_gathering_herb, progress 0
plot 2 = null, progress 0
plot 3 = null, progress 0
```

如果旧角色已经达到 plot 2 / 3 解锁层，migration 仍保持这些 plot 为空，由玩家自行选择作物，不猜测历史偏好。

永久丹药服用次数：两项均 0。

Gameplay setting `rare_clear_downgrade_enabled=false`。

## 5.4 旧 Legendary deterministic migration

v2 Legendary 没有 Rule，migration 必须 0 RNG 且跨机器稳定。

冻结算法：UTF-8 FNV-1a 32-bit。

```text
hash = 2166136261
for each UTF-8 byte in instance_id:
    hash = ((hash XOR byte) * 16777619) & 0xFFFFFFFF
rule_index = hash % 8
```

冻结 Rule 顺序：

```text
0 burn_can_crit
1 crit_extra_cooldown_reduction
2 basic_attack_follow_up
3 low_hp_crit_damage
4 skill_empowers_basic_attack
5 boss_opening_damage
6 basic_attacks_empower_skill
7 burn_expiration_explosion
```

规则：

- 所有旧 Legendary 按该算法分配 Rule；
- 自动 `locked=true`；
- Rule 加入 collection discovered；
- 非 Legendary migration `legendary_rule_id=""`、`locked=false`；
- 禁止使用语言运行时默认 `hash()`；
- 禁止依赖 JSON dictionary iteration order。

## 5.5 restore / rollback

保持 M7/M8 已冻结 contract：

- migration / Load 本身不写盘；
- 先完整 decode + validate，再构造 restore plan；
- snapshot 全部 live domain；
- apply 后 final validation；
- 任一 apply / final validation 失败完整 rollback；
- rollback failure 进入 safety stop；
- 完整 startup 成功后才允许正式 v3 Save。

新增 rollback 范围：

- CultivationDomainState；
- CollectionState；
- Equipment rule / lock；
- 扩展后的 Wallet resources / gameplay settings。

---

# 6. 正式配置文件、字段与 ID

M11 不建立大量碎片配置。正式推荐只新增 2 个 balance 文件，并扩展现有文件。

## 6.1 新增 `data/balance/cultivation_domain.json`

顶层 exact fields：

```text
schema_version
balance_version
base_insight_per_minute
insight_requirement
paths
spirit_gathering_array
spiritual_roots
inheritance_slot_count
techniques
```

M11 数据版本初始使用：

```text
schema_version = 1
balance_version = "0.2.0"
```

`insight_requirement`：

```text
base = 2000
 growth = 1.07
rounding = "round"
```

目标等级 T（T >= 1）的 requirement：

```text
InsightRequired(T) = round(2000 × 1.07^(T - 1))
```

`paths` 每项 exact fields：

```text
id
display_name_zh
cultivation_multiplier
insight_multiplier
profession_exp_multiplier
favored_technique_id
favored_technique_insight_multiplier
```

`spirit_gathering_array` exact fields：

```text
speed_bonus_per_level
level_caps_by_major_realm
gold_cost
```

`spiritual_roots` exact fields：

```text
base_effective_level
extra_points_per_global_layer_after_first
matching_technique_insight_bonus_per_effective_level
matching_crop_growth_bonus_per_effective_level
reset_gold_per_global_layer
roots
```

`techniques` 每项 exact fields：

```text
id
display_name_zh
category
root_affinity_id
required_effective_root_level
effects
```

每个 `effects` entry exact fields：

```text
effect_id
value_per_level
```

允许的 M11 effect_id 仅为：

```text
hp_percent
defense_percent
skill_damage
profession_exp_gain
penetration_flat
crit_heal_max_hp_ratio
haste
```

不建设万能 Effect Engine。

## 6.2 新增 `data/balance/alchemy.json`

顶层 exact fields：

```text
schema_version
balance_version
garden_plots
crops
recipes
pills
```

`garden_plots` 每项：

```text
id
unlock_feature_id
```

`crops` 每项：

```text
id
display_name_zh
root_affinity_id
base_cycle_seconds
yield_resource_id
yield_amount
```

`recipes` 每项：

```text
id
display_name_zh
output_resource_id
output_amount
required_root_id
required_effective_root_level
ingredients
```

ingredient exact fields：

```text
resource_id
amount
```

`pills` 每项使用对应合法 `resource_id`，并按 effect type 读取固定所需字段；M11 只允许四种正式 effect type：

```text
cultivation_instant
hp_percent_per_consumption
defense_percent_per_consumption
insight_instant
```

## 6.3 扩展 `progression.json`

继续保留既有 `cultivation.seclusion_per_minute = 10`，这是基础修为速率唯一真相，不在新文件重复一份。

新增 feature unlock：

| feature id | minimum_global_layer | 含义 |
|---|---:|---|
| `garden_plot_2` | 10 | 炼体境一层开放地块 2 |
| `garden_plot_3` | 19 | 聚气境一层开放地块 3 |
| `secondary_skill` | 19 | 聚气境一层开放第二技能 |
| `legendary_rule` | 28 | 筑基境一层激活 Legendary Rule Runtime |

现有 `slot_enhancement` / `auto_salvage` 保持 10。

所有 Production / UI / Debug 通过 FeatureUnlockResolver 查询，不各自硬编码 realm 名称。

## 6.4 扩展 `skills.json`

所有正式 skill 增加：

```text
behavior_type
cast_priority
```

现有三个 primary：

```text
behavior_type = "damage"
cast_priority = 20
```

新增 skill ID：

```text
warrior_war_cry
ranger_weakness_mark
mage_arcane_amplification
```

三个 secondary `cast_priority=10`，确保同 timestamp Setup Skill 先于 primary damaging skill。

允许 behavior_type：

```text
damage
self_stat_buff
target_player_damage_taken_debuff
```

只为当前三类实现最小 typed behavior registry，不创建通用脚本表达式 / ECS / 万能 Effect Engine。

## 6.5 扩展 `resources.json`

新增：

| id | 中文 | kind |
|---|---|---|
| `spirit_gathering_herb` | 聚灵草 | cultivation_herb |
| `body_tempering_flower` | 炼体花 | cultivation_herb |
| `insight_fruit` | 悟心果 | cultivation_herb |
| `cultivation_pill` | 聚灵丹 | cultivation_pill |
| `body_tempering_pill` | 炼体丹 | cultivation_pill |
| `bone_forging_pill` | 锻骨丹 | cultivation_pill |
| `insight_pill` | 悟道丹 | cultivation_pill |

它们是 stackable materials，不建立七套独立货币。

## 6.6 扩展 `combat_runtime.json`

同 timestamp priority 正式变为：

```text
boss_mechanic       10
player_effect       15
status_tick         20
player_skill        30
player_basic_attack 40
enemy_basic_attack  50
status_expire       60
```

M10 原有六类相对顺序不变。

`player_effect` 只承载：

- Warrior 周期 passive；
- player temporary buff / target debuff 精确 expiry；
- Legendary battle-local counter / expiry。

## 6.7 `affixes.json` / `equipment.json`

现有 8 个 Legendary Rule ID 与参数继续使用，不重新命名；`equipment.json` 现有 Legendary `legendary_rule_count=1` 继续有效。

需要扩展 AffixRepository 或新增窄 RuleRepository 使 Rule 数据可按 ID exact 解析，但不得复制第二份 Rule 参数。

---

# 7. 初始数值表：持续修炼

## 7.1 基础速率

| 项目 | 初始值 |
|---|---:|
| 基础修为 | 10 / 分钟 |
| 基础参悟 | 5 / 分钟 |
| Offline cap | 7 天，沿用现有 |

修为写入既有 Character cultivation；参悟写入当前 `selected_study_technique_id`。

在线由 Main 累计真实 `delta_seconds`，只在 `10 / 20 / 30 / ...` 秒边界执行正式 settlement；不足 10 秒不提前增加修为、insight 或药园进度。一次大 delta 跨过多个周期时，以完整的 `10 秒 × 周期数` 一次提交，结果必须与逐个 10 秒提交一致，不按周期循环。10 / 30 / 60 presentation cadence 在相同真实 elapsed 后必须得到相同结果。

每分钟基础速率与倍率公式保持唯一真相；每次 settlement 按实际完成的 elapsed 换算，并继续使用按修为 / 各功法分别持有的 runtime-only fractional remainder，长期总收益不得因 10 秒批次漂移。未满 10 秒的在线 elapsed 与小于 1 的 fractional remainder 均不写 Save，也不新增第二时间戳；退出 / 重启时允许丢失当前尚未完成的一个在线 10 秒周期及 fractional remainder。Offline 不走 10 秒调度，仍使用同一个 `settled_offline_seconds` 一次结算。

## 7.2 修炼方向

| path id | 中文 | 修为倍率 | 基础参悟倍率 | Profession EXP | 偏好功法 | 偏好参悟倍率 |
|---|---|---:|---:|---:|---|---:|
| `body_tempering` | 炼体 | 1.00 | 1.00 | 1.00 | `body_tempering_art` | 1.25 |
| `bone_forging` | 锻骨 | 1.00 | 1.00 | 1.00 | `bone_forging_art` | 1.25 |
| `dao_comprehension` | 悟道 | 0.90 | 1.20 | 1.20 | `dao_comprehension_art` | 1.25 |

修炼速度：

```text
CultivationPerMinute = 10 × PathCultivationMultiplier × ArraySpeedMultiplier
```

参悟速度：

```text
InsightPerMinute
= 5
× PathInsightMultiplier
× ArraySpeedMultiplier
× FavoredTechniqueMultiplierIfMatched
× RootAffinityMultiplierIfMatched
```

切换不重置任何已获得进度，不追溯重算。

## 7.3 聚灵阵

| 大境界 | level cap |
|---|---:|
| 凡体境 | 5 |
| 炼体境 | 10 |
| 聚气境 | 15 |
| 筑基境 | 20 |

```text
ArraySpeedMultiplier = 1 + 0.04 × level
GoldCost(N→N+1) = floor(500 × 1.25^N)
```

- 100% 成功；
- 0 RNG；
- 只消耗 Gold；
- Gold + level increment 原子提交；
- active battle 不反向修改当前 CombatState。

---

# 8. 初始数值表：功法与灵根

## 8.1 功法通用规则

```text
TechniqueLevelCap = global_layer
InsightRequired(target_level T) = round(2000 × 1.07^(T - 1))
```

该曲线在基础 5 insight / 分钟、无其它加成时，一门从 0 修到 36 约需 41 天；8 门顺序全部修满属于数月级长期目标，而不是几小时毕业。

达到当前 cap 后最多保存下一目标等级 100% requirement。

## 8.2 三本基础功法

基础功法默认 level 1、永久学习、始终生效、不占槽。

| ID | 中文 | 每级效果 |
|---|---|---|
| `body_tempering_art` | 炼体诀 | HP +1.00% |
| `bone_forging_art` | 锻骨诀 | DEF +1.00% |
| `dao_comprehension_art` | 悟道诀 | Skill Damage +0.50%；Profession EXP gain +1.00% |

## 8.3 五行灵根

Root ID：

```text
metal
wood
water
fire
earth
```

```text
EffectiveRootLevel = 1 + allocation
AvailableExtraPoints = max(0, global_layer - 1)
```

匹配 inheritance technique / crop 时：

```text
RootAffinityMultiplier = 1 + 0.02 × EffectiveRootLevel
CropGrowthSpeedMultiplier = 1 + 0.02 × EffectiveRootLevel
```

基础功法 `root_affinity_id=null`，不吃灵根参悟加成。

灵根重置：

```text
ResetGoldCost = 500 × global_layer
```

- 0 RNG；
- 在非 active battle 安全边界执行；
- 原子扣 Gold + 清空 allocations + 自动卸下不再满足资格的传承功法；
- 不删除功法 level / insight；
- 若当前 selected study 因重置失去资格，自动切换到当前 path 的 favored 基础功法。

## 8.4 五本传承功法

学习 / 装配资格：对应 `EffectiveRootLevel >= 3`。

| ID | 中文 | root | 每级效果 |
|---|---|---|---|
| `metal_spirit_art` | 金灵诀 | metal | PEN +0.5 |
| `wood_spirit_art` | 木灵诀 | wood | Crit Heal 最大 HP 比例 +0.0001 |
| `water_spirit_art` | 水灵诀 | water | HASTE +0.005 |
| `fire_spirit_art` | 火灵诀 | fire | Skill Damage +0.0075 |
| `earth_spirit_art` | 土灵诀 | earth | HP +0.005；DEF +0.005 |

最多装配 2 本，重复 ID 不允许。

传承功法曾学会后如果灵根重置导致失去资格：保留 level / insight，但不能继续参悟或装配，直到重新满足资格。

## 8.5 Cultivation contribution 合并

Cultivation domain 先把基础功法、当前两本已装配传承功法和 capped 永久丹药效果按 effect_id **同类相加**，形成唯一 cultivation contribution。

StatCalculator 顺序：

1. Character foundation / core base；
2. Equipment contribution；
3. Cultivation contribution；
4. Profession base / milestones；
5. 既有 Combat caps / runtime。

Cultivation contribution 应用：

```text
HP *= 1 + hp_percent
DEF *= 1 + defense_percent
PEN += penetration_flat
HASTE += haste
SkillDamageMultiplier *= 1 + skill_damage
CritHealMaxHpRatio += crit_heal_max_hp_ratio
```

Profession EXP：

```text
ProfessionExpMultiplier
= PathProfessionExpMultiplier
× (1 + profession_exp_gain)
```

在线战斗奖励使用 encounter-start cultivation / technique snapshot；active battle 中功法升级不改变本场 CombatState 或本场已冻结奖励倍率。

---

# 9. 初始数值表：药园与炼丹

## 9.1 地块

| plot | feature | minimum global layer |
|---|---|---:|
| 1 | start | 1 |
| 2 | `garden_plot_2` | 10 |
| 3 | `garden_plot_3` | 19 |

## 9.2 药材

| resource id | 中文 | affinity | base cycle | yield |
|---|---|---|---:|---:|
| `spirit_gathering_herb` | 聚灵草 | water | 1800 s | 1 |
| `body_tempering_flower` | 炼体花 | wood | 3600 s | 1 |
| `insight_fruit` | 悟心果 | fire | 7200 s | 1 |

每秒：

```text
progress_seconds += elapsed_seconds × CropGrowthSpeedMultiplier
```

完成周期数用除法 / floor 一次计算，不按成熟次数循环。成熟自动收获进入 ResourceWallet，并保持同一 crop 自动重复种植。

更换 crop：如果 progress > 0，UI 二次确认；确认后旧 progress 清零。0 RNG。

## 9.3 四种丹方

| recipe id | 输出 | 灵根要求 | 材料 |
|---|---|---|---|
| `cultivation_pill_recipe` | 聚灵丹 ×1 | 无 | 聚灵草 ×3 |
| `body_tempering_pill_recipe` | 炼体丹 ×1 | wood 3 | 炼体花 ×2 + 聚灵草 ×1 |
| `bone_forging_pill_recipe` | 锻骨丹 ×1 | earth 3 | 炼体花 ×2 + 悟心果 ×1 |
| `insight_pill_recipe` | 悟道丹 ×1 | fire 3 | 悟心果 ×2 + 聚灵草 ×1 |

炼丹 100% 成功、0 RNG，材料扣除 + 丹药增加走一次 ResourceWallet atomic delta。

## 9.4 丹药效果

| pill | 初始效果 | 上限 |
|---|---|---|
| `cultivation_pill` 聚灵丹 | `600 + 40 × (global_layer - 1)` 修为 | 无 |
| `body_tempering_pill` 炼体丹 | HP +0.5% / 次 | `5 × 已达到大境界数量` |
| `bone_forging_pill` 锻骨丹 | DEF +0.5% / 次 | `5 × 已达到大境界数量` |
| `insight_pill` 悟道丹 | 当前功法 +300 insight | 无 |

四个 Alpha 大境界下，永久丹累计 cap 分别为 5 / 10 / 15 / 20。

聚灵丹 / 悟道丹消费必须经过 overflow / target eligibility preflight；悟道丹不能给当前不具备参悟资格的传承功法使用。

---

# 10. 三职业被动与第二技能

## 10.1 secondary unlock

```text
feature_id = secondary_skill
minimum_global_layer = 19
```

BattleSession preflight 在分配 battle seed 前：

1. 读取 profession + level；
2. 获取该职业全部正式 skills；
3. 通过 FeatureUnlockResolver 过滤 secondary；
4. 构造 detached skill list；
5. 解析 active Legendary Rule set；
6. 完成其它 no-RNG preflight；
7. 之后才分配 battle seed。

Offline representative combat 使用同一正式 skill / feature / passive / active Rule resolution，不维护第二套职业规则。

## 10.2 双技能 cooldown

每个技能独立 `next_ready_at`。

- cast 时使用当时 HASTE 计算本次 cooldown；
- 后续 HASTE 改变不回溯重算已开始 cooldown；
- Ranger / Legendary CDR 可直接减少剩余 cooldown；
- 最早只能缩到 `current_time + time_epsilon`，不得同 timestamp 无限重施法；
- 同 timestamp skill 按 `cast_priority` 升序，再按 skill id 稳定排序。

## 10.3 战士

### 越战越勇

| 参数 | 值 |
|---|---:|
| interval | 5.0 s |
| damage / stack | +1% |
| max stacks Lv1～29 | 10 |
| max stacks Lv30 | 12 |

battle start 0 层；精确 t=5/10/... 先加层，再处理同 timestamp 玩家伤害；battle end 清空。

### 战吼 `warrior_war_cry`

```text
slot_id = secondary
behavior_type = self_stat_buff
cast_priority = 10
cooldown_seconds = 12.0
duration_seconds = 8.0
ATK multiplier = 1.20
stacking = refresh
```

Buff 有效区间 `[cast_time, expires_at)`。

## 10.4 游侠

### 猎杀节奏

- 每个实际成功的 player-origin critical damage packet 在 `_deal_damage()` 完成且 battle 仍运行后触发；
- Lv1～29：全部技能 remaining cooldown -0.20 s；
- Lv30：-0.25 s；
- 不额外 Roll RNG；
- multi-hit 每个真实 crit packet 独立触发；
- burn 在 Legendary `burn_can_crit` 激活后产生的真实 crit 同样属于正式 critical fact。

### 弱点标记 `ranger_weakness_mark`

```text
slot_id = secondary
behavior_type = target_player_damage_taken_debuff
cast_priority = 10
cooldown_seconds = 10.0
duration_seconds = 6.0
player-origin damage multiplier = 1.15
stacking = refresh
```

影响所有 player-origin basic / skill / status / follow-up / rule explosion damage。

## 10.5 法师

### 法力涌动

```text
damage per stack = +5%
max stacks = 5
```

- 任意 skill cast 完成后 +1 层；
- damaging skill 在 cast start 快照此前已有层并立即清空；
- 该 cast 的全部 damage packet / burn snapshot 使用同一份 stack bonus；
- cast 完成后再 +1 层，因此新获得层不强化当前 cast；
- secondary 如果先于 primary 施放，可以合法强化随后同 timestamp 的 damaging primary；
- battle end 清空。

### 奥术增幅 `mage_arcane_amplification`

```text
slot_id = secondary
behavior_type = self_stat_buff
cast_priority = 10
cooldown_seconds = 14.0
duration_seconds = 6.0
HASTE add = 0.35
stacking = refresh
```

自身 cooldown 使用施放前 HASTE；Buff 不回溯修改已开始 cooldown。

---

# 11. Legendary Rule 正式运行契约

## 11.1 生成与激活

- 新 Legendary 在 4 个 ordinary affix 完整生成之后，再使用同一 per-item Loot RNG **恰好 1 次** Rule selection roll；
- 8 Rule 等权；
- 非 Legendary 不消费该 Rule roll；
- Rule selection 不使用 Combat RNG；
- Rule 永久属于 EquipmentInstance；
- `legendary_rule` feature 未解锁时 Rule 保留 / 展示但 Runtime sealed；
- 解锁后 encounter-start 从当前 Loadout 构造 active Rule set。

## 11.2 同名 Rule 不叠加

同一 Loadout 装备多个相同 `legendary_rule_id` 时：

- encounter active Rule set 按 Rule ID 去重；
- 同名 Rule 不叠倍率、不建立多份 counter、不额外 Roll 多次 RNG；
- 不同 Rule 可以同时存在并按冻结时序交互；
- UI / M9 应提示“同名传奇规则不叠加”。

## 11.3 8 条 Rule 初始参数

| ID | 参数 |
|---|---|
| `burn_can_crit` | 每个实际 burn tick 可暴击；每 tick 恰好 1 次 crit roll |
| `crit_extra_cooldown_reduction` | crit 后技能 CD -0.5s；共享 ICD 1.0s |
| `basic_attack_follow_up` | scheduled basic 后 20% 触发 60% ATK follow-up |
| `low_hp_crit_damage` | player HP ratio <0.40 时 crit damage +0.80 |
| `skill_empowers_basic_attack` | skill cast 后下一 scheduled basic 总伤害 ×2.50 |
| `boss_opening_damage` | Boss `[0,15)` player-origin damage ×1.40 |
| `basic_attacks_empower_skill` | 5 次 scheduled basic 后下一 damaging skill 全部 packet ×1.60 |
| `burn_expiration_explosion` | burn 自然最后一 tick 后追加剩余 burn raw budget ×0.80 的 non-crit explosion |

### follow-up 细则

- follow-up 可以正常 crit，并触发现有 crit heal、Ranger passive、Boss critical hook、Legendary crit CDR；
- follow-up 不递归触发 `basic_attack_follow_up`；
- 不算 scheduled basic；
- 不计入“5 次普攻”；
- 不消费 `skill_empowers_basic_attack` armed；
- battle 已结束不再 Roll / 追加。

### burn can crit 细则

- burn application / refresh 快照 CRIT / CDMG；
- Rule 激活时每个实际 tick 使用一个正式 Combat crit roll；
- Rule 未激活时 burn 继续 0 crit roll；
- burn crit 使用统一 `was_critical` post-packet fact，不建立第二套 crit hook。

### burn expiration explosion 细则

- 只在自然最后一 tick 发生；refresh 不触发；
- final tick 先按 `status_tick` 正常结算；battle 仍运行时，在同一个 status-tick handling 内立即追加 explosion，再返回其它 timestamp event；
- explosion 使用 burn source snapshot、当前目标 DEF 与统一 player-origin outgoing / target incoming / Boss modifier 链；
- explosion 默认不可暴击，不消费额外 RNG，不重新施加 burn，不递归触发自己；
- `status_expire` 之后只负责正式清理，不再次爆炸。

---

# 12. 装备锁定、图鉴与高级整理

## 12.1 lock

- 任意品质都可手动 lock / unlock；
- 新 Legendary 默认 locked；
- Equip / Unequip 不改变 lock；
- locked item 不能单件分解、一键品质分解或 Auto Salvage；
- lock mutation 0 RNG，并标记 gameplay Save dirty。

M9 手动一键分解增量规则：

- rarity selectors 语义保持；
- 点击后先按已选品质得到候选，再剔除 locked；
- `salvage_batch()` 只接收 unlocked IDs；
- feedback 同时显示实际分解数与因锁定跳过数；
- 如果没有任何 unlocked 目标，不调用空 batch；
- recommendation 仍不是硬保护，lock 才是硬保护。

## 12.2 最小 Rule 图鉴

- 首次正式获得 / migration 拥有某 Rule 时记录 discovered；
- 不做完成奖励；
- 只展示 8 条 Rule；
- 分解不回退发现状态。

## 12.3 Rare clear-downgrade Auto Salvage

新增 setting：`rare_clear_downgrade_enabled`，默认 false。

只有同时满足才自动分解：

- rarity = Rare；
- 本批新掉落；
- 非 locked；
- M9 evaluation valid；
- M9 classification = `clear_downgrade`；
- salvage transaction 成功。

Epic / Legendary M11 V1 永不 Auto Salvage。

---

# 13. M9 Equipment Evaluation 增量适配

M11 不把 M9 扩成完整战斗模拟器或 Boss 胜率预测器。

正式原则：

- current / preview 都必须使用相同 Cultivation contribution 和正式 Final Stats；
- 继续保留可可靠计算的通用基础输出 / 生存指标；
- 不伪造时序 passive、secondary uptime 或 Legendary Rule 的“精确实际 DPS”；
- 新增解释 reason 类型：

```text
profession_passive_synergy
secondary_skill_synergy
legendary_rule_synergy
cultivation_technique_synergy
```

Legendary candidate 的 Rule 如果与当前 Build 存在未数值化规则差异，UI 必须显示 Rule reason；不得仅因通用数值低而把“全新规则型 Legendary”误导成确定性的万能 clear downgrade。Epic / Legendary 无论如何都不进入 M11 Auto Salvage。

同名重复 Rule 应提示规则效果不叠加。

---

# 14. Online / Offline 单一时间语义

同一次正 elapsed 只计算一次：

1. 按 M7/M8 当前 1800s chunk 语义执行既有 Offline combat / reward / loot / Safe Auto Salvage；
2. 使用同一个 `settled_offline_seconds` 结算持续修炼 / 参悟；
3. 使用同一个 elapsed 结算药园；
4. 合并 Offline Summary；
5. 全部成功后执行现有 positive-elapsed startup immediate Save。

M11 不给修炼、参悟、药园分别新增 last timestamp。

Offline 新系统 settlement 开始前必须能 rollback：Character / progression / Wallet / Equipment / Cultivation / Collection / settings。任一 M11 新 settlement 失败，不允许留下“战斗奖励已经应用但洞府 settlement 失败”的半启动状态。

M11 不在一次离线区间中按细粒度时间轴反复模拟功法升级影响 combat；该简化是正式 V1 语义。

---

# 15. UI 最低结构

Main 常驻只增加紧凑摘要：

- 当前修炼方向；
- 每 10 秒修为 / 参悟收益；
- 当前参悟功法和进度；
- 聚灵阵等级；
- 药园可收获简报；
- “洞府”入口。

洞府页面固定 3 页：

1. 修炼：方向、速度、聚灵阵、当前境界上限；
2. 功法 / 灵根：8 功法、2 装配槽、灵根分配 / 重置；
3. 药园 / 炼丹：3 地块、3 药材、4 丹方、丹药使用。

Battle / Profession：显示 passive、Skill 1 / Skill 2、secondary 解锁条件、重要 stack / buff / debuff。

Equipment：显示 Rule、sealed / active 状态、lock、图鉴入口、M9 reason。

1280×720 实用性以用户人工查看为主要证据，只保留必要 layout smoke，不为每段文案增加大量 geometry assertion。

---

# 16. Batch A～E 最低 acceptance

Acceptance 是最低安全边界，不等于每批都做完整历史回归。

## Batch A — 数据、长期状态与 Save v3

必须 PASS：

1. 新增 / 扩展配置 cross-reference 全部合法，重复 ID / unknown ID / 非法 feature gate 能拒绝；
2. Save v3 exact-field：缺字段、额外字段、非法 ID、非法类型能稳定拒绝；
3. 新游戏 v3 save → load → save round-trip 保持 canonical facts；
4. 合法 v2 使用冻结 legacy 4-resource schema 成功迁移到 v3，7 个新 material 自动 0；
5. 合法 v1 继续按 v1→v2→v3 链迁移；
6. 旧 Legendary 的 FNV-1a Rule 分配在重复 migration / 不同顺序输入下稳定一致且 0 RNG；
7. Equipment ownership / next serial / loadout 在 migration 后不漂移；
8. primary invalid → 合法 backup v1/v2/v3 的恢复路径保持现有安全语义；
9. apply / final validation failure 全 domain rollback；rollback failure 进入 safety stop；
10. Batch A 不实现实际修炼、炼丹或 Combat gameplay。

Batch A 后进行 **Independent Review #1**，只审 Save / migration / ownership / schema 边界，不审 UI 数值体验。

## Batch B — 修炼、功法、灵根、药园、炼丹

必须 PASS：

1. 在线 9.99 秒不提前结算，10 / 20 / 30 / ... 秒边界正式结算；大 delta 与逐个 10 秒结算一致，且相同实际秒数在 10/30/60 presentation cadence 下得到相同整数修为 / insight / 药园结果；
2. 正 Offline elapsed 只消费一次，startup save 后重启不重复获得修炼 / 药园收益；
3. 三 path 速率与 favored technique 语义正确，切换不追溯；
4. 聚灵阵 Gold + level 原子，realm cap 正确；
5. 8 功法自动升级、global_layer cap、next-level bank cap 正确；
6. 灵根 point budget、资格、reset / auto-unequip / study fallback 正确；
7. 3 地块 gate、三作物公式、大 elapsed O(1) 周期结算正确；
8. 炼丹材料→丹药 atomic delta，0 RNG；
9. 两种永久丹 cap、即时丹 overflow / target preflight 正确；
10. StatCalculator / Profession EXP 使用正式 cultivation contribution，active battle 不被中途长期成长反向修改；
11. 用户人工完成一次“修炼→功法→灵根→药园→炼丹→突破前查看”的完整玩法验收。

Batch B 不做独立 Formal Review / Finalization。

## Batch C — 三职业被动与双技能

必须 PASS：

1. global_layer 18 只有 primary，19 开始 secondary；
2. t=0 setup secondary 先于 primary damaging skill，skill id tie-break 稳定；
3. HASTE 只在 cast 时决定新 cooldown，后续变化不回溯；
4. Warrior t=5 exact boundary / stack cap / Lv30 cap / battle reset 正确；
5. Ranger 每个真实 crit packet 减 CD，不增加额外 crit roll；
6. Mage cast snapshot / consume / post-cast gain 与同 timestamp secondary→primary 顺序正确；
7. Buff / Debuff exact `[start, expiry)` 边界正确；
8. Weakness Mark 覆盖所有 player-origin damage，不建立第二 `_deal_damage()`；
9. same seed 下 `run_to_completion` 与针对新时间线的 10/30/60 advance 结果一致；
10. M10 五 Boss 直接交互至少各有一条 targeted integration，原 Boss priority 相对顺序不变；
11. Offline representative combat 使用完整正式技能 / passive 集合；
12. M9 能显示 secondary / passive synergy reason，不伪造精确 Boss DPS。

Batch C 不跑无关 Equipment long soak。

## Batch D — Legendary Rule 与装备管理

必须 PASS：

1. 新 Legendary 恰好一次 Rule roll、一个合法 Rule、默认 locked；非 Legendary 不多 consume Rule roll；
2. global_layer 27 Rule sealed，28 Rule active；
3. active Rule set 同名去重，不因装备槽 iteration order 改变结果；
4. 8 条 Rule 每条至少一条真实 Runtime boundary test；
5. `burn_can_crit` 只有激活时每实际 tick 增加一个声明的 crit roll；
6. follow-up 不递归、不计 scheduled basic / 5-basic counter，但真实 crit hook 正常；
7. burn expiry explosion 的 final-tick ordering、non-crit / no-recursion / no-extra-roll 正确；
8. Save / Load 后 Rule / lock 不漂移、不重 Roll；
9. lock 对 single salvage / rarity batch / Auto Salvage 都是硬保护；
10. manual rarity batch 跳过 locked 并正确反馈 skipped count；
11. Rare clear-downgrade 只有 setting on + valid evaluation + unlocked + new drop 才执行；
12. Epic / Legendary 永不 Auto Salvage；
13. collection 发现只增不减；
14. M9 能显示 Rule / duplicate / sealed-active reason。

无真实 ownership leak / RNG drift 迹象时，不运行历史通用长 soak。

## Batch E — UI、人工调参与最终集成

最低 PASS：

1. 1280×720 正常 UI 可完整使用，洞府 3 页无关键控件被裁切；
2. 用户人工体验三 path、三个职业、药园 / 炼丹、Legendary lock / Rule；
3. 只根据实际体验调整本规格标记为 balance-tunable 的数值，不新增系统；
4. v1 / v2 / v3 startup、Save / Load、positive Offline、backup recovery production smoke；
5. 现有 50 Stage / 5 Boss 能在 M11 Runtime 下正常推进 / 挂机；
6. 一次 final risk-matched integration / regression 覆盖 Save、Offline、Combat RNG、Equipment ownership、M9 直接相关契约；
7. 没有证据表明存在累积风险时，不机械跑历史 heavy soak；
8. **Independent Review #2** 基于 remote main 真实代码通过后，M11 才可 overall Approved。

---

# 17. 评审与人工介入预算

整个 M11：

- 1 个正式 Spec（本文）；
- 后续最多 1 个 GitHub Issue；
- 约 5 个 substantive implementation batches；
- 最多 2 次正式 Independent Review；
- 1 次最终 Integration / Regression。

Batch B / C / D 完成后采用 GitHub remote 快速风险 Review + 用户人工试玩，不创建每批 Finalization，不做 Review Pending→Approved docs-only 状态提交。

必须自动保护的是 Save / Offline / RNG / ownership / transaction / battle snapshot；UI、文案、内容节奏和大多数数值由用户人工验收优先。

---

# 18. 必要 Decision 草案

以下作为 M11 Design Freeze 草案记录；进入 Batch A substantive commit 时再正式写入 `docs/DECISIONS.md`，当前不单独创建状态文档提交。

## D-039（草案）：M11 采用单一合并大版本与风险匹配评审预算

M11 将修炼、灵根/功法、药园/炼丹、职业双技能和 Legendary 装备作为一个产品里程碑，共用一次 Save v3 和最终集成；内部 batch 不升级为独立里程碑。正式 Independent Review 最多两次，测试按 D-024 风险匹配。

## D-040（草案）：CultivationDomainState 独立拥有修炼长期事实并与单一 elapsed 结算

CharacterState 继续拥有修为 / 境界 / foundation；CultivationDomainState 拥有 path、功法、聚灵阵、灵根、药园、永久丹服用计数；ResourceWallet 拥有可堆叠药材 / 丹药。Offline 与在线不新增第二时间戳，M11 新长期成长不反向修改 active CombatState。

## D-041（草案）：Save v3 一次扩展长期事实并冻结历史 validator schema

Save v3 一次增加 cultivation / collection、Equipment rule / lock、M11 materials 与 Rare Auto Salvage setting。v1/v2 historical validation 使用冻结历史 resource schema，不能用 current expanded resources 重新解释旧档；migration 继续 exact decode / plan / rollback。

## D-042（草案）：玩家职业能力使用 typed multi-skill / passive runtime，并进入既有 Combat timeline

第二技能、passive、temporary player effects 使用最小 typed registry/runtime，不按 profession id 在 CombatEngine 四处散落特判，也不创建万能 Effect Engine。正式 timestamp 在 M10 相对顺序中插入 `player_effect`；所有外部长久成长在 encounter start snapshot。

## D-043（草案）：Legendary Rule 属于 EquipmentInstance 永久事实，筑基激活且同名不叠加

每件 Legendary 永久拥有一个 Rule；旧档以冻结 FNV-1a 确定性 migration；Rule 保存 / 图鉴与激活门槛分离，筑基一层后进入 Runtime；同名已装备 Rule 只生成一个 active rule runtime。Rule generation 使用 Loot RNG，Rule combat effect 只按各自声明消费 Combat RNG。

---

# 19. 可人工调参但不可自行改架构的字段

以下允许用户试玩后直接调：

- 10 / 分钟修为、5 / 分钟参悟；
- 三 path 倍率与 1.25 favored multiplier；
- 聚灵阵 +4%、Gold 曲线；
- insight 2000 / 1.07 曲线；
- 功法每级效果；
- 灵根 +2% 与 reset Gold；
- 药材周期；
- 丹方材料与丹药数值；
- UI 排版和中文文案。

以下不得以“调参”名义改变：

- M11 五组内容合并范围；
- 一次 Save v3；
- 3 path / 5 root / 3 herb / 4 pill / 3 passive / 3 secondary / 8 Rule 内容上限；
- single elapsed；
- no RNG 的修炼 / 药园 / 炼丹；
- active battle snapshot；
- v1/v2 historical exact validation；
- Legendary Rule Equipment ownership；
- 筑基一层 Rule runtime gate；
- 同名 Rule 不叠加；
- 最多两次 Independent Review；
- M11 排除项。

---

# 20. 下一步边界

本规格完成后仍然：

- **不创建 M11 Issue**；
- **不让 Codex 写代码**；
- **不修改 production code / data**。

下一步只需由用户确认本规格。如果确认，再进入 M11 实施准备：把 D-039～D-043 正式写入 Decisions、同步 M10 最终状态，并创建唯一 M11 Issue / 开始 Batch A。不得重新进行一次 M11 大方向规划。
