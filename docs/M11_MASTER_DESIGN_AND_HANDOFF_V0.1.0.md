# 《摸鱼修炼录》M11 总体详细设计与模型切换交接基线

版本：v0.1.0  
基线日期：2026-08-25  
前置状态：M0～M10 Completed / Approved  
规划基线 commit：`5e36bb3d48458e342dfceb1755cb7ced744793dd`  
状态：**M11 产品范围与核心语义基线已冻结；具体数值仍允许人工试玩后调整；M11 Issue 尚未创建；不得开始代码实现。**

> 本文档用于保证后续从 Pro 切换到 xhigh、切换新聊天或交给 Codex 后，M11 不被重新拆分、改题或扩张。本文档在 M11 范围内优先于旧 GDD 中尚未实现的概括性描述；与 `docs/DECISIONS.md`、既有正式规格和已完成 production contract 冲突时，必须先报告冲突，不得静默改写旧系统。

---

# 1. 模型切换后的强制接手顺序

后续任何 ChatGPT / Codex 在继续 M11 前必须按顺序读取：

1. `docs/PROJECT_STATUS.md`
2. `docs/DECISIONS.md`
3. `docs/ROADMAP_LONG_TERM_DESIGN_V0.2.0.md`
4. **本文档 `docs/M11_MASTER_DESIGN_AND_HANDOFF_V0.1.0.md`**
5. `docs/PROJECT_GDD.md`
6. `docs/CODEX_GUIDE.md`
7. `docs/CHATGPT_WORKFLOW_RULES.md`
8. M7 Save / Offline、M9 Equipment Evaluation、M10 Boss Mechanic 正式规格
9. 当前 remote `main` 真实代码、数据和测试

模型切换后不得：

- 重新提出把 M11 拆成 M11～M15；
- 把 M11 改回 Roguelike 试炼；
- 因为内容较多就自行删除修炼、灵根、炼丹、职业或 Legendary 中任一主模块；
- 未经用户明确决定增加新地图、新境界、套装、灵兽、道侣或大型门派；
- 把本文“初始调参值”误当成不可修改的架构决策；
- 把本文“核心语义基线”当成可自行重写的建议。

如实现时发现真实代码与本文设计存在矛盾，应先说明：

1. 冲突位置；
2. 对玩家和架构的影响；
3. 最小修正方案；
4. 是否需要用户决定。

不得直接换一套设计继续。

---

# 2. M11 正式主题

## M11 — 修真长线养成与职业构筑大版本

M11 的产品目标不是再补一个孤立功能，而是把当前完整 Alpha 升级为能够长期游玩的单机修真放置 RPG。

完成后的主要体验：

- 角色即使不战斗，也在持续修炼和参悟；
- 洞府药园在在线与离线期间持续成长；
- 境界突破会提高功法、聚灵阵、药园和职业能力上限；
- 三个职业拥有战斗被动和第二主动技能；
- Legendary 装备真正改变战斗规则，而不只是更高数值；
- 装备、职业、修炼、灵根、炼丹和 Boss 形成互相反馈的长期循环；
- 玩家以低频决策管理长期方向，不被大量日常任务绑架。

M11 完整主循环：

`在线 / 离线时间流逝`

→ `自动战斗 + 洞府修炼 + 药园成长`

→ `Character / Profession / Cultivation / Equipment / Herbs`

→ `修炼方向 + 功法参悟 + 灵根分配 + 炼丹`

→ `长期属性、职业能力和 Build 改善`

→ `境界突破提高上限并解锁第二技能 / 新功法能力`

→ `挑战现有 50 关与 5 个 Boss`

→ `Legendary Rule 与装备整理`

→ `继续长期培养`

---

# 3. M11 一次合并的正式范围

M11 统一包含五组内容：

1. 洞府修炼、聚灵阵与基础功法；
2. 五行灵根与简化功法传承；
3. 药园与确定性炼丹；
4. 三职业战斗被动、第二主动技能和双技能调度；
5. 现有 8 条 Legendary Rule、装备锁定、最小图鉴与安全高级整理。

M11 共用：

- 一份后续正式 Spec；
- 一个 GitHub Issue；
- 一次 Save v2 → v3 migration；
- 一次长期状态扩展；
- 一次最终 Integration / Regression；
- 最多两次正式 Independent Review。

M11 不要求一个巨型 commit，也不要求一次 Codex 提示词完成全部内容。内部按实现批次推进，但批次不升级为独立里程碑。

---

# 4. M11 明确排除项

M11 不包含：

- 新区域、Stage 51+；
- 新大境界；
- Profession Lv31～100；
- 职业专精树；
- 套装；
- 新装备品质或新装备槽；
- 炼器或第二套装备生成来源；
- 五行攻击 / 五行抗性；
- 物攻 / 法攻、物防 / 法防双体系；
- 真元、命中、闪避、格挡、速度、控制抗性等新战斗属性；
- 灵兽、道侣；
- 大型门派经营、门派贡献、门派任务；
- 炼丹失败、炸炉、随机丹药品质；
- Roguelike / 每局重置；
- 每日任务、体力、签到、排行榜；
- 新的复杂货币体系；
- 万能 ECS / 万能 Effect Engine。

M11 继续使用当前八个核心战斗属性：

- HP
- ATK
- DEF
- APS
- CRIT
- CDMG
- PEN
- HASTE

---

# 5. 内容数量硬上限

为防止切换模型后内容失控，M11 V1 内容量冻结为：

- 3 个修炼方向；
- 1 个聚灵阵；
- 3 本基础功法；
- 5 本五行传承功法；
- 5 种灵根；
- 3 个药园地块；
- 3 种药材；
- 4 种丹药 / 丹方；
- 3 个职业被动；
- 3 个第二主动技能；
- 现有 8 条 Legendary Rule；
- 2 个可装配五行传承功法槽。

实现期间不得为了“内容更丰富”自行扩大数量。

---

# 6. 核心架构与长期状态

## 6.1 新增独立 CultivationDomainState

M11 新增独立长期状态，建议正式类名为 `CultivationDomainState` 或等价名称，不塞回 `CharacterState`。

最小正式状态：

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

职责边界：

- `CharacterState` 继续拥有角色等级、foundation、修为、境界和职业进度；
- `CultivationDomainState` 拥有修炼方向、聚灵阵、功法、灵根、药园和丹药服用状态；
- `ResourceWallet` 继续拥有 Gold、Boss Core、Equipment Essence、药材和丹药等 stackable material；
- `EquipmentInstance` 拥有自身 Legendary Rule 和 lock；
- Collection 状态只保存已发现 Legendary Rule ID；
- battle-local buff、passive stack、skill cooldown 不进入长期状态或 Save。

## 6.2 功法状态

每本正式功法保存：

```text
level
insight
```

全部 8 本正式功法在 Save 中使用 exact ID dictionary；未解锁功法也保留 level 0 / insight 0，避免动态字段漂移。

## 6.3 药园地块状态

固定 3 个地块，每个地块保存：

```text
crop_id
progress_seconds
```

锁定地块保持空 crop。不得为每个地块保存独立 unix timestamp；全部离线增长共用顶层 `saved_at_unix`。

## 6.4 EquipmentInstance 扩展

每件装备在 Save v3 增加：

```text
legendary_rule_id
locked
```

规则：

- 非 Legendary 的 `legendary_rule_id` 必须为空；
- Legendary 必须且仅有一个合法 Rule；
- lock 是玩家长期偏好，必须保存；
- Load 不重新 Roll Rule。

## 6.5 Collection 状态

只保存：

```text
discovered_legendary_rule_ids
```

M11 不做完整装备图鉴、词条图鉴、怪物图鉴或成就系统。

---

# 7. Save v3 正式方向

Save v3 顶层建议冻结为：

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

## 7.1 v2 → v3 migration

Migration 必须：

- 0 RNG；
- exact decode v2 后生成 v3 plan；
- validate v3；
- snapshot live state；
- apply；
- final validation；
- 任一失败完整 rollback；
- migration / Load 本身不写盘；
- 完整 startup 成功后的正式 Save 才写 v3。

默认迁移值：

- 修炼方向：`body_tempering`；
- 当前参悟：基础炼体功法；
- 聚灵阵等级：0；
- 三本基础功法：level 1、insight 0；
- 五本传承功法：level 0、insight 0；
- 灵根分配：全部 0；
- 已装配传承功法：空；
- 第一个药园地块默认种植聚灵草，其余为空；
- 丹药服用次数：全部 0；
- 新增药材和丹药 Wallet amount：0；
- Collection：根据迁移后已有 Legendary Rule 生成发现集合。

## 7.2 旧 Legendary 的迁移

v2 中已经存在的 Legendary 没有 Rule。Migration 不得随机 Roll，也不得把旧 Legendary 变成无规则残次品。

正式推荐：

- 使用冻结的稳定字符串哈希算法处理 `instance_id`；
- `rule_index = stable_hash(instance_id) % 8`；
- 为旧 Legendary 确定性分配一个 Rule；
- 自动设为 locked；
- 加入 discovered Rule；
- 同一 Save 重复 migration 结果必须一致。

禁止使用语言运行时可能改变的默认 `hash()` 作为长期契约。

---

# 8. 洞府持续修炼

## 8.1 时间语义

修炼与自动战斗并行：

- 不要求暂停战斗；
- 不存在“进入闭关后不能打怪”；
- 在线按整秒结算；
- 离线按 `saved_at_unix → now_unix` 的同一合法 elapsed 结算；
- 继续使用现有 7 天 Offline cap；
- 不保存第二个修炼时间戳；
- 不因 FPS 不同改变整数结算结果。

Online 采用 runtime remainder + whole-second settlement；退出最多允许损失不足 1 秒的未结算 remainder，不为此增加复杂持久化。

## 8.2 修炼产出

正式基础：

- 继续复用当前 `seclusion_per_minute = 10` 作为初始基础修为速度；
- 新增基础参悟速度；
- 修炼、参悟均为 0 RNG；
- 修为继续写入既有 Character cultivation；
- 参悟写入当前选中功法的 insight。

初始调参建议，不属于不可修改架构：

```text
基础修为：10 / 分钟
基础参悟：5 / 分钟
```

## 8.3 三个修炼方向

### 炼体 `body_tempering`

- 修为倍率：100%；
- 参悟倍率：100%；
- 无额外 Profession EXP；
- 作为默认路径。

### 锻骨 `bone_forging`

- 修为倍率：100%；
- 参悟倍率：100%；
- 无额外 Profession EXP。

### 悟道 `dao_comprehension`

- 修为倍率：90%；
- 参悟倍率：120%；
- 战斗和 Offline 的 Profession EXP ×1.20。

切换规则：

- 可随时切换；
- 不重置既有功法或灵根；
- 不追溯重算已结算时间；
- 进行中的 encounter 使用 encounter-start 修炼路径快照；
- 切换从下一 encounter 的 Profession EXP 和 Final Stats 生效；
- 切换 0 RNG，不消耗资源。

## 8.4 聚灵阵

聚灵阵同时提高：

- 修为速度；
- 参悟速度。

冻结结构：

- 100% 成功；
- 0 RNG；
- 只消耗 Gold；
- Gold 扣除与等级提升原子提交；
- 大境界限制等级上限；
- active battle 中升级不修改当前 CombatState。

建议上限：

| 大境界 | 上限 |
|---|---:|
| 凡体境 | 5 |
| 炼体境 | 10 |
| 聚气境 | 15 |
| 筑基境 | 20 |

初始调参建议：

```text
每级修为 / 参悟速度 +4%
GoldCost(N→N+1) = floor(500 × 1.25^N)
```

数值允许人工试玩后调整，但不能把聚灵阵改成失败、掉级或随机系统。

---

# 9. 功法与参悟

## 9.1 功法上限

每本功法等级上限：

```text
TechniqueLevelCap = current global_layer
```

因此每次小层或大境界突破都会为所有功法提高 1 级上限。

## 9.2 参悟升级

- 玩家单独选择当前参悟功法；
- 参悟速度受路径、聚灵阵和匹配灵根影响；
- insight 达到要求后自动升级；
- 升级 0 RNG；
- 达到当前境界上限时，最多保留下一等级所需的一整份 insight，不继续无限囤积；
- 突破后可立即消费这份已存 insight 升 1 级。

初始需求公式建议：

```text
InsightRequired(N→N+1) = round(120 × 1.18^N)
```

该公式属于平衡参数，可人工调整。

## 9.3 三本基础功法

基础功法默认全部学习且始终生效，不占装配槽。

### 炼体基础功法

- 每级 Max HP +1%。

### 锻骨基础功法

- 每级 DEF +1%。

### 悟道基础功法

- 每级 Skill Damage +0.5%；
- 每级 Profession EXP gain +1%。

所有收益通过 `StatCalculator` / Reward multiplier 派生，不每分钟直接修改 foundation。

---

# 10. 五行灵根与简化传承

## 10.1 灵根状态

五种灵根：

- 金
- 木
- 水
- 火
- 土

每种灵根基础有效等级为 1。

可分配点数：

```text
AvailableRootPoints = max(0, global_layer - 1)
```

Save 只保存各灵根额外分配点数。分配总和不得超过可用点数。

优点：

- 每次突破自然增加 1 个灵根分配点；
- 不新增灵根货币；
- v2 高层角色 migration 后自动拥有应有的未分配点；
- 不需要为旧突破补发事件。

## 10.2 灵根 V1 效果

灵根不直接增加五行攻击或五行抗性。

每本功法、药材和丹方可以拥有一个 `root_affinity_id`。匹配灵根每个有效等级初始提供：

- 功法参悟速度 +2%；
- 药材成长速度 +2%。

炼丹 V1 不随机提升品质；灵根只用于丹方解锁条件，不动态改变已炼丹药的永久数值。

## 10.3 灵根重置

- 只能在非 active battle 的安全边界执行；
- 全部额外分配点可重置；
- 使用 Gold 作为轻度成本；
- 0 RNG；
- 不降低已学功法等级；
- 若重置后已装配传承功法不再满足最低灵根条件，自动卸下但不删除。

重置 Gold 数值为可调参数，不作为结构性决策。

## 10.4 五本传承功法

五本传承功法各对应一条灵根，达到有效灵根等级 3 时解锁学习资格。

玩家有 2 个传承功法装配槽。只有已装配功法生效。

建议初始效果：

| 功法 | 方向 | 每级建议效果 |
|---|---|---|
| 金灵诀 | 穿透 | PEN +0.5 |
| 木灵诀 | 恢复 | Crit Heal 最大生命比例 +0.01 个百分点 |
| 水灵诀 | 技能循环 | HASTE +0.5% |
| 火灵诀 | 技能输出 | Skill Damage +0.75% |
| 土灵诀 | 稳定生存 | HP +0.5%、DEF +0.5% |

这些是初始平衡值，可人工调整。不得在 M11 V1 把传承功法扩成五行伤害系统。

---

# 11. 药园

## 11.1 地块解锁

固定 3 个地块：

| 地块 | 解锁条件 |
|---|---|
| 1 | 新游戏 / migration 即开放 |
| 2 | 炼体境一层（global layer 10） |
| 3 | 聚气境一层（global layer 19） |

## 11.2 三种药材

初始建议：

| 药材 | 灵根亲和 | 基础周期 | 每周期产出 |
|---|---|---:|---:|
| 聚灵草 | 水 | 30 分钟 | 1 |
| 炼体花 | 木 | 60 分钟 | 1 |
| 悟心果 | 火 | 120 分钟 | 1 |

- 0 RNG；
- 成熟后自动收获进入 ResourceWallet；
- 同一地块自动重复种植当前作物；
- Offline 使用公式一次计算完整周期数，不逐周期循环；
- 更换作物会丢弃当前进度，进度大于 0 时 UI 必须确认；
- 未解锁地块不能选择作物。

药材周期属于可调参数。

---

# 12. 炼丹

## 12.1 正式原则

- 确定性；
- 100% 成功；
- 0 RNG；
- 一次炼制使用 ResourceWallet 原子 delta；
- 不做炼丹等级、失败、炸炉和随机品质；
- 丹药作为 stackable material 存入 ResourceWallet；
- 服用永久丹药只保存服用次数，效果由正式公式派生。

## 12.2 四种丹药

### 聚灵丹

- 材料：聚灵草 ×3；
- 作用：立即增加修为；
- 不设服用次数上限；
- 初始建议：`600 + 40 × (global_layer - 1)` 修为。

### 炼体丹

- 材料：炼体花 ×2 + 聚灵草 ×1；
- 每次服用 Max HP +0.5%；
- 每个已达到大境界提供 5 次总上限，即凡体 / 炼体 / 聚气 / 筑基阶段总上限依次为 5 / 10 / 15 / 20。

### 锻骨丹

- 材料：炼体花 ×2 + 悟心果 ×1；
- 每次服用 DEF +0.5%；
- 上限与炼体丹相同。

### 悟道丹

- 材料：悟心果 ×2 + 聚灵草 ×1；
- 作用：向当前选中功法增加固定 insight；
- 不设服用次数上限；
- 初始建议：300 insight。

丹药数值允许人工调整，但 M11 V1 不增加更多丹方。

---

# 13. ResourceWallet 扩展

M11 新增以下 material ID：

```text
spirit_gathering_herb
body_tempering_flower
insight_fruit
cultivation_pill
body_tempering_pill
bone_forging_pill
insight_pill
```

这些是材料，不是七种新货币。

正式 UI 应按类别折叠展示，不能把 Main Wallet 区域挤成资源清单。

---

# 14. 职业被动与双技能

## 14.1 Skill 数据和 Session preflight

`SkillRepository` 从只支持 primary 升级为支持当前职业完整技能集合。

建议新增：

```text
get_skills_for_profession(profession_id)
```

BattleSession 在 encounter preflight：

1. 读取 profession；
2. 读取全部正式技能；
3. 通过 FeatureUnlockResolver 判断 secondary skill；
4. 构造本场 detached skill list；
5. 通过 preflight 后才分配 battle seed。

新 feature key：

```text
secondary_skill
minimum_global_layer = 19
```

即聚气境一层解锁。

## 14.2 多技能兼容策略

CombatEngine 正式输入升级为 skill list，但建议临时兼容旧 Dictionary caller：

- Dictionary 自动包装为单元素 list；
- production Main / Session 使用正式 list；
- `get_state()` 新增 `skills`；
- 可暂时保留 primary `skill` alias 供旧工具 / 测试兼容；
- M11 Final 后不得存在两套可独立修改的 skill truth。

每个技能拥有独立 `next_ready_at`。

## 14.3 同时间戳顺序

M11 在不改变 M10 既有相对顺序的基础上增加 `player_effect`：

```text
boss_mechanic
→ player_effect
→ status_tick
→ player_skill
→ player_basic_attack
→ enemy_basic_attack
→ status_expire
```

`player_effect` 负责：

- Warrior 周期被动；
- 临时自 Buff / 目标 Debuff 的精确 expiry；
- Legendary battle-local counter / expiry。

同一时间戳多个技能按：

1. `cast_priority` 升序；
2. skill id 稳定排序；

执行。

三个 secondary setup skill 的 priority 小于 primary damage skill，因此 t=0 同时 Ready 时先 Buff / Mark，再执行伤害技能。

## 14.4 Cooldown 语义

- 每次技能释放时根据当时 HASTE 计算并写入该次 cooldown；
- 后续 HASTE 变化不回溯重算已开始的 cooldown；
- Arcane Amplification 自身 cooldown 使用施放前 HASTE；
- Ranger / Legendary 减 CD 可以直接减少剩余 cooldown；
- 减 CD 不得制造同时间戳无限再施法，最早只能到 `current_time + time_epsilon`。

---

# 15. 三职业正式规则

## 15.1 战士

### 被动：越战越勇

- battle start 0 层；
- 每持续战斗 5 秒增加 1 层；
- 每层所有玩家来源伤害 +1%；
- 默认最多 10 层；
- Profession Lv30 milestone 使用现有参数提高到 12 层；
- 精确触发时间先增加层数，再处理同时间戳玩家伤害；
- battle 结束清空。

### 第二技能：战吼

- CD 12 秒；
- 持续 8 秒；
- ATK ×1.20；
- refresh，不叠加；
- `cast_priority` 低于重斩；
- Buff 区间 `[cast_time, expires_at)`；
- 精确 expiry 在同时间戳伤害前失效。

## 15.2 游侠

### 被动：猎杀节奏

- 只消费正式 `was_critical` 事实；
- 当前 player-origin critical damage packet 完成 `_deal_damage()` 后触发；
- 每次将所有技能剩余 cooldown 减少正式 profession parameter；
- Lv1～29 为 0.20 秒，Lv30 milestone 后为 0.25 秒；
- 不额外 Roll RNG；
- fatal packet 后不再修改 cooldown；
- multi-hit 每个真实暴击 packet 可以独立触发。

### 第二技能：弱点标记

- CD 10 秒；
- 目标 6 秒受到所有玩家来源伤害 ×1.15；
- 作用于 basic / skill / status；
- refresh，不叠加；
- priority 低于连射；
- 玩家目标增伤在 critical 后、Boss mechanic incoming modifier 前应用，最终仍进入唯一 `_deal_damage()`。

## 15.3 法师

### 被动：法力涌动

- 每次技能 cast 完成后增加 1 层；
- 每层令下一次 damaging skill 的全部 packet 伤害 +5%；
- 最多 5 层；
- damaging skill 在 cast start 快照已有层数并清空；
- 该次技能完成后再新增 1 层，因此自己的 cast 不强化自己，但会强化下一次 damaging skill；
- multi-hit 使用同一份快照；
- battle 结束清空。

### 第二技能：奥术增幅

- CD 14 秒；
- 持续 6 秒；
- HASTE +35%（additive）；
- refresh，不叠加；
- priority 低于火球术；
- 对 Buff 激活后施放的技能 cooldown 生效；
- 不回溯重算已经开始的 cooldown。

---

# 16. Legendary Rule 正式语义

每件 Legendary 恰好一个 Rule。新 Legendary 在 ordinary affix 完整生成后，再使用同一 per-item Loot RNG 做一次 Rule 选择；当前 8 条默认等权。

## 16.1 灼烧可以暴击

- burn application / refresh 时额外快照 CRIT 和 CDMG；
- 每个实际 burn tick 消耗一次正式 critical roll；
- critical tick 触发职业 / Legendary 的 post-critical hook；
- 无该 Rule 时 burn 继续 0 roll。

## 16.2 暴击额外缩短技能冷却

- player critical packet 完成后触发；
- 所有技能剩余 CD -0.5 秒；
- 共享 1 秒 internal cooldown；
- 与游侠被动可同时触发；
- 不额外 Roll RNG。

## 16.3 普攻概率追加攻击

- 每个实际执行的 scheduled player basic attack 后 Roll 1 次；
- 20% 成功时追加一个 60% ATK packet；
- follow-up 可以暴击；
- 使用 basic attack damage modifier；
- 不递归触发自己；
- 不增加正式 scheduled basic attack count；
- 不计入“每 5 次普通攻击”的计数；
- battle 已结束时不再 Roll 或追加。

## 16.4 低生命提高暴击伤害

- player HP 严格低于 40% 时，critical damage multiplier +0.80；
- 只改变真实 crit packet；
- 不增加额外 RNG。

## 16.5 技能强化下一次普攻

- 任一技能成功 cast 后获得一层 armed 状态；
- 下一次 scheduled player basic attack 总伤害 ×2.50；
- 消耗 armed；
- 多次技能 cast 只 refresh，不叠加；
- follow-up attack 不消费或触发该状态。

## 16.6 Boss 战开场增伤

- 仅 Boss；
- `0 <= sim_time < 15` 时玩家来源伤害 ×1.40；
- 精确 t=15 不生效；
- Normal / Elite 不生效。

## 16.7 每 5 次普攻强化下一技能

- 每个实际 scheduled basic attack 计数 +1；
- 达到 5 次后 armed；
- armed 时暂停继续累积；
- 下一次 damaging skill 的全部 packet ×1.60；
- cast start 消耗 armed；
- follow-up attack 不计数；
- 非伤害 secondary skill 不消费。

## 16.8 灼烧结束爆炸

- 只在 burn 自然 expiry 时触发；
- 同一时间戳先执行正式最后一跳 status tick；
- 随后 explosion 造成“该时间戳开始时尚未结算的 burn 剩余总伤害”×0.80；当前正式 burn 通常等于最后一跳基准伤害的 80%；
- refresh 不算结束，不触发 explosion；
- battle 已因最后一跳结束时不再额外 explosion；
- explosion 不再次施加 burn，不递归触发。

---

# 17. Equipment 锁定、图鉴与整理

## 17.1 锁定

- 新生成 / migration 的 Legendary 默认自动 locked；
- locked Equipment 不能单件分解、品质一键分解或 Auto Salvage；
- 必须先主动解锁；
- Equip / Unequip 不改变 lock；
- lock 切换 0 RNG，立即 Save dirty。

## 17.2 最小图鉴

- 首次正式获得某 Legendary Rule 后记录 discovered id；
- 分解装备不删除发现记录；
- 只展示 8 条 Rule 的已发现 / 未发现和中文说明；
- 不做完成奖励。

## 17.3 高级 Auto Salvage V1

保留当前 Safe Common，并增加唯一一项：

- 可选“自动分解 Rare 明显降级”。

必须同时满足：

- rarity 为 Rare；
- 本批新掉落；
- M9 classification 为 `clear_downgrade`；
- 非 locked；
- evaluation valid；
- transaction 正常。

Epic / Legendary 在 M11 V1 永不自动分解。

推荐结果继续不是 manual one-click salvage 的隐式保护；玩家显式选择品质时，只有 lock 是硬保护。

---

# 18. M9 Equipment Evaluation 适配

M11 不建设完整战斗模拟评分器。

Numeric 部分应当：

- 支持两个正式 active skill；
- 纳入简单、可稳定计算的 Buff / Debuff uptime；
- 继续复用正式 CombatMath；
- 不读取具体 Boss mechanic 作为通用输出真相。

以下复杂效果允许使用结构化 Build reason，而不强行进入单一数值：

- Ranger 实际暴击减 CD；
- Mage 法力涌动循环；
- Legendary proc；
- Burn explosion；
- 低血条件；
- Boss 开场条件。

M9 新增 reason 至少覆盖：

```text
profession_passive_synergy
secondary_skill_synergy
legendary_rule_synergy
cultivation_technique_synergy
```

UI 必须明确区分：

- 通用输出的可计算变化；
- 无法精确折算但真实存在的规则型 Build 价值。

不得伪造“当前 Boss 胜率”或“精确实际 DPS”。

---

# 19. Online / Offline 统一结算

## 19.1 单一 elapsed

同一次 startup elapsed 同时用于：

- 既有 Offline combat / reward / loot；
- 修炼；
- 参悟；
- 药园。

不得为不同系统重复消费时间，也不得建立多套 last timestamp。

## 19.2 建议结算顺序

为了避免“离线末尾获得的功法成长被当成整个离线期间都已拥有”，正式顺序建议：

1. 使用 loaded-at-save 状态执行既有 representative Offline combat；
2. 结算修炼 / 参悟；
3. 结算药园；
4. 合并 summary；
5. 正 elapsed startup immediate Save。

M11 V1 不按时间片逐步让功法升级反向影响同一次 Offline combat；这是明确的简化语义。

## 19.3 原子性

Main 在开始任何 Offline settlement 前 snapshot 所有长期状态。任一服务失败：

- Character；
- progression；
- Wallet；
- Equipment；
- CultivationDomainState；
- Collection；

全部恢复。

Save failure 继续按当前正式 startup safety contract 处理。

---

# 20. UI 结构

M11 不继续把大块内容塞进 Main RootVBox。

## 20.1 Main 常驻摘要

只增加紧凑摘要：

- 当前修炼方向；
- 修为 / 分钟；
- 当前参悟功法及进度；
- 聚灵阵等级；
- 可收获 / 药材简报；
- “洞府”入口。

## 20.2 洞府 Modal / 页面

使用一个主入口，内部三页：

1. 修炼：方向、速率、聚灵阵、突破上限；
2. 功法 / 灵根：基础功法、传承装配、灵根分配；
3. 药园 / 炼丹：地块、药材、丹方、丹药。

## 20.3 Battle / Profession 展示

显示：

- Passive 名称和简述；
- Skill 1 / Skill 2；
- 未解锁 secondary 时显示聚气境解锁条件；
- 当前重要 passive stack / Buff / Debuff；
- 不显示每个 internal timer 的调试细节。

## 20.4 Equipment 展示

- Legendary Rule 中文名与说明；
- lock 控件；
- Rule 图鉴入口；
- M9 Build reason；
- one-click salvage 对 locked item 显示跳过数量。

1280×720 的最终可用性由人工实际查看为主要证据，配最小布局 smoke，不再为每个小文案建立大量几何断言。

---

# 21. M11 实现批次

## Batch A — 数据、长期状态与 Save v3

目标：

- 形成后续正式 M11 Spec / Decision；
- 第一份 substantive commit 顺带同步 M10 最终 Approved 状态；
- 新增正式配置；
- 建立 CultivationDomainState / Collection；
- 扩展 EquipmentInstance；
- 完成 v2 → v3 migration、validation、restore 和 rollback；
- 不实现实际 gameplay。

正式 Independent Review #1 在 Batch A 后进行，重点只看 Save / ownership / migration 边界。

## Batch B — 修炼、功法、灵根、药园与炼丹

一次完成长期修真主循环及洞府 UI。

验证：

- targeted domain tests；
- Online / Offline 同 elapsed；
- formula / cap；
- transaction；
- 用户人工试玩。

不单独做 Independent Review / Finalization。

## Batch C — 三职业被动与双技能

一次完成 Combat 能力扩展、聚气解锁、Offline 和 M9 适配。

验证重点：

- same-seed；
- 10 / 30 / 60 FPS 仅针对新时间线；
- no-extra-roll；
- exact expiry；
- current battle snapshot / next encounter；
- M10 Boss compatibility。

不跑无关 Equipment soak 或全部历史 Finalization。

## Batch D — Legendary Rule 与高级装备管理

一次完成 8 条 Rule、生成、Save、Load、Runtime、锁定、图鉴和 Rare 安全整理。

验证重点：

- Rule 不重 Roll；
- Equipment ownership；
- lock 保护；
- Rule RNG consumption；
- M9 reason；
- manual / auto salvage 边界。

无真实累积风险时不运行历史长 soak。

## Batch E — 整体 UI、数值试玩与最终集成

- 整合入口与反馈；
- 用户人工试玩；
- 按实际体验调整数值；
- 修真实问题；
- 一次最终风险匹配 regression；
- 正式 Independent Review #2；
- M11 完成。

---

# 22. 精简评审规则

整个 M11 最多：

- 1 个 Issue；
- 1 份正式 Spec；
- 5 个实现批次；
- 2 次 Independent Review；
- 1 次最终 Integration / Regression。

中途不做：

- 每个 batch 的 Review Pending → Approved 文档提交；
- 每个小模块独立 Finalization；
- 无生产价值的 docs-only 状态收口；
- 每个数据改动都跑 full regression；
- 未修改旧系统却重复审计旧系统；
- Review 没有 blocker 时增加 Codex 修复轮次。

ChatGPT 在 Batch B / C / D 后仍要基于 GitHub 远端真实代码检查，但采用风险匹配快速 Review，不机械复制旧里程碑完整流程。

---

# 23. 自动测试与人工介入边界

## 必须自动验证

- Save v2 → v3 exact migration；
- primary / backup / rollback；
- 旧 Legendary 确定性 Rule migration；
- Offline elapsed 不重复消费；
- Garden 大 elapsed 计算；
- ResourceWallet 原子炼丹；
- 双技能 deterministic scheduling；
- passive / Legendary 不产生未声明 RNG；
- active battle snapshot；
- Rule Save / Load 不漂移；
- lock / ownership / salvage；
- M10 Boss 与新职业能力直接交互。

## 主要由用户人工验收

- 修炼速度是否舒服；
- 功法升级是否有长期目标；
- 灵根选择是否有意义；
- 药园是否像玩法而不是任务；
- 丹药收益是否过高 / 过低；
- 三职业实际手感；
- Legendary Rule 是否有趣；
- UI 是否顺手；
- 中文提示；
- 1280×720 是否实用。

人工体验问题按小任务直接修，不重新开启大流程。

---

# 24. 初始调参值与冻结语义的区别

以下属于**冻结语义**，切换模型后不得自行改变：

- 五组内容合并为一个 M11；
- 一次 Save v3；
- 修炼和自动战斗并行；
- 单一 elapsed；
- 三方向、五灵根、三药材、四丹方、双技能、三被动、八 Rule；
- 无新增战斗属性体系；
- 功法收益派生，不直接无限改 foundation；
- active battle snapshot；
- 0 RNG 的修炼 / 药园 / 炼丹；
- 两次 Independent Review 上限；
- 明确排除项。

以下属于**初始调参值**，可以在用户试玩后调整：

- 修为 / 参悟每分钟数值；
- 聚灵阵成本和倍率；
- insight requirement；
- 功法每级百分比；
- 灵根效率；
- 药材周期；
- 丹药材料和收益；
- 灵根重置 Gold；
- UI 具体排版。

调参不得变成新增系统或改变所有权语义。

---

# 25. M11 开始前仍需完成的设计动作

当前本文已经冻结总体方向，但在创建 Issue 和让 Codex 写代码前，还需完成：

1. 将本文收敛成正式 `M11_*_SPEC_V0.1.0.md`；
2. 为 Save v3 / Cultivation ownership / Multi-skill timeline / Legendary Rule ownership 记录必要 Decision；
3. 冻结正式 JSON 字段名和 ID；
4. 冻结最终初始调参数值；
5. 冻结 Batch A～E 的最低 acceptance；
6. 用户确认后再创建一个 M11 Issue。

不需要再重新讨论 M11 是否拆分或是否改成 Roguelike。

---

# 26. 切换到 xhigh 后的继续指令

切换模型后应从这里继续：

> 以 GitHub remote main 为唯一真相源，读取 `docs/ROADMAP_LONG_TERM_DESIGN_V0.2.0.md` 和 `docs/M11_MASTER_DESIGN_AND_HANDOFF_V0.1.0.md`。M11 已冻结为一个合并大版本，不重新拆分，不改题，不创建 Issue，不写代码。继续把 Master Design 收敛为正式 M11 Spec，优先完成 Save v3 schema、正式 ID / JSON contract、数值表和 Batch A～E acceptance；发现真实代码冲突时先报告，不静默改变设计。

该指令只负责保持设计连续性，不替代读取真实仓库。
