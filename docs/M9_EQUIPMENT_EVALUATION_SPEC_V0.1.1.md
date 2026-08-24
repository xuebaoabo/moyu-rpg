# 《摸鱼修炼录》M9 装备评估与 Build 候选闭环规格补充

版本：v0.1.1  
基线日期：2026-08-24  
状态：M9-00 Design Frozen / Approved；M9-01～M9-04 Implementation Pending  
GitHub Issue：尚未创建

> 本版本为 `docs/M9_EQUIPMENT_EVALUATION_SPEC_V0.1.0.md` 的正式增量修订。v0.1.0 中未被本文件修改的条款继续有效；如有冲突，以 v0.1.1 为准。

---

# 1. 本次修订目标

在 M9 原“装备评估与 Build 候选闭环”基础上，新增一个小型装备整理能力：

**装备一键分解：玩家可以在 Equipment Panel 中一次性分解当前背包里的全部装备。**

该功能属于明确的玩家手动操作，不属于智能自动分解，不新增推荐算法，不新增长期状态，不新增 RNG，也不单独拆新的 M9 子阶段。

---

# 2. 正式产品规则

## 2.1 “背包全部装备”的定义

“一键分解”目标集合严格定义为：

`EquipmentInventory` 在玩家发起操作时的当前完整快照中的全部 `EquipmentInstance`。

因此：

- 包含 Common / Rare / Epic / Legendary 全部品质。
- 包含 M9 评估结果为“强烈推荐”的装备，只要它仍在背包中。
- 包含 M9 评估结果为“Build 候选”的装备，只要它仍在背包中。
- 包含“侧向选择”和“明显降级”。
- 不自动排除任何品质。
- 不自动排除任何 recommendation category。
- 不读取当前 UI filter 来缩小目标集合。
- 不只分解当前可见列表。
- 不包含已经穿戴在 `EquipmentLoadout` 中的装备。

“背包全部装备”必须按 Inventory ownership 判断，而不是按画面是否可见判断。

## 2.2 与装备推荐的关系

M9 装备推荐仍然只是只读决策辅助。

“一键分解”是玩家主动发出的破坏性命令，因此：

- Recommendation 不得自动阻止该操作。
- `strong_recommendation` 不等于受保护。
- `build_candidate` 不等于受保护。
- `clear_downgrade` 仍不等于“可安全自动分解”。

也就是说，**推荐系统不能自行删除装备，但玩家明确选择“一键分解全部背包装备”后，全部背包装备都属于目标。**

## 2.3 必须二次确认

虽然 UI 名称为“一键分解”，但该操作必须统一弹出一次确认对话框，不允许点击按钮后立即不可逆删除。

确认信息至少显示：

- 本次将分解的装备总数。
- Common / Rare / Epic / Legendary 的数量拆分。
- 本次预计获得的装备精华总量。
- 明确提示“将分解当前背包内全部装备，分解后不可恢复”。

若包含 Epic / Legendary，应在同一个确认框中明确突出高品质数量，但不要求逐件列出所有装备名称，避免背包较大时确认框无限增长。

玩家取消确认时：

- Inventory 不变。
- Loadout 不变。
- ResourceWallet 不变。
- 不消耗任何 RNG。

## 2.4 空背包

当背包为空时：

- “一键分解”按钮应 disabled，或点击后明确无操作并返回。
- 不弹空确认框。
- 不调用空 `salvage_batch` 请求。

---

# 3. 架构与事务边界

## 3.1 必须复用现有 EquipmentSalvageService

当前项目已经存在正式：

- `EquipmentSalvageService.salvage_one()`
- `EquipmentSalvageService.salvage_batch()`

一键分解不得重新实现第二套分解结算逻辑。

正式链路：

`EquipmentPanel`

→ 获取当前 `EquipmentInventory` 全部 instance_id 快照

→ 显示一次确认

→ 玩家确认

→ `EquipmentSalvageService.salvage_batch(all_inventory_instance_ids)`

→ 成功后刷新 Equipment Panel / Wallet 相关展示

## 3.2 必须作为一个 batch 事务提交

UI 不允许：

```text
for each item:
    salvage_one(item)
```

正式行为必须是一笔 `salvage_batch()`。

原因：现有 SalvageService 已经负责：

- Inventory / Loadout ownership preflight
- 每件装备 salvage yield 校验
- Wallet preflight
- Inventory 删除
- Equipment Essence 发放
- final state verification
- failure rollback

M9 一键分解只增加“如何收集全部背包 instance_id”和 UI 入口，不复制事务实现。

## 3.3 一键分解允许的 mutation

v0.1.0 中“no ownership mutation”只约束 Equipment Evaluation / Classification。

v0.1.1 正式澄清：

- 装备评估仍然 100% read-only。
- 一键分解是独立的、玩家确认后的正式 gameplay mutation。
- mutation 只能通过 `EquipmentSalvageService.salvage_batch()` 发生。
- 成功后目标装备从 Inventory 移除，并按既有规则增加 `equipment_essence`。
- Loadout 不应发生变化。
- CharacterState 不应发生变化。
- CombatState 不应发生变化。
- 不消耗 Session / Combat / Loot RNG。

## 3.4 目标快照语义

确认框显示的目标集合与最终提交目标必须保持明确一致。

V1 建议采用：

1. 点击“一键分解”时抓取 Inventory instance_id 快照。
2. 基于该快照计算数量、品质拆分和预计精华。
3. 打开确认框。
4. 确认后把同一组 instance_id 交给 `salvage_batch()`。
5. 若确认期间 ownership 已发生变化，沿用 SalvageService 的正式 preflight / rejection / rollback 语义，不静默改成另一批装备。

这样玩家确认的是哪一批，正式请求就是哪一批。

---

# 4. 对 M9 正式范围的修订

在 v0.1.0 `3.1 包含` 中追加：

- Equipment Panel “一键分解”入口。
- 一次性选择当前 Inventory 全部装备。
- 所有品质统一参与手动全背包分解。
- 必须确认后调用既有 `EquipmentSalvageService.salvage_batch()`。
- 确认框显示总数、品质拆分、预计 Equipment Essence。
- 空背包禁用 / 无操作。

v0.1.0 `3.2 明确不包含` 中的以下条款保持不变：

- Rare / Epic / Legendary **智能自动分解**仍不属于 M9。
- “明显降级 == 可安全销毁”仍不成立。
- 收藏 / 锁定 / 图鉴仍不属于 M9。

本次新增的是**玩家明确确认的全背包手动分解**，不是智能自动分解。

---

# 5. 对 M9-03 — Equipment Decision UI 的修订

M9-03 仍是唯一承接该 UI 功能的子阶段，不新增 M9-03A / M9-03B。

在原 M9-03 最低 UI 内容中追加：

- 在 Equipment Panel 提供清晰的“一键分解”按钮。
- 背包为空时按钮 disabled / 不可提交。
- 点击后显示统一确认框。
- 确认框至少显示：总件数、各品质数量、预计装备精华总量、不可恢复警告。
- 确认后整批分解当前确认快照中的所有背包装备。
- 取消确认不产生任何 gameplay mutation。
- 一键分解不受当前推荐筛选 / Inventory 可见过滤影响。

原有：

- 单件分解
- 批量选择分解
- Safe Common Auto Salvage

继续保留；一键分解不取代这些入口。

## 5.1 M9-03 新增最低验收

至少覆盖：

1. 背包为空 → 一键分解不可提交。
2. 背包仅 Common / Rare → 点击后仍必须确认，确认后全部分解。
3. 背包含 Epic / Legendary → 确认框明确显示高品质数量，确认后仍按“全部”语义分解。
4. 背包同时存在 `strong_recommendation / build_candidate / sidegrade / clear_downgrade` → 确认后全部背包装备都被提交，不自动过滤推荐装备。
5. 已穿戴装备保持在 Loadout，不进入一键分解目标。
6. 当前 UI 处于“值得关注”筛选时，一键分解目标仍是完整 Inventory，而不是当前可见子集。
7. 取消确认 → Inventory / Wallet / Loadout 完全不变。
8. 成功确认 → Inventory 目标全部移除，Equipment Essence 增量正确。
9. SalvageService 事务失败 → 不出现部分装备已经分解、部分未分解的半提交状态。
10. 1280×720 Equipment Panel 新按钮 / 确认框不产生新增裁切或重叠。

---

# 6. 对 M9-04 — Integration / Final Validation 的修订

原“Evaluation / classification read-only”保持不变。

新增验证：

- 一键分解只由明确玩家操作触发。
- 确认前不产生 mutation。
- 确认后仅通过既有 `EquipmentSalvageService.salvage_batch()` 变更 Inventory / Wallet。
- Loadout 不变。
- 一键分解不消耗 Session / Combat / Loot RNG。
- batch 全成功或完整失败 / rollback，不允许 partial salvage。
- 推荐分类不作为自动销毁规则。
- 现有单件 / 批量选择分解行为不回归。

测试范围继续遵守 `docs/CHATGPT_WORKFLOW_RULES.md`：只跑 M9 targeted 和直接相关 Equipment / UI / Salvage regression；没有真实跨系统影响时不机械扩大到历史全量回归。

---

# 7. M9 完成定义追加

M9 overall 进入 Completed / Approved 前，除 v0.1.0 原完成条件外，还必须满足：

1. 玩家能在 Equipment Panel 中一键发起“分解当前背包全部装备”。
2. 操作始终有一次明确确认。
3. 所有背包品质都属于目标，不暗中保护 recommendation category。
4. 已穿戴装备绝不被该入口分解。
5. 分解结果与既有 salvage yield / Equipment Essence 规则一致。
6. 事务失败不会留下部分提交状态。
7. 不新增 RNG、不新增 Save schema、不新增第二套 Salvage 实现。
8. 1280×720 UI 验证通过。

---

# 8. 当前状态

- M9-00：Completed / Approved
- M9-01：Implementation Pending
- M9-02：Implementation Pending
- M9-03：Implementation Pending（含装备一键分解）
- M9-04：Implementation Pending（含一键分解 integration validation）
- M9 overall：In Planning / Implementation Not Started
- M9 GitHub Issue：Not Created
