# 《摸鱼修炼录》M9 装备评估与 Build 候选闭环规格补充

版本：v0.1.3  
基线日期：2026-08-24  
状态：M9-00～M9-04 Completed / Approved；M9 overall Completed / Approved

GitHub Issue：#11 — M9: 装备评估与 Build 候选闭环（Closed / Completed）

Final Validation checkpoint：`a6219c4b843f880371e8512b591e02b10fd3ea5d`

> 本版本为 `docs/M9_EQUIPMENT_EVALUATION_SPEC_V0.1.2.md` 的正式增量修订。v0.1.0～v0.1.2 中未被本文件修改的条款继续有效；如有冲突，以 v0.1.3 为准。

---

# 1. 本次修订目标

修正 v0.1.2 对“一键分解”的交互理解。

正式行为调整为：

**品质选择是 Equipment Panel 中常驻、提前设置好的状态；玩家点击“一键分解”后，立即按当前已选品质分解背包中的全部匹配装备，不再弹出二次确认框。**

也就是说：

`提前勾选品质`

→ `保持当前选择`

→ `点击一键分解`

→ `立即执行 salvage_batch()`

品质选择不是点击“一键分解”后才出现的步骤。

---

# 2. 常驻品质选择

Equipment Panel 的一键分解区域常驻显示四个独立选择项：

- Common / 普通
- Rare / 稀有
- Epic / 史诗
- Legendary / 传奇

品质选择控件与“一键分解”按钮必须同时可见，使玩家在点击按钮之前就能清楚看到当前分解范围。

允许任意组合，例如：

- 普通
- 普通 + 稀有
- 稀有 + 史诗
- 史诗 + 传奇
- 四种全部选择

切换品质勾选本身：

- 不执行分解。
- 不修改 Inventory。
- 不修改 Loadout。
- 不修改 ResourceWallet。
- 不消耗 RNG。

它只改变下一次“一键分解”的目标筛选条件。

---

# 3. 选择状态生命周期

品质选择属于 Equipment Panel 的轻量 UI 状态。

M9 V1：

- 在当前运行期间保持玩家最后一次勾选组合。
- 关闭并重新打开 Equipment Panel 时保持当前运行期内的选择。
- 不写 gameplay Save。
- 不新增 Save schema。
- 不要求跨游戏重启持久化。
- 不新增独立 Client Settings 持久化需求。

若未来需要跨启动记忆，可单独进入 client preference，不属于本次 M9 必需范围。

## 3.1 初始默认

为避免首次使用时在无明确选择意识的情况下直接分解高品质装备，M9 V1 初始默认冻结为：

- Common：选中
- Rare：未选中
- Epic：未选中
- Legendary：未选中

玩家之后可自行调整，并在当前运行期间保持。

---

# 4. 一键分解即时执行

玩家点击“一键分解”时，正式流程为：

1. 读取当前常驻 rarity selector 状态。
2. 读取完整 `EquipmentInventory` 当前快照。
3. 过滤出 rarity 属于当前已选集合的全部 EquipmentInstance。
4. 生成目标 instance_id 数组。
5. **不打开 ConfirmationDialog。**
6. 立即调用既有 `EquipmentSalvageService.salvage_batch(filtered_inventory_instance_ids)`。
7. 成功后刷新 Equipment Panel / Wallet，并显示结果反馈。

不得在点击后再次要求：

- 选择品质。
- 点击“确认”。
- 逐件确认高品质装备。

当前品质勾选状态本身就是该一键操作的明确范围设置。

---

# 5. 目标集合规则保持不变

一键分解仍然只基于：

`完整 EquipmentInventory × 当前已选 rarity set`

因此：

- 当前 Inventory UI filter 不改变目标。
- “值得关注”筛选不改变目标。
- 当前列表不可见但仍在 Inventory 的匹配品质装备仍会被分解。
- 已穿戴在 EquipmentLoadout 的装备不进入目标。
- recommendation category 不参与保护或过滤。
- `strong_recommendation` / `build_candidate` / `sidegrade` / `clear_downgrade` 只要仍在背包且 rarity 被选中，就属于目标。

M9 recommendation 仍不得自动触发销毁；本功能只有在玩家主动点击“一键分解”时执行。

---

# 6. 按钮可用性

“一键分解”按钮只有同时满足以下条件时才 enabled：

1. 至少选择一个品质。
2. 当前完整 EquipmentInventory 中至少存在一件匹配所选品质的装备。

以下情况按钮 disabled：

- 四种品质全未选。
- Inventory 为空。
- 已选择品质，但当前背包没有任何匹配装备。

不得为了响应 disabled 状态调用空 `salvage_batch()`。

品质选择变化、Inventory 内容变化、成功分解、装备获得等可能改变目标集合的事件后，都应重新刷新按钮 enabled 状态。

---

# 7. 执行后反馈

由于取消二次确认，成功 / 失败反馈必须清晰。

成功后至少显示：

`已分解 X 件装备，获得装备精华 × Y`

可额外显示品质摘要，例如：

`普通 12 件 · 稀有 3 件`

但不要求逐件列出装备名称。

失败时沿用现有 SalvageService error / rollback 语义，并给玩家明确失败反馈；不得出现 UI 显示成功但 transaction 实际失败。

---

# 8. 高品质行为

v0.1.2 中“一键分解包含 Epic / Legendary 时必须二次确认”的规则废止。

v0.1.3 正式规则：

- Epic / Legendary 与其他品质一样由常驻品质选择控制。
- 玩家提前勾选 Epic / Legendary 后，点击“一键分解”即立即分解所有匹配背包装备。
- 不额外弹高品质确认框。
- 不自动排除强烈推荐 / Build 候选。

安全边界来自：

1. 品质选择常驻可见。
2. Epic / Legendary 默认不选中。
3. 玩家必须主动改变勾选状态后才可能一键分解这些品质。
4. 已穿戴装备始终不在目标集合。

M9 不因此引入收藏 / 锁定系统。

---

# 9. 架构与事务边界

继续完全复用既有：

`EquipmentSalvageService.salvage_batch()`

不得：

- 新建第二套“一键分解 Service”。
- 循环调用 `salvage_one()`。
- UI 直接删除 Inventory item。
- UI 直接增加 Equipment Essence。
- 把一键分解接入 Auto Salvage policy。

正式链路：

`EquipmentPanel rarity selectors`

→ `EquipmentInventory snapshot`

→ `filter by selected rarities`

→ `salvage_batch(filtered_ids)`

→ `refresh UI / Wallet feedback`

必须保持既有 batch 原子事务、preflight 与 rollback 行为。

---

# 10. 对 M9-03 — Equipment Decision UI 的修订

M9-03 仍然承接该功能，不新增子阶段。

Equipment Panel 中必须常驻显示：

- Common 选择控件。
- Rare 选择控件。
- Epic 选择控件。
- Legendary 选择控件。
- 一键分解按钮。

建议布局：

一键分解区域位于左侧背包列表下方，四个品质采用紧凑两列布局，按钮独占一行；品质选择不得藏进点击后的弹窗。

正式保留：

- 单件分解
- Safe Common Auto Salvage

旧“批量选择分解”及 Inventory 多选模式删除；多件批量处理统一使用按品质一键分解。单件 Epic / Legendary 保留 ConfirmationDialog；一键分解 Epic / Legendary 不确认。

## 10.1 M9-03 新增最低验收

至少覆盖：

1. 初始默认仅 Common 选中。
2. 品质选择控件在点击“一键分解”前始终可见。
3. 切换品质选择不会立刻分解装备。
4. 关闭 / 重开 Equipment Panel 后，当前 runtime 内选择保持。
5. 只选 Common → 点击后立即分解全部 Common Inventory item，无确认框。
6. 只选 Rare → 点击后立即只分解 Rare。
7. Common + Rare → 点击后立即分解两种品质全部匹配装备。
8. 玩家主动勾选 Epic / Legendary 后 → 点击即立即分解匹配高品质装备，不再二次确认。
9. 四品质全选 → 点击即分解完整 Inventory。
10. 四品质全不选 → 按钮 disabled。
11. 已选品质无匹配装备 → 按钮 disabled。
12. 当前推荐 / Inventory 可见筛选不会缩小目标。
13. 已穿戴装备不进入目标。
14. recommendation category 不自动保护目标装备。
15. 一次点击最多产生一笔 `salvage_batch()` transaction。
16. transaction 成功 → 显示件数与 Equipment Essence 反馈。
17. transaction 失败 → 不产生 partial salvage。
18. 1280×720 下常驻 rarity selectors + 按钮无裁切 / 重叠。

---

# 11. 对 M9-04 — Integration / Final Validation 的修订

新增 / 替换验证：

- 一键分解无 ConfirmationDialog 路径。
- rarity selector 在点击前常驻可见。
- selector 只改变目标范围，不触发 mutation。
- 点击按钮后直接调用单次 `salvage_batch()`。
- Common 默认选中；Rare / Epic / Legendary 默认关闭。
- runtime 内 selector 状态保持，但不写 gameplay Save。
- 推荐系统仍然 read-only，不会自行触发一键分解。
- Loadout 装备不受影响。
- 一键分解不消耗 Session / Combat / Loot RNG。
- 现有单件分解与 Safe Common Auto Salvage 不回归；不再保留旧批量选择分解入口。

测试范围继续遵循 `docs/CHATGPT_WORKFLOW_RULES.md`，只运行 M9 targeted 与直接相关 Equipment / UI / Salvage regression；无真实跨系统影响时不机械扩大测试。

---

# 12. 当前状态

- M9-00：Completed / Approved
- M9-01：Completed / Approved
- M9-02：Completed / Approved；final approved checkpoint `c55d34f48a0dcdf8e1b5268436962633008d1695`
- M9-03：Completed / Approved；final approved checkpoint `4bcd74960ce1eba830e3f8aaec5a7bccfc32e559`
- M9-04：Completed / Approved（含 Save/Load recommendation re-derive 与直接 one-click salvage integration validation）；Final Validation checkpoint `a6219c4b843f880371e8512b591e02b10fd3ea5d`
- M9 overall：Completed / Approved
- M9 GitHub Issue：#11 Closed / Completed
