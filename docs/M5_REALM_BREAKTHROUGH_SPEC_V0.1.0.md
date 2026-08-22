# 《摸鱼修炼录》M5 境界突破与突破材料闭环规格

**版本：v0.1.0**  
**状态：Design Review Draft**  
**日期：2026-08-22**  
**技术基线：Godot 4.7.x + GDScript**  
**前置里程碑：M0～M4 Completed；M2 Frozen；M3 / M4 Approved / merged**

---

## 1. M5 目标

M5 在 M4 已完成的战斗奖励与角色成长闭环之上，建立 Alpha v0.1 第一版正式境界突破闭环：

**战斗成长 → Lv.100 → 修为达到要求 → 玩家主动发起突破 → 消耗突破资源 → 境界层推进 → Lv.1 / 当前层经验重置 → 永久根基保留 → 下一 encounter 使用新的 global layer。**

大境界突破额外接入：

**关键 Boss 首次正式通关 → 固定 Boss Core → 大境界突破消费 Boss Core。**

M5 的目标是为 M4 已经能够持续累积的 Character EXP / Cultivation 提供正式成长出口，而不是顺带实现各大境界后续解锁的装备强化、自动分解、第二技能、传奇规则词条等系统。

---

## 2. 核心原则

### 2.1 M5 不改变 CombatEngine 职责

CombatEngine 继续只负责单场战斗。

CombatEngine 不读取或修改：

- global layer / major realm / minor layer
- Cultivation requirement
- Boss Core
- Breakthrough Readiness
- pending breakthrough request

CombatEngine 不执行突破，也不因为突破新增 RNG。

### 2.2 突破是玩家主动成长操作

M5 不自动突破。

达到全部条件只表示“可以突破”，玩家必须显式发起突破请求。

Alpha v0.1 继续遵守 D-005：小层突破与大境界突破均为确定性成功，不使用纯 RNG 失败。

### 2.3 当前 CombatState 永不被突破反向修改

如果玩家在 active battle 中发起突破：

- 当前 CombatState / CombatResult 不改变；
- 当前 encounter 按旧境界快照完成；
- 请求只登记为 pending breakthrough intent；
- 真正突破在下一 encounter preflight 之前的安全边界重新校验并提交；
- 下一 encounter 才读取突破后的 CharacterState。

### 2.4 正式长线节奏不为测试压缩

继续遵守 D-011。M5 不降低正式 Lv.1～100、Cultivation 或大境界需求来方便测试。

高层境界、Lv.100、Boss Core、边界条件通过 Debug 构造。

---

## 3. M5 正式范围

### 3.1 包含

- global layer / major realm / minor layer 的正式生产映射与校验
- 小层突破
- 大境界突破
- 突破资格查询 / blocker 列表
- 突破修为需求
- 突破时修为消费
- 超额修为保留
- 突破后 Lv.1 / current EXP = 0
- 永久 foundation 保留
- Profession progress 保留
- Equipment / Loadout 保留
- Stage progression 保留
- Boss Core stackable progression material
- 关键 Boss first progression clear 固定 Boss Core 奖励
- Boss Core 重复 Boss 不重复发放
- Boss Core 大境界突破消费
- ResourceWallet 的 stackable material 能力
- Derived Breakthrough Readiness
- pending breakthrough request
- encounter-boundary breakthrough commit
- Breakthrough Result / Session event
- Main UI 突破信息与操作
- Debug 境界 / 修为 / Boss Core 验证能力
- deterministic / snapshot / atomicity / large-delta / FPS 回归
- M4 Reward / M3 Loot RNG isolation 回归

### 3.2 不包含

- Save / Load
- Offline
- 闭关 / 自动修炼
- 装备强化
- 自动分解 / 手动分解
- Equipment Essence 正式获取 / 消耗
- Boss 特殊战斗机制
- Boss First Kill Epic+ 特殊装备 Loot
- Legendary Rule Affix
- 套装系统
- Profession Combat Passive
- 第二主动技能
- 职业专精 / 大师 / 觉醒 / 融合
- 新区域 / Stage 51+
- 办公 / 静态模式
- 独立持久化“准备度资源”
- 自动突破
- 突破概率 / 失败惩罚 / 保底

---

## 4. 境界结构与权威状态

CharacterState 当前长期境界状态继续使用：

```text
global_layer
major_realm
minor_layer
level
current_exp
cultivation
```

### 4.1 global_layer 为映射权威

M2 Debug 已采用 global layer 为唯一权威并派生 major realm / minor layer。M5 将该规则正式用于 production breakthrough。

M5 不允许生产逻辑分别手写三套推进：

```text
global_layer += 1
minor_layer += 1
major_realm = ...
```

后再期待三者自然一致。

必须有一个共享的、纯数据驱动的 Realm / Layer resolver，根据 `progression.json` 的：

- `state_defaults.global_layer`
- `state_defaults.minor_layer`
- `cultivation.minor_layer_count`
- `major_realms[]`

解析任意合法 global layer 对应的 major realm / minor layer，以及下一 global layer。

Debug 与 production 应复用同一映射规则，避免第二套 derive logic。

### 4.2 Alpha 境界上限

Alpha v0.1 当前配置：

1. 凡体境
2. 炼体境
3. 聚气境
4. 筑基境

每个大境界 9 层。

当前最后一个已配置 global layer（筑基九层）为 Alpha 境界内容上限。

达到最后一层时：

- 不存在下一突破；
- UI 显示“当前 Alpha 境界上限”；
- 不伪造下一境界；
- 不消耗修为或材料。

数据结构仍必须支持未来追加新的 major realm。

---

## 5. 小层突破规则

小层突破定义：同一 major realm 内 `minor_layer 1～8 → minor_layer + 1`。

例如：

```text
炼体三层 → 炼体四层
```

正式条件：

```text
Character Level == 100
AND
Cultivation >= CultivationRequired(source_minor_layer)
```

Cultivation requirement 继续使用正式 `ProgressionMath.cultivation_required()` / Balance v0.1.1：

```text
round(25,000 × 1.55^(n - 1))
```

小层突破不需要 Boss Core。

小层突破确定成功，不消耗 RNG。

---

## 6. 大境界突破规则

大境界突破定义：当前 major realm 九层 → 下一 major realm 一层。

例如：

```text
凡体九层 → 炼体一层
炼体九层 → 聚气一层
聚气九层 → 筑基一层
```

正式条件：

```text
Character Level == 100
AND
Cultivation >= MajorBreakthroughCultivation(source_major_realm)
AND
Required Boss Core count >= required amount
AND
Derived Breakthrough Readiness == 100%
```

由于 Readiness 是显式条件的派生摘要，而不是第四种资源，`Readiness == 100%` 必须与“全部显式条件满足”等价。

Alpha v0.1 当前大境界修为需求继续使用 Balance v0.1.1：

| 突破 | 修为需求 |
|---|---:|
| 凡体九层 → 炼体一层 | 1,250,000 |
| 炼体九层 → 聚气一层 | 2,875,000 |
| 聚气九层 → 筑基一层 | 6,612,500 |

大境界突破确定成功，不消耗 RNG。

---

## 7. 突破资源必须消费

M5 冻结以下正式规则：

**突破所需修为是消费，不只是资格门槛。**

成功突破后：

```text
cultivation_after = cultivation_before - required_cultivation
```

超额修为保留。

示例：

```text
当前修为 = 40,000
一层 → 二层需求 = 25,000
突破后修为 = 15,000
```

不允许突破后仍保留完整 40,000 修为，否则提前囤积修为会穿透后续多层门槛，破坏“每一境界层都是中期成长阶段”的长线节奏。

大境界成功时同时消费：

```text
required_cultivation
+
required Boss Core × amount
```

二者必须在同一突破 transaction 内原子提交。

---

## 8. 突破后的 CharacterState

成功突破后：

```text
global_layer = next_global_layer
major_realm = resolver(next_global_layer).major_realm
minor_layer = resolver(next_global_layer).minor_layer
level = minimum character level (Alpha = 1)
current_exp = 0
cultivation = cultivation_before - required_cultivation
```

必须保持不变：

- foundation_hp / foundation_atk / foundation_def
- active profession
- 每个 profession progression
- equipped items
- slot enhancement levels（即使强化系统尚未实装）
- Equipment inventory / Loadout ownership
- Gold
- 未被本次突破消费的其他 materials
- Session highest cleared / stable normal / progression state

突破不是 Prestige 清档。

---

## 9. Boss Core 定义

Boss Core 是 **stackable progression material**，不是 EquipmentInstance，也不是 M3 Equipment Loot。

正式属性：

- 非装备；
- 非随机词条；
- 不进入 LootGenerator；
- 不进入 EquipmentInventory；
- 不消耗 Loot RNG；
- 不消耗 Combat RNG；
- 不消耗 Session RNG；
- 数量为非负整数；
- 由数据定义稳定 resource id 与中文显示名。

### 9.1 Alpha 首轮 Boss Core 映射

M5 Alpha 首轮采用以下 progression mapping：

| First progression clear Boss | 固定材料 | 用途 |
|---|---|---|
| Stage 10 Boss | `body_refinement_core` ×1 | 凡体九层 → 炼体一层 |
| Stage 20 Boss | `qi_gathering_core` ×1 | 炼体九层 → 聚气一层 |
| Stage 30 Boss | `foundation_establishment_core` ×1 | 聚气九层 → 筑基一层 |

中文显示名由数据定义，不以代码内 Stage if/else 决定。

Stage 40 / 50 Boss 在 M5 不新增大境界突破 Core 用途；未来内容通过数据扩展。

### 9.2 获取条件

Boss Core 只在 **Boss first progression clear** 发放。

沿用 M4 定义：

```text
enemy_type_id == boss
AND
first_progression_clear == true
```

重复刷取已经正式通关的 Boss：

```text
Boss Core +0
```

M5 不增加第二套“Boss 首杀历史”系统。

---

## 10. Boss Core 与 M4 Reward Settlement

Boss Core 属于确定性 victory progression reward。

M5 应扩展现有 Reward / Resource 边界，使关键 Boss first progression clear 的 Core 与同场：

- Character EXP
- Cultivation
- Gold
- Profession EXP

一起经过既有 Reward Settlement 的 preflight → plan → validation → commit 原子流程。

因此：

- Boss Core grant 失败不得留下“经验已加、Core 未加”的部分状态；
- Reward Settlement failure 继续遵守 M4：technical stop、不推进 Stage、不留下部分长期奖励；
- Core grant 本身 0 RNG；
- M3 Equipment Loot 链继续独立，不因为 Core 多一次 material grant 改变 Equipment Loot RNG 序列。

Boss Core 的获得属于 M4 Reward Settlement 的 M5 扩展；**境界突破本身不是 Victory Reward Settlement 的一部分。**

---

## 11. ResourceWallet 扩展

继续遵守 D-022：经济 / 玩家资源不并入 CharacterState。

M5 在现有 `ResourceWallet.gold` 之外增加通用 stackable material 能力，至少支持 Boss Core。

推荐稳定能力：

```text
get_material(resource_id)
can_add_material(resource_id, amount)
add_material(resource_id, amount)
can_spend_material(resource_id, amount)
spend_material(resource_id, amount)
materials_snapshot()
```

约束：

- resource id 非空；
- amount 必须为非负 / 消费时为正；
- 余额不得小于 0；
- 防止整数 overflow；
- query / preview 不修改状态；
- `to_dictionary()` 必须包含 Gold 与 materials 的稳定 snapshot。

M5 不借此实现商店、Equipment Essence 或其他新经济系统。

---

## 12. Breakthrough Readiness

M5 正式实现突破准备度，但 **Readiness 是 derived view，不是持久化资源**。

不得在 CharacterState / ResourceWallet 中增加一个可以积累、保存、消费的 `breakthrough_readiness` 数值。

### 12.1 组成

Level component：

```text
level_ratio = clamp(current_level / required_level, 0, 1)
```

Cultivation component：

```text
cultivation_ratio = clamp(current_cultivation / required_cultivation, 0, 1)
```

如果突破需要 materials，每个 required material component：

```text
material_ratio = clamp(current_amount / required_amount, 0, 1)
```

### 12.2 计算

对当前突破的全部 required components 做等权算术平均：

```text
readiness = floor(100 × average(required_component_ratios))
```

因此：

- 小层突破通常由 Level + Cultivation 两个 component 组成；
- 大境界突破由 Level + Cultivation + Required Materials 组成；
- readiness 范围为 0～100；
- 只有所有 required components 都达到 1.0 时，readiness 才能等于 100；
- Readiness 不参与 RNG，不单独消费。

UI 必须同时展示具体 blocker，不能只给一个百分比让玩家猜缺什么。

---

## 13. Breakthrough Evaluation

M5 应提供纯查询 / preview 能力，根据 CharacterState + ResourceWallet + Progression data 生成当前突破状态。

至少包含：

```text
breakthrough_kind          # minor / major / cap
source_global_layer
target_global_layer
source_major_realm
source_minor_layer
target_major_realm
target_minor_layer
required_level
current_level
required_cultivation
current_cultivation
required_materials
current_materials
readiness_percent
is_eligible
blockers
```

典型 blocker id：

```text
level_not_maximum
cultivation_insufficient
material_insufficient
no_next_layer
invalid_state
invalid_config
```

Evaluation：

- 不修改 CharacterState；
- 不修改 ResourceWallet；
- 不修改 Session；
- 不访问 UI；
- 不消耗 RNG；
- 同输入得到同输出。

---

## 14. Breakthrough Transaction

正式突破 mutation gateway 应执行：

```text
Evaluate
→ Build complete plan
→ Validate resulting state
→ Validate required resource spend
→ Commit
```

### 14.1 原子性

一次突破必须：

**全部成功，或完全不修改长期状态。**

禁止出现：

- 修为已经扣除但 layer 未推进；
- layer 已推进但 Boss Core 未扣；
- Core 已扣但 level 未重置；
- global_layer 与 major_realm / minor_layer 不一致。

大境界突破必须把 CharacterState + ResourceWallet material spend 作为同一 transaction 处理，并具备 rollback / commit validation。

### 14.2 Eligibility failure

正常玩法条件不足属于 gameplay rejection：

- 不修改任何长期状态；
- 不进入 Session technical stop；
- 返回明确 blocker / error；
- UI 继续正常运行。

### 14.3 Internal commit failure

如果已经通过 eligibility，但发生配置失配、mutation mismatch、rollback 失败等内部一致性错误：

- 不允许继续创建下一 encounter；
- Session 进入明确的 M5 technical stop；
- 保留已完成的此前 battle reward / stage progression；
- 突破 transaction 自身必须回滚到提交前状态；
- UI 显示中文技术错误。

可选突破失败不得反向撤销一个已经合法完成的 battle reward / stage clear。

---

## 15. CharacterState mutation boundary

现有 `CharacterState.apply_layer_breakthrough(...)` 可以作为底层 mutation primitive，但不能成为 UI 直接调用入口。

正式 UI / Main 不得自行：

- 扣 cultivation；
- 扣 Boss Core；
- `global_layer += 1`；
- 重置 level；
- 重置 current_exp。

这些必须通过正式 Breakthrough transaction service。

如果现有 `apply_layer_breakthrough()` 不能支持完整 commit validation / rollback，需要在 M5 中收紧其契约，但不得删除“突破保留 permanent foundation”的既有设计。

---

## 16. Pending Breakthrough Request

### 16.1 无 active battle

如果当前不存在 active CombatEngine 且 Session 处于允许创建下一 encounter 的安全状态，玩家发起且当前 eligible 的突破可以直接执行。

### 16.2 active battle

active battle 中点击突破：

```text
register pending breakthrough intent
```

不得立即修改长期状态。

Pending request：

- 只表示玩家意图；
- 重复点击幂等，只保留一个 pending request；
- 不保存“已经通过资格”的陈旧结果；
- 真正提交前必须重新 Evaluate；
- 当前 battle snapshot 不变。

如果点击时尚未 eligible，正式 UI 不登记 pending request，而是展示 blocker。

### 16.3 技术停止

如果当前 encounter 进入 technical stop，则不得偷偷执行 pending breakthrough。

pending request 必须保持可诊断或显式取消，由技术停止恢复策略处理；M5 不允许通过突破绕过 technical stop。

---

## 17. Session 安全边界与顺序

M5 不改写 M4 已批准的 victory reward 顺序。

Victory 仍然先完成：

```text
CombatEngine finished
↓
battle_finished
↓
M4 Reward Settlement（M5 可扩展其中的 Boss Core deterministic material grant）
↓
Stage Clear / Progression
↓
intermission
```

Defeat 继续按 M2 进入 revive / fallback 规则。

**Pending breakthrough 的提交点冻结为：下一 encounter preflight 之前的最后一个长期状态安全边界。**

也就是：

```text
上一 encounter 的 battle result / reward / stage progression 全部完成
↓
intermission / revive 等当前规定流程完成
↓
如果存在 pending breakthrough：重新 Evaluate + Breakthrough Transaction
↓
下一 encounter preflight
↓
StatCalculator
↓
新的 CombatState snapshot
```

这样保证：

1. 当前 battle 永远使用旧快照；
2. 已完成的 reward / stage clear 不被可选突破反向回滚；
3. 突破后的第一个 encounter 一定读取新 global layer；
4. large delta 一次跨多个 phase 时仍不能跳过 pending breakthrough boundary；
5. 10 / 30 / 60 FPS 不改变突破时机与结果。

---

## 18. M5 Session Events

至少新增稳定 Session / application event：

```text
breakthrough_requested
breakthrough_succeeded
breakthrough_rejected
```

`breakthrough_succeeded` payload 至少包含：

```text
kind
source_global_layer
target_global_layer
source_major_realm
source_minor_layer
target_major_realm
target_minor_layer
cultivation_spent
cultivation_after
materials_spent
readiness_before
```

Boss Core 作为 Reward Settlement 的材料 grant，应通过既有 `reward_settled` snapshot / material detail 暴露，不另外制造依赖 UI 的奖励逻辑。

UI 只消费稳定状态 / event，不通过动画或按钮 signal 直接改 CharacterState。

---

## 19. Main UI

M5 Main UI 至少展示：

```text
当前境界：凡体境 · 一层
角色等级：Lv.100 / 100
修为：25,000 / 25,000
突破准备度：100%
突破按钮
```

大境界时额外展示：

```text
Boss Core：1 / 1
```

UI 必须展示明确条件：

- 等级是否满足；
- 修为 current / required；
- 每种 required material current / required；
- readiness；
- blocker 中文说明。

### 19.1 active battle 交互

active battle 中 eligible 时点击：

```text
已准备突破，将在本场结束后的安全边界执行
```

当前 battle UI 不假装境界已经改变。

### 19.2 成功反馈

示例：

```text
突破成功：凡体境一层 → 凡体境二层
消耗修为：25,000
剩余修为：15,000
```

大境界额外显示消耗 Core。

### 19.3 Alpha cap

筑基九层显示：

```text
当前 Alpha 境界上限
```

不显示可用突破按钮。

---

## 20. 大境界功能解锁边界

GDD 已定义：

| 境界 | 未来解锁 |
|---|---|
| 凡体境 | 装备、自动战斗 |
| 炼体境 | 槽位强化、自动分解 |
| 聚气境 | 职业专精预览、第二技能槽 |
| 筑基境 | 传奇规则词条、套装预览 |

M5 只负责“角色已经达到该境界”的正式状态与 UI feedback。

M5 **不实现** 上表中尚未存在的后续系统。

可以产生 `major_realm_changed` / unlock information，供未来里程碑读取；不得为了让突破“看起来更完整”把装备强化、自动分解、第二技能、传奇词条、套装一起塞入 M5。

---

## 21. Debug / 开发验证

继续使用正式长线数值，不压缩成长曲线。

M5 Debug 至少支持快速构造：

- global layer
- Character Lv.100 / 任意合法 level
- current EXP
- Cultivation
- Boss Core material count
- 指定 Stage / first progression clear 验证环境

Debug 构造不得：

- 修改 production Balance；
- 消耗 live Combat / Session / Loot RNG；
- 绕过正式 BreakthroughService 来验证 production breakthrough；
- 在 active battle 中直接改写当前 CombatState。

现有 DebugCharacterBuilder 的 layer derive 逻辑应迁移 / 复用 M5 正式共享 Realm resolver，避免 production 与 Debug 两套映射。

---

## 22. 数据驱动要求

M5 新增 / 调整的数据必须保持配置化。

至少数据化：

- major realm 顺序与中文名
- minor layer count
- 小层修为需求参数
- 大境界修为需求
- required Boss Core resource id / amount
- Boss Core resource 中文名
- Stage first progression clear material reward

禁止：

```text
if stage == 10: give body_refinement_core
if major_realm == "mortal_body": consume hard-coded material
```

运行时必须通过 Stage / Progression / Resource definition 数据读取。

当前 `progression.json` 的大境界 requirement 可以在 M5-01 升级为结构化 schema，但不得保留两个互相可能漂移的正式 requirement 真相源。

---

## 23. RNG 与确定性

M5 Breakthrough / Readiness / Boss Core grant 全部 0 RNG。

不得：

- 为突破成功率创建 RNG；
- 为 Boss Core grant roll RNG；
- 为 resource instance id 消耗 RNG；
- 因 M5 material grant 改变 M3 Loot RNG 调用次数；
- 因 pending breakthrough 改变 current Combat RNG。

同初始 CharacterState、ResourceWallet、Session seed、用户输入序列下：

- 10 / 30 / 60 FPS；
- large delta；
- 同 seed replay；

必须得到一致的：

- battle result；
- reward settlement；
- Boss Core count；
- breakthrough event sequence；
- resulting CharacterState；
- next encounter CombatState snapshot。

---

## 24. M5 推荐实施拆分

### M5-01 — Realm / Breakthrough Data Contract

- 共享 Realm / Global Layer resolver
- Progression breakthrough schema
- Boss Core resource definitions
- Stage first-clear material reward schema
- validator
- ProgressionMath / repository compatibility

重点：先冻结数据契约，不接 UI。

### M5-02 — Minor Layer Breakthrough

- Evaluation / blockers
- Readiness（Level + Cultivation）
- Breakthrough transaction
- Cultivation spend
- excess preservation
- Lv.1 / EXP reset
- foundation / profession / equipment preservation
- minor layer / global layer consistency

### M5-03 — Boss Core Reward + ResourceWallet Materials

- stackable materials
- Stage 10 / 20 / 30 Core mapping
- first progression clear deterministic grant
- repeat Boss no Core
- Reward Settlement material atomicity
- Reward 0 RNG / M3 Loot isolation

### M5-04 — Major Realm Breakthrough

- layer 9 → next realm layer 1
- major requirement
- Boss Core blocker
- Readiness（Level + Cultivation + Materials）
- Cultivation + Core atomic spend
- Alpha realm cap

### M5-05 — Session Boundary Integration

- pending request
- repeated click idempotency
- no active battle immediate safe commit
- active battle defer
- pre-next-encounter commit boundary
- technical-stop behavior
- next encounter snapshot
- large-delta / FPS regression

### M5-06 — Main UI + Debug

- Realm / Layer / Cultivation / Core / Readiness display
- blocker display
- breakthrough action
- pending feedback
- success feedback
- Alpha cap display
- Debug layer / cultivation / material controls

### M5-07 — Finalization

- 完整 M5 acceptance
- M4 Reward regression
- M3 Loot RNG isolation
- M2 Session / fallback / revive regression
- 10 / 30 / 60 FPS
- same-seed replay
- large-delta
- Main production smoke
- docs / status / issue closeout

---

## 25. M5 验收重点

Finalization 至少覆盖：

1. 凡体一层 Lv.99 即使修为足够也不能突破。
2. Lv.100 但修为不足不能小层突破。
3. 小层条件满足时 deterministic 成功。
4. 小层突破消费精确 requirement，超额修为保留。
5. 小层突破后 Lv.1 / current_exp = 0。
6. foundation 三项突破前后完全一致。
7. profession active / progression 完全保留。
8. equipment / loadout 所有权完全保留。
9. global_layer / major_realm / minor_layer 始终由同一映射保持一致。
10. Stage progression 不因突破重置。
11. Stage 10 Boss first progression clear 固定获得正确 Core ×1。
12. Stage 10 Boss 重复 victory 不再获得 Core。
13. Stage 20 / 30 使用各自正确 Core。
14. Core grant 不消耗 Loot / Combat / Session RNG。
15. Core grant 与 M4 Reward Settlement 原子提交。
16. Core grant failure 不留下部分 Character / Gold / Profession reward。
17. 大境界 Lv.100 + 修为足够但缺 Core 时不能突破。
18. 有 Core 但修为不足不能突破。
19. 大境界全部条件满足时 readiness = 100。
20. 大境界成功同时精确消费修为 + Core ×1。
21. 大境界失败不消费任何资源。
22. 筑基九层正确返回 Alpha cap，不存在伪造下一层。
23. active battle 点击突破不改变当前 CombatState / result。
24. pending request 重复点击幂等。
25. pending request 在 commit 前重新 Evaluate。
26. 突破只在上一 encounter 完成全部 result / reward / progression 后提交。
27. 突破后的第一个 encounter 使用新 global layer 的 EXP / Stat snapshot。
28. large delta 不能越过 pending breakthrough boundary 先创建旧状态下一场。
29. 10 / 30 / 60 FPS breakthrough / reward / event sequence 一致。
30. same-seed combat 与 M3 Loot 序列在加入 M5 后保持既有确定性。
31. gameplay eligibility rejection 不进入 technical stop。
32. internal breakthrough commit mismatch 不创建下一 encounter，并保留此前已合法完成的 battle reward / stage progression。
33. Main UI 显示 current / required / blockers / readiness / pending / success。
34. Debug 可直接构造高层状态，不压缩正式 Balance。
35. Main production smoke PASS。

---

## 26. M5 完成定义

只有以下闭环全部成立，M5 才可标记 Completed：

```text
战斗 / M4 成长
→ Lv.100 + Cultivation
→ Breakthrough Evaluation
→ 玩家主动突破
→ 小层消费修为 / 大境界消费修为 + Core
→ CharacterState 原子推进 global layer
→ Lv.1 / EXP reset，永久成长保留
→ 下一 encounter 使用新层状态
```

并且：

```text
关键 Boss first progression clear
→ deterministic Boss Core grant
→ ResourceWallet material ownership
→ 大境界突破消费
```

在 M5-07 Finalization 通过前，不得因为“小层突破能点了”或“Core 能显示了”提前宣称 M5 完成。
