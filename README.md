# 摸鱼修炼录 / Moyu RPG

一款面向 Windows 的中文单机长线放置 RPG。

核心体验：**自动战斗 → 装备掉落 → Build 调整 → 战斗力增长 → 修炼/突破 → Boss → 新区域 → 继续挂机**。

## 项目定位

- Windows 10/11
- 简体中文第一优先
- 单机优先，不强制联网
- 2D / UI 驱动，不追求高成本美术
- 适合上班摸鱼：低操作频率、可静音、可小窗口、可低帧率/静态模式
- 长线成长：装备、职业、境界、战斗力都不能几天毕业
- 当前技术基线：Godot 4.7.x + GDScript

## 文档真相源

本仓库中的设计文档是项目唯一正式真相源。聊天中的讨论只有同步进文档后才视为正式定案。

- `docs/PROJECT_GDD.md`：主设计文档
- `docs/CHANGELOG.md`：设计/规则/数值变更日志
- `docs/DECISIONS.md`：关键架构与设计决策记录
- `docs/CODEX_GUIDE.md`：Codex / AI 开发规范与项目结构

## 当前阶段

**Alpha v0.1.0：第一版可运行规则基线**

目标是先验证：

1. 自动战斗是否足够稳定、低干扰。
2. 装备掉落与 Build 选择是否有持续吸引力。
3. 战斗力增长是否有明显反馈。
4. 等级 + 修炼境界是否能同时提供短期与长期目标。
5. Boss 是否能成为 Build 检验，而不是单纯战力门槛。
6. 离线收益与自动整理是否适合摸鱼场景。

## 开发原则

- 数据驱动优先，内容与核心逻辑分离。
- 战斗逻辑与画面/动画分离。
- 存档从第一版开始版本化。
- 不做体力、不做强制签到、不做强化失败碎装、不做充值战力。
- 新系统建立在旧系统之上，避免旧系统整体报废。
- 任何正式设计改动必须同步文档和变更日志。

## 推荐目录

```text
moyu-rpg/
├─ project.godot
├─ scenes/
│  ├─ main/
│  ├─ battle/
│  ├─ character/
│  └─ ui/
├─ scripts/
│  ├─ core/
│  ├─ combat/
│  ├─ character/
│  ├─ equipment/
│  ├─ profession/
│  ├─ cultivation/
│  ├─ loot/
│  ├─ offline/
│  └─ save/
├─ data/
│  ├─ items/
│  ├─ affixes/
│  ├─ classes/
│  ├─ skills/
│  ├─ enemies/
│  ├─ realms/
│  └─ worlds/
├─ assets/
│  ├─ icons/
│  ├─ sprites/
│  └─ fonts/
├─ tests/
└─ docs/
```

## 工作流

**ChatGPT 讨论/策划 → 文档定案 → CHANGELOG/DECISIONS 记录 → Codex 实现 → 测试 → 提交 Git**。
