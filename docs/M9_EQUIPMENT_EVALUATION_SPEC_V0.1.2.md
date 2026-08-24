# 《摸鱼修炼录》M9 装备评估与 Build 候选闭环规格补充

版本：v0.1.2  
基线日期：2026-08-24  
状态：M9-00 Design Frozen / Approved；M9-01～M9-04 Implementation Pending  
GitHub Issue：尚未创建

> 本版本为 `docs/M9_EQUIPMENT_EVALUATION_SPEC_V0.1.1.md` 的正式增量修订。v0.1.0 / v0.1.1 中未被本文件修改的条款继续有效；如有冲突，以 v0.1.2 为准。

---

# 1. 本次修订目标

将 v0.1.1 的“分解当前背包全部装备”调整为：

**玩家可先选择一个或多个装备品质，再一键分解当前背包中所有匹配这些品质的装备。**

该功能仍然属于玩家明确发起的手动批量分解，不属于智能自动分解，不读取推荐分类决定是否销毁，不新增 Save schema、不新增 RNG、不新增 Salvage domain service。

---

# 2. 正式 UI 规则

## 2.1 品质选择

Equipment Panel 的“一键分解”区域至少提供四个可独立勾选的品质：

- Common / 普通
- Rare / 稀有
- Epic / 史诗
- Legendary / 传奇

允许任意多选组合，例如：

- 仅普通
- 普通 + 稀有
- 稀有 + 史诗
- 四种全部选择

至少选择一个品质后，才可能形成合法的一键分解目标。

## 2.2 默认状态

为了保持 v0.1.1 原“一键分解全部背包装备”的行为连续性，M9 V1 初始默认：

- Common：选中
- Rare：选中
- Epic：选中
- Legendary：选中

品质勾选属于 Equipment Panel 的临时 UI 状态：

- 不写 Save。
- 不新增 Client Settings 持久化。
- 本次 runtime / panel 生命周期内允许保留当前选择。
- 游戏重新启动后无需恢复上次勾选组合。

## 2.3 目标集合

玩家点击“一键分解”时：

1. 读取完整 `EquipmentInventory` 当前快照。
2. 只保留 rarity 属于当前已勾选品质集合的 EquipmentInstance。
3. 得到本次目标 instance_id 快照。

因此：

- 当前 Inventory UI 搜索 / 推荐筛选 / “值得关注”筛选不得改变目标定义。
- 当前列表中不可见、但仍在 Inventory 且品质被勾选的装备仍属于目标。
- 已穿戴 `EquipmentLoadout` 装备不属于 Inventory，不进入目标。
- Recommendation category 不参与目标过滤。
- `strong_recommendation` / `build_candidate` / `sidegrade` / `clear_downgrade` 只要仍在背包且品质被选中，都属于目标。

## 2.4 无合法目标

以下任一情况发生时，不允许提交：

- 四个品质全部未勾选。
- 已勾选品质在当前 Inventory 中没有任何匹配装备。
- Inventory 为空。

此时“一键分解”按钮应 disabled，或点击后只显示明确的无目标提示；不得打开空确认框，也不得调用空 `salvage_batch()`。

---

# 3. 确认规则

一键分解仍然必须二次确认。

确认框显示的内容必须基于**点击一键分解时冻结的实际目标快照**，至少包括：

- 本次选择的品质名称。
- 本次将分解的装备总数。
- 各目标品质的实际装备数量。
- 本次预计获得的 Equipment Essence 总量。
- “分解后不可恢复”的明确提示。

例如：

`已选择：普通、稀有`

`将分解：普通 18 件，稀有 6 件，共 24 件`

`预计获得：装备精华 × 84`

若目标中包含 Epic / Legendary，确认框必须明确突出对应高品质数量。

玩家取消：

- Inventory 不变。
- Loadout 不变。
- ResourceWallet 不变。
- 不消耗 RNG。

---

# 4. 与推荐系统的关系

品质筛选只决定玩家本次手动一键分解的 rarity 范围。

M9 recommendation 不得自动加入保护规则：

- “强烈推荐”不自动排除。
- “Build 候选”不自动排除。
- “明显降级”仍不等于安全自动分解。

例如玩家选择：

`Epic + Legendary`

那么背包中所有 Epic / Legendary 都属于本次目标，即使其中包含“强烈推荐”或“Build 候选”。

安全保护来自：

- 玩家主动选择品质。
- 一次明确确认。
- 确认框显示高品质数量。

M9 V1 不额外引入收藏 / 锁定 / recommendation-protection。

---

# 5. 架构与事务边界

继续完全复用 v0.1.1 已冻结的 `EquipmentSalvageService.salvage_batch()`。

正式链路调整为：

`EquipmentPanel`

→ 读取已选 rarity set

→ 从完整 Inventory 快照中过滤匹配 rarity 的 instance_id

→ 冻结本次目标快照

→ 计算数量 / 品质拆分 / 预计 Equipment Essence

→ 显示统一确认框

→ 玩家确认

→ `EquipmentSalvageService.salvage_batch(filtered_inventory_instance_ids)`

→ 成功后刷新 Equipment Panel / Wallet 展示

不得：

- 为不同 rarity 重写第二套 salvage service。
- 对每件装备循环调用 `salvage_one()`。
- 让 UI 自己直接删除 Inventory item 或增加 Equipment Essence。
- 确认后重新根据当时 UI filter 换一批装备。

确认时提交的 instance_id 必须与确认框展示的冻结目标保持一致；若期间 ownership 变化，继续使用现有 SalvageService preflight / rejection / rollback 语义。

---

# 6. 对 M9-03 — Equipment Decision UI 的修订

M9-03 仍然承接该功能，不新增子阶段。

在 Equipment Panel 中增加：

- Common 品质选择控件。
- Rare 品质选择控件。
- Epic 品质选择控件。
- Legendary 品质选择控件。
- 一键分解按钮。

建议使用紧凑的 CheckButton / CheckBox，不额外增加复杂弹层。

按钮可用性由“当前选择是否至少匹配 1 件 Inventory 装备”决定。

原有：

- 单件分解
- 批量选择分解
- Safe Common Auto Salvage

全部继续保留。

## 6.1 M9-03 新增最低验收

至少覆盖：

1. 默认四品质全部选中。
2. 只选 Common → 只提交所有 Common Inventory item。
3. 只选 Rare → Common / Epic / Legendary 不进入目标。
4. 选择 Common + Rare → 只提交这两种品质全部 Inventory item。
5. 四品质全选 → 行为等价于 v0.1.1 的“当前背包全部装备”。
6. 四品质全不选 → 不允许提交。
7. 已选品质当前无匹配装备 → 不允许提交空 batch。
8. 当前推荐 / Inventory 可见筛选不会缩小目标。
9. 已穿戴装备不进入目标。
10. 被选品质中的 `strong_recommendation` / `build_candidate` 不会被自动过滤。
11. 确认框数量 / 品质拆分 / Equipment Essence 与冻结目标一致。
12. 含 Epic / Legendary 时确认框明确提示高品质数量。
13. 取消确认不产生 mutation。
14. 成功确认仍是一笔 `salvage_batch()` 原子事务。
15. 事务失败不产生 partial salvage。
16. 1280×720 Equipment Panel 品质选择控件与一键分解按钮无裁切 / 重叠。

---

# 7. 对 M9-04 — Integration / Final Validation 的修订

除 v0.1.1 已有验证外，新增：

- rarity selector 只控制手动一键分解目标，不改变 Auto Salvage policy。
- rarity selector 不写 Save / Client Settings。
- 组合选择形成的 instance_id 集合正确。
- UI filter 与 rarity target selection 相互独立。
- 四品质全选保持“全 Inventory”行为兼容。
- 四品质全不选 / 无匹配装备不会发出 salvage 请求。
- 现有单件分解、批量选择分解、Safe Common Auto Salvage 不回归。

测试仍按 `docs/CHATGPT_WORKFLOW_RULES.md` 只做风险匹配验证，不因此机械扩大为历史全量回归。

---

# 8. 当前状态

- M9-00：Completed / Approved
- M9-01：Implementation Pending
- M9-02：Implementation Pending
- M9-03：Implementation Pending（含“按品质选择的一键分解”）
- M9-04：Implementation Pending（含 rarity-selection salvage integration validation）
- M9 overall：In Planning / Implementation Not Started
- M9 GitHub Issue：Not Created
