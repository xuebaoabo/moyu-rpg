# 《摸鱼修炼录》M1 战斗运行时规格

**设计版本：v0.1.2**  
**日期：2026-08-19**  
**适用范围：M1 敌人与单场自动战斗**  
**状态：正式设计基线，可交给 Codex 实现**  
**数值基线：`BALANCE_V0.1.1.md`**

> 本文件是 M1 的正式设计规格。它扩展 `PROJECT_GDD.md` 的战斗章节，但不修改 v0.1.1 已确定的角色、职业、关卡、装备和成长数值。若旧实现计划中的 M1 描述与本文冲突，以本文为准；结构性决策同步记录在 `DECISIONS.md`。

---

# 0. M1 目标与边界

M1 的目标不是做完整游戏循环，而是完成一个：

**可重复、可测试、与 FPS/UI 无关、以后能支持实时显示和快速模拟的“单场战斗内核”。**

输入：

- `CharacterState` 的战斗开始快照
- 当前职业计算后的最终属性
- Stage / Enemy 数据
- 当前职业的 M1 主动技能
- RNG seed

输出：

- 单场结果：胜利 / 失败 / 超时
- 完整 `CombatEvent` 事件序列
- 战斗耗时
- 总有效伤害 / 承伤
- 平均 DPS
- 普攻次数
- 技能释放次数
- 暴击次数
- 最终双方 HP

## M1 明确不做

- 自动推关
- 连续刷怪循环
- 死亡后 5 秒复活流程
- 经验、金币、修为、职业经验结算
- 装备掉落
- 装备穿戴
- 存档
- 离线收益
- UI
- Boss 特殊机制
- 第二主动技能
- 战士/游侠/法师职业战斗被动的运行时效果
- 传奇词条

这些内容不得为了“顺便完成”而塞进 CombatEngine。

---

# 1. 核心设计：事件时间轴，而不是固定 Tick

M1 正式采用 **event-driven simulated timeline（事件驱动模拟时间轴）**。

CombatEngine 内部维护独立的：

`simulation_time_seconds`

所有实际战斗行为都有明确的模拟时间戳，例如：

- 下一次普通攻击
- 下一次技能可释放时间
- DOT 下一次 Tick
- 状态结束时间

CombatEngine 不以 `_process()`、动画帧、物理帧或 UI 刷新作为伤害发生依据。

## 1.1 为什么不采用固定 30/60 Tick

项目要求：

- 60 FPS 正常模式
- 30 FPS
- 10 FPS 摸鱼模式
- 静态 UI 模式
- 未来离线快速结算

如果战斗逻辑直接绑定帧率，会产生不同 FPS 不同结果、离线难以复用、技能 CD 漂移等问题。

因此正式规则是：

> **FPS 只决定 UI 多久调用一次 CombatEngine；CombatEngine 自己按事件时间处理。**

## 1.2 两种正式运行方式

CombatEngine 至少支持两个入口：

### `advance(delta_seconds)`

用于以后 M2 的实时 UI。

- UI 可以每 1/60 秒调用一次。
- 也可以每 1/10 秒调用一次。
- 一次 `delta` 内如果跨过多个战斗事件，必须按事件时间顺序全部处理。

### `run_to_completion()`

用于：

- 自动测试
- 调试模拟
- 未来离线/批量模拟的基础能力

它直接跳到下一战斗事件，不逐帧等待。

## 1.3 FPS 一致性硬约束

同一：

- 玩家战斗快照
- 敌人
- 技能配置
- RNG seed

分别使用：

- 10 FPS：`advance(0.1)`
- 30 FPS：`advance(1.0 / 30.0)`
- 60 FPS：`advance(1.0 / 60.0)`
- `run_to_completion()`

最终必须得到相同：

- 胜负
- 战斗耗时
- 最终 HP
- 总有效伤害
- 暴击次数
- 普攻/技能次数
- 规范化后的 CombatEvent 序列

时间戳比较可以使用统一的小 epsilon，但不能通过“大范围时间取整”掩盖逻辑差异。

---

# 2. 单场战斗快照

CombatEngine 开始战斗时必须创建独立战斗快照。

## 2.1 玩家快照

快照至少包括：

- `hp`
- `atk`
- `def`
- `aps`
- `crit_rate`
- `crit_damage_multiplier`
- `penetration`
- `haste`
- `skill_damage_multiplier`
- `burn_damage_multiplier`
- `profession_id`
- `profession_level`

当前 HP 在战斗开始时设为最终最大 HP。

## 2.2 快照隔离规则

战斗开始后：

- 外部修改 `CharacterState`
- 切职业
- 加经验
- 后续装备变化

都不得偷偷改变正在进行的这一场战斗。

变化从**下一场战斗**开始生效。

这样可以保证：

- 单场结果可复现
- UI 修改状态不会污染战斗内核
- 未来装备切换不会制造半场前后属性不一致
- 离线模拟可以直接使用历史快照

## 2.3 敌人快照

敌人从 `stages.json` 的运行时关卡数据创建。

至少包括：

- `stage_number`
- `enemy_type_id`
- `max_hp`
- `current_hp`
- `atk`
- `def`
- `aps`

M1 敌人默认：

`APS = 1.0 / 秒`

该值必须来自配置，不写死在 CombatEngine。

M1 敌人：

- 不暴击
- 无穿透
- 无技能
- 无 Boss 特殊机制

这些以后通过数据/组件扩展。

---

# 3. 普通攻击时间规则

玩家普通攻击间隔：

`BasicAttackInterval = 1 / CappedAPS`

`CappedAPS` 使用当前正式 CombatMath 的 APS 上限规则。

如果 APS <= 0：

- 不调度普通攻击
- 引擎不能产生除零或死循环

## 3.1 第一发普通攻击

普通攻击**不在 t=0 立即发生**。

第一发时间：

`battle_start + BasicAttackInterval`

例如：

- APS = 1.0 → 第一发 t=1.0
- APS = 2.0 → 第一发 t=0.5

之后按照自己的普通攻击时间轴继续调度。

## 3.2 敌人第一发

M1 敌人 APS=1.0，因此默认：

`t=1.0` 第一次攻击。

---

# 4. M1 主动技能规则

M1 为三个基础职业各实现**第一个主动技能**，用于验证：

- 技能 CD
- 技能急速
- 单段伤害
- 多段伤害
- 独立暴击
- DOT

第二技能和职业被动不属于 M1。

技能必须数据驱动，建议新增：

`data/balance/skills.json`

## 4.1 技能通用规则

- M1 技能无蓝量/怒气等资源消耗。
- 主动技能在战斗开始时为 Ready。
- 因此第一个主动技能可以在 `t=0` 自动释放。
- 技能冷却从实际释放时刻开始。
- 真实 CD 使用：`CombatMath.real_cooldown(base_cd, haste)`。
- 主动技能和普通攻击使用**独立计时器**。
- 释放技能不会推迟已经安排好的普通攻击。
- 技能 Ready 后自动释放，不需要玩家手操。

## 4.2 直接技能伤害

直接技能伤害：

`RawSkillDamage = ATK × Coefficient × SkillDamageMultiplier`

之后继续使用现有 CombatMath：

- 目标 DEF
- 玩家 PEN
- 暴击

是否可暴击必须由技能数据明确声明，禁止隐式猜测。

## 4.3 战士：重斩

- ID：`warrior_heavy_slash`
- 中文：重斩
- 基础 CD：4.0 秒
- 伤害：180% ATK
- 段数：1
- 可暴击：是

## 4.4 游侠：连射

- ID：`ranger_rapid_shot`
- 中文：连射
- 基础 CD：4.5 秒
- 段数：3
- 每段：70% ATK
- 每一段独立暴击
- 三段发生在同一模拟时间戳，按照 hit 1 → 2 → 3 顺序结算
- 如果目标在中途已经死亡，后续 hit 不再执行，也不再消耗 RNG

## 4.5 法师：火球术

- ID：`mage_fireball`
- 中文：火球术
- 基础 CD：5.5 秒
- 直接伤害：220% ATK
- 直接伤害可暴击：是
- 命中且目标仍存活时施加灼烧

### 灼烧

每秒基础伤害：

`ATK_snapshot × 0.25 × SkillDamageMultiplier_snapshot × BurnDamageMultiplier_snapshot`

之后使用施法者 PEN 和目标**当前** DEF 计算实际伤害。

持续：4 秒。

Tick：

`t+1, t+2, t+3, t+4`

M1 灼烧：

- 默认不能暴击
- 不消耗暴击 RNG
- 施法者 ATK / PEN / 技能倍率 / 灼烧倍率在施加或刷新时做快照
- 目标 DEF 在每次 Tick 时读取当前战斗状态

### 重复施加灼烧

同一来源、同一目标的 `burn` 不叠加多个独立实例。

重复施加时：

1. 刷新 `expires_at = 当前时间 + 4秒`
2. 更新来源伤害快照
3. **不重置已经存在的下一次 Tick 节奏**

目的是避免高技能急速时因为频繁刷新而反而丢失 DOT Tick。

---

# 5. 同一时间戳的确定性结算顺序

同一模拟时间戳出现多个事件时，M1 固定优先级：

1. `status_tick` / DOT Tick
2. 玩家主动技能
3. 玩家普通攻击
4. 敌人普通攻击
5. `status_expire`

未来增加敌人技能或新的状态时，必须扩展明确的 priority，而不是依赖容器遍历顺序。

## 5.1 死亡立即生效

每个伤害 packet 结算后立即检查死亡。

如果目标 HP <= 0：

1. HP clamp 到 0
2. 产生 `unit_died`
3. 产生 `battle_ended`
4. 后续同时间戳尚未处理的攻击不再执行

因此 M1 **不做“双方同时死亡”批量结算**。

当玩家普通攻击和敌人普通攻击刚好同一时间时，因为玩家普通攻击优先，如果玩家先击杀敌人，敌人当次攻击不会再发生。

这是正式确定性规则，而不是 UI 偶然顺序。

---

# 6. 伤害与 HP 精度

战斗运行时：

- HP 使用浮点数
- 伤害使用浮点数
- 中间伤害不为了 UI 显示而 floor
- UI 以后可以自行格式化显示

`damage_dealt` 同时区分：

- `attempted_damage`：公式算出的伤害
- `effective_damage`：目标实际损失的 HP，最多等于伤害前剩余 HP

例如敌人剩余 3 HP，攻击造成 100：

- attempted = 100
- effective = 3
- overkill = 97（可选统计）

DPS 正式使用：

`TotalEffectiveDamage / BattleDuration`

不把 overkill 算进实际 DPS。

当 `duration_seconds <= time_epsilon` 时，`average_dps = 0.0`。这里的 `0.0` 是“战斗瞬间结束，平均战斗 DPS 无可定义值”的 sentinel，不表示真实 DPS 为 0。未来 UI 应显示“瞬杀”，而不是“0 DPS”；M1 本轮不实现该 UI。

---

# 7. RNG 规则

建议新增：

`scripts/core/game_rng.gd`

CombatEngine 不允许直接调用：

- 全局 `randf()`
- 全局 `randi()`
- 其他不可注入随机入口

CombatEngine 必须接收独立 RNG 对象或 seed。

## 7.1 M1 RNG 消耗规则

每一个“允许暴击的伤害 packet”恰好消耗一个暴击 roll。

因此：

- 玩家普通攻击：1 roll
- 重斩：1 roll
- 连射：每实际执行的一段 1 roll
- 火球直接命中：1 roll
- 灼烧 Tick：0 roll
- 敌人普通攻击：0 roll

如果目标在连射第 1 段后死亡，第 2/3 段不会继续，也不会消耗两个额外 roll。

## 7.2 重现性

同一 seed + 同一输入必须得到相同随机序列和战斗结果。

M1 只要求同一项目构建 / Godot 4.7.x 环境内可稳定重现。

如果以后要求不同 Godot 大版本之间也保持完全一致的历史随机序列，再考虑自研固定算法 PRNG；M1 不提前复杂化。

## 7.3 子系统隔离

CombatEngine 使用自己的 RNG 实例。

未来 loot / affix 等系统使用独立 RNG stream，不能因为“多抽了一次装备词条”而改变同一场战斗的暴击序列。

---

# 8. CombatEvent 正式结构

建议：

`scripts/combat/combat_event.gd`

每个事件至少包含：

- `sequence: int`
- `sim_time: float`
- `type: String`
- `source_id: String`
- `target_id: String`
- `payload: Dictionary`

硬约束：

- sequence 严格递增
- sim_time 非递减
- UI 只能消费事件，不通过动画回调反写战斗结果

M1 最低事件类型：

- `battle_started`
- `skill_cast`
- `attack`
- `critical_hit`
- `damage_dealt`
- `status_applied`
- `status_tick`
- `unit_died`
- `battle_ended`

重复 DOT 刷新可以继续使用 `status_applied`，payload 标记 `refreshed=true`。

---

# 9. CombatState 与 CombatResult

建议：

```text
scripts/combat/combat_state.gd
scripts/combat/combat_result.gd
```

CombatState 保存正在进行的战斗状态，不等于可长期存档的 CharacterState。

至少包含：

- simulation_time
- player snapshot
- enemy state
- current HP
- next player basic attack time
- next enemy basic attack time
- skill ready times
- active statuses
- event sequence
- metrics
- battle status

CombatResult 至少包含：

- `outcome`: `victory | defeat | timeout`
- `duration_seconds`
- `player_hp_remaining`
- `enemy_hp_remaining`
- `player_effective_damage`
- `enemy_effective_damage`
- `average_dps`
- `player_basic_attack_count`
- `enemy_basic_attack_count`
- `skill_cast_count`
- `critical_hit_count`
- `damage_packet_count`
- `event_count`
- `seed`

---

# 10. StageRepository / EnemyFactory

建议：

```text
scripts/combat/stage_repository.gd
scripts/combat/enemy_state.gd
scripts/combat/enemy_factory.gd
```

## 10.1 StageRepository

职责：

- 从 BalanceRepository / `stages.json` 读取运行时关卡
- 按 stage number 查询
- 返回 deep copy 或只读语义的数据

禁止：

- 在运行时重新套 baseline_generation 公式覆盖 stages.json
- 在 UI 里自己构造敌人数据

`stages.json` 继续是 1～50 关运行时真相源。

## 10.2 EnemyFactory

职责：

把 Stage 数据转换成战斗用 EnemyState。

M1 默认 APS 从 combat runtime 配置读取：

`1.0`

不得在 CombatEngine 里出现：

`if stage == 10`

或：

`if enemy_type == boss then ...特殊机制...`

未来 Boss 机制通过 strategy/component/registry 挂载。

---

# 11. M1 运行时配置

建议新增：

`data/balance/combat_runtime.json`

至少包含：

- `default_enemy_aps = 1.0`
- `max_battle_duration_seconds = 600.0`
- `time_epsilon`
- 同时间戳 priority 配置或稳定 priority ID

这些值不能散落为 CombatEngine 魔法数字。

`combat_runtime.json` 和 `skills.json` 在 M1 中继续使用与现有 Balance 数据一致的 shared `balance_version`，当前为 `0.1.1`。设计文档版本 v0.1.2 与 Balance 数据包版本不是同一概念。

---

# 12. 安全终止规则

CombatEngine 必须有技术安全阀，防止错误配置导致无限循环。

M1：

`MaxBattleDuration = 600 秒模拟时间`

达到后仍未结束：

- outcome = `timeout`
- emit `battle_ended`
- 不伪装为 victory/defeat

另外建议有足够高的 `max_processed_events` 技术保护，但它属于防 Bug 保险，不应作为正常平衡规则。

GDD 中 Boss 超过 180 秒提示 Build 瓶颈仍属于未来 UI 规则，不等于 M1 的 600 秒技术 timeout。

---

# 13. Boss 机制扩展边界

M1 Boss 只使用 `stages.json` 的基础：

- HP
- ATK
- DEF
- 默认 APS

`PROJECT_GDD.md` 中已有的 5 个 Boss 特殊机制不在本轮实现。

但 CombatEngine 架构不得把未来 Boss 机制逼成：

```text
if stage == 10
elif stage == 20
...
```

未来应通过：

- mechanic ID
- component
- strategy
- registry

之一组合实现。

---

# 14. CombatEngine 的职责边界

CombatEngine **只负责单场战斗**。

它不知道：

- 玩家当前最高关
- 下一关是多少
- 这场应该给多少金币
- 是否第一次击败 Boss
- 连败次数
- 复活等待
- 是否离线

CombatEngine 输出 `CombatResult + CombatEvents`。

以后：

- M2 BattleLoop / Progression 层决定是否开始下一场
- RewardService 决定经验/金币/修为
- LootService 决定掉落
- OfflineSimulator 决定如何批量结算

这样 CombatEngine 才能长期复用。

---

# 15. M1 测试基线

M1 新测试不得只复制实现公式。至少包含以下独立行为测试。

## 15.1 Golden Mini Battle

构造不依赖正式 Stage 平衡表的最小战斗：

玩家：

- HP 100
- ATK 10
- DEF 0
- APS 1
- CRIT 0
- 无技能

敌人：

- HP 25
- ATK 4
- DEF 0
- APS 1

规则下应发生：

`t=1`
- 玩家打 10 → 敌人 15
- 敌人打 4 → 玩家 96

`t=2`
- 玩家打 10 → 敌人 5
- 敌人打 4 → 玩家 92

`t=3`
- 玩家打 10 → 敌人死亡
- 敌人同时间戳攻击不再执行

正式结果：

- victory
- duration = 3.0
- player HP = 92
- enemy HP = 0
- player effective damage = 25
- enemy effective damage = 8
- 玩家普通攻击 3 次
- 敌人普通攻击 2 次

这个测试用于固定同时间戳优先级和 effective damage 定义。

## 15.2 FPS Independence

同一场正式或 fixture 战斗分别用：

- 10 FPS
- 30 FPS
- 60 FPS
- run_to_completion

结果及规范化事件序列一致。

## 15.3 RNG Determinism

- 同 seed、同输入 → 相同事件序列
- 可注入 scripted/test RNG 验证每个可暴击 packet 的 roll 消耗数量

## 15.4 Skill Tests

分别验证：

- 重斩：180%、4s、可暴击
- 连射：3 × 70%，三段独立暴击，中途死亡停止后续 hit
- 火球：220%、可暴击
- 灼烧：4 Tick、25% snapshot ATK、不可暴击
- 灼烧刷新不重置 next tick cadence
- HASTE 会缩短技能 CD
- 技能计时与普攻计时独立

## 15.5 Snapshot Isolation

战斗开始后修改源 CharacterState / profession，不改变已经运行中的战斗快照。

## 15.6 Timeout

构造双方无法击杀的 fixture，600 秒后明确得到 timeout，不能卡死。

## 15.7 Regression

M0 现有全部测试必须继续通过。

---

# 16. 建议文件结构

M1 建议新增：

```text
data/balance/
  combat_runtime.json
  skills.json

scripts/core/
  game_rng.gd

scripts/combat/
  stage_repository.gd
  enemy_state.gd
  enemy_factory.gd
  skill_repository.gd
  combat_event.gd
  combat_state.gd
  combat_result.gd
  combat_engine.gd

tests/
  test_game_rng.gd
  test_stage_repository.gd
  test_enemy_factory.gd
  test_skill_repository.gd
  test_combat_engine.gd

tools/
  m1_battle_demo.gd
```

允许 Codex 根据现有代码结构做小幅调整，但不得合并成一个巨型 CombatEngine 或把 runtime 状态塞回 CharacterState。

---

# 17. M1 开发演示入口

为了让项目在没有 UI 时也能“看见战斗在跑”，M1 必须提供开发演示：

`tools/m1_battle_demo.gd`

建议命令：

```powershell
& "C:\Tools\Godot\godot.exe" --headless --path . --script res://tools/m1_battle_demo.gd -- --stage=1 --profession=warrior --seed=12345
```

至少输出：

- 当前关卡/敌人
- 玩家职业与最终属性
- 关键战斗事件时间线
- 暴击标记
- 最终胜负
- 战斗耗时
- 玩家剩余 HP
- 总伤害 / DPS

这个 Demo 必须调用正式 CombatEngine，禁止复制另一套战斗公式。

---

# 18. M1 完成标准

只有全部满足才可进入 M2：

1. 50 关 Stage 数据均可创建 EnemyState。
2. 同 seed 战斗可重复。
3. 10 / 30 / 60 FPS 与 run_to_completion 结果一致。
4. Golden Mini Battle 完全符合本文件。
5. 三职业第一主动技能全部按配置运行。
6. CombatEngine 不引用 UI / 场景动画。
7. CombatEngine 不发经验、金币、装备或修为。
8. CombatEngine 不负责自动推关和复活。
9. Battle snapshot 与 CharacterState 隔离。
10. 600 秒技术 timeout 生效。
11. M0 全部测试继续通过。
12. M1 Demo 可以通过 Godot CLI 独立运行并打印战斗结果。
13. `git diff --check` 通过。
14. 无新增未记录的正式设计规则。
