# Codex / AI 开发规范

本文件约束 Codex、Copilot 和其他 AI 工具对本仓库进行代码开发时的行为。

## 1. 真相源优先级

结构与产品方向：

1. `docs/DECISIONS.md`
2. 当前里程碑的最新正式规格（例如 `docs/M1_COMBAT_SPEC_V0.1.2.md`）
3. `docs/PROJECT_GDD.md`

当前正式数值：

4. 最新版本的 `docs/BALANCE_*.md`
5. `docs/CHANGELOG.md`
6. 当前代码与数据文件
7. 聊天中的临时描述

当前里程碑规格只在其明确覆盖的范围内比 GDD 更具体；不属于该规格范围的产品结构仍以 Decisions + GDD 为准。

如果最新 Balance 文件与旧 GDD 的具体数值存在冲突，**仅在数值/成长规则范围内以最新 Balance 为准**；结构性方向以 Decisions + 当前里程碑规格 + GDD 为准。

如果聊天内容与文档冲突，必须先更新文档，再修改代码。

## 2. 当前技术基线

- Godot 4.7.x
- GDScript
- Windows 10/11
- 简体中文第一优先
- 单机优先
- 数据驱动

## 3. 当前正式设计版本

- GDD 结构基线：v0.1.2
- M1 战斗运行时规格：v0.1.2
- 当前 M1 规格：`docs/M1_COMBAT_SPEC_V0.1.2.md`
- 数值基线：v0.1.1
- 当前数值文件：`docs/BALANCE_V0.1.1.md`

Codex 开始 M1 前必须依次阅读：

1. `docs/DECISIONS.md`
2. `docs/M1_COMBAT_SPEC_V0.1.2.md`
3. `docs/PROJECT_GDD.md`
4. `docs/BALANCE_V0.1.1.md`
5. `docs/CODEX_GUIDE.md`
6. `docs/M1_IMPLEMENTATION_PLAN_V0.1.2.md`
7. 对应 GitHub Issue

## 4. 目录约定

```text
scenes/
  main/
  battle/
  character/
  ui/

scripts/
  core/
  combat/
  character/
  equipment/
  profession/
  cultivation/
  loot/
  offline/
  save/

data/
  balance/

assets/
  icons/
  sprites/
  fonts/

tests/

tools/

docs/
```

## 5. 架构硬规则

- 战斗逻辑不得依赖动画帧。
- 战斗结果由独立 CombatEngine / combat domain 计算。
- M1 CombatEngine 使用事件驱动模拟时间轴，不绑定固定 Tick / FPS。
- M1 CombatEngine 只负责单场战斗，不负责奖励、推关、复活、掉落或 UI。
- 战斗开始时使用独立 CombatState 快照；运行中的战斗不得直接引用可变 CharacterState 作为实时真相源。
- UI 只消费 CombatEvent / CombatResult，不通过动画信号决定实际伤害。
- 存档数据必须独立于场景节点。
- 内容定义优先放在数据文件，而不是硬编码进脚本。
- 所有随机系统必须可注入随机种子，方便测试与复现。
- Combat RNG 与未来 Loot/Affix RNG 必须使用独立随机流。
- 所有长期成长数值应避免只支持固定上限写死。
- 离线收益使用快速结算，不逐帧模拟离线时长。
- 角色等级永久根基与职业战斗修正必须分开存储、分开计算。
- 境界层突破不得删除已获得的永久根基属性。
- Boss 特殊机制未来使用 mechanic/component/strategy/registry 扩展，禁止在 CombatEngine 里用大量 `if stage == N`。

## 6. 数值实现规则

以下内容必须配置化/数据化：

- 角色经验公式与境界层倍率
- 职业经验公式与里程碑
- 修为需求
- 怪物 HP / ATK / DEF / 奖励
- 敌人默认 APS 等 M1 runtime 参数
- 技能 CD、倍率、段数、是否可暴击、DOT 参数
- 装备槽位 Base
- 品质倍率
- 词条 Tier 范围
- 装备掉率与传奇保底
- 槽位强化金币/精华成本
- 战斗力公式

不得把当前具体平衡数字散落在多个 UI 或战斗脚本中。

## 7. M1 战斗运行时硬约束

- 普攻第一发在 `1 / APS`，不是 t=0。
- M1 第一主动技能在 t=0 Ready 并自动释放。
- 技能和普通攻击是独立计时器。
- 同时间戳顺序按 M1 spec：DOT Tick → 玩家技能 → 玩家普攻 → 敌人普攻 → 状态过期。
- 每个伤害 packet 后立即死亡检查；死亡后取消尚未处理的同时间戳后续攻击。
- HP 和伤害内部使用浮点；DPS 使用 effective damage，不计 overkill。
- 每个允许暴击的实际伤害 packet 恰好消耗一次 combat RNG roll。
- CombatEngine 必须同时支持实时 `advance(delta)` 与快速 `run_to_completion()`。
- 10/30/60 FPS 与快速模拟必须在同 seed 下得到一致结果。
- M1 600 秒只是一场战斗的技术 timeout，不等于 GDD 的 180 秒 Boss UI 提示规则。

## 8. 开发调试入口

正式成长节奏故意较长，开发构建必须逐步支持：

- 设置角色等级/经验
- 设置境界与小层
- 添加修为
- 设置关卡
- 添加金币与装备精华
- 指定 ItemLevel / 品质 / 词条生成装备
- 模拟离线 1h / 8h / 24h / 7d
- 一键设置职业 Lv.30
- 固定 RNG 种子
- 输出 DPS、承伤、暴击率、技能占比、击杀时间

M1 必须先提供无 UI 的 `tools/m1_battle_demo.gd`，直接调用正式 CombatEngine 输出单场战斗事件和结果。

调试入口不得出现在正式发布构建中。

## 9. 代码质量要求

- 单个脚本职责清晰，避免巨型 God Object。
- 核心公式写成可单测的纯函数。
- 重要常量不要散落魔法数字，放入配置或数据定义。
- CombatEvent sequence 必须严格递增，sim_time 必须非递减。
- StageRepository 返回独立数据，不允许运行时用 baseline formula 覆盖 `stages.json`。
- CombatEngine 不直接发奖励。
- 对存档 Schema 做版本字段和迁移入口。
- 新增系统时优先考虑向后兼容已有存档。
- 中文 UI 文案与内部 key 分离，为未来国际化预留空间。
- 浮点主属性在最终汇总/显示阶段再取整，避免中间步骤累计误差。

## 10. 当前开发顺序

已完成：

- M0：Balance 配置、角色根基、职业即时属性、ProgressionMath、CombatMath、测试基础

当前：

- M1：Stage/Enemy、GameRNG、Primary Skills、CombatState/Event/Result、单场 CombatEngine、CLI Demo

之后：

- M2：最小中文 UI、自动推进、失败/复活循环、开发调试面板
- M3：装备闭环
- M4：首个完整 Alpha 核心循环
- 存档 / 离线 / 自动整理 / 正式 Boss 机制 / 办公模式

## 11. 每次代码改动前

Codex 应先：

1. 阅读相关 Decision。
2. 阅读当前里程碑正式规格。
3. 阅读 GDD 对应章节。
4. 阅读最新 Balance 文件对应章节。
5. 检查现有数据结构和测试。
6. 明确此次改动是否改变正式设计。

若改变正式设计，先更新文档和 CHANGELOG；不得自行替设计侧拍板。

## 12. 每次代码改动后

至少完成：

- 运行 M0 + 当前里程碑全部相关测试。
- 检查固定 seed 重现性。
- 检查是否引入 UI/FPS 对战斗结果的依赖。
- 检查 `git diff --check`。
- 检查是否破坏已有配置 Schema 或存档兼容预留。
- 检查中文显示名与内部 ID 是否分离。
- 检查数值是否符合最新正式文档。
- 如实现正式新规则，同步更新 CHANGELOG。

## 13. 禁止事项

- 不得为了快速实现而把单件装备、单个 Boss 的逻辑散落硬编码在 UI 脚本中。
- 不得以动画信号决定实际伤害时机。
- 不得让 CombatEngine 负责关卡奖励、掉落、最高关或复活。
- 不得直接在 CombatEngine 中调用全局不可控 RNG。
- 不得未经文档修改就擅自重写核心公式。
- 不得添加体力、签到、充值战力等与项目红线冲突的设计。
- 不得用新的高阶系统直接让旧成长系统整体失效。
- 不得为了方便测试而压缩正式玩家的长期成长曲线。
