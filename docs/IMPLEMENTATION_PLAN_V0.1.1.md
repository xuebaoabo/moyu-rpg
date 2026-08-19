# 《摸鱼修炼录》Alpha v0.1.1 实现计划

**日期：2026-08-19**  
**状态：准备交给 Codex 实现**

> 目标：严格按照 `DECISIONS.md`、`PROJECT_GDD.md`、`BALANCE_V0.1.1.md` 和 `CODEX_GUIDE.md`，先做一个不依赖美术、能够稳定验证数值与自动战斗的核心原型。

---

## 0. 总体原则

第一批代码不追求“看起来像完整游戏”，而要优先证明以下事情正确：

1. 角色永久根基能正确升级、突破后保留。
2. 职业修正与永久根基完全解耦。
3. 战斗公式与动画/FPS 无关。
4. 怪物 1～50 关数据可以从配置生成。
5. 战斗力计算与实际战斗统计可以同时输出。
6. 所有随机结果能够通过固定种子复现。
7. 以后加入离线计算时无需推翻 CombatEngine。

---

# M0：数据与纯公式层

这是第一优先级。完成前不要做复杂 UI。

## M0-01 Balance 配置

建立数据文件，至少包含：

```text
data/
  balance/
    core_stats.json
    progression.json
    stages.json
    equipment_slots.json
    affixes.json
    professions.json
```

要求：

- v0.1.1 的平衡数字不得散落在 UI 脚本。
- 数据加载失败时必须给出明确错误。
- 配置 key 使用英文稳定标识，中文名称单独存储。

验收：

- 能加载全部 50 关。
- 能加载 8 个装备槽。
- 能加载 3 个职业。
- 能读取角色/职业经验公式参数。

---

## M0-02 CharacterState

建议文件：

```text
scripts/character/character_state.gd
scripts/character/stat_calculator.gd
```

CharacterState 至少保存：

- `level`
- `current_exp`
- `global_layer`
- `major_realm`
- `minor_layer`
- `foundation_hp`
- `foundation_atk`
- `foundation_def`
- `profession_id`
- `profession_level`
- `profession_exp`
- 装备引用
- 槽位强化等级

关键规则：

- 角色升级：HP +6、ATK +1.5、DEF +0.45 永久写入 foundation。
- 境界层突破：Level → 1、当前层经验 → 0，但 foundation 不变。
- 切职业不能修改 foundation。

必须有测试：

1. Lv.1 → Lv.2 后基础根基正确增加。
2. 连升 99 级后累计值正确。
3. 突破后永久属性不减少。
4. 战士切法师再切回来，foundation 完全不变。

---

## M0-03 ProgressionMath

建议文件：

`scripts/core/progression_math.gd`

实现纯函数：

- `exp_to_next_level(level, global_layer)`
- `profession_exp_to_next(level)`
- `cultivation_required(minor_layer)`
- `major_breakthrough_cultivation(major_realm)`

必须验证：

- 第一层 Lv.1→100 累计经验 = 7,429,751。
- 第二层总经验约 12,259,089。
- 职业 Lv.1→30 累计经验 = 175,579。
- 一层→二层修为 = 25,000。
- 八层→九层修为 = 537,356。

所有公式必须是纯函数，可直接单元测试。

---

## M0-04 CombatMath

建议文件：

`scripts/combat/combat_math.gd`

实现：

- 有效防御
- 防御减伤
- 普攻伤害
- 技能倍率伤害
- 暴击判定/暴击伤害
- 技能急速/真实冷却
- Expected DPS
- EHP
- BattlePower

硬上限：

- CRIT 75%
- APS 5.0/s
- Damage Reduction 80%
- HASTE 100%

验收：

初始角色：

- HP 120
- ATK 10
- DEF 5
- APS 1.00
- CRIT 5%
- CDMG 150%

计算出的初始 BattlePower 应约为 132。

---

# M1：敌人与自动战斗

## M1-01 Stage / Enemy 数据

建议：

```text
scripts/combat/stage_repository.gd
scripts/combat/enemy_factory.gd
```

要求：

- 从配置读取 1～50 关。
- 普通/精英/Boss 类型不能写死在 UI。
- Boss 特殊机制以 strategy/component 方式扩展，不要在一个巨大 `if stage == 10` 文件里不断追加。

首轮先验证基础属性，不要求一次实现全部 Boss 特殊机制。

---

## M1-02 Deterministic RNG

建议文件：

`scripts/core/game_rng.gd`

要求：

- 支持传入 seed。
- 暴击、掉落、词条等随机结果都使用统一可测试 RNG 入口。
- 测试中同 seed 必须得到同结果。

禁止核心系统直接到处调用不可控随机函数。

---

## M1-03 CombatEngine

建议文件：

```text
scripts/combat/combat_engine.gd
scripts/combat/combat_state.gd
scripts/combat/combat_event.gd
```

核心要求：

- 不依赖动画帧。
- 不依赖 UI。
- 能使用固定时间步或事件时间轴模拟。
- 普攻、技能 CD、暴击、死亡都由 CombatEngine 决定。
- UI 只消费 CombatEvent。

最小事件：

- `battle_started`
- `attack`
- `skill_cast`
- `damage_dealt`
- `critical_hit`
- `unit_died`
- `battle_ended`

验收：

- 10 FPS / 30 FPS / 60 FPS 下同 seed 战斗结果一致。
- 无 UI 的测试环境可以完整跑一场战斗。
- 能输出击杀时间、总伤害、平均 DPS、暴击次数。

---

# M2：首个可玩竖切

## M2-01 最小中文 UI

只做功能性 UI：

左侧：

- 角色名称
- 等级
- 境界
- 职业
- 战斗力
- HP

中间：

- 当前敌人名称
- 敌人 HP
- 当前关卡
- 简单战斗日志

右侧：

- DPS
- 本次战斗时间
- 金币
- 经验
- 修为

底部：

- 开始/暂停自动战斗
- 上一关/下一关（开发版）
- 职业切换（开发版）

暂时不需要角色立绘和复杂动画。

---

## M2-02 自动推进

规则：

- 普通关首次胜利自动推进。
- 精英/Boss 胜利自动推进。
- Boss 连败 3 次退回最近稳定普通关。
- 死亡无金币/经验/装备损失。
- 5 秒复活。

首轮稳定关判定可以先仅记录最近成功关卡；完整 30 场胜率统计在离线系统前补齐。

---

## M2-03 开发调试面板

仅开发构建显示。

功能：

- 设置 Level
- 添加 Exp
- 添加修为
- 设置境界层
- 设置关卡
- 固定 RNG Seed
- 输出当前完整计算属性
- 跑 100/1000 次战斗模拟

这是长线系统开发的必要工具，不是可选功能。

---

# M3：装备闭环

M0～M2 验证稳定后再开始。

顺序：

1. 装备数据模型
2. 8 个槽位
3. ItemLevel 主属性计算
4. 品质倍率
5. 随机词条
6. 装备掉落
7. 装备穿戴
8. 战斗力对比
9. 自动分解
10. 槽位强化
11. 传奇保底
12. 传奇规则词条

首版必须先把普通/稀有/史诗装备跑通，再做传奇规则词条。

---

# M4：首个完整 Alpha 核心循环

完成条件：

`自动战斗 → 获得经验/金币/修为/装备 → 升级 → 换装备 → 战斗力上涨 → 推关 → Boss 卡点 → 调整 Build → 继续推进`

到这里才算“第一版游戏原型成立”。

之后才进入：

- 本地存档
- 离线收益
- 自动整理/推荐
- 修炼闭关
- 正式 Boss 机制
- 办公模式

---

# Codex 第一条推荐任务

建议不要一次让 Codex 实现整个游戏。

第一条任务范围只包含：

> 阅读 `docs/DECISIONS.md`、`docs/PROJECT_GDD.md`、`docs/BALANCE_V0.1.1.md`、`docs/CODEX_GUIDE.md` 与本文件；实现 M0-01～M0-04。建立数据配置、CharacterState、ProgressionMath、CombatMath 以及对应自动测试。不要实现 UI、装备掉落和完整 CombatEngine。所有 v0.1.1 数值配置化，核心公式写成纯函数。完成后运行测试并说明与文档基线是否一致。

验收通过后，再交 M1。
