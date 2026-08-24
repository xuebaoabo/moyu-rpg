# 《摸鱼修炼录》M8 挂机控制与办公模式闭环规格

**版本：v0.1.0**

**状态：Design Review Approved / Final**

**日期：2026-08-23**

**技术基线：Godot 4.7.x + GDScript**

**前置里程碑：M0～M7 Completed / Approved / merged**

**跟踪：GitHub Issue #9 `M8: 挂机控制与办公模式闭环`**

**实现状态：M8-00～M8-07 Completed / Approved；M8-06A Completed / Approved；M8-06B Completed / Approved；M8 overall Completed / Approved；M9 Not Started**

---

## 1. M8 目标

M8 同时解决两个 Alpha 核心体验问题：

1. 在线自动推进在普通关 / Elite 数值不足时可能长期形成“失败 → 复活 → 再挑战同一关 → 再失败”，玩家在线挂机反而长期没有成长收益；
2. 项目已经具备 FPS-independent Combat / Session 基础，但尚未完成正式办公模式、低帧率与静态显示闭环。

M8 正式主题：**挂机控制与办公模式闭环**。

目标闭环：

`正常自动推进 → 遇到当前不想 / 暂时无法继续推进的关卡 → 玩家选择已通关 Normal Stage → 在线稳定挂机并获得 repeat-clear Reward / Loot → 可随时继续推进 → 挑战失败时恢复明确的挂机状态 → Save / Load / Offline 保持同一玩家意图 → 办公模式以低干扰方式持续运行。`

M8 优先采用“玩家手动选择已通关关卡挂机”，不把普通 / Elite 扩展为统一 N 连败自动回退系统。

---

## 2. Progression 与 Farming 概念拆分

### 2.1 `highest_cleared_stage`

表示历史上已经正式完成 first progression clear 的最高 Stage。

它是长期推进事实：

- 只能由合法 first progression clear 推进；
- 选择旧关挂机不得降低或改写；
- 重复刷旧关不得产生新的 first clear；
- first-clear reward / Boss Core 等历史语义不得因挂机选择重置。

### 2.2 `highest_stable_normal_stage`

继续表示系统维护的最高已通关 Normal Stage。

用途：

- 没有显式玩家选择时的默认安全挂机关；
- Save v1 / M7 Offline 旧行为的兼容基线；
- Boss fallback 在自动模式下的默认目标。

玩家手动选择挂机关不得修改该字段。

### 2.3 `progression_target_stage`

M8 不新增第二套持久化推进 target。

Alpha v0.1 当前为严格线性 Stage 1～50，因此：

```text
if progression_complete:
    progression_target_stage = none
else:
    progression_target_stage = highest_cleared_stage + 1
```

该值是派生视图，不进入独立 Save truth。

### 2.4 `selected_farming_stage_number`

新增长期玩家选择：

```text
0   = 自动模式，使用 highest_stable_normal_stage
> 0 = 玩家明确选择的已通关 Normal Stage
```

正数选择必须满足：

- StageRepository 中存在；
- `stage_number <= highest_cleared_stage`；
- `enemy_type_id == "normal"`。

M8 V1 不允许选择 Elite 或 Boss 作为手动挂机关。

### 2.5 `online_activity_mode`

新增长期玩家在线意图：

```text
progression
farming
```

- `progression`：下一安全 encounter 应前往 progression target；
- `farming`：下一安全 encounter 应前往 resolved farming stage。

该字段表达玩家意图，不等于当前 CombatState。

### 2.6 `current_stage_number`

M8 起正式收窄其语义：

> `current_stage_number` 只表示当前 Session 当前/下一 encounter 实际使用的 runtime Stage。

它不再作为：

- 主线推进真相；
- 玩家挂机偏好真相；
- Save v2 的长期导航权威。

M8 不要求立刻删除 BattleSessionState 中的该字段；允许保留为 runtime routing 状态。

---

## 3. Resolved Farming Stage

统一 resolver：

```text
if selected_farming_stage_number > 0:
    validate selected Stage exists, is already cleared, and is Normal
    if validation fails:
        return technical / persistence consistency failure
    resolved_farming_stage = selected_farming_stage_number
else if highest_stable_normal_stage > 0:
    validate highest_stable_normal_stage exists, is already cleared, and is Normal
    if validation fails:
        return technical / persistence consistency failure
    resolved_farming_stage = highest_stable_normal_stage
else:
    resolved_farming_stage = none
```

合法新游戏状态：

```text
highest_cleared_stage == 0
highest_stable_normal_stage == 0
selected_farming_stage_number == 0
```

此时没有 resolved farming stage，不能默认解锁或刷取 Stage 1。

`resolved_farming_stage = none` 只允许出现在上述尚未通关任何关卡的状态，且该状态不能进入 farming mode。玩家选择失效、已有 clear 但 stable normal 为 0，或自动 stable normal 本身非法，都属于 Save / runtime 数据一致性问题，不能静默改为任意 Stage。v2 Load / restore 必须按正式 migration / validation 规则处理。

---

## 4. 在线模式与玩家操作

### 4.1 正常自动推进

`online_activity_mode = progression` 时：

- 未完成 progression 时，目标为 `highest_cleared_stage + 1`；
- 合法 first clear 继续按现有规则推进 highest cleared；
- 当前 CombatState 仍使用 encounter-start snapshot；
- active battle 中的外部模式切换不得修改当前场。

### 4.2 前往挂机

玩家只能选择已通关 Normal Stage。

当玩家点击“前往挂机”：

- safe idle / 可立即路由状态：可在下一 encounter 进入 resolved farming stage；
- active battle / 正在 `advance()`：只登记下一 encounter routing intent；
- 当前 CombatState、当前结果、当前 Reward / Loot 不被取消或反向修改；
- large delta 不得跨过该 routing boundary 先创建错误的 progression encounter。

成功切换后：

```text
online_activity_mode = farming
current encounter stage = resolved_farming_stage
```

### 4.3 挂机胜利

已通关旧 Normal Stage 的胜利：

- 正常获得 repeat-clear Character EXP；
- Cultivation；
- Gold；
- encounter-start active Profession EXP；
- 正常 repeat-clear Loot；
- Safe Auto Salvage（若已解锁并开启）；
- 不自动装备；
- 不产生 first progression clear；
- 不推进 `highest_cleared_stage`；
- 不修改 `highest_stable_normal_stage`；
- 不发 Boss Core / first-clear material。

### 4.4 继续推进

产品 UI 统一使用“继续推进”，不再把入口限制为 Boss-only “继续挑战”。

玩家从 farming mode 点击“继续推进”后：

- 保留 `selected_farming_stage_number`，不清除玩家挂机偏好；
- `online_activity_mode` 切换为 progression；
- 下一安全 encounter 前往派生 progression target；
- active battle 时仍按 pending routing boundary 处理。

### 4.5 从 Farming 发起的 Progression Challenge 失败

如果玩家原本处于 farming，并主动点击“继续推进”挑战 progression target：

- 本次挑战使用正常 progression encounter；
- 若挑战成功，继续正常推进；
- 若挑战失败，则在 revive / next-encounter boundary 恢复此前 resolved farming stage；
- 不因该失败进入永久重复挑战循环。

该规则适用于 Normal / Elite / Boss progression target。

它不等于“所有 Normal / Elite 自动失败回退”；只有玩家已经明确处于 farming，并显式发起一次 progression challenge 时才恢复 farming。

### 4.6 自然 Progression Mode 的普通 / Elite 失败

如果玩家一直处于 progression mode，且从未以 farming 状态发起挑战：

- M8 不新增普通 / Elite N 连败自动回退；
- 继续沿用现有 defeat → revive → retry 当前 progression target 语义；
- UI 必须提供明显的“选择已通关普通关挂机”出口，避免玩家不知道如何退出长期 0 收益循环。

---

## 5. Boss Fallback 共存

现有 Boss 连败阈值 fallback 保留，不删除。

### 5.1 自动 fallback 目标

Boss 达到既有 fallback threshold 后：

```text
fallback_stage = resolved_farming_stage
```

其中：

- 有合法显式选择时优先回玩家选择；
- 没有显式选择时仍回 `highest_stable_normal_stage`。

Fallback 应进入明确 farming 状态：

```text
online_activity_mode = farming
```

### 5.2 Boss fallback 后继续推进

玩家点击“继续推进”后挑战 progression target Boss。

如果再次失败：

- 这是从 farming 发起的显式 progression challenge；
- 失败后恢复 resolved farming stage；
- 不要求再次先连续失败 3 次才允许回挂机。

原有“三连败 fallback”仍服务于玩家从自然 progression mode 首次卡 Boss 时的保护。

### 5.3 active Boss battle 中选择挂机

不取消当前 Boss CombatState。

当前 Boss encounter 按既有规则完成；玩家显式“前往挂机”作为下一 encounter routing intent，优先于尚未发生的自动 Boss retry。

---

## 6. RNG 与 Encounter Boundary

M8 Farming routing 本身 0 RNG。

必须保持：

- 选择挂机关不消耗 Session / Combat / Loot RNG；
- pending routing intent 不分配 battle seed；
- 只有通过正式 pre-flight 并真正接受 start attempt 时才继续使用既有 seed allocation；
- 当前 active battle 的 seed / CombatState 不因选择变化；
- farming selection on/off 不允许改变已经生成的当前场 Loot 或 Combat RNG consumption；
- same input + same routing actions + same seed 必须可重放。

M5 pending breakthrough 的 next-encounter 安全边界继续保留。M8 routing 与 breakthrough boundary 必须定义稳定顺序，不能绕过或吞掉已经合法登记的 breakthrough intent。

### 6.1 请求入口

Farming selection / route 与 continue progression request 必须先在不消耗 RNG 的请求入口完成验证：

1. Farming selection / “前往挂机”验证 resolved Stage 存在、已经正式通关且为 Normal；“继续推进”则验证 progression 未完成且派生的 `highest_cleared_stage + 1` 是存在的正式 Stage，不要求该 progression target 为 Normal；
2. 判断 request 是否与当前长期选择 / 已登记 routing intent 完全相同；
3. 非法选择返回 gameplay rejection；完全相同返回 no-op / idempotent success；两者均不得修改 pending state、不得标记 Save dirty、不得消耗 RNG；
4. 合法 selection change 只更新 `selected_farming_stage_number` 并标记长期状态 dirty，不自行把 progression mode 切成 farming；如果当前已经是 farming mode，则它同时影响下一 encounter resolved target，active battle / `advance()` 中登记 pending farming route；
5. 合法“前往挂机”才把 `online_activity_mode` 设为 farming；合法“继续推进”才设为 progression 并登记本次 challenge 的 runtime-only return-to-farming context。Mode change 是长期状态变化，应进入既有 deferred Save；
6. active battle 或 `advance()` 中只保留一个 pending route；同一 boundary 前后续合法显式 route request 以最后一次玩家意图为准；
7. 请求入口不得调用 encounter pre-flight 或分配 battle seed。

Persisted / migrated 的非法选择不能走 gameplay rejection；它属于 technical / persistence failure。

### 6.2 下一 encounter boundary 正式顺序

当前 active CombatState 永远先按 encounter-start snapshot 完成。进入下一 encounter 的稳定顺序冻结为：

1. **完成当前 encounter fact**：固定 CombatResult、`battle_finished` identity 与不可变 encounter metadata；routing 不得取消、重标或改写当前场。
2. **完成当前长期结算并固定 Loot fact**：victory 先同步完成 Reward Settlement，再合法更新 first-clear / highest cleared / highest stable normal / progression complete；defeat 先记录现有 Boss failure / fallback schedule。当前 victory 的 Loot eligibility 与 immutable finished-event metadata 此时已经固定，后续 routing 无权取消、重标或改变其 RNG consumption。实际 Loot → Inventory → Safe Auto Salvage 继续由 M3 Main post-`Session.advance()` pipeline 在同一帧处理并在 Save 前完成；M8 不新增 Session↔Main Loot acknowledgement、不把 Loot 公式搬入 Session，也不新增第二套 Loot settlement。
3. **完成既有正 timer**：victory intermission 或 defeat revive 必须完整结束；active battle 中的 routing request 不能跳过 timer。
4. **处理 pending breakthrough**：沿用 M5 的重新 Evaluate → success commit / gameplay rejection / technical failure 语义。合法 rejection 清除该 intent 后继续；technical failure 停止，后续 routing、pre-flight 与 seed allocation 均不得发生。
5. **解析显式 M8 route**：应用最后一个合法 pending farming / continue-progression request。显式 farming route 优先于尚未发生的普通 / Elite / Boss retry 与 Boss fallback；continue progression 派生 `highest_cleared_stage + 1`，并为该次 challenge 保存仅限当前 runtime 的“失败恢复到此前 resolved farming stage”上下文。
6. **解析 outcome-derived route**：若没有更晚的显式 route，则依次处理从 farming 发起的 progression challenge defeat → 恢复 captured farming stage、Boss threshold fallback → 当前 resolved farming stage、最后才是既有 scheduled advance / repeat / retry。Boss fallback 与 challenge failure 都把 `online_activity_mode` 明确设为 `farming`。
7. **完成唯一 target decision**：progression 未完成时 target 为派生 progression target；farming 时 target 为严格验证后的 resolved farming stage。Stage 50 已完成且 mode 为 progression 时，允许继续沿用既有 terminal repeat，runtime target 为正式 final Stage；`progression_target_stage` 本身仍为 none。
8. **target routing validation**：验证 route 与长期导航事实一致。玩家 request 已在入口被拒绝的非法目标不得到达此处；persisted / migration inconsistency 在此进入 technical / persistence failure。
9. **encounter pre-flight**：routing decision 完成后才读取 Stage、Character / Profession / Equipment snapshot，构造 Enemy / Skill 并执行现有无 RNG pre-flight。
10. **seed allocation / start attempt**：只有 pre-flight 全部成功后才从 Session RNG 分配一个不回滚、不复用的 battle seed；Engine 接受 start 后才增加 battle serial。

该顺序保持 large delta 不越过 pending breakthrough 或显式 routing，并保持 rejected request / no-op 本身 0 RNG。M8-00 只冻结顺序，不修改 BattleSessionController runtime。

---

## 7. Save v2

### 7.1 原则

M7 Save v1 使用 strict exact-field schema。M8 不允许直接给 v1 静默加字段。

M8 正式引入：

```text
save_version = 2
```

只实现当前需求所需的 **v1 → v2 定向 migration**，不建设通用 migration framework。

### 7.2 Save v2 长期导航事实

Save v2 不新增独立 `navigation` object。顶层 exact-field shape 与 v1 保持相同，只把 `save_version` 改为 2，并用新的 exact-field `progression` object 取代 v1 progression shape：

```text
{
  "save_version": 2,
  "saved_at_unix": int,
  "character": {
    "level": int,
    "current_exp": int,
    "global_layer": int,
    "cultivation": int,
    "foundation_hp": number,
    "foundation_atk": number,
    "foundation_def": number,
    "profession_id": string,
    "profession_progress": {
      "<each formal profession_id>": {"level": int, "exp": int}
    }
  },
  "progression": {
    "highest_cleared_stage": int,
    "highest_stable_normal_stage": int,
    "progression_complete": bool,
    "selected_farming_stage_number": int,
    "online_activity_mode": "progression" | "farming"
  },
  "wallet": {
    "gold": int,
    "materials": {"<each formal resource_id>": int}
  },
  "equipment": {
    "instances": [
      {
        "instance_id": string,
        "template_id": string,
        "item_level": int,
        "rarity": string,
        "main_stats": {"<each main stat present on the template>": number},
        "affixes": [
          {
            "affix_id": string,
            "tier_id": string,
            "value_kind": string,
            "value": number
          }
        ]
      }
    ],
    "inventory_instance_ids": [string],
    "loadout": {
      "weapon": string | null,
      "helmet": string | null,
      "chest": string | null,
      "gloves": string | null,
      "boots": string | null,
      "necklace": string | null,
      "ring": string | null,
      "talisman": string | null
    },
    "slot_enhancement_levels": {
      "weapon": int,
      "helmet": int,
      "chest": int,
      "gloves": int,
      "boots": int,
      "necklace": int,
      "ring": int,
      "talisman": int
    },
    "next_equipment_instance_serial": int
  },
  "gameplay_settings": {
    "safe_common_enabled": bool
  }
}
```

所有对象继续使用 strict exact-field validation；`profession_progress`、`materials`、八槽、Equipment ownership、历史 roll、JSON-safe integer 与 finite numeric 规则全部继承 Save v1。`current_stage_number` 不出现在 Save v2，Client / Presentation Settings 也不进入该文档。

Save v2 progression consistency 至少要求：

- `highest_cleared_stage` 在 0～final Stage；`progression_complete == (highest_cleared_stage == final Stage)`；
- `highest_stable_normal_stage` 为 0 或已通关且存在的 Normal；只有 `highest_cleared_stage == 0` 时允许其为 0；
- `selected_farming_stage_number` 为 0，或已通关且存在的 Normal；
- `online_activity_mode` 只能是 `progression` / `farming`；farming mode 必须能严格 resolve 到合法 Normal；
- progression complete + progression mode 是合法终局状态，启动后按既有 final Stage terminal repeat 重建 runtime，不伪造 Stage 51。

### 7.3 Load 后重建

Load 只恢复长期事实，然后创建新的安全 Session。

仍然不恢复：

- CombatState / EnemyState；
- 当前 HP / cooldown / status；
- Session phase / timer；
- Boss failure streak；
- pending challenge / pending farming route / pending breakthrough；
- Combat / Session / Loot RNG cursor；
- event history。

启动时根据 `online_activity_mode` + resolved target 构造新的安全 online Session。

具体重建规则：

```text
if online_activity_mode == farming:
    runtime_stage = resolved_farming_stage
else if not progression_complete:
    runtime_stage = highest_cleared_stage + 1
else:
    runtime_stage = final_stage_number
```

最后一项只保留 M2 已批准的 Stage 50 完成后 terminal repeat；它不把 final Boss 变成可手动选择的 farming stage。

### 7.4 v1 → v2 migration

默认：

```text
selected_farming_stage_number = 0
```

旧 v1 若符合 M7 已有合法 Boss fallback 保存形态：

- `progression_complete == false`
- `current_stage_number == highest_stable_normal_stage`
- `highest_stable_normal_stage > 0`
- `highest_cleared_stage + 1` 是合法 Boss

则迁移：

```text
online_activity_mode = farming
```

否则：

```text
online_activity_mode = progression
```

迁移必须：

1. 先完整 decode / validate v1；
2. 生成 v2 migration plan；
3. 完整 validate v2；
4. 构造 v2 restore plan；
5. 对 live runtime 取完整 rollback snapshot 后一次性 apply；
6. apply / final validation 失败时恢复调用前状态；rollback failure 进入明确 persistence safety stop。

不得因为 migration 失败静默进入 new game 后覆盖旧档。

### 7.5 Migration edge cases

- **Stage 50 complete**：v1 validator 已要求 `progression_complete == true`、`highest_cleared_stage == final Stage` 且 `current_stage_number == final Stage`。迁移为 `selected_farming_stage_number = 0`、`online_activity_mode = progression`；Load 后重建 final Stage terminal repeat，不创建 Stage 51。
- **new game v1**：`current_stage_number = 1`、highest cleared / stable normal 均为 0、progression incomplete。迁移为 auto selection 0 + progression mode；首次 runtime target 由 progression 派生为 Stage 1，Offline 仍无 farming stage。
- **`highest_stable_normal_stage == 0`**：仅 highest cleared 同时为 0 时可迁移。已有 clear 却没有 stable normal 的 v1 即使通过旧 schema 的局部结构校验，也会在 migration consistency / v2 validation 阶段失败；不得猜测或回填 Stage。
- **corrupt / invalid v1**：不生成 migration plan，按既有 primary → backup 顺序尝试其它文件；无合法 fallback 时保持 persistence disabled 并保留原文件。
- **primary v1 invalid + backup v1 valid**：允许从 backup recovery，再执行 v1 → v2 migration。
- **primary v2 invalid + backup v1 valid**：允许按版本分别精确验证；primary 失败后从合法 backup v1 recovery + migration。不得用 v2 validator 接受 v1 扩展字段，也不得用 v1 validator 宽松接受 v2。
- **unsupported future version**：该文件对当前 runtime 不可用；仍可尝试另一个合法 v1 / v2 backup，但不得降级解释 future document。
- **primary v1 schema valid but migration / v2 consistency invalid**：该 primary candidate 视为不可迁移，可在任何 live apply 之前继续尝试合法 backup。只有 source decode / version validation / migration / normalized v2 validation 全部成功后，才选定用于 restore 的 candidate。

### 7.6 Migration write / rollback / file preservation

Load / migration 本身不写文件。只有以下全部完成后，第一次既有正式 Save trigger 才真正写 v2：

1. source file decode + 对应版本 validator 成功；
2. migration plan 与 v2 validation 成功；
3. restore plan apply + final live-state validation 成功；
4. Offline settlement（若有）与正常 startup 成功。

positive Offline elapsed 的 startup immediate Save 可以成为第一次 v2 Save；zero elapsed 时不为 migration 单独强制写盘，等待下一次 deferred / periodic / normal-exit Save。成功写 v2 时继续沿用 verified temp replacement：合法 primary v1 在替换前成为 `save.bak`；若是 invalid primary + valid backup recovery，invalid primary 不得覆盖合法 backup，第一次 v2 Save 写 primary 并保留合法 v1 backup。

decode、migration、v2 validation、restore plan、apply 或 startup 任一步失败时：

- 不得执行 autosave / periodic / exit Save；
- migration apply 前 live runtime 不变；apply 中途失败必须用完整 snapshot rollback；
- 原 primary / backup 字节保持不变；
- 禁止静默 new game、禁止用默认状态覆盖旧档。

若已选定 normalized v2 candidate 并开始 live apply，apply / final validation failure 在 rollback 后直接进入 persistence safety stop；不在同一次启动中继续用另一文件做第二次 live apply，以避免扩大跨领域恢复面。

### 7.7 Backup

继续保留 M7 primary / backup 安全语义。

能够成功读取合法 v1 primary / backup 时必须允许定向 migration；migration 后的第一次成功 Save 才写成 v2。Primary 与 backup 必须各自按声明的 `save_version` 做 exact-field validation，再决定是否 recovery / migration。

---

## 8. Offline Farming Selection

M8 采用 Online / Offline 一致的显式挂机选择。

### 8.1 farming source

```text
if selected_farming_stage_number > 0:
    validate selected Stage exists, is already cleared, and is Normal
    offline_farming_stage = selected_farming_stage_number
else:
    validate automatic highest stable Normal, or accept the legal no-clear state
    offline_farming_stage = highest_stable_normal_stage
```

显式选择必须经过与 Online 同源的 Normal / already-cleared validation。非法 positive selection 是 persistence consistency failure，不能静默回退到 highest stable；只有字段值恰好为 0 才使用自动 highest stable。

### 8.2 保持 M7 Offline 规则

M8 只修改 Offline farming-stage source / resolver。

以下 M7 Approved 规则全部保持：

- `max_offline_seconds = 604800`；
- `settlement_chunk_seconds = 1800`；
- 代表性 Combat + bounded estimated victories；
- Character EXP；
- Cultivation；
- Gold；
- active Profession EXP；
- bounded Equipment Loot opportunities；
- Safe Auto Salvage / Equipment Essence；
- 不推进 Stage；
- 不首次击败 Boss；
- 不产生 first-clear reward；
- 不发 Boss Core；
- 不自动突破；
- Offline Combat / Loot RNG 与 production RNG 隔离；
- startup immediate Save / duplicate prevention / rollback；
- monotonic `saved_at_unix` anchor。

### 8.3 兼容性

v1 migration 后 `selected_farming_stage_number = 0`，因此没有显式修改挂机选择的旧玩家继续按 `highest_stable_normal_stage` 离线，行为与 M7 一致。

玩家显式选择旧 Normal 后，Offline Summary 必须显示实际使用的该 Stage，避免 Online 设置与 Offline 反馈不一致。

---

## 9. 最小 Farming UI

M8 不建设地图 / 章节选择器。

正式最低 UI 信息：

```text
推进目标：第 N 关 · Normal / Elite / Boss
当前挂机：自动最高稳定普通关（第 N 关）
或
当前挂机：第 N 关 · 区域名
```

操作：

- `选择挂机关卡`
- `前往挂机`
- `继续推进`

选择列表只显示：

- 已经正式通关；
- enemy type = Normal。

可以额外提供：

- `自动（最高稳定普通关）`

作为 `selected_farming_stage_number = 0` 的玩家可见选项。

active battle 中操作需要显示“本场结束后生效”或同义反馈。

普通 / Elite progression 连续失败时，UI 应显示轻量提示：可选择已通关普通关挂机获得成长；不自动替玩家改变关卡。

---

## 10. Client Settings 与办公模式

### 10.1 独立本机设置

办公模式、目标 FPS、静态显示属于本机 Presentation / Client Settings，不属于游戏长期成长事实。

不得因为这些设置修改 Save v2 gameplay schema。

推荐独立使用 Godot `ConfigFile` 或等价本机配置，例如：

```text
user://settings.cfg
```

正式字段语义至少包含：

- office mode enabled；
- target presentation FPS：60 / 30 / 10；
- static presentation enabled。

M8 V1 冻结的最小契约：

```text
user://settings.cfg

[presentation]
office_mode_enabled=false
target_presentation_fps=60
static_presentation_enabled=false
```

- 合法值：两个 enabled 字段必须为 bool；FPS 只允许整数 `60 / 30 / 10`；
- 文件不存在：使用完整默认值，不创建 gameplay Save；
- ConfigFile 无法解析、section / field 缺失、类型错误或 FPS 不在枚举中：整组 Presentation Settings 回完整安全默认值，不把部分损坏配置混入 runtime；
- 其它未知 section / key 不属于本契约，读取时忽略；它们不会进入 gameplay Save，也不会让三个正式字段形成第二套来源；
- 读取 fallback 本身不修改文件；只有玩家之后明确修改 Client Settings 时才按独立设置流程写入；
- Client Settings load / save failure 不能禁用 gameplay persistence，也不能修改 Save v2；
- 读取、验证、切换这些字段 0 gameplay RNG，且不得改变 Combat / Session simulation delta、Reward、Loot 或 Offline correctness。

### 10.2 F10

`F10` 作为 Alpha 办公模式快捷键。

切换只改变 presentation，不改变：

- Character；
- Stage progression；
- current CombatState；
- RNG；
- Reward / Loot；
- Offline anchor。

### 10.3 FPS 档位

支持：

- 60 FPS
- 30 FPS
- 10 FPS

Combat / Session 的逻辑结果必须继续满足 FPS independence。

M8 不通过改变 Combat timestep 规则实现低 FPS；只调整外层调用 / presentation 策略，并用已有事件驱动 simulation 保持结果一致。

### 10.4 静态显示

静态显示意味着：

- Combat / Session 继续运行；
- 非必要动画停止或降频；
- 高频 combat log / UI redraw 可降频或暂停可视更新；
- 重大事件、失败、突破可用、背包重要变化等必须仍能被玩家发现。

静态显示不能等于暂停游戏。

### 10.5 办公模式内容

第一版优先显示：

- 当前状态：推进 / 挂机；
- 当前区域 / 当前实际 Stage；
- progression target；
- resolved farming stage；
- 角色等级 / 境界 / 职业；
- Gold / Cultivation / Equipment Essence 等核心资源；
- 最近成长 / 重大事件摘要。

资源增速 / 成长趋势只能使用现有 runtime events / bounded transient statistics 派生，不新增新的长期持久化成长资源或历史统计系统。

---

## 11. 边界与错误语义

### 11.1 Gameplay rejection

以下属于普通 gameplay rejection，不进入 technical stop：

- 选择未通关 Stage；
- 选择 Elite / Boss 作为 M8 V1 farming；
- 重复选择当前相同挂机关形成 no-op；
- progression 已完成时请求不存在的下一 target；
- 当前操作不满足产品允许的切换条件。

### 11.2 Technical failure

以下属于技术一致性问题：

- Save v2 / migration 产生非法长期导航状态；
- selected farming 指向不存在的 Stage；
- 已持久化 selected farming 指向非 Normal 或未通关 Stage；
- routing boundary 应用后形成无法 preflight 的 Stage；
- migration / restore partial commit 或 rollback failure。

技术失败不得静默修正为任意玩家未选择的关卡后继续覆盖 Save。

### 11.3 Ownership / Reward / Loot

M8 不改变 M4～M7 已冻结的跨系统事务和 Equipment ownership 规则。

Farming routing 只能改变 encounter target，不能绕过：

- Reward Settlement；
- Equipment generation；
- Inventory ownership；
- Auto Salvage ownership-first；
- Save dirty / persistence boundary。

---

## 12. 实施拆分

### M8-00 — Truth Source Sync + Architecture Review

- **Completed**；
- 已同步 GDD / DECISIONS / CHANGELOG / PROJECT_STATUS / CODEX_GUIDE；
- 已修正 M7 Issue #8 Closed / Completed 状态；
- 已冻结 Save v2 document shape、v1→v2 migration failure semantics、routing boundary ordering 与 Client Settings 边界；
- 未写 runtime。

### M8-01 — Farming / Progression State Contract + Save v2

- **Completed / Approved**；
- derived progression target；
- selected farming state；
- online activity mode；
- Save v2 codec / validator；
- v1→v2 narrow migration；
- backup / restore / rollback compatibility。

### M8-02 — Session Farming Routing + Boss Fallback Compatibility

- **M8-02A Completed / Approved；M8-02B Completed / Approved；M8-02 Completed / Approved**；
- M8-02A 已完成 0-RNG selection / go farming / continue progression 请求入口、runtime-only pending route、最后合法 intent 覆盖、continue challenge return context 捕获与长期 change events；
- M8-02B 已完成 next-encounter pending route 应用、boundary-time progression target 重派生、farming-origin challenge failure return、Boss fallback / retry precedence、legacy `continue_challenge()` 桥接与 large-delta 完整处理；
- active progression challenge return context 为 runtime-only，Save v2 / progression snapshot 排除，Load 清空，Save restore rollback 覆盖；
- boundary 冻结为 pending breakthrough → 最后合法 explicit route → challenge return / resolved Boss fallback / scheduled route → target validation → no-RNG pre-flight → seed allocation → accepted engine 后 battle serial；
- Review Fix：active final Stage 的合法 progression request 若在当前胜利后因 completion 变 stale，则消费为 final Stage terminal repeat，不创建 Stage 51 / challenge return；只有可证明 request 先于 completion 的 route 适用，其他 complete routing state 仍 technical failure；
- Review Fix：`pending_route` 保持唯一 routing truth；legacy `pending_challenge_stage` 在 route 替换时清零，只有与当前 progression route 精确匹配时才产生 `challenge_applied`。
- Normal-only farming validation；
- next-encounter pending routing；
- progression ↔ farming；
- generalized continue progression；
- challenge failure → restore farming；
- Boss fallback → resolved farming；
- same-seed / large-delta / no premature RNG consumption。

### M8-03 — Offline Farming Selection Integration

- **Completed / Approved**；implementation checkpoint `700c30ed4ec8ab259664a03cdc4a8d3953808bb7`；
- `OfflineService` 复用正式 `FarmingStageResolver`，positive explicit selection 优先于 highest stable normal，且与当前 online activity mode 无关；
- selection 0 保持 M7 automatic highest stable normal；no-clear / stable 0 / selection 0 是合法 positive elapsed、零收益、零 representative Combat；
- 非法未通关 / Elite / Boss positive selection 以 `invalid_farming_stage` 硬失败，不 fallback、不修改长期状态，并在 Offline RNG / Combat 创建前失败；
- M7 settlement / RNG / reward / no-progression contract 与 Save v2 schema / migration 保持不变；
- Production Main 既有完整 progression snapshot 与 Load → restore → Offline → immediate Save 顺序无需修改；selection / online mode 经 immediate Save 与 restart 保持，已消费 elapsed 不重复结算；
- targeted 1 suite / 74 assertions / 0 failures；related regression 3 suites / 359 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-07 soak 或 FPS matrix。

### M8-04 — Minimal Farming UI

- **Completed / Approved**；implementation checkpoint `b1d1f286f5361889ce5f59a45ac15826c5a06cf5`；Code Review Fix checkpoint `4a32173122aab1b718854459b2fb77cc43295d99`；
- Main 新增独立紧凑 FarmingPanel，progression target 只由 highest cleared + 1 派生，完成态固定显示第 50 关；current farming 严格复用正式 `FarmingStageResolver`；
- OptionButton 只列自动项与已通关 Normal，保存 Stage number metadata，并仅在候选集合或 selection 变化时刷新；
- 选择、前往挂机、继续推进只调用 M8-02 Approved Session API；正式 UI 不调用 legacy `continue_challenge()`，Session routing implementation 未修改；
- active battle selection 仅在正式 response `pending_route_changed` 为 true 时显示本场结束后生效；go farming / continue progression 的 next-encounter feedback 绑定 response pending route；普通 feedback 绑定 Session event sequence；route 被替换 / 消费或新的合法 progression defeat 出现后旧 feedback 自动失效；
- Normal / Elite progression defeat 只显示轻量挂机建议；Session routing implementation 未修改；
- 初始实现 targeted 1 suite / 67 assertions / 0 failures；related regression 4 suites / 902 assertions / 0 failures；
- Code Review Fix targeted 1 suite / 96 assertions / 0 failures；related regression 2 suites / 397 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-07 soak 或 FPS matrix。

### M8-05 — Client Settings + FPS / Static Runtime Control

- **Completed / Approved**；implementation checkpoint `a79cc36d878b297b9e03b39d7aa389fb653a1fce`；
- 独立 `ClientSettingsService` 使用 `user://settings.cfg` / `[presentation]` 三个正式字段与唯一完整 defaults；测试可注入其它路径；
- missing file 合法且不创建；parse / section / field / type / FPS enum 任一无效时严格整组 fallback，不自动修文件；unknown keys 忽略；
- 只有显式有效修改才保存；非法 FPS 不改 runtime / 文件；保存失败保留当前进程 presentation 修改并报告非致命错误，不影响 gameplay persistence / Save / RNG；
- 可注入 presentation runtime adapter；Production 只以 `Engine.max_fps` 应用 60 / 30 / 10，未修改 Main `Session.advance(delta)` 或既有 simulation pipeline；
- static presentation 当前只建立 runtime flag，office / static 均不 pause Session、Loot 或 Save processing；
- F10 直接处理非 echo key press，仅切换 office mode，不修改 `project.godot`，不覆盖 FPS / static；
- targeted Client Settings + Main integration 2 suites / 143 assertions / 0 failures；Main UI / process、BattleSession determinism 10 / 30 / 60、Save v2 schema related regression 3 suites / 1587 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-07 final FPS matrix 或 soak。
- Code Review 已确认 Client Settings 不进入 Save v2、不触发 gameplay Save dirty，不影响 Character / progression / wallet / equipment / gameplay RNG；M8-06 office 可视 UI / low-refresh presentation 尚未实现。Issue #9 保持 Open；M8-05 checkbox 待用户 Push 后由 ChatGPT 同步勾选，M8-06～M8-07 保持未勾选。

### M8-06A — Office Mode UI + Presentation Controls

- **Completed / Approved**；implementation checkpoint `3b4dbbb133267c698a29e9311b06ff19e6044c79`；status-close checkpoint `f5aaad4404bd4a75c198d7bc07a141ec7d64f79c`；M8-06 overall **Completed / Approved**；
- PresentationPanel 在 Normal / Office 均可见；F10 / visible toggle 共用正式 `office_mode_enabled` truth，controls 程序同步使用 refresh guard。FPS Option 使用正式 int metadata，并经 Main setter → `PresentationRuntimeAdapter` → `Engine.max_fps`；static 在本阶段仍只更新正式 Client Settings runtime flag；Client Settings save failure 为非致命 presentation error；
- OfficePanel 只承担紧凑 projection。office=false 时 Content / FarmingPanel / ControlsPanel 可见、OfficePanel 隐藏；office=true 时反向切换；StartupPersistenceStatus / TechnicalReason / RuntimeError 不因 Office layout 隐藏；
- compact summary 使用正式 `online_activity_mode`、实际 `current_stage_number` + region、M8-04 progression derived helper、`FarmingStageResolver`、Character / Wallet / Equipment Essence、last combat result / reward settlement / growth formatter；progression complete 不生成 Stage 51，instant result 使用“瞬杀”语义；
- major event 使用独立 runtime-only cursor，只保留最近一条中文摘要；不写 Save、不修改 Session events，不新增长期 statistics / history / analytics subsystem；
- Office / FPS / static 不触发 gameplay Save dirty，不改变 Character / progression / wallet / equipment / Combat / RNG；Session routing 与 Save schema 未修改；
- Main `_process(delta)` pipeline 仍为 Session.advance(delta) → Loot runtime → Session Save events → periodic Save → Combat events → presentation refresh；`Session.advance(delta)` 与 delta 未修改，没有 `Engine.time_scale`、SceneTree pause 或第二套 simulation loop，CombatLog refresh 策略未修改；
- 最终验证：targeted 1 suite / 138 assertions / 0 failures；Main UI、M8-05 Client Settings / Main integration、M8-04 Farming UI directly related regression 4 suites / 499 assertions / 0 failures；未发现跨系统影响，未运行 ordinary full regression、M8-06B scheduler tests、M8-07 final FPS matrix 或 soak。

### M8-06B — Low-Refresh / Static Presentation Scheduler

- **Completed / Approved**；M8-06 overall **Completed / Approved**；implementation checkpoint `fe9a5a6d3a54dc89165fc396a91fde96f43a1c37`；Code Review Fix checkpoint `f98dc22dfe1cb2e5e81b79e9f73b15a6ed255648`；
- automatic full presentation policy：Normal non-static 每 frame（interval 0.0），Office non-static 每 0.5 秒，Static 每 2.0 秒且覆盖 Office；target FPS 不参与 cadence；
- MainController 持有 runtime-only accumulator / force-refresh flag；一次 `_process()` 最多一次 full visual refresh，large delta 不 catch up 中间画面；office / static 有效变化 immediate refresh，FPS 有效变化 reset accumulator；`refresh_from_session()` 仍为立即完整刷新；
- gameplay pipeline 每 frame 继续为 Session.advance(raw delta) → Loot runtime → Session Save events → periodic Save → CombatEvent drain → presentation observation → conditional visual refresh；无 delta 改写、`Engine.time_scale`、SceneTree pause、physics tick 修改或第二套 simulation loop；
- Session major events、Main runtime error 与 persistence error 每 frame观察并 bypass interval；observer 不修改 Session event stream、不触发额外 gameplay Save dirty；
- CombatEvent 始终 drain / format，`_visible_log_lines` capped 100；Office / Static 冻结 CombatLog RichTextLabel redraw，返回 Normal non-static 后一次 flush 最新 bounded buffer；explicit clear 无条件同步清 buffer / visible text / dirty；
- retained equipment 在 Loot collection → Inventory ownership → Safe Auto Salvage → Save dirty 顺序完成后，按本 batch instance ids 的最终 `EquipmentInventory.has_item()` truth 统计；保留至少一件时形成 bounded runtime-only“获得新装备 ×N”并 immediate refresh，全部已自动分解时不提示；0 ownership mutation、0 Loot / Session / Combat RNG、无新 Save 字段；
- Code Review Fix 在 OfficePanel 外的共享 RootVBox 增加 `StaticMajorEventValue`：只在 office=false + static=true 且存在最近事件时显示，与 `OfficeMajorEventValue` 复用同一 `_office_major_event_text` / cursor / event mapping；Office 模式隐藏 Static surface 且 OfficePanel 仍只由 office setting 控制。Normal + Static 的 Session major event 与 retained equipment 在 forced refresh 当 frame 可见，fully auto-salvaged 不误报；scheduler、CombatLog 与 gameplay pipeline 未修改；
- 当前 Main / Office 不存在 AnimationPlayer、Tween 或其它持续 presentation animation，故不新建 speculative animation framework；static low-refresh + CombatLog visual freeze 已覆盖当前实际高频 presentation；
- implementation checkpoint 验证：targeted 1 suite / 115 assertions / 0 failures；Main UI / process、M8-06A、M8-05 Client Settings / Main integration、CombatLog formatter、BattleSession 10 / 30 / 60 determinism、M6 Auto Salvage post-Inventory ownership / RNG isolation directly related regression 7 suites / 1925 assertions / 0 failures。Code Review Fix 验证：targeted 1 suite / 143 assertions / 0 failures；Main UI + M8-06A directly related regression 2 suites / 398 assertions / 0 failures；未发现跨系统影响，未扩大到 BattleSession determinism、M6 Auto Salvage、M8-05、ordinary full regression 或任何 M8-07 验证。
- M8-06 overall **Completed / Approved**：正式完成 Office Mode UI、Presentation controls、独立 FPS / Static settings、compact Office summary、low-refresh scheduler、CombatLog visual throttling、major-event immediate visibility、important retained-equipment visibility 与 simulation / presentation isolation。Issue #9 保持 Open；用户 Push status-close commit 后由 ChatGPT 勾选 M8-06，M8-07 保持未勾选。

### M8-07 — Finalization

- **Completed / Approved**；M8 overall **Completed / Approved**；M8-00～M8-06 保持 **Completed / Approved**；Finalization checkpoint：`410cf159e6c130e1f44e08939ef664dfa7918c31`；Independent Final Review：Approved；
- 新增独立 `tests/m8_07_test_runner.gd`：13-suite M8 final acceptance，结果 2696 assertions / 0 failures；新增 `tests/m8_07_regression_runner.gd`：以 M7 Approved 44-suite ordinary runner 为基础并加入 reward / breakthrough / Loot bridge / equipment-session / Main-Loot 五个 M8 相关 integration suites，结果 49 suites / 6360 assertions / 0 failures；runner 对无法 instantiate 的 suite 计 failure；
- `tests/test_m8_07_finalization.gd` 以两层证据验证 final matrix：实际 `BattleSessionController` 的 60 / 30 / 10 FPS、same-seed replay 与 large-delta gameplay fingerprint 一致，fingerprint 覆盖 Session phase / progression / farming state / routing、battle serial / seed、CombatResult、Character、Reward / Wallet、Session event / Combat bridge 与 Session RNG；Main 12-cell presentation matrix只验证 Normal / Office / Static / FPS 边界 isolation，不将 Fake Session 冒充 actual gameplay determinism；
- presentation cadence final acceptance 为 Normal non-static 每 frame、Office non-static 0.5 秒、Static 2.0 秒、Office + Static 2.0 秒，Static 覆盖 Office，60 / 30 / 10 target FPS 不决定 cadence；每 `_process(raw delta)` gameplay pipeline 仍逐 frame执行，large delta 只调用一次 Session.advance(raw delta) 且最多一次 full visual refresh，不 catch up 中间 UI frame；
- farming routing final acceptance 覆盖 cleared Normal-only explicit selection、selection 0 的 highest stable resolution、safe next-encounter application、last legal route wins、rejected / no-op 0 RNG、farming-origin progression challenge return、Boss 三连败 resolved-farming fallback、explicit selection precedence 与 active Boss battle explicit route override；farming repeat-clear 的 Character EXP / Cultivation / Gold / active Profession EXP / Loot / Safe Auto Salvage / Equipment Essence 保持，且不产生 first progression clear / Boss Core / progression rollback / 自动突破；
- Online / Offline 对 explicit selected Stage 7 与 automatic highest stable Stage 8 使用相同正式 resolver；非法 positive persisted selection在两侧均硬失败且不静默 fallback，player request rejection 与 persisted-invalid failure 语义继续分离；
- Save acceptance 覆盖 exact v2 shape、`selected_farming_stage_number` / `online_activity_mode`、不持久化 `current_stage_number`、v1 automatic default / narrow Boss inference、invalid migration preservation、valid primary、primary failure + backup、persistence validation、transactional restore / apply failure rollback；Client Settings 的 office / FPS / static只存在独立 settings，损坏整组 fallback，不能进入或改变 gameplay Save；
- 新增 `tests/test_m8_07_production_smoke.gd`，实际实例化 `scenes/main/main.tscn`，使用隔离 Save / backup / temp / Client Settings path 执行两阶段真实 Main scene：默认 new game（false / 60 / false）→ Office + 10 FPS + Static（`Engine.max_fps == 10`，presentation 不 dirty gameplay Save）→ normal exit 建立 Save → restart 加载 gameplay Save / Client Settings → Office + Static 下 bounded gameplay 继续；结果 PASS（35 assertions / 0 failures），并恢复测试开始前 `Engine.max_fps`、清理 test artifacts；
- `test_main_loot_runtime.gd` 只补旧 FakeRuntimeSession 的 M8 state fields 与 farming routing request contract，原 Loot / ownership / RNG assertions 未删除或放宽；`test_equipment_session_integration.gd` 的两处 Production Main fixture只增加隔离 Save / backup / temp / backup temp / Client Settings 路径与 artifact cleanup；
- production scripts / scenes / data / Save schema / routing / Combat / Reward / Loot / gameplay RNG均未修改。按 D-024 未运行 `test_equipment_loot_soak.gd`、`test_m6_finalization.gd`，未新增 generic long soak；正式验证未发现 ownership leak、RNG drift、unbounded state 或 accumulated routing corruption，Final Review 未要求 production runtime fix、第二次 Finalization Fix、additional ordinary regression 或 historical heavy soak；
- M8 正式完成 Progression / Farming truth split、manual cleared-Normal / automatic farming、online boundary / challenge return / Boss fallback、Save v2 / v1→v2 / primary-backup-rollback、Online / Offline consistency、Client Settings、Office / FPS / Static、low-refresh / CombatLog、major-event / retained-equipment visibility 与 final gameplay / presentation invariance acceptance；未新增范围；
- Issue #9 在本次 final status-close push 后应勾选 M8-07、完成全部 checklist 并关闭为 Completed；Codex 不修改 GitHub Issue。M9 Not Started。

---

## 13. M8 明确不包含

- 普通 / Elite 连败 N 次统一自动 fallback；
- Elite 手动挂机；
- Boss 手动挂机；
- 自动计算收益最高 Stage；
- 自动推荐最佳挂机点；
- 复杂地图 / 章节选择器；
- Boss mechanics；
- 第二主动技能；
- 职业战斗被动 runtime；
- Legendary Rule Affix；
- 套装；
- Rare+ 智能自动分解；
- 收藏 / 锁定系统；
- 闭关；
- 通用 Save migration framework；
- 多存档 / 云存档 / 防作弊。

---

## 14. M8 runtime 开工门槛与当前状态

M8 Design Review 已 Approved / Final。M8-00 Truth Source Sync + Architecture Review 已完成，Architecture Review 结论为 **Approved**。

M8-01 的文档门槛已由 M8-00 完成：

1. 仓库真相源同步；
2. Save v2 精确文档形状冻结；
3. v1→v2 migration failure semantics 冻结；
4. pending breakthrough / farming / progression routing boundary 顺序冻结；
5. 架构 Review 通过。

当前执行状态为：**M8-00～M8-07 Completed / Approved；M8-06A Completed / Approved；M8-06B Completed / Approved；M8 overall Completed / Approved；M0～M8 Completed / Approved**。Issue #9 在本次 final status-close push 后应勾选 M8-07、完成全部 checklist 并关闭为 Completed；Codex 不修改 Issue，用户 Push 后由 ChatGPT 核对远端并同步。**M9 Not Started**。
