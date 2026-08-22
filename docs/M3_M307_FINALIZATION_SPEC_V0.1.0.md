# 《摸鱼修炼录》M3-07 Debug、测试与最终回归规格

版本：v0.1.0  
状态：Design Review Approved / Implementation Pending

本文件是 `docs/M3_EQUIPMENT_SPEC_V0.1.1.md` 的 M3-07 收尾补充规格。除本文件明确补充的 Debug、UX 收尾、测试与最终验收规则外，M3-01～M3-06 已批准规则全部保持不变。

M3-06 已批准 checkpoint：

`06a49a51b34b6b7cacd62862611d97c18141fbc8`

当前正式回归基线：

- 35 suites
- 5873 assertions
- 0 failures
- Main Scene headless smoke 通过
- 10 / 30 / 60 FPS、same-seed replay、large-delta 通过
- `git diff --check` 通过

---

# 1. M3-07 目标

M3-07 是 M3 最后一个实现阶段，只负责：

1. 补齐正式 Debug 装备生成工具。
2. 收掉 M3-06 已知但非 blocker 的装备 UI 语义问题。
3. 增加装备闭环长运行 / 边界测试。
4. 完成 M3 全量最终回归、状态文档与 Issue 收尾准备。

M3-07 不新增新的装备玩法系统，不提前进入 M4。

---

# 2. Debug 装备生成

## 2.1 正式能力

开发调试面板必须支持显式指定：

- Equipment Template
- ItemLevel
- Rarity
- seed

然后生成一件真实 `EquipmentInstance` 并加入 live `EquipmentInventory`，使开发者可以直接在正式 EquipmentPanel 中查看、比较并通过 `EquipmentManager` 手动穿戴。

Debug 生成不自动装备，不直接修改 `EquipmentLoadout`。

## 2.2 复用正式生成器

Debug 不实现第二套装备数值公式。

必须复用：

`EquipmentRepository + AffixRepository + EquipmentGenerator`

主属性、Affix 数量、Tier、roll 值全部继续由正式 M3 装备生成逻辑决定。

## 2.3 Debug RNG 隔离

每次 Debug 生成请求使用该请求 seed 创建独立 Debug RNG。

Debug RNG 不得复用或消费：

- Session RNG
- Combat RNG
- root Loot seed stream
- per-victory Loot RNG

同一 Template + ItemLevel + Rarity + seed 必须生成相同的数值内容：

- main_stats
- Affix ID 顺序
- Tier
- Affix value

`instance_id` 不属于上述数值确定性比较。

## 2.4 Debug instance_id

Debug instance ID 必须：

- 非空
- 不消费 RNG
- 与当前 Inventory 和 Loadout 中所有 instance_id 不冲突
- 重复执行完全相同的 Debug 请求也能获得新的唯一实例

建议使用 `debug-...` 前缀 + 单调 serial / collision-safe suffix。允许基于 seed、Template、ItemLevel、Rarity 与 serial 组合，但不得使用随机 roll 解决冲突。

## 2.5 正式写入边界

Debug 生成成功后通过 `EquipmentInventory` 公共 API 加入 live Inventory。

不得调用私有 transfer API，不得绕过 `EquipmentManager` 修改 Loadout。

如果 generation 或 Inventory insert 失败：

- 不产生半件装备
- 不改变 Loadout
- 不改变任何正式 RNG 状态
- Debug Panel 显示可诊断错误

## 2.6 Debug UI

现有开发调试面板增加“装备生成”区域，至少包含：

- Template 下拉框
- ItemLevel 输入
- Rarity 下拉框
- seed 输入
- “生成到背包”按钮
- 最近一次生成结果 / 错误状态

Template / Rarity 显示名称优先来自正式 Repository / Balance。

Debug 工具只在既有 debug-tools 条件成立时可见；release / debug disabled 路径不得暴露该工具。

---

# 3. M3-06 UX 收尾

## 3.1 核心属性比较显示

EquipmentPanel 的八个核心最终属性比较应明确显示：

`当前值 → 预览值（delta）`

至少覆盖：

- HP
- ATK
- DEF
- APS
- CRIT
- CDMG
- PEN
- HASTE

仍然使用 `EquipmentComparisonService` 已计算结果，不新增第二套计算公式。

显示层允许格式化小数 / 百分比，但不得修改计算值。

## 3.2 “下一场生效”操作提示生命周期

active battle 中成功 equip / swap / unequip 后，继续显示：

“已换装，将从下一场战斗开始生效。”

该提示必须在操作后的下一次 encounter 已实际开始、最新 Loadout 已进入新 `CombatState` snapshot 后自动清除或切换为普通状态。

不得仅按时间自动消失，也不得通过重建当前 battle 达成。

装备面板的一般说明“战斗中换装仅影响下一场战斗”可以继续保留。

---

# 4. 长运行与边界测试

M3-07 必须在现有 M3-06 测试基础上增加以下覆盖。

## 4.1 Debug Equipment 测试

至少验证：

- 指定合法 Template / ItemLevel / Rarity / seed 可生成并加入 Inventory。
- 同输入同 seed 的数值内容 deterministic。
- 重复同请求 instance_id 仍唯一。
- instance_id 不与 Inventory / Loadout 冲突。
- Debug 请求不消费 Session / Combat / Loot RNG。
- 非法 Template / ItemLevel / Rarity 不修改 Inventory / Loadout。
- Debug 生成装备可被 EquipmentPanel 看到，并可通过正式 `EquipmentManager` 穿戴。
- debug disabled 时对应工具不可用。

## 4.2 Inventory / Loot soak

增加不依赖真实帧率的应用层 soak：

- 连续处理大量合法 victory 事件（建议至少 1000 个事件）。
- SessionLootBridge cursor 不重复消费。
- 所有生成 instance_id 保持唯一。
- Inventory ownership 不出现重复实例。
- 重复 process 在无新事件时不新增 Loot。
- 不发生 runtime error / collector partial mutation。

如果 normal drop chance 导致部分 victory 无装备，断言应基于实际 LootResult，而不是假设每场都掉装备。

## 4.3 UI 稳定性

继续锁定 M3-06 render signature 优化：

- no-op refresh 不 rebuild InventoryList / LoadoutList。
- selection 保持。
- 非零 scroll position 保持。
- 新 Loot 只触发必要 Inventory rebuild。
- equip / swap / unequip 触发必要列表刷新。

## 4.4 战斗快照

继续覆盖：

- active battle 中换装不改变当前 CombatState / CombatResult。
- 下一 encounter 使用最新 Loadout。
- “下一场生效”操作提示在新 encounter 开始后正确结束。

---

# 5. M3 最终回归

M3-07 完成后必须运行完整正式测试：

- M0
- M1
- M2
- M3-01
- M3-02
- M3-03
- M3-04
- M3-05
- M3-06
- M3-07

继续验证：

- 10 FPS
- 30 FPS
- 60 FPS
- same-seed replay
- large-delta
- Main Scene headless smoke
- Debug Panel / Debug Equipment smoke
- `git diff --check`

不得因为 M3-07 Debug 工具改变正式 production deterministic 行为。

---

# 6. M3-07 明确不包含

M3-07 不实现：

- Save / Load
- Offline 收益
- 装备强化
- 宝石
- 洗练
- 套装
- Legendary Rule Affix
- 自动装备
- 自动推荐 / 装备评分
- 自动分解 / 手动分解
- Inventory 容量 / overflow
- 收藏 / 锁定
- 高级筛选 / 搜索 / 排序
- 拖拽换装
- Boss 首杀特殊掉落
- Legendary pity
- Elite quality upward reroll
- 新职业 / 新技能 / 新战斗机制
- M4 任何功能

---

# 7. 最终 M3 完成条件

只有以下条件全部满足，M3 才能标记 Completed：

1. M3-07 实现通过 Review。
2. 全量正式测试 0 failures。
3. Main Scene headless smoke 通过。
4. Debug 装备生成 deterministic 且 RNG 隔离。
5. Loot / Inventory soak 通过。
6. M3-01～M3-06 已批准规则无回归。
7. `git diff --check` 通过。
8. M3-07 checkpoint 已普通 commit 并 push 到 `main`。
9. 远端 `main` 已确认指向 M3-07 checkpoint。
10. `PROJECT_STATUS / CODEX_GUIDE / CHANGELOG` 已标记 M3 Completed。
11. GitHub Issue #4 在最终 push 及远端确认后关闭为 completed。

M3 完成后进入人工 Alpha playtest，再根据实际体验决定下一个 Milestone，不在 M3-07 内预设或实现 M4。
