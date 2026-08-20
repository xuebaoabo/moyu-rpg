# 《摸鱼修炼录》M2 首个可玩竖切规格

**设计版本：v0.1.3**

**日期：2026-08-20**

**适用范围：M2 首个 Windows / Godot 功能性可玩竖切**

**状态：正式设计草案，等待 ChatGPT Design Review**

**数值基线：`BALANCE_V0.1.1.md`**

> 本文件是 M2 的正式设计规格。它扩展 `PROJECT_GDD.md` 的跨战斗流程与 UI 章节，但不修改 M1 已定案的单场战斗公式、事件优先级或 RNG 消耗规则。`IMPLEMENTATION_PLAN_V0.1.1.md` 中的 M2 仅为历史草案；其描述与本文冲突时，以本文为准。结构性决策同步记录在 `DECISIONS.md`。

---

# 0. M2 目标与里程碑边界

M2 的目标是建立第一个真正可以在 Windows / Godot 窗口运行的功能性竖切：

- 最小简体中文 UI
- M1 CombatEngine 实时接入
- 连续自动战斗
- 首次通关自动推进
- 失败 / 复活循环
- Boss 连败退回稳定普通关
- 玩家重新挑战卡点
- 基础职业切换
- 开发调试面板
- 可测试的跨战斗 Session 层

M2 必须继续保持以下硬边界：

> **CombatEngine 永远只负责一场战斗。跨战斗流程全部由更高层 BattleSessionController / Session domain 负责。**

M2 不重新设计 M1 的普通攻击、技能、DOT、伤害、暴击、同时间戳优先级、死亡检查或单场 timeout 规则。

## 0.1 M2 明确不做

M2 不实现：

- 战斗胜利奖励结算
- 角色经验发放
- 职业经验发放
- 金币发放
- 修为发放
- Loot
- 装备生成
- 装备穿戴
- 自动分解
- 槽位强化
- 存档
- 离线收益
- 正式 Boss mechanics
- 第二主动技能
- 职业战斗被动
- 传奇词条
- 正式办公模式
- 复杂动画
- 角色立绘

当前 `CharacterState` 已有的 level、current exp、cultivation、profession level 等状态可以在 UI / Debug Panel 中显示或由调试功能修改，但普通 M2 战斗不会发放任何上述奖励。

M2 UI 不显示会随战斗虚假增长的 Gold。正式金币状态、RewardService 与奖励闭环以后再实现。

---

# 1. Application / Session 架构

M2 在 CombatEngine 之上新增独立 application/session 层。

建议核心文件：

```text
scripts/session/battle_session_state.gd
scripts/session/battle_session_controller.gd
```

## 1.1 分层职责

| 层 | 正式职责 |
|---|---|
| CharacterState | 玩家长期状态；不保存单场当前 HP |
| StatCalculator | 根据 CharacterState 与正式配置计算下一场最终属性 |
| StageRepository / EnemyFactory / SkillRepository | 提供当前 encounter 的配置与独立运行时对象 |
| CombatEngine / CombatState | 只模拟一场战斗 |
| BattleSessionState | 保存跨场进度、phase、计时器、Boss 连败和 UI 可读状态 |
| BattleSessionController | 创建每场 CombatEngine、推进跨 phase 时间、解释 CombatResult、执行推进/复活/fallback |
| MainController / UI | 调用 SessionController、消费 state/events、渲染与转发用户输入 |

`BattleSessionController` 与 `BattleSessionState` 必须可在无 SceneTree、无 Control 节点的测试中实例化。主场景只负责组合依赖和显示。

## 1.2 BattleSessionController 职责

BattleSessionController 负责：

- 当前关卡
- 已通关关卡
- 最近稳定普通关
- 连续战斗启动 / 暂停
- 每场 CombatEngine 创建
- 每场独立 combat RNG
- 跨场 battle seed 序列
- 胜利后的下一场
- 失败后的复活
- Boss 连败统计
- Boss fallback
- “继续挑战”卡点
- profession change 对下一场生效
- timeout 技术停止
- session timers
- session-level UI state

## 1.3 禁止职责倒置

禁止：

- 将推进、复活、Boss 连败或 fallback 塞回 CombatEngine
- 让 UI 自己判断谁赢了
- 让 UI 自己计算 5 秒复活
- 让动画结束信号决定下一场战斗
- 让 UI 或日志行为改变 session RNG / combat RNG
- 把 SessionState 存在场景节点字段中作为唯一真相源

---

# 2. M2 Session runtime 配置

M2 runtime 实现阶段新增：

`data/balance/session_runtime.json`

本轮设计阶段只定义 Schema 与正式参数，不创建 JSON。

| 参数 | M2 首轮值 | 语义 |
|---|---:|---|
| `encounter_transition_seconds` | 0.5 | 胜利到下一场 encounter 开始的间隔 |
| `revive_delay_seconds` | 5.0 | defeat 后的复活等待 |
| `boss_failures_before_fallback` | 3 | 同一 Boss 连败后 fallback 的阈值 |
| `boss_bottleneck_hint_seconds` | 180.0 | 仍在进行的 Boss 战 Build 瓶颈提示时间 |
| `max_session_transitions_per_advance` | 10000 | 单次 `advance` 的技术安全阀，不是玩法限制 |

这些 runtime 参数必须由 BalanceRepository 加载并由 BalanceValidator 校验，不得散落为 UI / Controller 魔法数字。`session_runtime.json` 继续使用 shared `balance_version = 0.1.1`；M2 设计版本 v0.1.3 与 Balance 数据包版本不是同一维度。

## 2.1 正 encounter transition 的必要性

M1 允许 t=0 主动技能瞬杀。如果连续胜利之间没有任何正时间间隔，一个已经通关的低级关卡可能在同一个 session timestamp 无限创建并结束 t=0 战斗。

因此 M2 正式要求：

`encounter_transition_seconds > 0`

首轮正式值为 0.5 秒。后续允许根据试玩调整，但必须同步设计 / 平衡变更日志。

`max_session_transitions_per_advance` 只防止错误配置或逻辑 Bug 形成无限 phase 循环；触发时进入 technical stop，不得作为正常玩法限速。

---

# 3. BattleSessionState

BattleSessionState 至少表示以下 phase：

- `idle`
- `battle`
- `intermission`
- `revive`
- `technical_stop`

`is_paused` 是与 phase 正交的状态。暂停不应把当前 phase 改写成另一个玩法 phase。

## 3.1 最低字段

BattleSessionState 至少保存：

- `phase`
- `is_paused`
- `current_stage_number`
- `highest_cleared_stage`
- `highest_stable_normal_stage`
- `boss_failure_stage`
- `consecutive_boss_failures`
- `progression_blocked_by_boss`
- `progression_complete`
- `session_time`
- `phase_time_remaining`
- `battle_serial`
- `last_battle_seed`
- `start_attempt_serial`
- `last_start_attempt_seed`
- `pending_challenge_stage`
- `last_combat_result`
- session event sequence / history
- 当前或最近 technical stop reason
- Boss 180 秒提示所需的派生 UI 状态

当前 CombatEngine reference、当前场 CombatEvent cursor、当前场固定的 stage / seed envelope metadata 与待消费 CombatEvent queue 由 Controller 持有，不要求进入 State，也不要求序列化。

## 3.2 初始状态

新 Session 初始值：

- `phase = idle`
- `is_paused = true`
- `current_stage_number = 1`
- `highest_cleared_stage = 0`
- `highest_stable_normal_stage = 0`
- `boss_failure_stage = 0`
- `consecutive_boss_failures = 0`
- `progression_blocked_by_boss = false`
- `progression_complete = false`
- `session_time = 0.0`
- `phase_time_remaining = 0.0`
- `battle_serial = 0`
- `last_battle_seed = 0`
- `start_attempt_serial = 0`
- `last_start_attempt_seed = 0`
- `pending_challenge_stage = 0`

M2 尚无 Save。程序重启后 Session progress 可以重新开始；不得提前实现存档或迁移逻辑。

---

# 4. Session 时间模型

BattleSessionController 至少支持：

`advance(delta_seconds)`

UI 的 `_process(delta)` 只能调用 `BattleSessionController.advance(delta)`，不得自行推进 CombatEngine 或 phase timer。

## 4.1 Session simulation time

- `session_time` 只累计未暂停时实际被 Session 消费的模拟时间。
- Pause 期间 `advance` 不推进 session_time、CombatEngine、intermission 或 revive。
- 动画、窗口刷新、日志格式化耗时不属于 session_time。
- 负 delta 不产生状态变化。

## 4.2 跨 phase leftover delta

Controller 必须正确消费跨边界的 leftover delta。

例如某次调用还有 0.08 秒，当前战斗只需 0.03 秒结束：

1. CombatEngine 只实际消费 0.03 秒并结束。
2. Session 解释 CombatResult，进入 intermission 或 revive。
3. 剩余 0.05 秒继续消费新 phase 的 timer。
4. 不能把剩余时间直接丢到下一帧。

对 battle phase，Controller 必须比较 CombatEngine 推进前后的实际 `simulation_time`，从 remaining delta 中扣除真实消费量；不能假设 CombatEngine 总会消费传入的全部 delta。

对 intermission / revive phase，每次消费：

`consumed = min(remaining_delta, phase_time_remaining)`

timer 到 0 后立即执行确定性 phase transition，再继续消费 leftover delta。

## 4.3 单次 advance 技术 guard

每完成一次 phase / encounter transition，增加本次 `advance` 的 transition 计数。超过 `max_session_transitions_per_advance` 时：

- 停止继续消费
- `phase = technical_stop`
- 停止连续自动战斗
- 记录明确 technical reason
- 不伪装成 victory / defeat

正常流程因为 0.5 秒 encounter transition 不应触发该 guard。

## 4.4 Session FPS independence

相同：

- CharacterState
- 当前 Stage / Session progress
- profession
- session seed
- 用户输入序列

分别用 10 FPS、30 FPS、60 FPS 推进时，必须得到相同：

- Battle outcome 序列
- battle seed 序列
- Stage transition 序列
- Boss failure / fallback 结果
- 最终 current stage
- 最终 highest cleared
- 最终 highest stable normal
- session phase transition / event 顺序

允许浮点比较使用统一 epsilon，但不得通过粗粒度取整掩盖逻辑差异。

---

# 5. Session event 结构与顺序

为了测试跨场行为，Controller 必须产生独立于 CombatEvent 的 Session event 序列。每个 Session event 至少包含：

- `sequence: int`，Session 内从 1 连续递增
- `session_time: float`，非递减
- `type: String`
- `payload: Dictionary`

最低事件语义包括：

- 自动战斗开始 / 暂停 / 恢复
- phase changed
- encounter started（stage、battle serial、battle seed）
- battle finished（outcome、termination reason）
- stage changed
- Boss failure recorded
- Boss fallback
- progression blocked / complete
- profession changed
- technical stop

返回给外部的 Session events 必须是副本。UI 消费事件不得反写 SessionState。

M2 可以暂时保留完整 Session event history 供确定性测试与 Debug 检查，但 UI 必须通过 Session 级增量接口或 queue 消费新增 Session events，不得每帧复制全部 history。长时间挂机 soak 或后续里程碑开始前，必须评估 bounded history / ring buffer / 流式消费；M2 当前不要求提前实现复杂 ring buffer。

同一个 session timestamp 上，一场战斗结束后的正式处理顺序为：

1. Controller 从当前 CombatEngine drain 所有新增 CombatEvent，写入 Session 级稳定 bridge queue。
2. Controller 保存 `last_combat_result` 并产生 battle finished Session event。
3. Controller 更新通关 / 连败 / blocked 状态并产生相应 Session events。
4. Controller 设置下一 phase 与 timer，产生 phase changed event。
5. 替换或释放当前 CombatEngine 前再次 drain，确认没有未桥接事件。
6. 若仍有 leftover delta，再推进新 phase。

测试比较规范化 Session event 序列，不依赖 UI 控件信号顺序。

---

# 6. 每场 encounter 创建

Encounter 创建正式分为两个阶段。不得把 seed allocation 混入能够无随机完成的输入校验。

## 6.1 Pre-flight（不得消耗 session RNG）

Controller 先完成所有不需要 session RNG 的验证与构造：

1. BattleSessionController 所需 repository、factory、calculator、runtime config 与其他依赖完整。
2. `session_runtime` 已通过 BalanceValidator。
3. StageRepository 能从 `stages.json` 取得 current stage，且 stage 数据合法。
4. 从 CharacterState 读取正式状态，StatCalculator 能生成合法、可开始战斗的最终玩家属性。
5. EnemyFactory 能创建 max HP / current HP 均大于 0 的存活 EnemyState。
6. 当前 profession 合法，SkillRepository 能返回该职业合法的第一主动技能。

Pre-flight 不能调用 session RNG，也不能创建或推进 CombatEngine。任一项失败时：

- `phase = technical_stop`
- 停止自动战斗并记录稳定、明确的英文 reason
- session RNG call count 不变
- `start_attempt_serial` 与 `battle_serial` 都不增加
- 不产生 `encounter_started`
- 不伪装成玩家 defeat

StageRepository 继续直接读取 `stages.json`，不得重算关卡。敌人类型必须来自 stage 数据，禁止 stage-number Boss 特判。

## 6.2 Seed allocation / start attempt

只有 pre-flight 全部通过后才执行：

1. 从 session RNG 恰好取得一次 battle seed。
2. `start_attempt_serial += 1`，并把 seed 写入 `last_start_attempt_seed`。
3. 使用该 seed 创建新的独立 combat GameRNG。
4. 使用 pre-flight 产物创建新的 CombatEngine。
5. 调用 `start_battle()`。

`start_battle()` 返回 `true` 表示该 encounter 已被 Engine 接受并进入 started / running 生命周期；即使 t=0 攻击使它在函数返回前结束，也属于成功开始。此时才：

- `battle_serial += 1`
- 将该 seed 写入 `last_battle_seed`
- 为该场固定记录 battle serial、stage number 与 battle seed bridge metadata
- 将当前场 CombatEvent cursor 重置为 0
- 产生一次 `encounter_started`
- 立即 drain `start_battle()` 期间已经产生的 CombatEvent

如果 pre-flight 已通过，但注入的 Engine 在 start attempt 中异常返回 `false`：

- 进入 `technical_stop` 并记录 start rejection reason
- 已分配 seed 保持消耗，不回滚 session RNG，也不得在后续复用
- `start_attempt_serial` 保留本次增加，`last_start_attempt_seed` 保留该 seed
- `battle_serial` 与 `last_battle_seed` 不变
- 不产生 `encounter_started`，不伪装成 defeat

不得为了失败不消耗 seed 实现 RNG rollback。

每场都必须使用全新的 EnemyState、CombatEngine、CombatState 与 combat RNG，不得复用上一场 mutable 对象。玩家每场按照 M1 规则从最终最大 HP 开始；M2 不实现跨战斗残血继承。

---

# 7. Session RNG 与 battle seed stream

连续战斗不能每场复用完全相同 seed。

BattleSessionController 持有一个独立 session RNG。每个通过 pre-flight 的 start attempt：

1. session RNG **恰好消耗一次** battle seed。
2. 该 seed 立即归属于本次 attempt，分配后不得回滚或复用。
3. 使用该 seed 创建新的 GameRNG，注入候选 CombatEngine。
4. `start_battle()` 接受成功后才增加 `battle_serial` 并更新 `last_battle_seed`；失败 attempt 只更新独立的 attempt 诊断字段。

因此 session RNG 与 combat RNG 必须是两个不同实例。

如实现需要，可以向 GameRNG 增加 `next_int()` / `next_seed()` 一类可测试接口；不得改变现有 `next_float()`、`get_seed()` 或 M1 combat RNG 消耗行为。

硬约束：

- 同 session seed + 同初始状态 + 同用户输入序列，battle seed 序列与战斗结果相同。
- 改变 FPS 不改变 battle seed 消耗次数。
- UI refresh、日志、Debug 显示和事件读取不消耗 RNG。
- Pause / Resume 不消耗 RNG。
- Pre-flight 未通过时不得消耗 battle seed。
- Pre-flight 通过后，每个 start attempt 恰好分配一个 seed；分配后不回滚、不复用。
- Debug Panel 可以设置固定 session seed；该操作不得篡改当前场已注入的 combat RNG。

跨 Godot 大版本保持历史 seed 序列仍不是当前要求；同一项目构建 / Godot 4.7.x 内必须重现。

---

# 8. CombatEvent 增量消费与跨场 bridge

当前 `CombatEngine.get_events()` 会复制完整历史。M2 正式增加：

`get_events_since(sequence_exclusive: int) -> Array[Dictionary]`

语义：

- `sequence_exclusive <= 0`：返回当前已有全部事件。
- 只返回 `sequence > sequence_exclusive` 的事件。
- 没有新事件时返回空数组。
- 返回值及每个 payload 必须是 copy，外部修改不能污染 CombatState。
- 原 `get_events()` 保留兼容，现有 M1 测试和调用不修改。

CombatEvent sequence 在单场内从 1 连续递增。实现必须利用连续 sequence 直接从对应数组索引开始复制，避免每次从 `events[0]` 扫描 / 复制到末尾。

MainController 不得持有“当前 CombatEngine cursor”作为唯一真相源，因为一次 Session `advance()` 可以跨越 battle → intermission → next battle，并在 UI 重新取得控制前替换 Engine。

BattleSessionController 必须为当前 CombatEngine 维护内部 `current_combat_event_cursor`。以下时点都必须调用等价于 `_drain_current_combat_events()` 的内部逻辑：

- `start_battle()` 接受成功后，捕获 t=0 已产生事件
- 每次推进当前 CombatEngine 后
- 解释 CombatResult 前
- 替换、清空或释放当前 CombatEngine 前

Drain 使用该场 Engine 的 `get_events_since(current_combat_event_cursor)`，逐条按原顺序写入 Session 级 FIFO bridge queue，再把 cursor 更新到最后一个已桥接 combat sequence。每个 envelope 至少包含：

- `stream_sequence`：Session 内跨 battle 连续递增
- `battle_serial`
- `stage_number`
- `battle_seed`
- `combat_sequence`
- `event`：完整 CombatEvent dictionary

`battle_serial`、`stage_number` 与 `battle_seed` 必须取自该 Engine 创建成功时固定的 metadata，不能在 later stage transition 后回读可变 SessionState。

Controller 对 UI 提供：

`drain_pending_combat_events() -> Array[Dictionary]`

正式语义：

- 返回当前 bridge queue 中所有待消费 envelope，允许一次包含多个 `battle_serial`。
- 返回数组、envelope、`event` 及其 payload 都必须 deep copy。
- 成功返回后清空 pending queue；没有待消费事件时返回空数组。
- 外部修改返回值不能污染 Controller、SessionState 或 CombatState。
- Drain 不消耗 RNG，不推进时间，不改变伤害、结果或关卡逻辑。
- 即使一次 `advance()` 内结束 battle 1、跨过 intermission 并开始或结束 battle 2，两个 battle 的全部事件仍保留在 queue，直到 consumer drain。

MainController 在 `BattleSessionController.advance(delta)` 返回后只 drain Session 级稳定出口，不直接追踪 Engine 生命周期，也不每帧调用 Engine `get_events()`。如果未来另提供 UI-side cursor，它也必须绑定 Session 级 `stream_sequence`，不能绑定可被替换的 CombatEngine。

Combat log UI 仍只保留约 100 条显示记录。完整 Session event history 在 M2 可供测试暂存，但 UI 不得每帧复制完整 history；长时间 soak 前需要 bounded history 或流式策略。

---

# 9. CombatResult termination reason

M2 向 CombatResult 增加：

`termination_reason: String`

正式值来自 `CombatEngine._end_battle(outcome, reason)` 当前 reason：

- `unit_died`
- `max_battle_duration`
- `max_processed_events`

未来技术原因可以继续增加稳定英文 ID。

不得改变现有 outcome：

- `victory`
- `defeat`
- `timeout`

`termination_reason` 必须进入 `CombatResult.to_dictionary()`，并与 `battle_ended` event payload 中的 reason 一致。M1 既有结果字段与事件保持向后兼容。

---

# 10. Timeout 正式 Session 语义

任何 `CombatResult.outcome == "timeout"`，M2 一律视为技术停止。

Session 必须：

- 停止连续自动战斗
- `phase = technical_stop`
- 保存并显示 termination reason
- 不算 victory
- 不算 defeat
- 不增加 Boss 连败
- 不修改 highest cleared
- 不修改 highest stable normal
- 不执行 Boss fallback
- 不开始 5 秒 revive

尤其 `max_processed_events` 绝对不能被解释成玩家打输了。

用户或开发者处理原因并明确重新启动前，Session 不得自动离开 technical stop。

M1 的 600 秒 CombatEngine timeout 仍是单场技术安全上限；M2 的 180 秒 Boss 规则只显示提示，不结束战斗。

---

# 11. 首次通关与自动推进

M2 使用连续通关进度。

初始：

- `current_stage_number = 1`
- `highest_cleared_stage = 0`
- `highest_stable_normal_stage = 0`

只有：

`current_stage_number == highest_cleared_stage + 1`

且该场 outcome 为 victory，才视为首次连续通关。

## 11.1 首次胜利

首次胜利：

- `highest_cleared_stage = current_stage_number`
- 如果当前 `enemy_type_id == normal`，同时设置 `highest_stable_normal_stage = current_stage_number`
- 普通 / 精英 / Boss 首次胜利均可以推进

如果 current stage 小于 Alpha 最大关卡 50：

- `phase = intermission`
- `phase_time_remaining = 0.5`
- timer 结束后 `current_stage_number += 1`
- 创建下一场 encounter

Stage 类型与 Alpha 最大关卡必须来自 StageRepository / stages 数据，不得在 CombatEngine 中判断。

## 11.2 Stage 50

Stage 50 首次胜利：

- `highest_cleared_stage = 50`
- `progression_complete = true`
- 不允许出现 Stage 51
- 0.5 秒 intermission 后继续在 Stage 50 重复战斗
- UI 显示“Alpha 50 关已完成”或等价简体中文状态

---

# 12. 已通关关卡重复刷取

如果：

`current_stage_number <= highest_cleared_stage`

该场 victory 不再次推动最高通关，也不改变 highest stable normal。

0.5 秒 intermission 后继续当前 Stage。

这是 Boss fallback 后稳定挂机的基础。不得因为 fallback Stage 又胜利一次而自动爬回后续 Elite / Boss。

M2 重复胜利同样不发经验、金币、修为、职业经验或 Loot。

---

# 13. 普通 / 精英失败

当 enemy type 不是 Boss 且 outcome 为 defeat：

- 不改变 `highest_cleared_stage`
- 不改变 `highest_stable_normal_stage`
- `phase = revive`
- `phase_time_remaining = 5.0`
- revive 结束后重新挑战相同 Stage
- 新战斗从最大 HP 开始

Pause 会冻结 revive timer。

死亡不损失金币、经验或装备；M2 本身也不结算这些资源。

---

# 14. Boss 连败与 fallback

Boss defeat 时，记录当前 Boss stage 并增加其 consecutive failure。

如果 `boss_failure_stage` 与 current stage 不同，先把 failure stage 切换到当前 Boss，并从新的 challenge cycle 重新计数。

## 14.1 第 1 / 2 次失败

- 进入 5 秒 revive
- revive 后重试同一个 Boss
- current stage 不变

## 14.2 第 3 次失败

- 先进入完整 5 秒 revive
- revive 结束后：`current_stage_number = highest_stable_normal_stage`
- `progression_blocked_by_boss = true`
- 自动战斗在 fallback Stage 继续
- 不自动回到中间 Elite 或该 Boss

在第 10 关 Boss 的正常连续流程中：

- Stage 9 是 Elite
- 最近已通关 normal 是 Stage 8
- 因此 Boss 10 三连败后回到 Stage 8，而不是 Stage 9

fallback 只引用已记录的稳定 normal stage，不按 `Boss stage - 1` 猜测，也不按关卡编号特判。

Boss victory 会清除该 Boss 的 failure stage / streak。处于 blocked fallback 状态时，第三次失败记录可以保留供 UI 显示，直到玩家调用 continue challenge 重置新的 challenge cycle。

通过正常连续推进能够到达的 Boss 必然已有合法 `highest_stable_normal_stage`。Debug / 测试直接构造 Boss Session 时必须同时构造一致的通关与 stable normal 状态；不得让无效 Stage 0 进入正式 encounter。

---

# 15. 重新挑战卡点

主 UI 必须提供“继续挑战”或等价按钮。

仅当：

`progression_blocked_by_boss == true`

时启用。

进行中的 battle 期间，`current_stage_number` 必须始终表示当前 active encounter 的 Stage，并与当前 CombatState / EnemyState snapshot 一致。任何用户输入都不得中途改变这个字段或把当前场结果按另一 Stage 解释。

`continue_challenge()` 正式采用 next-encounter request：

- 如果 `progression_blocked_by_boss == false`，返回 `false`，不改变任何状态。
- 目标关卡为 `highest_cleared_stage + 1`。
- 第一次有效调用只写入 `pending_challenge_stage = target`，返回 `true`。
- 同一个 pending request 上重复点击是幂等操作：不追加第二个请求、不重复产生状态变化或重置 streak。
- 请求登记时不销毁当前 CombatEngine，不修改当前 encounter snapshot，不立即改变 `current_stage_number`，也不立即清除 blocked / failure streak。

如果请求发生在 fallback Stage battle 中：

- 当前场 victory 仍按该 fallback Stage 解释，正常进入 0.5 秒 intermission。
- 当前场 defeat 仍按 non-Boss defeat 解释，不增加 Boss failure，正常进入 5 秒 revive。
- intermission / revive timer 都必须完整、确定性地推进；请求不会跳过 timer。

在 timer 结束、即将创建下一 encounter 的边界，Controller 才应用 pending challenge：

1. `current_stage_number = pending_challenge_stage`
2. `progression_blocked_by_boss = false`
3. `boss_failure_stage = 0`
4. `consecutive_boss_failures = 0`
5. `pending_challenge_stage = 0`
6. 对目标关执行正常 pre-flight / seed allocation，开始新的 Boss challenge cycle

如果请求发生时没有 active battle 且没有尚待消费的 timer，同样只在下一次 encounter start 边界应用；Pause 会冻结该边界的到达。Pending target 必须在应用前由 StageRepository 验证，不能按关卡编号猜测 Boss。

例如 highest cleared=9、fallback current stage=8 时，continue challenge 的目标是 Stage 10。

这样玩家可以：

`退回稳定挂机 → 调整职业 / Build → 再挑战 Boss`

M2 尚无装备系统，因此当前主要用于职业切换与调试状态调整。

---

# 16. Profession switching

沿用 GDD：玩家可在非 Boss battle 切换职业。

M2 主 UI 使用 `professions.json` 的正式 `display_name_zh` 提供：

- 战士
- 游侠
- 法师

正式规则：

- 如果当前 phase 为 battle 且当前敌人为 Boss：禁止切职业。
- 如果当前 phase 为 battle 且敌人为 normal / elite：允许调用 `CharacterState.switch_profession()`。
- 当前正在运行的 CombatState snapshot 永远不改变。
- 新 profession 只从下一场 encounter 创建时生效。
- idle / intermission / revive / technical stop 没有正在运行的 Boss snapshot，可以修改长期 profession；同样只影响下一场。
- UI 在当前 battle 内成功切换后显示“下场生效”。

禁止为切职业重建、重启或篡改当前 CombatEngine。

---

# 17. Pause / Resume

主 UI 提供“开始 / 暂停自动战斗”。

Pause：

- 不销毁当前 CombatEngine
- 不推进 CombatEngine
- 不推进 intermission timer
- 不推进 revive timer
- 不推进 session_time
- 不修改 RNG
- 不修改 stage progress

Resume：

- 清除 `is_paused`
- 从原 phase、原 timer、原 CombatEngine snapshot 继续

初次 Start 从 idle 创建 Stage 1 encounter。technical stop 不能仅靠普通 Resume 自动跳过；必须通过明确的重新启动 / 调试处理入口。

暂停墙钟时间不是战斗或 Session 模拟时间。

---

# 18. Boss 180 秒 Build 瓶颈提示

如果当前敌人为 Boss，且：

`CombatEngine simulation_time >= boss_bottleneck_hint_seconds`

并且战斗仍 running，UI 显示：

`当前 Build 可能遇到瓶颈`

或等价简体中文。

这里只提示：

- 不结束战斗
- 不改变伤害
- 不改变 RNG
- 不算 defeat
- 不启动 fallback

提示状态由 Session / UI 从当前 enemy type、CombatEngine simulation time 和 runtime 配置派生；不得写回 CombatEngine。

---

# 19. Main Scene 与最小中文 UI

M2 第一次建立正式 main scene：

```text
scenes/main/main.tscn
scripts/main/main_controller.gd
```

并将 `project.godot` 的 `run/main_scene` 指向该场景。

窗口继续使用现有 1280 × 720。M2 使用 Godot 原生 Control / Container / Label / ProgressBar / RichTextLabel / Button / OptionButton 等即可，不做复杂动画或美术资源。

## 19.1 功能布局

左侧：

- Lv
- 境界
- 职业
- 战斗力
- 玩家 HP
- current exp
- cultivation

中间：

- 当前区域
- 当前关卡
- 敌人类型
- 敌人 HP
- 当前 Session phase
- 战斗日志

右侧：

- 当前 / 上一场 DPS
- 当前战斗时间
- 上一场结果
- 普攻次数
- 技能次数
- 暴击次数
- highest cleared
- Boss 连败次数

底部：

- 开始 / 暂停
- 继续挑战
- 职业选择
- Debug Panel 开关（仅 Debug）

瞬杀场景的 `average_dps = 0.0` 是 sentinel；UI 显示“瞬杀”，不得显示成真实的“0 DPS”。

## 19.2 UI 只能消费正式状态

- MainController 的 `_process(delta)` 只调用 SessionController.advance(delta)。
- UI 不计算伤害、胜负、复活结束时间、下一关或 Boss fallback。
- UI 不直接修改 CombatState / EnemyState。
- UI 通过 SessionState、CombatResult、增量 CombatEvent 与 Session events 刷新。
- 动画与控件信号不能决定模拟时间上的事件发生。

---

# 20. 中文显示名与内部 ID

业务逻辑继续使用稳定英文 ID，例如：

- `warrior / ranger / mage`
- `normal / elite / boss`
- `mortal_body`
- region / stage / skill / status ID

UI 中文名称必须来自已有 `display_name_zh` 配置，或独立 UI text catalog / formatter。

业务逻辑不得依赖“战士”“Boss”“凡体境”等中文字符串判断状态。

---

# 21. Combat log

建议新增：

`scripts/ui/combat_log_formatter.gd`

它负责把以下 CombatEvent 格式化为简体中文：

- `battle_started`
- `skill_cast`
- `attack`
- `damage_dealt`
- `critical_hit`
- `status_applied`
- `status_tick`
- `unit_died`
- `battle_ended`

日志只保留有限显示窗口，M2 首轮约最近 100 条。该限制是 UI 内存保护，不是战斗规则，也不允许删除 CombatState 内为当前场保留的正式事件。

CombatLogFormatter：

- 不控制 CombatEngine
- 不修改 battle / session state
- 不消耗 RNG
- 不依赖动画完成信号

---

# 22. 开发调试面板

M2 必须提供开发调试面板，只在：

`OS.is_debug_build()`

或等价明确 Debug gate 下显示。正式发布构建不能显示或通过隐藏快捷键访问。

至少支持：

- 设置 Level
- 设置境界 / global layer / minor layer
- 添加 Exp
- 添加 cultivation
- 设置 Stage
- 设置 profession
- 设置 profession level
- 设置固定 session RNG seed
- 输出完整最终属性
- 跑 100 次单场模拟
- 跑 1000 次单场模拟

## 22.1 Batch simulation

Batch simulation 必须调用正式：

- StatCalculator
- StageRepository
- EnemyFactory
- SkillRepository
- CombatEngine.run_to_completion()

禁止复制战斗公式。

Batch simulation：

- 不修改当前真实 Session
- 不推进当前 Stage
- 不修改 live CharacterState
- 使用独立 seed stream
- 不消费 live session RNG
- 至少输出 win / loss / timeout、平均 duration、平均 DPS

---

# 23. DebugCharacterBuilder

角色 foundation 是永久累积状态。Debug “Set Level” 不允许只写：

`state.level = X`

同时留下错误 foundation。

建议新增：

`scripts/debug/debug_character_builder.gd`

DebugCharacterBuilder 使用正式配置构造 canonical test CharacterState：

- 初始 foundation
- 已完成的历史 global layer
- 当前 global layer
- 当前 level
- major realm / minor layer
- profession
- profession level

构造历史层和当前层时必须调用或复用正式 `CharacterState.level_up()`、breakthrough 规则与 Progression 配置，不能另写一套永久成长公式。

境界输入正式采用 **global layer 为唯一权威**：

- Builder API 只接收一个合法 `global_layer` 作为境界进度输入。
- `major_realm` / `major_realm_id` 与 `minor_layer` 必须从 Progression 配置中该 global layer 的正式映射派生。
- Debug UI 可以显示或让用户选择 realm / minor layer，但必须先通过正式映射转换成唯一 global layer，再调用 Builder。
- Builder 不接受彼此独立的 global layer / major realm / minor layer 三元组；非法 global layer 或无法唯一映射时直接拒绝，不得猜测或静默修正。

Debug “Set Stage” 正式采用方案 A：只有不存在 active battle 时才允许直接设置 Stage。若 `phase == battle` 或仍持有 active CombatEngine，调用返回 `false`，不得修改 `current_stage_number`、当前 snapshot、进度或 pending challenge。有效的 Debug Set Stage 必须引用现有 Stage；作为明确的开发 override，它清除旧的 `pending_challenge_stage`，但不替开发者推断 highest cleared / stable normal，输入状态不一致时必须拒绝。

Debug 操作可以重建测试 CharacterState，不要求保留旧 debug state 的永久成长历史。这是开发工具，不是正式玩家功能。

---

# 24. M2 自动测试与验收 fixture

M2 测试必须保留全部 M0 + M1 regression；M1 的 10/30/60 FPS、run_to_completion、Golden Mini Battle、技能、RNG、snapshot isolation 与 timeout 测试不得回归。

## 24.1 Session FPS Independence

固定 CharacterState、初始 Session progress、Stage、profession、session seed 与用户输入序列，分别用：

- `advance(0.1)`
- `advance(1.0 / 30.0)`
- `advance(1.0 / 60.0)`

运行跨多场战斗，比较：

- battle outcome 序列
- battle seed 序列
- current stage
- highest cleared
- highest stable normal
- Boss failure count
- fallback
- session phase transitions / normalized events
- Session 级 bridged CombatEvent envelope 序列

结果必须一致。

## 24.2 Leftover delta

构造战斗在一次 `advance` 中途结束的 fixture，验证剩余 delta 会继续推进 intermission / revive，且不会等待下一帧。

## 24.3 t=0 连续战斗安全

构造玩家可在 t=0 击杀敌人的 fixture，并用一次足够大的 `Session.advance(delta)` 跨越 battle 1 end → intermission → battle 2 start，必要时继续到 battle 2 end。验证：

- Session 不进入零时间无限循环
- victory 后进入 0.5 秒 intermission
- 下一场不会在同一 session timestamp 无限生成
- 不依赖 UI FPS 才能停止循环
- 正常流程不触发 max session transition guard
- advance 返回后仍能从 Session bridge 取得 battle 1 的全部 CombatEvent
- battle 2 已产生的全部 CombatEvent 同样存在
- 每条 envelope 的 battle serial / stage / seed / combat sequence 正确
- 跨 battle 顺序稳定且没有事件丢失
- 10 / 30 / 60 FPS 的规范化 bridge 序列一致

## 24.4 Timeout Session fixture

分别让 `max_battle_duration` 与 `max_processed_events` 产生 CombatResult timeout，验证 Session：

- `phase = technical_stop`
- 自动战斗停止
- Boss failure 不增加
- stage progress 不改变
- 不启动 revive
- 不 fallback
- UI 可取得明确 termination reason

## 24.5 Boss fallback fixture

初始：

- highest cleared=9
- highest stable normal=8
- current stage=10

让 Boss 连续失败 3 次，验证：

- 第 1 次失败后 revive 5 秒并重试 Stage 10
- 第 2 次失败后 revive 5 秒并重试 Stage 10
- 第 3 次失败后仍完成 5 秒 revive
- revive 后 current stage=8
- progression blocked=true
- Stage 8 胜利后继续 Stage 8
- 不自动回 Stage 9 / 10

在 fallback Stage 8 battle 正在运行时调用 `continue_challenge()`，分别覆盖该场 victory 与 defeat 路径，验证：

- 调用后 `current_stage_number` 与当前 CombatState 仍是 Stage 8
- 当前场结果继续按 Stage 8 解释，不误计 Boss failure
- victory 完成 0.5 秒 intermission，defeat 完成 5 秒 revive
- timer 结束前 current stage 不变
- 下一 encounter 边界才切到 Stage 10
- 应用请求时 failure stage / streak reset、progression blocked=false、pending request 清空
- 重复点击不创建多个请求
- 新的 Stage 10 encounter 开始新的 Boss challenge cycle

## 24.6 Profession snapshot

验证 normal / elite battle 中切职业：

- CharacterState profession 改变
- 当前 CombatState snapshot 不变
- 下一场使用新 profession

验证进行中的 Boss battle 禁止切职业。

## 24.7 Pause / Resume

分别在 battle、intermission、revive 暂停，验证 timer、CombatEngine、session_time、RNG 和 stage progress 全部冻结；恢复后从原状态继续。

## 24.8 Incremental CombatEvent 与跨 battle bridge

单场 Engine 验证 cursor 边界、空增量、连续 sequence、返回副本，以及原 `get_events()` 兼容。

Session bridge 验证：Controller 在每次 Engine 推进后及替换前 drain；一次 queue 可包含多个 battle serial；envelope metadata 固定且有连续 stream sequence；返回 deep copy；外部修改不污染内部；读取事件不消耗 RNG 或改变模拟结果。MainController 不保存 per-engine cursor。

## 24.9 Debug isolation

验证 DebugCharacterBuilder 以 global layer 为权威派生 major realm / minor layer；非法或无法映射的 global layer 被拒绝，API 不接受冲突三元组。验证 active battle 中 Debug Set Stage 返回 false 且 encounter identity 不变；无 active battle 时合法 Stage 才可设置。100 / 1000 batch simulation 不修改 live CharacterState、Session progress 或 live RNG stream。

## 24.10 Encounter pre-flight 与 seed allocation

使用可计数的 session RNG 与可注入 Engine fixture 验证：

1. invalid Stage pre-flight failure：seed call count=0，两个 serial 不增加，technical stop。
2. invalid Enemy / Skill pre-flight failure：seed call count=0，不产生 encounter started。
3. pre-flight 成功但 Engine start 返回 false：technical stop，seed call count=1，start attempt serial 增加，battle serial 不增加，seed 不回滚、不复用，不伪装成 defeat。
4. 正常 encounter：每个 start attempt 恰好消耗一个 seed，接受成功后 battle serial 恰好增加一次。
5. t=0 accepted battle 即使 start 返回时已经结束，仍有 battle serial、seed 与完整 bridge events。
6. 10 / 30 / 60 FPS 的 start attempt / battle seed 序列完全一致。

---

# 25. 建议文件结构

M2 runtime Review Approved 后建议新增 / 修改：

```text
data/balance/
  session_runtime.json

scripts/session/
  battle_session_state.gd
  battle_session_controller.gd

scripts/main/
  main_controller.gd

scripts/ui/
  combat_log_formatter.gd

scripts/debug/
  debug_character_builder.gd
  debug_panel_controller.gd

scenes/main/
  main.tscn

tests/
  test_battle_session_controller.gd
  test_debug_character_builder.gd
  test_combat_log_formatter.gd
```

具体拆分可以根据现有代码职责小幅调整，但不得把 Session、Debug、UI 和单场 CombatEngine 合并成 God Object。

---

# 26. M2 完成标准

只有全部满足才可宣布 M2 完成：

1. Godot Windows 窗口能启动正式 Main Scene。
2. Main UI 使用简体中文并能观察真实 M1 CombatEngine 战斗。
3. CombatEngine 仍只负责单场战斗。
4. Session 支持连续战斗、0.5 秒 intermission、5 秒 revive。
5. 首次通关推进、重复刷取、Stage 50 完成状态正确。
6. Boss 三连败 fallback 与 encounter-boundary continue challenge 正确。
7. timeout 一律进入 technical stop。
8. profession 切换遵守当前场 snapshot、下一场生效规则。
9. Pause / Resume 冻结全部 Session 模拟时间和 RNG。
10. CombatEvent 经 Controller 跨场 bridge 后不丢失，UI 不绑定 per-engine cursor，也不每帧复制完整历史。
11. Pre-flight 零 seed 消耗；每个通过 pre-flight 的 start attempt 恰好分配一个不回滚、不复用的 seed。
12. Session seed stream 可重现且与 combat RNG 隔离。
13. 10/30/60 FPS 的跨场结果、Session events 与 bridged CombatEvents 一致。
14. t=0 瞬杀不会形成零时间连续循环或跨场事件丢失。
15. Debug Builder 的 realm / layer 一致，active battle 不允许 Set Stage，batch simulation 不污染 live state。
16. M0 + M1 + M2 全部测试 0 failures。
17. M2 没有实现奖励、Loot、装备、Save、Offline、Boss mechanics 或 M3 内容。
