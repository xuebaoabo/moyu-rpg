# 《摸鱼修炼录》M6 装备品质视觉规则补充规格

**版本：v0.1.0**  
**状态：Approved / Final**  
**日期：2026-08-22**  
**所属里程碑：M6 — 装备精华、分解与槽位强化闭环**  
**基础规格：`docs/M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md`**

---

## 1. 目的

在 M6 runtime 实现开始前，补充装备品质的统一视觉语义，使玩家可以通过装备名称颜色快速识别品质，同时避免 UI 各处自行硬编码颜色。

本补充规格只增加 Equipment Rarity Visual 数据契约与 M6-06 UI 接入要求，不改变 M6 已冻结的装备分解、槽位强化、Auto Salvage、RNG、事务或 encounter snapshot 规则。

---

## 2. 正式品质名称颜色

Alpha v0.1 四个正式品质使用以下名称颜色：

| Rarity | 中文 | 名称颜色 |
|---|---|---|
| Common | 普通 | `#C8C8C8` 灰白 |
| Rare | 稀有 | `#4DA3FF` 蓝色 |
| Epic | 史诗 | `#B56CFF` 紫色 |
| Legendary | 传奇 | `#FFB347` 金橙 |

这些颜色表示**装备品质**，不表示属性比较结果。

属性比较继续使用其自身的正向 / 负向视觉语义；例如装备名称可以是紫色，但 `+ATK` / `-DEF` 不因装备为 Epic 而全部变成紫色。

---

## 3. 数据驱动要求

M6-01 在正式 equipment rarity / quality 数据中增加一个稳定的显示颜色字段，例如：

```text
display_color = "#B56CFF"
```

最终字段名应遵循仓库现有命名风格，但必须满足：

- 每个正式 rarity 都有一个明确 display color；
- 颜色来自正式数据，不由 EquipmentPanel / Main / Salvage UI 按 rarity 写 if/else；
- Repository 可以读取该字段；
- Validator 校验颜色为合法的 `#RRGGBB` hex 字符串；
- 缺失、空字符串、非法 hex 必须在正式数据校验阶段被拒绝；
- display color 只是 presentation metadata，不进入 EquipmentInstance RNG、Combat、BattlePower、Salvage yield 或其它玩法计算。

M6-01 **只建立和验证数据契约，不修改正式 UI**。

---

## 4. M6-06 UI 接入

M6-06 统一把 rarity display color 应用于至少以下装备名称位置：

- Inventory / 背包中的装备名称；
- 装备详情标题；
- 当前已装备八槽的装备名称；
- M6 新增的手动分解预览 / 确认中的装备名称；
- Auto Salvage / Loot feedback 中实际展示装备名称的位置（如该反馈展示具体装备名）。

同一 rarity 在不同正式 UI 中必须使用同一数据定义颜色，不允许各 UI 各自维护颜色常量。

为了不只依赖颜色表达品质，装备详情 / 关键确认界面仍应保留 `普通 / 稀有 / 史诗 / 传奇` 的文字品质信息或等价标签。

---

## 5. 阶段边界

### M6-01

新增 rarity display color 数据字段、Repository 读取与 Validator 测试。

禁止为了验证颜色提前修改 EquipmentPanel、Main Scene 或其它正式 UI。

### M6-06

正式接入装备名称颜色和中文品质文字 / 标签，并做针对性 UI / smoke 验证。

---

## 6. 最低验证

M6-01 至少验证：

1. Common / Rare / Epic / Legendary 四个正式 display color 分别为 `#C8C8C8` / `#4DA3FF` / `#B56CFF` / `#FFB347`。
2. 缺失 display color 被 Validator 拒绝。
3. 非 `#RRGGBB` 合法格式的 display color 被 Validator 拒绝。
4. Repository 返回的数据包含可供后续 UI 使用的 display color。
5. 加入 display color 不新增、也不消耗任何 RNG。

M6-06 至少验证：

- 四个品质装备名称在正式装备 UI 中使用对应数据驱动颜色；
- 品质文字仍可识别，不只依赖颜色；
- 属性比较正 / 负向颜色不被 rarity color 覆盖。

---

## 7. 真相源关系

本文件是 `M6_EQUIPMENT_PROGRESSION_SPEC_V0.1.0.md` 的正式补充规格。若涉及装备品质名称颜色、rarity visual metadata 或 M6-06 的名称着色，以本文件为准；其它 M6 产品 / 架构规则继续以基础 M6 spec、D-029～D-032、GDD v0.1.5 与 Balance v0.1.1 为准。