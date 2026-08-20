# 《摸鱼修炼录》M2 实施计划

**设计版本：v0.1.3**

**日期：2026-08-20**

**状态：正式实施草案，等待 ChatGPT Design Review**

> 本文件只负责把 `M2_VERTICAL_SLICE_SPEC_V0.1.3.md` 拆成实现任务，不拥有独立游戏设计权。若实现需要改变正式规则，停止对应部分并回到设计侧更新 spec、GDD、Decisions 与 CHANGELOG。

---

# 0. 实施总原则

1. CombatEngine 永远只负责单场战斗。
2. BattleSessionController 是无 UI 依赖、可单元测试的 application/session 层。
3. UI 只转发输入并消费 SessionState、CombatResult、CombatEvent 与 Session events。
4. Session 与单场 Combat 都使用模拟时间，不依赖动画或 FPS。
5. Session RNG 与每场 combat RNG 分离；日志和 UI 不消耗 RNG。
6. `stages.json` 继续是运行时关卡真相源。
7. M2 不实现任何奖励、Loot、装备、Save、Offline 或 Boss mechanics。
8. 每一阶段完成后先跑相关测试；M2-09 再跑完整 M0 + M1 + M2 regression。

建议按 M2-00 → M2-09 顺序实施。未经 ChatGPT M2 Design Review Approved、正式文档提交、Issue #3 创建及开工架构 Review，不得开始 runtime。

---

# M2-00 开工同步、文档与 M1 baseline

## 目标

在写任何 M2 runtime 前确认正式真相源、工具链和 M1 回归基线。

## 步骤

1. `git status -sb`，确认无未知改动。
2. `git pull --ff-only origin main`。
3. 按 `CODEX_GUIDE.md` 的 M2 顺序完整阅读：
   - `docs/PROJECT_STATUS.md`
   - `docs/DECISIONS.md`
   - `docs/M2_VERTICAL_SLICE_SPEC_V0.1.3.md`
   - `docs/PROJECT_GDD.md`
   - `docs/BALANCE_V0.1.1.md`
   - `docs/CODEX_GUIDE.md`
   - 本文件
   - GitHub Issue #3
4. 检查 M1 CombatEngine、CombatState、CombatResult、repositories、GameRNG、CharacterState 与 StatCalculator 当前接口。
5. 运行现有完整 M0 + M1 测试。
6. 确认基线仍为 Godot 4.7.2、11 suites、1720 assertions、0 failures。
7. 运行 M1 CLI Battle Demo，并确认 Golden / FPS / same-seed 基线未回归。
8. 确认本轮正式 GDD 已为 v0.1.3，Balance 仍为 v0.1.1。

## 停止条件

- 文档之间存在未定案冲突。
- Issue #3 尚未完成开工架构 Review。
- M1 baseline 测试失败。
- 需要改变 M1 正式战斗规则才能继续。

---

# M2-01 session_runtime 配置、BalanceRepository / Validator

## 新增

```text
data/balance/session_runtime.json
```

## 修改

```text
scripts/core/balance_repository.gd
scripts/core/balance_validator.gd
tests/test_balance_repository.gd
tests/test_balance_validator.gd
```

## 配置字段

- `encounter_transition_seconds = 0.5`
- `revive_delay_seconds = 5.0`
- `boss_failures_before_fallback = 3`
- `boss_bottleneck_hint_seconds = 180.0`
- `max_session_transitions_per_advance = 10000`

## Validator 要求

- shared `schema_version` 必须是代码支持版本。
- shared `balance_version` 必须与其他 Balance 文件一致，保持 `0.1.1`。
- encounter transition 必须为正数。
- revive delay 必须为正数。
- Boss fallback threshold 必须为正整数。
- Boss bottleneck hint 必须为正数。
- max transitions 必须为正整数。
- 不把这些字段写成生产 Validator 的特定 M2 内容数量常量。

## 验收

- BalanceRepository 能加载并返回 deep-copy `session_runtime`。
- 缺失、类型错误、零值、负值、非整数阈值均有失败测试。
- M0 / M1 全部 Balance 测试继续通过。

---

# M2-02 CombatResult termination_reason 与 CombatEvent 增量接口

## 修改

```text
scripts/combat/combat_result.gd
scripts/combat/combat_state.gd
scripts/combat/combat_engine.gd
tests/test_combat_engine.gd
```

## CombatResult

新增：

`termination_reason: String`

要求：

- `_end_battle(outcome, reason)` 将 reason 写入结果。
- `to_dictionary()` 包含该字段。
- 与 `battle_ended.payload.reason` 一致。
- `outcome` 仍只有 victory / defeat / timeout。
- unit death、max duration、max processed events 都有精确测试。

## Incremental CombatEvent API

新增：

`get_events_since(sequence_exclusive: int) -> Array[Dictionary]`

要求：

- `<= 0` 返回全部现有事件。
- 只返回 sequence 更大的事件。
- 无增量返回空数组。
- 利用连续 sequence 直接计算起始 index，不从 events[0] 全扫描。
- 返回 deep copy，外部修改不污染 CombatState。
- 原 `get_events()` 行为不变。

## 验收

- M1 现有 10/30/60/run_to_completion 规范化事件序列完全不变。
- M1 t=0 average DPS、multi-hit guard、burn 与 snapshot tests 全部通过。
- 新增 cursor 边界 / copy isolation / termination reason 测试。

---

# M2-03 BattleSessionState / Controller、session seed stream 与跨 phase delta

## 新增建议

```text
scripts/session/battle_session_state.gd
scripts/session/battle_session_controller.gd
tests/test_battle_session_controller.gd
```

如职责清晰需要，可独立：

```text
scripts/session/session_event.gd
```

## 修改建议

```text
scripts/core/game_rng.gd
tests/test_game_rng.gd
```

## BattleSessionState

实现 spec 第 3 节的 phase、pause、progress、timer、seed、last result、technical reason 与 Session event 状态。明确区分：

- `start_attempt_serial` / `last_start_attempt_seed`：所有已分配 seed 的 start attempt
- `battle_serial` / `last_battle_seed`：`start_battle()` 接受成功的 encounter
- `pending_challenge_stage`：尚未在 encounter 边界应用的 Boss challenge request

State 必须独立于 UI / Node，不保存当前 CombatEngine reference，不提前实现 Save。

## BattleSessionController 基础

- 依赖通过构造或明确初始化注入。
- 创建每场全新 EnemyState、CombatEngine、CombatState 与 combat RNG。
- 每场开始时读取当前 CharacterState 并调用 StatCalculator。
- Controller 持有 active Engine、该场固定 metadata、per-engine CombatEvent cursor 与 Session 级 bridge queue。
- 维护 attempt serial、battle serial、两种 last seed 与 encounter started event。
- 任一 pre-flight / start failure 都进入 technical stop，不伪装成 defeat。

## Encounter pre-flight / seed allocation

按 spec 第 6～7 节实现严格两阶段：

1. Pre-flight 验证依赖、runtime config、Stage、Character/Stats、存活 Enemy、profession/Skill；这一阶段禁止调用 session RNG。
2. Pre-flight 失败：seed call count=0，两个 serial 不增加，不产生 encounter started。
3. Pre-flight 通过后，每个 start attempt 恰好分配一个 battle seed，并立即增加 attempt serial。
4. Seed 分配后创建 combat RNG / Engine，再调用 `start_battle()`。
5. Start 接受成功后才增加 battle serial、更新 last battle seed 并产生 encounter started；t=0 accepted battle 也计入。
6. Start 异常拒绝时 seed 已消费且不得回滚 / 复用；battle serial 不增加，进入 technical stop。

## GameRNG 扩展

若增加 `next_seed()` / `next_int()`：

- 不改变现有 `next_float()` 行为。
- 一个通过 pre-flight 的 start attempt 对应 session RNG 的一次调用。
- 同 seed 在同 Godot 4.7.x 构建内可重现。
- 增加独立 seed sequence 测试。

## CombatEvent 跨场 bridge

- 使用 Engine `get_events_since()` 实现 Controller 内部 drain。
- Start 接受后、每次 Engine advance 后、解释结果前与替换 / 释放 Engine 前都必须 drain。
- 每条 envelope 保存连续 stream sequence、battle serial、固定 stage / seed、combat sequence 与完整 event dictionary。
- `drain_pending_combat_events()` 返回 queue 的 deep copy 后清空 queue；允许一次返回多个 battle serial。
- UI / 日志读取不消耗 RNG，不改变 Session / CombatState。
- MainController 不维护 per-engine cursor。

## Session event history

M2 可保留完整 Session event history 供测试，但同时提供 Session 级增量读取；UI 不得每帧复制完整 history。在长期 soak / 后续里程碑前记录 bounded history 或流式策略待办，本轮不实现复杂 ring buffer。

## advance(delta) 核心循环

- Pause / idle / technical stop 的正式语义明确。
- battle phase 使用 CombatEngine 前后 simulation time 计算真实 consumed delta。
- timer phase 使用 min(remaining, timer)。
- phase 边界后继续消费 leftover delta。
- 每次 transition 计数并受 max transitions guard 保护。
- t=0 battle 结束后必须进入正 0.5 秒 intermission。
- Session events sequence 严格递增、session_time 非递减、返回副本。
- 一次 advance 跨过多个 encounter 时，所有 Engine 事件先进入 bridge queue，再允许替换 Engine。

## 验收

- 不依赖 SceneTree 的测试能启动并推进一场 encounter。
- session RNG 与 combat RNG 是不同实例。
- Pause 不消耗 RNG / 时间。
- leftover delta fixture 通过。
- t=0 encounter 不形成无限循环。
- transition guard 进入 technical stop。
- invalid Stage / Enemy / Skill pre-flight 的 seed call count 为 0。
- 注入 start rejection 后 seed call count 为 1、attempt serial 增加、battle serial 不增加。
- 一次 advance 跨多个 battle 后 bridged CombatEvent 无丢失。

---

# M2-04 推进、intermission、revive、Boss fallback 与 technical stop

## 实现范围

- 首次连续通关识别
- `highest_cleared_stage`
- `highest_stable_normal_stage`
- 0.5 秒 intermission
- 已通关 Stage 重复刷取
- Stage 50 progression complete / repeat
- normal / elite defeat 后 5 秒 revive
- Boss failure stage / streak
- Boss 第三次失败后 revive 再 fallback
- `progression_blocked_by_boss`
- `continue_challenge()` pending next-encounter request
- CombatResult timeout → technical stop

## 硬规则

- 类型读取 stage `enemy_type_id`，不得按关卡号猜 Boss。
- fallback 目标是 highest stable normal，不是上一关或最近成功的 Elite。
- 第三次 Boss defeat 也必须完成 5 秒 revive 后才 fallback。
- fallback Stage victory 后继续该 Stage，不自动爬回卡点。
- active battle 期间 current stage 始终等于当前 encounter Stage，任何输入不得中途改写。
- continue challenge 只在 blocked 状态登记 `pending_challenge_stage = highest_cleared + 1`，不销毁 Engine、不立即改 Stage / blocked / streak。
- pending challenge 在 fallback victory 的 0.5 秒 intermission 或 defeat 的 5 秒 revive 完成后，于下一 encounter 边界应用并重置 challenge streak。
- 重复 continue challenge 幂等；非 blocked 状态返回 false / no-op。
- timeout 不计 victory / defeat，不改进度、不 revive、不 fallback。
- Stage 50 后不得创建 Stage 51。
- 本任务不调用任何 Reward / Loot 服务。

## 自动测试

- Stage 1 首胜推进。
- normal / elite defeat 同关复活。
- 已通关关重复胜利不推进。
- Stage 50 首胜与重复刷取。
- Boss 第 1 / 2 / 3 次失败全过程。
- Stage 10 → Stage 8 fallback fixture。
- fallback 后重复 Stage 8。
- active Stage 8 battle 中请求 continue challenge：当前场身份不变，victory / defeat 分别完成 intermission / revive，下一 encounter 才到 Stage 10。
- 重复 continue challenge 不累计请求，应用时 streak / blocked / pending 状态正确重置。
- max duration / max events 两种 technical stop。

---

# M2-05 最小中文 Main Scene 与实时显示

## 新增建议

```text
scenes/main/main.tscn
scripts/main/main_controller.gd
scripts/ui/combat_log_formatter.gd
tests/test_combat_log_formatter.gd
```

## 修改

```text
project.godot
```

## Main Scene

- `run/main_scene` 指向 `scenes/main/main.tscn`。
- 保持 1280 × 720。
- 使用原生 Control / Container / Label / ProgressBar / RichTextLabel / Button / OptionButton。
- 不加入复杂动画、角色立绘或新美术资源。

## MainController

- `_process(delta)` 只调用 `BattleSessionController.advance(delta)`。
- 不保存当前 CombatEngine 或 per-engine `last_consumed_combat_sequence`。
- 通过 `BattleSessionController.drain_pending_combat_events()` 读取 Session 级跨场 envelope。
- 一次 drain 可以格式化来自多个 battle serial 的事件，不能因 Engine 已替换而丢弃旧场事件。
- 使用 SessionState / Result 刷新 HP、stage、phase、统计和按钮。
- 不计算伤害、胜负、复活、推进或 fallback。
- t=0 average DPS sentinel 显示“瞬杀”。

## Combat log

- formatter 只负责简体中文格式化。
- UI 保留约最近 100 条显示记录。
- formatter 不修改 state、不控制 engine、不消耗 RNG。

## 中文与 ID

- profession / realm / region / enemy type 等中文来自 `display_name_zh` 或 UI text catalog。
- 业务逻辑继续使用稳定英文 ID。
- 不显示虚假的动态 Gold。

## 验收

- Headless 可实例化 Main Scene。
- Windows 窗口可启动、开始、暂停并观察真实战斗。
- 控件操作不改变固定 seed 结果。
- 发布构建不显示 Debug Panel 入口。

---

# M2-06 Profession switching 与 next-battle snapshot

## 实现

- 主 UI 使用 professions config 构造职业选择。
- battle + Boss 时拒绝切换。
- battle + normal / elite 时允许更新 CharacterState。
- 当前 CombatState snapshot 不改变。
- 下一场 encounter 重新调用 StatCalculator 和 SkillRepository。
- idle / intermission / revive 可切换，并从下一场生效。
- UI 显示“下场生效”。

## 测试

- normal battle 切 warrior → mage，当前事件/伤害不变，下一场变更。
- elite battle 同样遵守 snapshot。
- Boss battle switch 返回失败且 CharacterState 不变。
- 切职业不修改 foundation。
- 切职业不额外消耗 session / combat RNG。

---

# M2-07 DebugCharacterBuilder、Debug Panel 与 batch simulation

## 新增建议

```text
scripts/debug/debug_character_builder.gd
scripts/debug/debug_panel_controller.gd
scenes/ui/debug_panel.tscn
tests/test_debug_character_builder.gd
```

## Debug gate

- 仅 `OS.is_debug_build()` 或等价明确 gate 下实例化 / 显示。
- 正式发布构建无入口。

## DebugCharacterBuilder

- 从正式 initial stats / progression / professions / equipment slots 构造默认 state。
- 使用正式 `level_up()` 和 breakthrough 路径重建历史 foundation。
- Set Level 不得留下与 level 不一致的 foundation。
- global layer 是唯一权威境界输入；major realm / minor layer 从 Progression 配置映射派生。
- Builder 不接收独立三元组；非法或无法唯一映射的 global layer 直接拒绝，不猜测、不静默修正。
- Debug UI 的 realm / minor selector 必须先转换成唯一 global layer，再调用 Builder。
- 可设置 profession、profession level。
- Debug 重建不要求保留旧 debug state 的永久成长历史。

## Panel 功能

- 设置 Level / realm / layer / Stage / profession / profession level / session seed。
- 添加 Exp / cultivation。
- 输出完整 StatCalculator 最终属性。
- 触发 100 / 1000 次单场 batch simulation。
- Debug Set Stage 正式采用方案 A：只有没有 active battle 时允许；active battle 中返回 false，当前 Stage / snapshot / pending challenge 全部不变。
- 合法 Set Stage 是明确 developer override，可清除旧 pending challenge，但不得推断矛盾的 highest cleared / stable normal；状态不一致时拒绝。

## Batch simulation

- 调用正式 StatCalculator、StageRepository、EnemyFactory、SkillRepository、CombatEngine.run_to_completion()。
- 使用 live CharacterState 的独立副本或 canonical debug state。
- 使用独立 seed stream。
- 不修改 live Session / CharacterState / stage / RNG。
- 输出 win / loss / timeout、平均 duration、平均 DPS。

## 测试

- 多个 level / layer 组合的 canonical foundation。
- global layer 派生 realm / minor layer 的一致性，以及非法映射拒绝。
- profession 变更不污染 foundation。
- active battle 中 Set Stage 被拒绝且 encounter identity 不变。
- batch 前后 live dictionaries、session events、seed stream 完全相同。
- 100 与 1000 次路径调用正式 Engine，不复制公式。

---

# M2-08 M2 自动测试与 Session FPS independence

## 新增 / 更新建议

```text
tests/test_battle_session_controller.gd
tests/test_debug_character_builder.gd
tests/test_combat_log_formatter.gd
tests/test_runner.gd
tests/run_tests.ps1
```

## 必须覆盖

1. M2 spec 第 24 节全部 fixture。
2. 10 / 30 / 60 FPS 跨多场 Session 一致性。
3. battle outcome / seed / stage / phase / Session event / bridged CombatEvent 序列一致。
4. leftover delta 跨 battle → intermission / revive。
5. t=0 连续战斗安全。
6. normal / elite revive。
7. Boss 三连败 Stage 10 → Stage 8 fallback。
8. active fallback battle 中 pending continue challenge 的 victory / defeat encounter-boundary 语义与幂等性。
9. Stage 50 completion。
10. max duration / max events technical stop。
11. Pause / Resume 各 phase 冻结。
12. profession next-battle snapshot。
13. CombatEngine incremental cursor / copy isolation。
14. 跨 battle CombatEvent bridge：大 delta、多 battle serial、deep copy、10/30/60 一致且无丢失。
15. Pre-flight 失败零 seed；start rejection 消耗一个不回滚 seed；正常每 attempt 一个 seed。
16. Debug builder realm / layer 一致性、Set Stage boundary、batch isolation。
17. Main Scene headless instantiate smoke。

## Regression

- M0 全部基线继续通过。
- M1 Golden Mini Battle 精确值不变。
- M1 10/30/60/run_to_completion 完整结果与事件一致。
- same-seed、三职业技能、Rapid Shot RNG、burn、snapshot、600 秒 timeout 全部通过。

测试 runner 继续通过 Godot `--script` 返回明确 exit code：成功 0，失败非 0。

---

# M2-09 Windows / headless smoke、完整回归与 Review patch

## 最终验证

1. 使用 Godot 4.7.x 运行全部 M0 + M1 + M2 tests，0 failures。
2. 运行 Godot headless editor import / project parse smoke。
3. Headless 实例化正式 Main Scene。
4. Windows 窗口启动 Main Scene，验证中文 UI、开始 / 暂停、职业、继续挑战、Debug gate。
5. 重跑 M1 CLI Battle Demo。
6. 验证 Session 10/30/60 FPS fixture。
7. 验证 t=0、timeout、Boss fallback、snapshot、batch isolation。
8. `git diff --check`。
9. 搜索 CombatEngine 不包含 Session / reward / revive / progression 逻辑。
10. 搜索 UI 不包含伤害 / 胜负 / fallback 计算。
11. 搜索生产代码不存在全局不可控 combat / session RNG。
12. 确认没有 Loot、装备、Save、Offline、Boss mechanics 或 M3 内容。

## Review patch

- 通过 intent-to-add / alternate index 包含全部新增 runtime、scene、test 与 UID 文件。
- 明确排除历史 Review patch 和临时文件。
- 生成完整 `m2_review.patch`。
- 不 commit、不 push，先交给 ChatGPT Code Review。

---

# M2 实施完成报告要求

Codex 最终至少报告：

- Godot 版本
- suites / assertions / failures
- M0 / M1 regression
- Golden Mini Battle
- Session 10/30/60 FPS 一致性
- t=0 intermission 安全结果
- timeout technical stop
- Boss fallback / continue challenge
- profession next-battle snapshot
- Debug batch isolation
- Windows / headless smoke
- `git diff --check`
- 完整 Review patch 路径、文件数、大小、SHA-256
- 未解决问题

M2 Approved 前不得 commit / push runtime。不得开始 M3。
