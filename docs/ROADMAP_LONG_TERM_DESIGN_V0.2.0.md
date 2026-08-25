# 《摸鱼修炼录》长期发展路线规划

版本：v0.2.0  
基线：M10 Completed / Approved  
状态：长期产品规划推荐基线；M11 正式 Spec / Issue 尚未创建

> 本文档取代 `docs/ROADMAP_LONG_TERM_DESIGN_V0.1.0.md` 的阶段拆分建议。v0.1.0 保留为历史记录。

---

# 1. 产品目标

后续开发不再按“小功能 = 一个独立 Milestone”机械拆分。

项目优先目标是：

1. 尽快形成真正可长期游玩的单机修真放置 RPG；
2. 让修炼、职业、装备和洞府形成互相反馈的完整循环；
3. 减少重复的 Design Freeze、状态同步、Independent Review、Finalization 和历史回归；
4. 把严格验证集中在 Save / Offline / Combat RNG / Equipment ownership 等真实高风险边界；
5. UI、文案、数值和内容体验允许由玩家人工介入验收和调整。

核心方向：

> 自动战斗 + 装备 Build + 修真长期成长 + 低频洞府经营。

不以 Roguelike 每局重置为主要方向。

---

# 2. 合并后的正式推荐

## M11 — 修真长线养成与职业构筑大版本

M11 不再只做一个小系统，也不再把洞府、职业、灵根、炼丹和 Legendary 装备拆成 M11～M15 五个独立里程碑。

M11 统一承接以下五组内容：

1. 洞府修炼与基础功法；
2. 灵根与简化功法传承；
3. 药园与炼丹；
4. 职业被动与第二主动技能；
5. Legendary Rule 与高级装备管理。

这五组内容属于同一次“游戏从完整 Alpha 进入可长期游玩版本”的产品扩展，适合共用：

- 一份 M11 正式 Spec；
- 一个 GitHub Issue；
- 一次 Save v3 迁移；
- 一套新增长期状态模型；
- 一次 Main / Modal UI 扩展；
- 一次最终 Integration / Regression；
- 最多两次正式 Independent Review。

一个 Milestone 不等于一个巨型 commit。M11 内部仍按实现批次交付，但不为每个批次建立独立里程碑、独立 Finalization 或独立状态收口。

---

# 3. M11 推荐范围

## 3.1 洞府修炼与基础功法

包含：

- 在线与离线持续修炼；
- 炼体 / 锻骨 / 悟道三个修炼方向；
- 当前修炼速度与参悟速度；
- 聚灵阵等级与升级；
- 三本基础功法及参悟进度；
- 境界限制聚灵阵 / 功法等级上限；
- 功法收益通过正式 StatCalculator 派生，不按时间直接无限修改 foundation；
- 突破后的新上限、解锁与中文反馈。

原则：

- 与自动战斗并行，不要求暂停战斗才能修炼；
- 在线 / 离线共用一套时间语义；
- 继续使用既有 `saved_at_unix` 作为离线时间权威，不新增第二个可漂移时间戳；
- 不新增复杂洞府资源帝国。

## 3.2 灵根与简化功法传承

包含：

- 五行灵根 V1；
- 灵根等级或成长状态；
- 简化传承来源与功法池；
- 少量可长期培养的功法；
- 灵根优先影响修炼 / 参悟 / 功法效果。

明确不在 M11 增加：

- 五种元素攻击与五种元素抗性；
- 物攻 / 法攻、物防 / 法防双体系；
- 门派贡献、门派任务、门派排名等大型门派系统。

## 3.3 药园与炼丹

包含：

- 最小药园；
- 少量正式药材；
- 少量正式丹方；
- 确定性炼丹；
- 丹药服用次数 / 境界上限；
- 丹药对修炼或长期属性的明确收益；
- 在线 / 离线药材成长。

第一版不做：

- 炼丹失败；
- 炸炉；
- 随机品质；
- 完整五行生克炼丹；
- 炼器。

## 3.4 职业被动与第二主动技能

包含：

- 战士：越战越勇 + 战吼；
- 游侠：猎杀节奏 + 弱点标记；
- 法师：法力涌动 + 奥术增幅；
- 聚气境第二技能解锁；
- 双技能自动调度；
- 最小 battle-local Buff / Debuff；
- Profession parameter / milestone 正式接入；
- active battle 中长期状态变化不反向修改当前 CombatState；
- 下一 encounter 使用新能力；
- Offline representative combat 使用同一正式能力集合；
- M9 Evaluation 适配，但不伪造无法可靠计算的精确 DPS。

## 3.5 Legendary Rule 与高级装备管理

包含：

- 现有 8 条 Legendary Rule 的正式生成、保存和 Runtime；
- EquipmentInstance 持久化 Legendary Rule；
- 装备锁定；
- 最小图鉴 / 已发现 Legendary Rule；
- 高级自动分解在锁定、收藏、推荐和 Rule 识别之后再扩展；
- M9 对 Rule 装备返回可解释的 Build reason；
- 不因无法精确数值化而给出虚假的万能总分。

明确不在 M11 增加：

- 套装；
- 新装备品质；
- 新装备槽；
- 炼器制造第二套装备来源。

---

# 4. 一次性 Save v3

M11 新增长期事实，建议只做一次窄而完整的 v2 → v3 migration。

Save v3 统一承载：

- 当前修炼方向；
- 聚灵阵等级；
- 功法等级与参悟进度；
- 灵根状态；
- 药园状态；
- 药材库存；
- 丹药服用状态；
- Equipment Legendary Rule；
- Equipment lock；
- 最小收藏发现状态。

原则：

- 不为每个模块分别升级 Save；
- Load 不重新随机 Equipment Rule；
- Offline 修炼、药园和既有战斗收益使用同一 elapsed；
- migration / restore 失败保持原有 transactional rollback 语义；
- 不保存 battle-local Buff、技能 cooldown、当前 CombatState 或临时 UI 状态。

---

# 5. M11 内部实现批次

## Batch A — 统一数据、状态与 Save v3 基础

目标：

- 冻结 M11 Spec 与必要 Decision；
- 同一个首个 substantive commit 顺带同步 M10 最终 Approved 状态；
- 建立全部新增长期状态的最小模型；
- 完成 v2 → v3 migration / validation / rollback；
- 建立正式配置入口。

该批次属于高风险边界，需要定向自动化测试。

## Batch B — 修炼、灵根、功法、药园与炼丹

目标：

- 一次完成修真长期成长主循环；
- 建立修炼 / 参悟 / 聚灵阵 / 灵根 / 药园 / 丹药的最小可玩 UI；
- 接入在线 / 离线结算；
- 接入 StatCalculator 与突破反馈。

该批次以 targeted domain tests + 人工玩法验收为主，不单独做 Independent Review 或 Finalization。

## Batch C — 职业被动与双技能

目标：

- 升级单技能契约为最小双技能调度；
- 完成三个被动和三个第二技能；
- 接入聚气解锁、Offline、CombatLog 和 M9。

该批次影响 Combat timeline / RNG，必须有确定性、same-seed 和 no-extra-roll 定向测试。

## Batch D — Legendary Rule 与装备管理

目标：

- 完成 8 条正式 Rule；
- 接入生成、保存、Load、Runtime、M9、UI；
- 完成锁定、发现记录与高级整理安全边界。

该批次重点验证 Equipment ownership、Save round-trip、Rule activation 和分解保护，不重复无关历史 soak。

## Batch E — 整体 UI、数值试玩与最终集成

目标：

- 统一修炼 / 洞府 / 装备入口；
- 调整数值节奏和中文反馈；
- 用户人工体验；
- 只修真实问题；
- 执行一次最终风险匹配 Integration / Regression；
- 完成最终 Independent Review。

---

# 6. 精简后的评审与测试流程

## 6.1 正式流程数量

整个 M11 推荐控制为：

- 1 份正式 Spec；
- 1 个 Issue；
- 5 个左右 substantive implementation batches；
- 最多 2 次正式 Independent Review：
  1. 核心架构边界 Review；
  2. M11 Final Review；
- 不为每个模块单独 Finalization；
- 不做纯状态 docs-only commit；
- Review 未发现 blocker 时不制造额外 Codex 轮次。

## 6.2 必须自动验证

- Save v2 → v3 migration、round-trip、rollback；
- 同一 elapsed 不重复结算 Offline 修炼 / 药园 / 战斗收益；
- 双技能与被动 same-seed determinism；
- 不增加未声明 Combat / Loot RNG consumption；
- Legendary Rule 保存后不重 roll；
- Equipment ownership、锁定和分解保护；
- active battle snapshot / next encounter boundary；
- 关键 transaction all-or-nothing。

## 6.3 可由人工验收为主

- UI 布局与入口是否顺手；
- 功法、药园和炼丹是否有修仙感；
- 技能、被动和 Rule 文案；
- 数值速度是否过快或过慢；
- 丹方 / 功法内容是否有吸引力；
- 1280×720 的实际可用性；
- 普通玩法流程和中文反馈。

## 6.4 不机械执行

- 每个 batch 都跑 ordinary full regression；
- 每个小 UI 都跑历史 Finalization；
- 每个数据修改都跑 10 / 30 / 60 FPS matrix；
- 没有 ownership / RNG / 累积状态风险时跑长期 soak；
- 每个实现批次都创建 Review Pending → Approved 的 docs-only 收口；
- 重复审核已经冻结且未修改的旧系统。

最终完整回归只在 M11 Final Integration 执行一次；中途只运行当前风险直接相关测试。

---

# 7. 人工介入方式

用户人工介入不是替代所有工程安全，而是替代低价值流程。

推荐人工验收点：

1. Batch B 后体验修炼、功法、药园和炼丹循环；
2. Batch C 后分别体验三个职业；
3. Batch D 后检查 Legendary Rule、锁定和整理；
4. Final 前进行一次正常速度和 Debug 加速速度试玩。

人工发现体验问题后按小任务直接修，不重新开启完整里程碑流程。

---

# 8. M11 明确排除项

为保证一个 Milestone 内可控，M11 不包含：

- 新区域 / Stage 51+；
- 新大境界；
- Profession Lv31～100 / 职业专精；
- 套装；
- 炼器；
- 灵兽；
- 道侣；
- 完整大型门派经营；
- 五行战斗伤害 / 抗性体系；
- 大量新货币；
- 每日任务、体力、签到；
- Roguelike run；
- 万能 Effect Engine 或大规模核心重构。

这些内容在 M11 完成并进行实际试玩后，再按真实缺口选择下一阶段，不预先机械排成多个里程碑。

---

# 9. 最终原则

M11 的目标不是把五个小标题做成五份流程，而是交付一个明显的大版本：

> 玩家可以持续修炼、培养功法和灵根、经营药园并炼丹；三个职业拥有完整被动和双技能；传奇装备真正改变 Build，并具备可长期管理和收集的价值。

完成 M11 后，再依据玩家实际体验决定下一步是扩世界、扩境界、做职业专精还是做套装。
