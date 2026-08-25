# 《摸鱼修炼录》M10 Boss 特殊机制与阶段挑战闭环规格

版本：v0.1.0

基线日期：2026-08-25

状态：Design Frozen；M10-00 Completed / Approved；M10-01 Not Started

> 本规格是 M10 的正式范围、架构、时序与验收真相源。若与旧 GDD 中尚未细化的 Boss 描述冲突，以本规格为准；未被本规格修改的 Combat / Session / Save / Offline 契约继续有效。

---

# 1. 正式主题与目标

M10 正式主题：**Boss 特殊机制与阶段挑战闭环**。

核心目标：把现有五个 Boss 从纯 HP / ATK / DEF 数值放大敌人升级为数据驱动、在 CombatEngine simulation timeline 上确定性运行的正式 Boss mechanics，同时保持既有 Combat / Session / Save / Offline 架构边界。

正式链路：

`Stage → boss_mechanic_id → BossMechanicRepository → BossMechanic Registry / Runtime → CombatEngine`

Stage 负责 encounter / content identity；Boss mechanic 配置负责行为类型、参数、中文静态描述与当前 battle runtime 的构造输入。

---

# 2. 数据架构

## 2.1 独立配置与 Stage 引用

M10 使用独立 `data/balance/boss_mechanics.json`。`stages.json` 中的 Boss Stage 只通过 `boss_mechanic_id` 引用 mechanic，不内嵌整套 mechanic 参数。

`boss_mechanics.json` 的最小正式结构为：

- `schema_version`
- `balance_version`
- `mechanics` 数组
- 每项包含唯一 `id`、合法 `type`、`display_name_zh`、`description_zh` 与该 type 所需参数

确切字段命名与参数分组可在 M10-01 按现有 JSON / Repository 风格做最小实现，但不得改变本规格冻结的 ID、type、数值和行为语义。

五个正式映射为：

| Stage | `enemy_display_name_zh` | `boss_mechanic_id` | mechanic `type` |
|---:|---|---|---|
| 10 | 黑风头目 | `black_wind_chieftain_fury` | `periodic_atk_stack` |
| 20 | 腐化树王 | `corrupted_tree_king_regeneration` | `periodic_max_hp_regeneration` |
| 30 | 遗迹守卫 | `ruins_guardian_overload` | `timed_defense_overload` |
| 40 | 深渊猎手 | `abyss_hunter_critical_guard` | `post_critical_defense_stack` |
| 50 | 深渊看守 | `abyss_warden_shield_cycle` | `periodic_damage_reduction_window` |

M10-01 为这五个 Boss Stage 增加 `enemy_display_name_zh` 与 `boss_mechanic_id`。Normal / Elite Stage 不携带 `boss_mechanic_id`。

## 2.2 Repository 与 validation

M10-01 新增最小 `BossMechanicRepository`，由 `BalanceRepository` 加载 `boss_mechanics` 配置。Repository 返回 detached config，不暴露可被业务层改写的配置真相。

`BalanceValidator` 后续必须验证：

- mechanic id 非空且唯一；
- mechanic type 属于当前正式支持集合；
- 每种 type 的必需参数存在、类型正确、finite 且处于合法范围；
- 每个 Boss Stage 引用存在的 mechanic；
- 非 Boss Stage 不携带 Boss mechanic；
- 当前五个正式 Boss 均且仅有一个合法 mechanic；
- `combat_runtime.same_timestamp_priorities` 包含且只包含正式 priority id，并保持本规格顺序。

Boss mechanic dependency、配置或 Stage mapping 非法时，BattleSessionController 必须在 session battle seed 分配前 technical failure。不得先调用 `next_seed()` 再发现 mechanic 无法构造。

## 2.3 禁止 Stage-number 行为分支

禁止在 CombatEngine、BattleSessionController、MainController、UI 或其它业务代码中使用 `if stage_number == 10 / 20 / 30 / 40 / 50` 决定 mechanic 行为。

Stage number 只能经 Stage 数据映射到 `boss_mechanic_id`。Mechanic runtime / registry 只能依据 resolved mechanic config / type 选择 strategy 并执行。

---

# 3. Boss mechanic runtime 边界

CombatEngine 继续负责单场战斗调度与统一伤害流程，但不按具体 Boss 名称编写规则。M10 建立当前五种机制所需的最小 Boss mechanic runtime / registry abstraction，不建设万能 ECS 或大型通用框架。

该边界至少必须支持：

- 根据 resolved config / type 构造当前 battle 独有的 mutable mechanic state；
- 查询下一 mechanic scheduled time；
- 处理到期 mechanic event；
- 提供当前 effective enemy ATK / DEF；
- 提供 Boss incoming player-damage multiplier；
- 在真正的 player-origin critical damage packet 完成结算后接收 hook；
- 输出正式 CombatEvent；
- 向 `CombatEngine.get_state()` 提供 detached / read-only `boss_mechanic` snapshot；
- battle 结束后丢弃 mutable state，下一 encounter 构造全新 state。

建议 snapshot 使用统一小结构，并只在适用时填充字段：

- `active`
- `boss_mechanic_id`
- `mechanic_type`
- `phase`
- `stacks`
- `next_trigger_at`
- `expires_at`
- `effective_atk_multiplier`
- `effective_def_multiplier`
- `incoming_damage_multiplier`
- `shield_active`

UI / tests 只能读取 detached snapshot，不能持有或修改 runtime strategy/state。

---

# 4. 五个 Boss 正式规则

所有五种 Boss mechanic 均为 0 RNG，不调用 Combat RNG、Session RNG 或 Loot RNG。

## 4.1 黑风头目

Mechanic：每 10 秒 ATK +5%。

- 首次 trigger：`t = 10.0`；后续为 `20 / 30 / 40 ...`。
- 每次 trigger 增加 1 stack。
- 每层以 battle-start Base ATK 为基准线性增加 5%。
- `EffectiveATK = BaseATK × (1 + 0.05 × stacks)`。
- M10 不设置额外 stack cap。
- 每场 battle 重置为 0 stack。
- 精确 trigger 时间的新 ATK 先于同时间戳 enemy basic attack 生效。

## 4.2 腐化树王

Mechanic：每秒恢复 Max HP 的 0.8%。

- 第一次 heal tick：`t = 1.0`；此后每 1.0 秒。
- `RequestedHeal = MaxHP × 0.008`。
- HP capped at MaxHP。
- 满血时 `effective_healing` 可以为 0，但 timer 继续正常推进。
- heal tick 0 RNG。
- 同时间戳先完成 heal，再处理后续 status / player damage。

## 4.3 遗迹守卫

Mechanic：前 15 秒 DEF +50%；随后过载并受到伤害 +30%。

- 区间 `[0, 15)`：`EffectiveDEF = BaseDEF × 1.50`。
- 精确 `t = 15.0` 进入 `overload` phase。
- `t >= 15`：DEF 恢复 Base DEF；所有玩家来源伤害最终乘 `1.30`。
- phase transition 先于 `t = 15.0` 的 status / player damage。
- battle 结束后 phase 与 modifier 全部重置。

## 4.4 深渊猎手

Mechanic：每次玩家暴击后，Boss 在共享 2 秒持续时间内 DEF +10%，最多 5 层。

- 只有真正发生的 player-origin critical damage packet 才触发。
- 当前触发 stack 的 critical packet 使用触发前 DEF。
- 该 packet 通过统一 `_deal_damage()` 完成结算后，才增加 DEF stack 并触发 post-damage hook。
- 随后的 damage packet 立即使用新 DEF；multi-hit skill 中较早 hit 的暴击可影响同时间戳的后续 hit。
- 每层相对 battle-start Base DEF 增加 10%。
- `EffectiveDEF = BaseDEF × (1 + 0.10 × stacks)`。
- 最多 5 层。
- 使用整个 buff 共用的 duration，不为每层建立独立 expiry。
- 每次新暴击都把整个 buff 的 `expires_at` 刷新为 `current_time + 2.0`。
- 5 层时继续暴击不产生第 6 层，但仍刷新共享 expiry。
- expiry 精确到达时，先清除全部 stacks，再处理同时间戳之后的玩家伤害。
- mechanic 不自行 roll；只响应 Combat RNG 已经决定的 critical fact。

## 4.5 深渊看守

Mechanic：每 20 秒获得持续 5 秒的护盾，护盾存在期间受到伤害 -70%。

- battle start 不带盾。
- 第一次 active window 为 `[20, 25)`；后续为 `[40, 45)`、`[60, 65)`……
- 精确 `t = 20` 先开盾，再处理该时间戳玩家伤害。
- 精确 `t = 25` 先关盾，再处理该时间戳玩家伤害。
- shield active 时：`BossIncomingPlayerDamageMultiplier = 0.30`。
- 该护盾不是独立 shield HP，不吸收固定数值，也不增加 DEF。
- 所有玩家来源 damage packet 均适用，包括 direct / basic / skill / status tick。
- shield schedule 与伤害减免均为 0 RNG。

---

# 5. 同时间戳顺序

当前 M1 顺序为：

`status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`

M10 增加 `boss_mechanic` 后，正式顺序冻结为：

`boss_mechanic → status_tick → player_skill → player_basic_attack → enemy_basic_attack → status_expire`

未来 `combat_runtime.json.same_timestamp_priorities` 必须保持该语义。`boss_mechanic` 包括周期 trigger、phase transition、shield activation / expiration 与共享 duration expiry 等 scheduled transition。

每个 due boundary 必须按 simulation time 逐个处理。一次 large delta 跨过多个 mechanic boundary 时不得只处理最后状态或漏掉中间 trigger；`advance(delta)` 与 `run_to_completion()` 必须得到一致规范化结果。

深渊猎手的 post-critical stack hook 是当前 player damage packet 完成后的即时响应：它不反向改变触发自己的 packet，但必须在同一 skill 的下一 hit 前完成。其精确 expiry 仍属于 `boss_mechanic` priority，并在同时间戳玩家伤害前清空。

Boss mechanic 必须继续运行在 CombatEngine simulation timeline 中。禁止用 SceneTree Timer、MainController `_process()` 累计、animation callback、UI 状态或 FPS 决定 mechanic trigger / expiry / battle result。

---

# 6. 伤害与治疗结算顺序

遗迹守卫 overload 与深渊看守 shield 的玩家伤害顺序冻结为：

`现有玩家伤害公式 → existing player outgoing modifiers → critical → Boss mechanic incoming-damage modifier → existing _deal_damage()`

继续复用现有 `_deal_damage()` 负责：

- HP mutation；
- attempted / effective damage；
- overkill；
- `damage_dealt`；
- `unit_died`；
- battle end。

不得建立第二套 Boss damage settlement。Boss incoming modifier 应在调用 `_deal_damage()` 前改变传入的 attempted damage；`_deal_damage()` 仍是 HP 与死亡事实的唯一正式结算点。

深渊猎手只在 `_deal_damage()` 完成当前 critical packet 后收到 hook，因此新 DEF 不得反向影响该 packet。

腐化树王 heal 使用正式 mechanic state 修改当前 enemy HP，并输出 requested / effective healing；HP clamp 到 MaxHP。不得把 heal 伪装成负伤害或绕进第二套伤害结算。

---

# 7. CombatEvent 与 UI contract

M10 使用正式 CombatEvent stream 反馈 Boss mechanics。采用单一稳定 event type：`boss_mechanic`，通过小型 payload 区分 action / phase，不为五个 Boss 建立大量 event class。

payload 至少能够按事件适用性表达：

- `boss_mechanic_id`
- `mechanic_type`
- `action` / `phase`
- `stacks`
- `effective_modifier`
- `requested_healing` / `effective_healing`
- `shield_active`

正式 action 至少覆盖：

- `stack_added`
- `heal_tick`
- `phase_changed`
- `stacks_cleared`
- `shield_activated`
- `shield_expired`

CombatEvent 自身的 `sim_time` 是 transition timestamp 的权威，不要求 payload 复制第二份可漂移时间真相。

M10-04 中 `CombatLogFormatter` 必须为 `boss_mechanic` 产生中文文案，不能落入“未识别事件”。Main UI 增加紧凑 Boss mechanic projection，例如：

```text
Boss · 深渊猎手
机制：暴击后 DEF +10%，持续2秒，最多5层
当前：3层 / DEF +30%
```

Normal / Elite 不显示 mechanic 行。Boss static description 来自正式 mechanic config，current state 来自 CombatState snapshot；UI 不维护 timer、stack、phase、shield 或 modifier truth。

M10 不做 Boss 动画、特效、新血条美术系统或大型 Boss 面板。

---

# 8. Session / RNG / Save / Offline

BattleSessionController 继续保持：

`no-RNG preflight → session battle seed allocation → combat RNG → CombatEngine`

Boss mechanic config / mapping / dependency 必须在 preflight 验证完成。Mechanic 自身 0 RNG，不读取或推进 Combat / Session / Loot RNG。

Session 继续负责 current stage、progression、revive、Boss consecutive failure、fallback 与 next encounter。Boss mechanic runtime 只属于当前 CombatEngine battle，不进入 Session 长期状态。

Save v2 保持不变：

- 不保存 active Boss mechanic state；
- 不新增 Save field；
- 不升级 Save version。

Offline contract 保持不变：

- 仍只使用正式 resolved Normal Stage；
- 不首次挑战或击败 Boss；
- 不增加 Boss Core / progression / Offline 特例；
- 不模拟或持久化 Boss mechanic runtime。

---

# 9. 子阶段

## M10-00 — Design Freeze + Truth Source Sync

- 本规格；
- 结构性 Decision；
- M9 final truth sync；
- GDD / Project Status / Codex Guide / Changelog 交接同步；
- 不修改 production code、tests、scenes 或 balance JSON。

## M10-01 — Boss Mechanic Data Contract

- `boss_mechanics.json`；
- BossMechanicRepository；
- BalanceRepository integration；
- BalanceValidator 与 cross-config validation；
- Boss Stage `boss_mechanic_id`；
- Boss `enemy_display_name_zh`；
- Enemy / battle snapshot plumbing；
- 只建立必要合法解析边界，不实现 mechanic runtime behavior。

## M10-02 — Timed Boss Mechanic Runtime

- mechanic runtime / registry foundation；
- `boss_mechanic` simulation-time priority；
- 黑风头目；
- 腐化树王；
- 遗迹守卫；
- deterministic / boundary / large-delta tests。

## M10-03 — Reactive / Protection Mechanics

- 深渊猎手；
- post-critical-damage hook；
- shared duration / stack cap；
- 深渊看守；
- incoming-damage modifier；
- shield activation / expiration boundary；
- multi-hit / status tick / same-timestamp tests。

## M10-04 — Boss Presentation

- Boss display name；
- mechanic static description；
- current mechanic state；
- CombatLogFormatter；
- Normal / Elite 不显示 mechanic row；
- 当前可缩放 Main UI 不引入 clipping / overlap。

## M10-05 — Integration / Final Validation

- 全五 Boss；
- progression / repeat Boss；
- Boss fallback / retry；
- Stage 50 terminal repeat；
- FPS determinism / `run_to_completion()` / large delta；
- no state leakage / RNG isolation；
- Save v2 / Offline contract unchanged；
- M10 targeted + directly-related regression；只有真实跨系统风险才扩大范围。

M10-00 完成后正式交接入口为 **M10-01 Boss Mechanic Data Contract**；未收到明确 M10-01 任务前不得开始实现。

---

# 10. 明确排除

M10 不实现：

- Boss Score；
- Current Boss DPS prediction；
- 自动针对 Boss 推荐换装；
- 第二技能；
- 职业被动 runtime / 职业专精；
- Legendary Rule；
- 套装；
- 收藏 / 锁定；
- Rare+ 高级 Auto Salvage；
- 闭关；
- 新境界 / 新区域 / Stage 51+；
- Save v3；
- Offline 最近 30 场稳定度系统；
- 大规模 balance retune。

M9 Equipment Evaluation / Recommendation 不因 M10 自动升级为 Boss-aware evaluator。Boss Score 必须等真实 Boss mechanics 完成后另行设计。

---

# 11. 最低最终验收

M10-05 最低必须确认：

1. 五个 Boss 均由 `Stage → boss_mechanic_id` 数据映射。
2. production code 无 Stage-number Boss behavior hardcode。
3. 五个 mechanic 的精确时间边界正确。
4. `boss_mechanic` priority 位于 `status_tick` 前。
5. 10 / 30 / 60 FPS 同 seed 一致。
6. `run_to_completion()` 与增量推进一致。
7. large delta 跨多个 mechanic boundary 不漏 trigger。
8. 黑风头目线性 ATK stack 正确。
9. 腐化树王 heal cap 与满血 timer 正确。
10. 遗迹守卫 `t = 15` phase transition 正确。
11. 深渊猎手触发 crit 不被自身新 DEF 反向影响。
12. 深渊猎手后续 packet 使用新 DEF。
13. 深渊猎手最多 5 stack，shared 2 秒 refresh / expiry 正确。
14. 深渊看守 `[20,25)` 等 shield window 正确。
15. direct / skill / basic / status damage 均应用正确 incoming modifier。
16. mechanic 自身 0 RNG，既有 RNG fingerprint 不因 mechanic 内部新增 roll 改变。
17. encounter reset 后无 mechanic state leakage。
18. invalid mechanic preflight 不消耗 session battle seed。
19. Normal / Elite combat 无行为回归。
20. Boss fallback / retry 正确。
21. Stage 50 completion / terminal repeat 正确。
22. Save v2 schema 不变。
23. Offline settlement contract 不变。
24. UI / CombatLog feedback 可发现且中文可读。
25. 未实现任何 M10 out-of-scope 内容。

测试继续遵循 `docs/CHATGPT_WORKFLOW_RULES.md`：以 M10 targeted + directly-related regression 为主，不机械运行无关历史 Finalization、soak 或完整 FPS matrix；M10-05 再按其真实跨系统风险执行正式收口。
