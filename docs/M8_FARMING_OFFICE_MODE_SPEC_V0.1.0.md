# 《摸鱼修炼录》M8 挂机控制与办公模式闭环规格

**版本：v0.1.0**

**状态：Design Review Approved / Final**

**日期：2026-08-23**

**技术基线：Godot 4.7.x + GDScript**

**前置里程碑：M0～M7 Completed / Approved / merged**

**跟踪：GitHub Issue #9 `M8: 挂机控制与办公模式闭环`**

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
if selected_farming_stage_number > 0 and selection is valid:
    resolved_farming_stage = selected_farming_stage_number
else:
    resolved_farming_stage = highest_stable_normal_stage
```

合法新游戏状态：

```text
highest_cleared_stage == 0
highest_stable_normal_stage == 0
selected_farming_stage_number == 0
```

此时没有 resolved farming stage，不能默认解锁或刷取 Stage 1。

玩家选择失效属于 Save / runtime 数据一致性问题，不能静默改为任意 Stage。v2 Load / restore 必须按正式 migration / validation 规则处理。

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

Save v2 progression / navigation 必须表达：

- `highest_cleared_stage`
- `highest_stable_normal_stage`
- `progression_complete`
- `selected_farming_stage_number`
- `online_activity_mode`

`current_stage_number` 不再作为新的长期导航权威。

Save v2 继续保存 M7 v1 中 Character、Wallet、Equipment instances / ownership、SlotEnhancementState、Equipment serial、AutoSalvageSettings 和 `saved_at_unix` 等既有长期事实。

M8-01 开工前必须冻结精确 JSON document shape；此处冻结的是语义，不要求本 Design Review 预先指定内部嵌套字段名以外的全部 codec 实现细节。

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

### 7.4 v1 → v2 migration

默认：

```text
selected_farming_stage_number = 0
```

旧 v1 若符合 M7 已有合法 Boss fallback 保存形态：

- `current_stage_number == highest_stable_normal_stage`
- `highest_stable_normal_stage > 0`
- `highest_cleared_stage + 1` 是合法 Boss
- progression 未完成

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
4. 再 restore live runtime；
5. 任何失败不得留下半恢复状态。

不得因为 migration 失败静默进入 new game 后覆盖旧档。

### 7.5 Backup

继续保留 M7 primary / backup 安全语义。

能够成功读取合法 v1 primary / backup 时必须允许定向 migration；migration 后的第一次成功 Save 才写成 v2。

---

## 8. Offline Farming Selection

M8 采用 Online / Offline 一致的显式挂机选择。

### 8.1 farming source

```text
if selected_farming_stage_number > 0:
    offline_farming_stage = selected_farming_stage_number
else:
    offline_farming_stage = highest_stable_normal_stage
```

显式选择必须经过与 Online 同源的 Normal / already-cleared validation。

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

客户端设置损坏应回安全默认，不得破坏游戏 Save。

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

- 同步 GDD / DECISIONS / CHANGELOG / PROJECT_STATUS / CODEX_GUIDE；
- 修正 M7 Issue #8 已 Closed 的陈旧状态；
- 加入本 M8 正式规格；
- 冻结 Save v2 document shape、v1→v2 migration failure semantics、routing boundary ordering；
- 不写 runtime。

### M8-01 — Farming / Progression State Contract + Save v2

- derived progression target；
- selected farming state；
- online activity mode；
- Save v2 codec / validator；
- v1→v2 narrow migration；
- backup / restore / rollback compatibility。

### M8-02 — Session Farming Routing + Boss Fallback Compatibility

- Normal-only farming validation；
- next-encounter pending routing；
- progression ↔ farming；
- generalized continue progression；
- challenge failure → restore farming；
- Boss fallback → resolved farming；
- same-seed / large-delta / no premature RNG consumption。

### M8-03 — Offline Farming Selection Integration

- explicit selection overrides Offline farming source；
- automatic mode preserves highest stable normal；
- M7 settlement / RNG / reward contract unchanged；
- startup Save / duplicate prevention / rollback regression。

### M8-04 — Minimal Farming UI

- progression target / current farming display；
- cleared Normal selection；
- 自动最高稳定普通关；
- 前往挂机 / 继续推进；
- boundary / failure feedback。

### M8-05 — Client Settings + FPS / Static Runtime Control

- independent local settings；
- 60 / 30 / 10 FPS；
- static display independent of simulation；
- F10 toggle。

### M8-06 — Office Mode UI + Low-Refresh Presentation

- compact low-interruption view；
- progress / farming state；
- resource / growth summary；
- major-event visibility；
- bounded transient statistics only。

### M8-07 — Finalization

- formal M8 acceptance；
- Save v1→v2 / primary / backup / rollback regression；
- Session routing / same-seed / large-delta；
- Online / Offline farming consistency；
- Boss fallback compatibility；
- 60 / 30 / 10 FPS + static presentation invariance；
- Production Main smoke。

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

## 14. 开工门槛

M8 Design Review 已 Approved / Final，但 runtime 仍未开始。

必须先完成 M8-00：

1. 仓库真相源同步；
2. Save v2 精确文档形状冻结；
3. v1→v2 migration failure semantics 冻结；
4. pending breakthrough / farming / progression routing boundary 顺序冻结；
5. 架构 Review 通过。

在 M8-00 完成前，不得开始 M8-01～M8-07 runtime 实现。
