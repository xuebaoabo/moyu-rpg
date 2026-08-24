# 《摸鱼修炼录》M9 装备评估与 Build 候选闭环规格

版本：v0.1.0  
基线日期：2026-08-24  
状态：M9-00 Design Frozen / Approved；M9-01～M9-04 Implementation Pending  
GitHub Issue：尚未创建

> 本规格是 M9 当前正式规格。M9 的目标不是替玩家自动换装，而是把已经存在的装备、职业、战斗公式与 Build modifier 转化成可解释、只读、可验证的装备决策辅助。

---

# 1. M9 目标

M8 已经建立自动战斗、稳定挂机选择、离线收益、装备获得与整理、Save / Load 和办公模式闭环。M9 解决下一层最明显的体验缺口：

**玩家获得越来越多装备后，游戏应帮助玩家快速识别“什么值得看、为什么值得看”，而不是只给一个战斗力数字。**

M9 正式目标闭环：

`在线 / 离线获得装备`

→ `只读装备评估`

→ `强烈推荐 / Build 候选 / 侧向选择 / 明显降级`

→ `显示关键原因`

→ `玩家自行决定是否换装`

→ `下一场战斗读取新 Loadout`

M9 不改变玩家对装备的最终控制权。

---

# 2. 核心产品原则

## 2.1 不建立第二个“万能战斗力”

M9 不输出一个神秘的单一总评分并宣称其代表装备绝对强弱。

正式评估由以下四类信息共同组成：

1. BattlePower 变化
2. 通用输出指数变化
3. EHP / 生存变化
4. Build 特征变化

BattlePower 继续只是参考值；允许出现“BattlePower 下降但当前 Build 明显增强”的合法结果。

## 2.2 推荐是只读建议，不是自动决策

M9：

- 不自动装备
- 不自动替换
- 不因为“明显降级”自动分解
- 不改变 Inventory / Loadout ownership
- 不修改 CharacterState
- 不修改当前 CombatState
- 不消耗任何 RNG
- 不保存评估结果

评估结果始终可以由当前正式状态重新派生。

## 2.3 当前职业感知，未来机制不提前参与

M9 只评估当前 profession 在当前 runtime 已真正生效的能力：

- 当前 profession 正式 base modifiers
- 当前 profession 第一主动技能
- 当前 FinalCombatStats
- 当前装备已真正生效的 ordinary modifier

尚未接入 runtime 的职业被动、第二主动技能、Legendary Rule、套装等不得提前进入 M9 评分。

## 2.4 当前职业相关性

Build trait 是否参与“Build 候选”判断必须考虑当前职业是否真正能消费该能力。

例如：

- `basic_attack_damage`：三个当前职业均相关
- `skill_damage`：三个当前职业均相关
- `burn_damage`：M9 V1 仅当前职业能通过正式第一技能施加 burn 时相关；当前正式数据即 mage
- `boss_damage`：三个职业均可识别，但属于条件型 Build trait
- `full_hp_damage` / `low_hp_damage`：三个职业均可识别，但属于条件型 Build trait
- `crit_heal`：仅在当前 / preview 状态存在合法可暴击玩家 packet 且 CRIT > 0 时视为相关

与当前职业无关的词条仍可正常显示在装备详情中，但不得单独把该装备判为当前职业的 Build 候选。

---

# 3. M9 正式范围

## 3.1 包含

- 装备 candidate 对当前同槽装备的只读评估
- 当前槽位为空的评估
- BattlePower delta
- 通用输出指数及 delta
- EHP delta
- Build modifier delta
- 当前职业第一技能参与评估
- HASTE 对第一技能频率的影响
- mage burn 对通用输出指数的正式 V1 支持
- 四档分类：强烈推荐 / Build 候选 / 侧向选择 / 明显降级
- 可解释 reason codes
- Equipment Panel 中的推荐标记、关键原因与最小筛选能力
- 风险匹配自动化测试

## 3.2 明确不包含

- 自动装备 / 自动换装
- Rare / Epic / Legendary 智能自动分解
- “明显降级 == 可安全销毁”规则
- 收藏 / 锁定 / 图鉴
- Save v3 或新的长期事实
- 正式 Boss Score
- 当前 Boss 胜率 / 当前 Boss DPS 模拟
- 自动选择最佳 farming stage
- 闭关系统
- 第二主动技能
- 职业战斗被动 runtime
- Profession specialization runtime
- Legendary Rule Affix runtime
- 套装
- 新装备品质或新装备槽
- 新掉落规则
- 新 RNG 流

---

# 4. 评估上下文与数据来源

每次评估输入至少包含：

- 当前 CharacterState
- 当前 profession
- 当前 EquipmentLoadout
- candidate EquipmentInstance
- 当前同槽 EquipmentInstance（可为空）
- EquipmentComparisonService 可得到的 current / preview FinalCombatStats 与 modifier
- CombatMath
- SkillRepository 当前 profession 的 `primary` skill
- 当前正式 combat / cap / penetration scale 配置

评估只允许基于正式 runtime / repository / balance 数据，不允许 UI 自建第二套权重。

正式 candidate preview 必须继续采用 detached / read-only 方式，不得为了评分先真实换装再换回。

---

# 5. 三个核心指标

## 5.1 BattlePower

继续复用现有 `CombatMath.battle_power()`：

- current BattlePower
- preview BattlePower
- `battle_power_delta`
- `battle_power_delta_percent`

M9 不修改既有 BattlePower 权重，不把 Build modifier 强行塞入 BattlePower。

## 5.2 EHP / 生存

继续复用现有 `CombatMath.effective_hp()`：

- current EHP
- preview EHP
- `ehp_delta_percent`

M9 V1 不把 `crit_heal`、低血增伤、Boss 行为等条件机制强行折算成 EHP。

## 5.3 通用输出指数

### 5.3.1 定义

M9 新增 `general_output_index`。

它是**目标无关、确定性、用于同角色同槽装备比较的攻击能力指数**，不是实际战斗 DPS，也不是 Boss DPS。

它必须：

- 0 RNG
- 不需要 EnemyState
- 不需要当前 Stage
- 对同一输入完全确定
- 使用 current / preview 各自真实 FinalCombatStats
- 使用当前 profession 当前正式第一主动技能配置

### 5.3.2 暴击期望

`CritExpectation = 1 + CappedCritRate × (CritDamageMultiplier - 1)`

CRIT 与 APS 必须使用现有 CombatMath cap 语义。

### 5.3.3 普攻贡献

`BasicPerSecond = ATK × CappedAPS × CritExpectation × BasicAttackDamageMultiplier`

### 5.3.4 第一主动技能直接伤害贡献

读取当前 profession 的正式 primary skill：

`RealCooldown = BaseCooldown / (1 + CappedHaste)`

`DirectCoefficient = DamageCoefficient × HitCount`

若该 skill `can_crit = true`：

`DirectSkillPerSecond = ATK × DirectCoefficient × CritExpectation × SkillDamageMultiplier / RealCooldown`

若不可暴击，则不乘 CritExpectation。

M9 不硬编码“战士 / 游侠 / 法师权重”；职业差异来自真实 FinalCombatStats 与 SkillRepository。

### 5.3.5 Burn 持续伤害贡献

M9 V1 只支持当前正式 `burn` status 的评估，不提前做通用未来 status 评分引擎。

对于当前正式 burn：

- duration = `D`
- tick interval = `I`
- tick coefficient = `K`
- `stacking_rule = refresh`
- `refresh_resets_next_tick = false`

在长期稳定输出指数中：

`BurnTickFrequency = min(1 / I, (D / I) / RealCooldown)`

`BurnPerSecond = ATK × K × BurnTickFrequency × SkillDamageMultiplier × BurnDamageMultiplier`

当前 burn 不暴击，因此不乘 CritExpectation。

该公式用于避免 HASTE 很高、Fireball 在 burn 结束前刷新时把“每次施法完整重新获得 4 个独立 Tick”错误重复计算。

若当前 profession primary skill 不施加 burn，则 `BurnPerSecond = 0`，`burn_damage` 不单独触发当前职业 Build 候选。

### 5.3.6 穿透归一化

由于 M9 通用输出指数不读取具体敌人 DEF，PEN 不计算“对某个目标的真实伤害提升”。

V1 复用现有 BattlePower offense 语义中的 penetration scale：

当 `penetration_scale > 0`：

`PenetrationFactor = 1 + max(0, PEN) / penetration_scale`

否则：

`PenetrationFactor = 1`

### 5.3.7 最终通用输出指数

`GeneralOutputIndex = (BasicPerSecond + DirectSkillPerSecond + BurnPerSecond) × PenetrationFactor`

输出：

- current GeneralOutputIndex
- preview GeneralOutputIndex
- `output_delta_percent`

UI 中文名称统一使用“通用输出”或“输出”，不得显示成“真实 DPS”“Boss DPS”或“胜率”。

### 5.3.8 明确排除的条件伤害

以下 modifier 不进入 GeneralOutputIndex：

- `boss_damage_multiplier`
- `full_hp_damage_multiplier`
- `low_hp_damage_multiplier`
- `crit_heal_max_hp_ratio`

原因是它们依赖目标类型或运行时 HP / 触发条件。它们由 Build trait 层单独解释。

---

# 6. Build trait 评估

## 6.1 无条件 / 当前职业直接相关伤害 trait

当前 V1 包含：

- Basic Attack Damage
- Skill Damage
- Burn Damage（仅当前 profession 能施加 burn 时）

对 multiplier 型字段采用真实最终倍率的相对变化：

`TraitEffectDeltaPercent = (PreviewMultiplier / CurrentMultiplier - 1) × 100%`

CurrentMultiplier 必须为合法正数；非法输入按现有 preflight / evaluation failure 处理，不允许静默伪造结果。

## 6.2 条件型伤害 trait

当前 V1：

- Boss Damage
- Full HP Damage
- Low HP Damage

同样比较最终 multiplier 的相对变化，但由于触发条件并非持续成立，单独触发 Build 候选所需阈值高于无条件 trait。

Boss Damage 可以显示：

`Boss 向候选 · Boss 伤害 +X%`

但不得推导：

- 当前 Boss DPS
- 当前 Boss 胜率
- Boss 推荐分

## 6.3 Crit Heal

`crit_heal` 是特殊条件型生存 trait，不强行折算进 EHP。

M9 V1 只负责：

- 展示 current / preview `crit_heal_max_hp_ratio`
- 展示绝对变化（最大生命百分比 / 暴击）
- 在当前 profession 存在合法可暴击 packet 且 CRIT > 0 时允许作为 Build reason

`crit_heal` 单独触发 Build 候选的 V1 阈值冻结为：

`preview - current >= 0.0025`

即每次合法暴击的最大生命恢复至少增加 **0.25 个百分点**。

M9 不计算治疗 HPS，不模拟 ICD，不把该结果包装成实际生存时间提升。

---

# 7. 阈值

M9 V1 阈值必须集中在正式 evaluation policy / balance 配置中，不允许散落在 UI 条件分支。

正式阈值：

| 阈值 | 数值 | 用途 |
|---|---:|---|
| Noise | 2% | 小于该变化不作为主要推荐理由 |
| Meaningful | 5% | 核心指标明显变化 |
| Downgrade Major | 8% | 明显降级判定使用 |
| Strong | 10% | 核心指标强变化 / 无条件 Build trait 强变化 |
| Conditional Build | 15% | 条件型伤害 trait 单独触发 Build 候选 |
| Crit Heal Absolute | 0.0025 | 暴击回血单独触发 Build 候选的绝对增量 |

边界使用 `>=` / `<=`，测试必须覆盖精确阈值。

百分比比较统一基于 current → preview。

若正常 production 输入出现 current 核心指标 <= epsilon 导致百分比无法定义：

- 不允许 NaN / Inf 进入 UI
- 结果必须带明确 sentinel / reason
- 当前槽位为空仍由“填补空槽”规则优先处理
- 非空槽的异常零基线应按 evaluation unavailable / invalid context 处理，而不是伪造百分比

---

# 8. 四档分类

正式枚举语义：

1. `strong_recommendation` / 强烈推荐
2. `build_candidate` / Build 候选
3. `sidegrade` / 侧向选择
4. `clear_downgrade` / 明显降级

判定顺序固定，不允许 UI 自行调整优先级。

## 8.1 第一步：空槽

若 candidate 对应当前槽位为空：

`strong_recommendation`

首要理由：

`填补空槽`

无需继续用百分比规则否定该结果。

## 8.2 第二步：强烈推荐

三个核心指标：

- BattlePower
- GeneralOutputIndex
- EHP

若没有任何核心指标下降 `>= 5%`，并满足以下任一条件：

A. 至少两个核心指标提升 `>= 5%`

或

B. 至少一个核心指标提升 `>= 10%`

则分类为：

`strong_recommendation`

示例：

- BP +8%、Output +11%、EHP +3% → 强烈推荐
- BP +2%、Output +12%、EHP +1% → 强烈推荐

## 8.3 第三步：Build 候选

仅当未命中强烈推荐时判断。

满足以下任一规则即可：

### A. 核心取舍

至少一个核心指标提升 `>= 10%`，同时至少另一个核心指标下降 `>= 5%`。

示例：

- Output +14%、EHP -8% → `Build 候选 · 偏输出`
- EHP +18%、Output -11% → `Build 候选 · 偏生存`

### B. 无条件 / 当前职业直接相关 Build trait

任一相关 trait 的 `TraitEffectDeltaPercent >= 10%`。

示例：

- Skill Damage 实际最终倍率提升 >=10%
- Burn Damage 实际最终倍率提升 >=10%，且当前 profession 能施加 burn

### C. 条件型伤害 Build trait

Boss / Full HP / Low HP 任一相关 trait 的最终倍率相对提升 `>= 15%`。

### D. Crit Heal

满足第 6.3 节相关性要求，且：

`preview_crit_heal_max_hp_ratio - current >= 0.0025`

Build candidate 必须至少返回一个可展示 reason code。

## 8.4 第四步：明显降级

仅当：

- 未命中强烈推荐
- 未命中 Build 候选
- 三个核心指标中至少两个下降 `>= 8%`
- 且没有任何核心指标提升 `>= 5%`

才分类为：

`clear_downgrade`

该规则故意保守。

`clear_downgrade` 只表示“当前职业 / 当前状态下没有发现足够的升级或 Build 理由”，**绝不等价于安全自动分解证明**。

## 8.5 第五步：侧向选择

其余所有合法结果：

`sidegrade`

侧向选择允许包含小幅提升与小幅下降，不强行判定好坏。

---

# 9. Reason Codes 与解释规则

正式 EvaluationResult 不只返回分类，还必须返回结构化 reason codes，UI 不允许重新实现分类规则。

最少支持：

- `fills_empty_slot`
- `battle_power_up`
- `output_up`
- `survivability_up`
- `output_tradeoff`
- `survivability_tradeoff`
- `basic_attack_build`
- `skill_build`
- `burn_build`
- `boss_build`
- `full_hp_build`
- `low_hp_build`
- `crit_heal_build`
- `multi_core_down`
- `evaluation_unavailable`

同一装备可以有多个 reason，但 UI 默认最多展示 **2 个主要理由**，避免信息噪音。

Reason 排序原则：

1. 空槽
2. 分类成立的关键原因
3. 最大核心提升
4. 相关 Build trait
5. 其他次要变化

不得把 `< 2%` 的噪音级变化作为主要 reason。

---

# 10. 架构边界

## 10.1 EquipmentComparisonService

现有 EquipmentComparisonService 继续负责：

- candidate 与当前同槽装备的 detached preview
- current / preview FinalCombatStats
- core stat / modifier delta
- BattlePower preview

M9 不要求把分类逻辑塞进 UI，也不要求通过真实 Equip/Unequip 得到 preview。

## 10.2 EquipmentEvaluationService

M9-01 建议新增独立只读 `EquipmentEvaluationService`（最终文件命名可在实现时按现有目录约定落位），职责：

- 消费 Comparison 结果
- 读取当前 profession primary skill
- 计算 GeneralOutputIndex
- 计算 EHP / core metric delta
- 计算 profession-aware Build trait delta
- 返回结构化 EvaluationResult

不得：

- mutate Inventory / Loadout
- 调用 EquipmentManager mutation
- 消耗 Loot / Combat / Session RNG
- 写 Save
- 读取 UI Node 作为规则输入

## 10.3 Classification Policy

M9-02 将四档分类与阈值判断放在 domain / application policy 层，不放在 EquipmentPanel。

允许：

- 独立 `EquipmentRecommendationClassifier`

或

- EvaluationService 内部明确的 pure classification policy

但正式要求只有一个规则真相源。

## 10.4 Evaluation 配置

2 / 5 / 8 / 10 / 15% 与 Crit Heal 绝对阈值应集中配置。

优先使用新的最小 `equipment_evaluation` balance 配置或等价正式 repository 数据，不把数值散落在多个脚本和 UI。

该配置不是 Save schema，不属于玩家长期事实。

---

# 11. M9-00～M9-04 子阶段

## M9-00 — Evaluation Rules / Design Freeze

状态：**Completed / Approved**

冻结内容：

- M9 正式主题与边界
- 四个评估维度
- GeneralOutputIndex 定义
- 当前职业感知规则
- burn V1 评估规则
- Build trait 相关性
- 2 / 5 / 8 / 10 / 15% 阈值
- Crit Heal V1 绝对阈值
- 四档分类顺序
- 0 RNG / read-only / no Save / no auto-equip / no smart-salvage 边界

## M9-01 — Equipment Evaluation Core

目标：建立 UI 无关的只读评估核心。

必须完成：

- 正式 evaluation policy / threshold 数据入口
- current / preview GeneralOutputIndex
- current / preview EHP
- BattlePower / Output / EHP delta
- 当前 profession primary skill 解析
- warrior / ranger / mage 正式第一技能支持
- mage burn steady-state contribution
- Build trait delta 与 profession relevance
- 结构化 EvaluationResult
- 0 RNG / no mutation 单元测试

M9-01 不做最终四档 UI，不做自动换装。

### M9-01 最低验收

- 同输入重复评估完全一致
- 不改变 Inventory / Loadout / CharacterState / CombatState
- 不消费 Session / Combat / Loot RNG
- Warrior / Ranger / Mage 输出指数均由正式配置派生
- HASTE 能改变 skill contribution
- Mage Burn 能改变 output；Warrior / Ranger 的 burn modifier 不因当前未拥有 burn source 而单独制造 Build 推荐理由
- PEN 使用正式 penetration scale 语义
- NaN / Inf 不进入合法 EvaluationResult

## M9-02 — Build Candidate Classification

目标：把评估结果转换成稳定、可解释的四档决策辅助。

必须完成：

- 强烈推荐
- Build 候选
- 侧向选择
- 明显降级
- exact-threshold boundary tests
- reason codes
- reason priority
- 当前职业相关性测试

### M9-02 最低验收

至少覆盖：

- 空槽 → 强烈推荐
- 两项 >=+5 且无 >=-5 → 强烈推荐
- 单项 >=+10 且无 >=-5 → 强烈推荐
- 输出明显升 / 生存明显降 → Build 候选
- 生存明显升 / 输出明显降 → Build 候选
- 当前 Mage burn 强增 → Build 候选
- 当前 Warrior / Ranger 仅 burn 增强不能单独触发 Build 候选
- Boss trait >=15% → Boss 向 Build 候选，但不产生 Boss Score
- Crit Heal 达绝对阈值 → Build 候选
- 多核心明显下降且无补偿 → 明显降级
- 不满足以上 → 侧向选择

## M9-03 — Equipment Decision UI

目标：让玩家在现有 Equipment Panel 内快速看懂“值得看什么、为什么”。

正式 UI 边界：

- 优先在 Equipment Panel / 装备弹层内完成
- 不向刚完成 1280×720 修复的 Main 主界面继续堆常驻信息
- 不破坏现有装备详情 / 比较 / 装备 / 卸下 / 分解 / 强化入口

最低 UI 内容：

- inventory item 的四档标记
- 选中 candidate 后显示 BP / 输出 / EHP 关键 delta
- 最多 2 个主要推荐理由
- 提供最小“值得关注”筛选：至少能快速查看 `strong_recommendation + build_candidate`
- 可返回查看全部装备
- “明显降级”不得出现“可安全分解”措辞

M9-03 不要求复杂搜索、拖拽、收藏、锁定或多套 Build 管理。

### M9-03 最低验收

- 1280×720 Equipment Panel 信息不重叠、不裁切
- recommendation badge 与详情一致
- filter 只影响展示，不影响 ownership
- candidate 换装后重新评估，结果反映新的 current Loadout
- profession 切换后重新评估，不保存旧职业推荐结果

## M9-04 — Integration / Final Validation

目标：验证 M9 增强决策体验但没有偷偷改变既有核心系统。

必须验证：

- Evaluation / classification read-only
- 0 RNG consumption
- no auto-equip
- no auto-salvage
- no ownership mutation
- no Save schema change
- load 后由真实状态重新计算相同 recommendation
- Equipment Panel 正式接线
- 当前 profession 改变后 recommendation 可重新派生

测试范围遵循 `docs/CHATGPT_WORKFLOW_RULES.md`：

- 运行 M9 targeted tests
- 运行直接相关 Equipment / UI / Stat / CombatMath regression
- 只有发现真实跨系统影响才扩大验证
- 不机械重复 M8 Finalization、historical soak、完整 FPS matrix 或与本次改动无关的全量回归

---

# 12. M9 非目标与后续依赖

M9 结束后，它可以成为后续两个方向的基础，但 M9 本身不提前实现：

1. Boss Score / Boss readiness
2. Rare+ 智能整理、收藏 / 锁定与更安全的自动分解

后续系统可以消费 M9 EvaluationResult，但必须继续遵守：

**“推荐”与“可安全销毁证明”是不同安全等级。**

任何未来 Rare+ 自动分解规则都必须拥有独立、更严格的保护条件。

---

# 13. M9 正式完成定义

M9 可进入 Completed / Approved 的最低条件：

1. 玩家能在 Equipment Panel 快速识别强烈推荐与 Build 候选。
2. 至少存在自动化用例证明“BattlePower 下降但 Build 更强”仍能被正确识别。
3. Warrior / Ranger / Mage 当前职业差异会真实影响 Evaluation。
4. Mage Burn 与 HASTE 在输出评估中真实生效。
5. 条件型 Boss / Full HP / Low HP 不被伪装成持续通用输出。
6. Recommendation 不保存、不消耗 RNG、不修改 ownership。
7. M9 不自动装备、不自动分解。
8. 1280×720 装备 UI 无新增裁切 / 重叠问题。
9. 风险匹配 targeted / directly-related regression 通过。
10. Independent Review 无 blocker。

---

# 14. 当前状态

- M9-00：Completed / Approved
- M9-01：Implementation Pending
- M9-02：Implementation Pending
- M9-03：Implementation Pending
- M9-04：Implementation Pending
- M9 overall：In Planning / Implementation Not Started
- M9 GitHub Issue：Not Created
