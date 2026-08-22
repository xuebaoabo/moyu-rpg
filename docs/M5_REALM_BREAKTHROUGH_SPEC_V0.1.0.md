# 《摸鱼修炼录》M5 境界突破与突破材料闭环规格

**版本：v0.1.0**  
**状态：Design Review Approved / Final**  
**日期：2026-08-22**  
**技术基线：Godot 4.7.x + GDScript**  
**前置里程碑：M0～M4 Completed；M2 Frozen；M3 / M4 Approved / merged**

---

## 1. M5 目标

M5 在 M4 已完成的战斗奖励与角色成长闭环之上，建立 Alpha v0.1 第一版正式境界突破闭环：

**战斗成长 → 当前境界层 Lv.100 → 修为达到要求 → 玩家主动发起突破 → 消耗突破资源 → 境界层推进 → Lv.1 / 当前层经验重置 → 永久根基保留 → 下一 encounter 使用新的 global layer。**

大境界突破额外接入：

**关键 Boss 首次正式通关 → 固定 Boss Core → 大境界突破消费 Boss Core。**

M5 为 M4 已能持续累积的 Character EXP / Cultivation 提供正式成长出口，不顺带实现各大境界后续解锁的装备强化、自动分解、第二技能、传奇规则词条等系统。

---

## 2. 核心原则

### 2.1 CombatEngine 边界不变

CombatEngine 继续只负责单场战斗，不读取或修改 global layer、major realm、minor layer、Cultivation requirement、Boss Core、Breakthrough Readiness 或 pending breakthrough request，不执行突破，也不因为突破新增 RNG。

### 2.2 玩家主动突破

M5 不自动突破。达到全部条件只表示“可以突破”，玩家必须显式发起突破请求。

Alpha v0.1 继续遵守 D-005：小层突破与大境界突破均为确定性成功，不使用纯 RNG 失败。

### 2.3 当前 CombatState 永不被反向修改

active battle 中发起突破时：

- 当前 CombatState / CombatResult 不改变；
- 当前 encounter 按旧境界快照完成；
- 只登记 pending breakthrough intent；
- 真正提交前重新 Evaluate；
- 下一 encounter 才读取突破后的 CharacterState。

### 2.4 正式长线节奏不为测试压缩

继续遵守 D-011。M5 不降低正式 Lv.1～100、Cultivation 或大境界需求来方便测试；高层境界、Lv.100、Boss Core 与边界条件通过 Debug 构造。

---

## 3. M5 正式范围

### 3.1 包含

- global layer / major realm / minor layer 正式生产映射与校验
- 小层突破
- 大境界突破
- 突破资格查询 / blocker
- 突破修为需求与消费
- 超额修为保留
- 突破后 Lv.1 / current EXP = 0
- permanent foundation / Profession / Equipment / Stage progression 保留
- Boss Core stackable progression material
- 关键 Boss first progression clear 固定 Boss Core
- 重复 Boss 不重复发 Boss Core
- Boss Core 大境界突破消费
- ResourceWallet stackable materials 与原子 resource delta
- Derived Breakthrough Readiness
- pending breakthrough intent
- next-encounter boundary breakthrough commit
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
- 独立持久化“突破准备度资源”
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

必须提供共享、纯数据驱动的 Realm / Layer resolver，根据 `progression.json` 中：

- `state_defaults.global_layer`
- `state_defaults.minor_layer`
- `cultivation.minor_layer_count`
- `major_realms[]`

解析任意合法 global layer 对应的 major realm / minor layer、全局上下界与 next global layer。

Production 与 Debug 必须复用同一 resolver。禁止各处分别手写 `global_layer += 1`、`minor_layer += 1`、realm if/else 后期待三者自然一致。

### 4.2 Alpha 境界内容上限

Alpha v0.1 当前配置 4 个大境界，每个 9 层：

1. 凡体境
2. 炼体境
3. 聚气境
4. 筑基境

筑基九层为当前 Alpha 境界内容上限。到达最后一个已配置 global layer 后：

- 不存在下一突破；
- UI 显示“当前 Alpha 境界上限”；
- 不伪造下一境界；
- 不消耗修为或材料。

数据结构必须允许未来仅通过数据追加更高大境界。

---

## 5. 小层突破

定义：同一 major realm 内 `minor_layer 1～8 → minor_layer + 1`。

正式条件：

```text
current_level == character_level.maximum   # Alpha = 100
AND
cultivation >= ProgressionMath.cultivation_required(source_minor_layer)
```

Balance v0.1.1 当前需求：

```text
round(25,000 × 1.55^(n - 1))
```

小层突破不需要 Boss Core，确定成功，0 RNG。

---

## 6. 大境界突破

定义：当前 major realm 九层 → 下一 major realm 一层。

Alpha 当前三次大境界突破：

```text
凡体九层 → 炼体一层
炼体九层 → 聚气一层
聚气九层 → 筑基一层
```

正式显式条件：

```text
current_level == character_level.maximum   # Alpha = 100
AND
cultivation >= MajorBreakthroughCultivation(source_major_realm)
AND
all required materials are sufficient
```

Balance v0.1.1 当前修为需求：

| 突破 | 修为需求 |
|---|---:|
| 凡体九层 → 炼体一层 | 1,250,000 |
| 炼体九层 → 聚气一层 | 2,875,000 |
| 聚气九层 → 筑基一层 | 6,612,500 |

`is_eligible` 以全部显式条件为权威。Derived Readiness 是同一条件集合的摘要，必须满足：

```text
is_eligible == true  <=>  readiness_percent == 100
```

Readiness 不是额外第四个门槛。

大境界突破确定成功，0 RNG。

---

## 7. 突破资源必须消费

突破所需修为是实际消费，不只是资格门槛。

成功后：

```text
cultivation_after = cultivation_before - required_cultivation
```

超额修为保留。例如当前修为 40,000，一层 → 二层需求 25,000，成功后修为为 15,000。

大境界成功时同时消费：

```text
required_cultivation
+
required Boss Core / materials
```

二者必须在同一 Breakthrough transaction 内原子提交。

---

## 8. 突破后的长期状态

成功突破后：

```text
global_layer = next_global_layer
major_realm = resolver(next_global_layer).major_realm
minor_layer = resolver(next_global_layer).minor_layer
level = character_level.minimum             # Alpha = 1
current_exp = 0
cultivation = cultivation_before - required_cultivation
```

必须保持：

- foundation_hp / foundation_atk / foundation_def
- active profession
- 每个 profession progression
- equipped items / Equipment inventory / Loadout
- slot enhancement levels
- Gold
- 未被本次突破消费的其他 materials
- Session highest cleared / highest stable normal / progression state

突破不是 Prestige 清档。

---

## 9. Boss Core

Boss Core 是 **stackable progression material**，不是 EquipmentInstance，也不是 M3 Equipment Loot。

约束：

- 非装备、无随机词条；
- 不进入 LootGenerator / EquipmentInventory；
- 不消耗 Combat / Session / Loot RNG；
- 数量为非负整数；
- resource id 与中文显示名数据定义。

### 9.1 Alpha 首轮映射

| First progression clear Boss | 固定材料 | 用途 |
|---|---|---|
| Stage 10 Boss | `body_refinement_core` ×1 | 凡体九层 → 炼体一层 |
| Stage 20 Boss | `qi_gathering_core` ×1 | 炼体九层 → 聚气一层 |
| Stage 30 Boss | `foundation_establishment_core` ×1 | 聚气九层 → 筑基一层 |

Stage / Core 关系必须存在于正式数据，不允许在代码里用 Stage if/else 决定。

Stage 40 / 50 Boss 在 M5 不新增大境界 Core 用途。

### 9.2 获取条件

只在既有 M4 定义的 Boss first progression clear 发放：

```text
enemy_type_id == boss
AND
first_progression_clear == true
```

重复刷取已正式通关 Boss：Boss Core +0。

M5 不增加第二套 Boss 首杀历史系统。

---

## 10. Boss Core 与 M4 Reward Settlement

Boss Core 属于确定性 victory progression reward。

关键 Boss first progression clear 的 Core 必须与同场 Character EXP / Cultivation / Gold / Profession EXP 一起经过既有：

```text
preflight → plan → validation → commit
```

并保持 M4 原子性：Core grant 失败不能留下“Character 已成长、Gold 已增加、Core 未增加”等半提交。

Reward Settlement failure 继续进入 M4 technical stop，不推进 Stage，不留下本场部分长期奖励。

Boss Core grant 0 RNG，M3 Equipment Loot 链完全独立。

**Boss Core 的获得属于 M4 Reward Settlement 的 M5 扩展；境界突破本身不是 Victory Reward Settlement 的一部分。**

---

## 11. ResourceWallet 扩展与原子资源提交

继续遵守 D-022：玩家经济 / stackable resources 不并入 CharacterState。

M5 在现有 `ResourceWallet.gold` 之外增加通用 materials 能力，至少支持 Boss Core。

基础查询 / 单项能力可以包括：

```text
get_gold()
get_material(resource_id)
can_add_material(resource_id, amount)
add_material(resource_id, amount)
can_spend_material(resource_id, amount)
spend_material(resource_id, amount)
materials_snapshot()
to_dictionary()
```

但**跨系统正式事务不得依赖多个顺序执行的 add/spend 调用来模拟原子性**。

ResourceWallet 必须新增一个 all-or-nothing resource delta gateway，等价能力例如：

```text
can_apply_delta(delta)
apply_delta(delta)
```

其中 delta 能同时表达 Gold 与多种 materials 的正负变化，例如：

```text
{
  gold: +220,
  materials: {
    body_refinement_core: +1
  }
}
```

或大境界消费：

```text
{
  gold: 0,
  materials: {
    body_refinement_core: -1
  }
}
```

`apply_delta()` 自身必须保证：

- 全部合法才提交；
- 任一余额不足、非法 resource id、整数 overflow / underflow 时整个 Wallet 不变；
- materials 余额不得小于 0；
- query / preview 不修改状态；
- `to_dictionary()` 返回 Gold + materials 的稳定 deep snapshot。

M4 Reward Settlement 在 M5-03 后应以一次 Wallet delta 同时提交 Gold + Boss Core，而不是 `add_gold()` 成功后再尝试 `add_material()`。

M5 不借此实现商店、Equipment Essence 或其他新经济系统。

---

## 12. Breakthrough Readiness

Readiness 是 **derived view**，不是持久化资源。不得在 CharacterState / ResourceWallet 保存、积累或消费独立 `breakthrough_readiness`。

组成：

```text
level_ratio = clamp(current_level / required_level, 0, 1)
cultivation_ratio = clamp(current_cultivation / required_cultivation, 0, 1)
material_ratio = clamp(current_amount / required_amount, 0, 1)   # 每个 required material
```

对当前突破所有 required components 等权算术平均：

```text
readiness = floor(100 × average(required_component_ratios))
```

因此：

- 小层通常由 Level + Cultivation 组成；
- 大境界由 Level + Cultivation + Required Materials 组成；
- 范围 0～100；
- 只有全部 component 达到 1.0 时 readiness 才是 100；
- UI 必须同时展示具体 blocker，不能只给百分比。

---

## 13. Breakthrough Evaluation

M5 提供纯查询 / preview，根据 CharacterState + ResourceWallet + Progression data 生成：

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

典型 blocker：

```text
level_not_maximum
cultivation_insufficient
material_insufficient
no_next_layer
invalid_state
invalid_config
```

Evaluation 不修改任何长期状态、不访问 UI、不消耗 RNG，同输入必须同输出。

---

## 14. Breakthrough Transaction

正式 mutation gateway：

```text
Evaluate
→ Build complete plan
→ Validate resulting CharacterState
→ Validate Wallet delta
→ Commit
→ Validate committed result
```

### 14.1 原子性

一次突破必须全部成功，或突破事务自身完全不修改长期状态。

禁止出现：

- 修为已扣但 layer 未推进；
- layer 已推进但 Core 未扣；
- Core 已扣但 level 未重置；
- global_layer 与 major_realm / minor_layer 不一致。

大境界必须把 CharacterState mutation + Wallet material spend 作为一个 Breakthrough transaction。推荐提交顺序是：

1. preflight / preview 全部通过；
2. snapshot CharacterState；
3. 提交并验证 CharacterState breakthrough plan；
4. 用 Wallet `apply_delta()` 原子提交 material spend；
5. Wallet 若失败则恢复 CharacterState snapshot；
6. 最终再次验证 CharacterState + Wallet 与 plan 一致。

Wallet `apply_delta()` 失败自身不得留下部分 Wallet 变化。

### 14.2 Eligibility failure

正常条件不足属于 gameplay rejection：不修改状态、不 technical stop，返回明确 blocker / error。

### 14.3 Internal commit failure

已经通过 eligibility 后若发生配置失配、mutation mismatch、rollback 失败等内部一致性错误：

- 不允许创建下一 encounter；
- Session 进入明确 M5 technical stop；
- 保留此前已合法完成的 battle reward / stage progression；
- Breakthrough transaction 自身回滚到提交前；
- UI 显示中文技术错误。

可选突破失败不得反向撤销已经合法完成的 battle reward / stage clear。

---

## 15. CharacterState mutation boundary

现有 `CharacterState.apply_layer_breakthrough(...)` 可以继续作为底层 primitive，但不能成为 UI / Main 直接入口。

正式 UI / Main 不得自行扣 cultivation、扣 Boss Core、递增 global layer 或重置 level / current_exp；这些必须通过 Breakthrough transaction service。

BreakthroughService 必须只允许 **exact next global layer**，不得借现有 primitive 支持跳过多个境界层。

如果现有 primitive 不能满足 commit validation / rollback，可在 M5 收紧其契约，但不得破坏“突破保留 permanent foundation”的既有规则。

---

## 16. Pending Breakthrough Intent

### 16.1 无 active battle

当前不存在 active CombatEngine、Session 不在 technical stop、且不处于一次正在执行的 `advance()` 内时，eligible 突破可以在安全状态直接执行。

idle / intermission / revive 均可作为无 active CombatState 的玩家操作窗口；成功后下一 encounter 读取新状态。

### 16.2 active battle

active battle 中 eligible 时点击：登记 pending breakthrough intent，不立即修改长期状态。

Pending：

- 只表示玩家意图；
- 重复点击幂等，只保留一个；
- 不保存陈旧 Evaluation 作为最终资格；
- 真正提交前必须重新 Evaluate；
- 当前 battle snapshot 不变。

点击时尚未 eligible，则不登记 pending，仅返回 blocker。

### 16.3 technical stop

technical stop 时不得偷偷执行 pending breakthrough。Pending 保持可诊断或由明确恢复 / 取消流程处理；M5 不允许通过突破绕过 technical stop。

---

## 17. Session 安全边界与固定顺序

M5 不改写 M4 victory reward 顺序：

```text
CombatEngine finished
↓
battle_finished
↓
M4 Reward Settlement（M5-03 可增加 deterministic Boss Core grant）
↓
Stage Clear / Progression
↓
intermission
```

Defeat 继续按 M2 revive / fallback。

Pending breakthrough 的正式提交点是：**下一 encounter preflight 之前的最后一个长期状态安全边界。**

为适配现有 BattleSessionController，定时阶段结束后的固定顺序冻结为：

```text
intermission / revive timer 完成
↓
如果有 pending breakthrough：重新 Evaluate + Breakthrough Transaction
↓
应用既有 next-encounter Session boundary
  - scheduled stage
  - boss fallback
  - continue challenge
↓
下一 encounter preflight
↓
StatCalculator
↓
新的 CombatState snapshot
```

即 M5 的 pending breakthrough 处理应位于现有 `_apply_next_encounter_boundary()` **之前**，而不是在 preflight 后补做。

这样保证：

1. 当前 battle 永远使用旧快照；
2. 已完成 reward / stage clear 不被可选突破回滚；
3. 突破失败时不先篡改下一场 Stage identity；
4. 突破后的第一个 encounter 一定读取新 global layer；
5. large delta 不能跨过 pending boundary 先创建旧状态下一场；
6. 10 / 30 / 60 FPS 不改变突破时机与结果。

如果突破已合法成功，而随后既有 Stage boundary / preflight 因独立技术问题失败，不反向回滚已经完成的合法突破。

---

## 18. M5 Events

至少新增稳定 Session / application event：

```text
breakthrough_requested
breakthrough_succeeded
breakthrough_rejected
```

`breakthrough_succeeded` 至少包含：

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

Boss Core grant 通过既有 `reward_settled` snapshot 增加 material detail 暴露，不制造 UI 专属奖励逻辑。

UI 只消费稳定状态 / event，不直接修改 CharacterState。

---

## 19. Main UI

至少展示：

```text
当前境界：凡体境 · 一层
角色等级：Lv.100 / 100
修为：25,000 / 25,000
突破准备度：100%
突破按钮
```

大境界额外展示每种 required material，例如：

```text
炼体核心：1 / 1
```

UI 必须明确显示等级、修为、materials、readiness、blocker 中文说明。

active battle 中 eligible 点击后显示“已准备突破，将在本场结束后的安全边界执行”，当前 battle UI 不假装境界已改变。

成功反馈示例：

```text
突破成功：凡体境一层 → 凡体境二层
消耗修为：25,000
剩余修为：15,000
```

筑基九层显示“当前 Alpha 境界上限”，不显示可用突破按钮。

---

## 20. 大境界功能解锁边界

GDD 当前定义：

| 境界 | 后续系统 |
|---|---|
| 凡体境 | 装备、自动战斗 |
| 炼体境 | 槽位强化、自动分解 |
| 聚气境 | 职业专精预览、第二技能槽 |
| 筑基境 | 传奇规则词条、套装预览 |

M5 只负责角色正式达到新境界及对应 feedback / unlock information，**不实现**上表尚未存在的后续系统。

---

## 21. Debug / 开发验证

正式长线数值不压缩。

M5 Debug 至少能快速构造：

- global layer
- 任意合法 Character level / Lv.100
- current EXP
- Cultivation
- Boss Core material count
- 指定 Stage / first progression clear 验证环境

Debug 不修改 production Balance，不消耗 live Combat / Session / Loot RNG，不绕过正式 BreakthroughService 验证 production breakthrough，不在 active battle 中直接改 CombatState。

现有 DebugCharacterBuilder 的 layer derive 逻辑必须迁移 / 复用正式共享 Realm resolver。

---

## 22. 数据驱动

至少数据化：

- major realm 顺序与中文名
- minor layer count
- 小层修为需求参数
- 大境界修为需求
- required Boss Core resource id / amount
- progression resource 中文名
- Stage first progression clear material reward

禁止：

```text
if stage == 10: give body_refinement_core
if major_realm == "mortal_body": consume hard-coded material
```

当前 `progression.json` 的 major breakthrough requirement 可在 M5-01 升级为结构化 schema，但不得留下两个会漂移的正式 requirement 真相源。

---

## 23. RNG 与确定性

M5 Breakthrough / Readiness / Boss Core grant 全部 0 RNG。

不得为突破、Core grant、resource id 消耗 RNG；不得因 material grant 改变 M3 Loot RNG 调用次数；不得因 pending breakthrough 改变当前 Combat RNG。

同初始 CharacterState、ResourceWallet、Session seed、用户输入序列下，10 / 30 / 60 FPS、large delta、same-seed replay 必须得到一致的：

- battle result
- reward settlement
- Boss Core count
- breakthrough event sequence
- resulting CharacterState
- next encounter CombatState snapshot

---

## 24. 实施拆分

### M5-01 — Realm / Breakthrough Data Contract

- 共享 Realm / Global Layer resolver
- Progression breakthrough schema
- progression resource / Boss Core definitions
- Stage first-clear material reward schema
- validator
- ProgressionMath / repository compatibility

先冻结数据契约，不接 UI。

### M5-02 — Minor Layer Breakthrough

- Evaluation / blockers
- Readiness（Level + Cultivation）
- Breakthrough transaction
- Cultivation spend / excess preservation
- Lv.1 / EXP reset
- foundation / profession / equipment preservation
- exact next layer / mapping consistency

### M5-03 — Boss Core Reward + ResourceWallet Materials

- stackable materials
- atomic Wallet resource delta
- Stage 10 / 20 / 30 data-driven Core mapping
- first progression clear deterministic grant
- repeat Boss no Core
- Reward Settlement Gold + Core atomicity
- Reward 0 RNG / M3 Loot isolation

### M5-04 — Major Realm Breakthrough

- layer 9 → next realm layer 1
- major requirement
- Boss Core blocker
- Readiness（Level + Cultivation + Materials）
- CharacterState + Wallet material spend transaction
- rollback / commit validation
- Alpha realm cap

### M5-05 — Session Boundary Integration

- pending intent
- repeated click idempotency
- no active battle immediate safe commit
- active battle defer
- pending breakthrough before existing next-encounter boundary
- technical-stop behavior
- next encounter snapshot
- large-delta / FPS regression

### M5-06 — Main UI + Debug

- Realm / Layer / Cultivation / Core / Readiness
- blockers / action / pending / success / cap feedback
- Debug layer / cultivation / material controls

### M5-07 — Finalization

- 完整 M5 acceptance
- M4 Reward regression
- M3 Loot RNG isolation
- M2 Session / fallback / revive / continue challenge regression
- 10 / 30 / 60 FPS
- same-seed replay
- large-delta
- Main production smoke
- docs / status / issue closeout

---

## 25. M5 验收重点

Finalization 至少覆盖：

1. Lv.99 即使修为足够也不能突破。
2. Lv.100 但修为不足不能小层突破。
3. 小层条件满足 deterministic 成功。
4. 小层精确消费 requirement，超额修为保留。
5. 小层后 Lv.1 / current_exp = 0。
6. foundation 三项完全保留。
7. active profession / profession progression 完全保留。
8. equipment / loadout 所有权完全保留。
9. global_layer / major_realm / minor_layer 始终一致。
10. Stage progression 不因突破重置。
11. Stage 10 Boss first progression clear 获得正确 Core ×1。
12. Stage 10 Boss repeat victory 不再获得 Core。
13. Stage 20 / 30 使用正确 Core。
14. Core grant 0 Combat / Session / Loot RNG。
15. Core grant 与 M4 Reward Settlement 原子提交。
16. 注入 Wallet material commit failure 时，Character / Profession / Gold / Core 均不留下本场部分 reward。
17. Wallet `apply_delta()` 中任一资源非法时整个 Wallet snapshot 不变。
18. 大境界 Lv.100 + 修为足但缺 Core 不能突破。
19. 有 Core 但修为不足不能突破。
20. 大境界全部显式条件满足 iff readiness = 100。
21. 大境界成功同时精确消费修为 + Core ×1。
22. 大境界 material spend commit failure 时 CharacterState 回滚、Wallet 不变。
23. 大境界 gameplay rejection 不消费任何资源。
24. 筑基九层返回 Alpha cap。
25. active battle 点击不改变当前 CombatState / result。
26. pending intent 重复点击幂等。
27. pending 提交前重新 Evaluate。
28. 突破只在上一 encounter result / reward / stage progression 完成后提交。
29. timer 完成后 pending breakthrough 先于既有 scheduled/fallback/continue-challenge boundary 处理。
30. 突破后的第一个 encounter 使用新 global layer。
31. large delta 不能越过 pending boundary 创建旧状态下一场。
32. 10 / 30 / 60 FPS breakthrough / reward / event sequence 一致。
33. same-seed combat 与 M3 Loot 序列保持既有确定性。
34. gameplay eligibility rejection 不 technical stop。
35. internal breakthrough commit mismatch 不创建下一 encounter，并保留此前合法 battle reward / stage progression。
36. Main UI 显示 current / required / blockers / readiness / pending / success。
37. Debug 可直接构造高层状态，不压缩正式 Balance。
38. Main production smoke PASS。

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