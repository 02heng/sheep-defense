# Sheep Defense 可玩性增强计划书

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在不丢掉「塔=武器+墙、一只羊生死线」独有钩子的前提下，把当前可跑通的原型补成「开局 10 分钟有决策、中期有危机、后期有成长感」的可玩版本。

**Architecture:** 继续以 Godot 4 + GDScript + `GameManager`/`Data` autoload 为中枢；玩法增强优先改数据与系统层（波次、经济、反馈、危机事件），地图与主题仅在第二阶段扩展。参考开源原型的系统清单，但**不整包移植**其迷宫式路径或英雄单位。

**Tech Stack:** Godot 4.3+ / GDScript / 现有 `scripts/`·`scenes/`·`assets/` / Godot MCP Pro（调试）/ Agnes API（美术）

## Global Constraints

- 保持核心支柱：一只羊、塔有物理碰撞、属性/元素互斥升级、战场可读
- 不做可控英雄、不做纯迷宫建造、不引入第三人称视角
- 源码不进发行包；计划文档放 `docs/`，实现按 sprint 分批提交
- Godot MCP 调试前须先打开编辑器并启用 `addons/godot_mcp`

---

## 0. 调研结论（MCP + GitHub）

### 0.1 MCP / 项目打开状态

| 项 | 状态 |
|----|------|
| Cursor 内置 MCP | Figma（需登录）、MongoDB（与本游戏无关） |
| Godot MCP Pro | CLI：`D:\godot-mcp-pro\server\build\cli.js`；插件：`addons/godot_mcp/` |
| 本次连接 | **失败**：Godot 编辑器未运行 / 插件未连上 `6510` |
| 恢复步骤 | 用 Godot 打开 `E:\桌面\cursor\sheep-defense` → 启用 MCP 插件 → `node ...\cli.js project info` |

### 0.2 GitHub 可参考原型（按相关度）

| 仓库 | Stars | 可借鉴点 | 不宜照搬 |
|------|------:|----------|----------|
| [quiver-dev/tower-defense-tutorial](https://github.com/quiver-dev/tower-defense-tutorial)（Outpost Assault） | ~75 | 多塔种、经济循环、Theme UI、FSM 敌人、相机、音效管线 | 固定 Path 行军；羊/围栏钩子不同 |
| [alpapaydin/Godot-4-Tower-Defense-Template](https://github.com/alpapaydin/Godot-4-Tower-Defense-Template) | ~65 | Data 驱动塔/怪/图、多地图、拖放建塔、升级/卖出 | 传统路线图；无「塔挡路」双重意义 |
| [LiGameAcademy/GodotTowerDefense](https://github.com/LiGameAcademy/GodotTowerDefense) | ~8 | 中文注释的 Godot4 小 Demo，适合对照波次/UI 结构 | 体量小，玩法浅 |
| [WideArchShark/godot-tower-defense](https://github.com/WideArchShark/godot-tower-defense) | ~11 | 教程级塔防源码，适合查攻击/放置样板 | 非产品级深度 |

**借鉴原则：** 抄「系统清单与节奏」，不抄「迷宫 TD 体验」。Sheep Defense 的差异化必须始终可见：堵口 + 保羊 + 标记优先。

### 0.3 当前项目可玩性诊断

**已具备（原型能玩）**

- 菜单 → 主场景、30s 自动出波、无尽波次缩放
- 三塔（箭/炮/电）放置校验、间距/堵路检测、升级环 UI、卖出
- 狼 A*、抱羊/救回、标记优先攻击、VFX 基础、像素美术资源

**可玩性缺口（玩家会觉得「浅 / 挫 / 空」）**

1. **目标感弱**：无尽波无「通关里程碑」，输了也缺阶段复盘
2. **信息反馈弱**：缺血条、伤害字、波次预告、危险狼高亮
3. **决策深度不足**：每波只是「多几只狼」，少有强制改阵的危机
4. **经济节奏模糊**：缺利息/利息替代、缺「提前开波奖励」、缺关键局资源锚点
5. **音频几乎空白**：打击感与紧张感不足
6. **单图疲劳**：一张图玩久了布局套路固定
7. **平衡未表格化**：`Data.gd` 有数，但缺可调的 `design/balance-sheet.md` 与验证局

---

## 1. 三种增强路线（择一为主）

| 方案 | 内容 | 工期感 | 风险 | 推荐 |
|------|------|--------|------|------|
| **A. 节奏抛光（推荐）** | 反馈 + 经济 + 危机事件 + 有限波里程碑 + 音效 | 1–2 周 | 低 | ✅ 先做 |
| **B. 内容扩张** | 多地图、新狼种、新塔、难度模式 | 2–4 周 | 中 | 接在 A 后 |
| **C. 元系统** | 局外解锁、成就、每日挑战 | 3+ 周 | 高（偏离核心） | 暂缓 |

**推荐：A → B。** 先让「一局」好玩，再扩「多局」内容。

---

## 2. 文件影响总览

| 区域 | 主要文件 | 职责 |
|------|----------|------|
| 节奏/经济 | `scripts/autoload/GameManager.gd`, `Data.gd` | 波次模式、提前开波奖励、失败统计 |
| 反馈 UI | `scripts/ui/hud.gd`, `scenes/ui/hud.tscn`, 新建 `scripts/ui/damage_number.gd` | 血条、伤害字、波次预告 |
| 敌人 | `scripts/enemies/wolf.gd`, 新建 `scripts/ui/health_bar.gd` | HP 条、精英标记 |
| 危机 | 新建 `scripts/systems/wave_events.gd` | 冲锋波、双洞、雾夜等事件 |
| 音效 | 新建 `scripts/autoload/AudioManager.gd`, `assets/audio/` | 击中/建塔/警报/BGM |
| 平衡 | 新建 `design/balance-sheet.md` | 数值源文档 |
| 地图（阶段 B） | `scenes/maps/`, `scripts/systems/fence.gd` | 第二张图布局 |

---

## 3. Sprint 计划（可执行任务）

### Task 1: 可读反馈层（血条 + 伤害字 + 危险提示）

**Files:**
- Create: `scripts/ui/health_bar.gd`, `scripts/ui/damage_number.gd`
- Modify: `scripts/enemies/wolf.gd`, `scripts/ui/hud.gd`, `scenes/ui/hud.tscn`
- Reference: Quiver / Template 的 HUD 信息密度（只学「显示什么」，不抄布局）

**Interfaces:**
- Consumes: `Wolf.take_damage()`, `GameManager.sheep_grabbed_update`
- Produces: 狼头顶 HP 条；击中飘字；羊被抓时 HUD 红色警报文案

- [ ] **Step 1:** 为 `Wolf` 增加 `max_hp`，`take_damage` 后刷新子节点血条
- [ ] **Step 2:** 击中时在世界坐标生成短时 `DamageNumber`（缩放淡出）
- [ ] **Step 3:** 羊被抓时 `hud.show_hint` 改为持续警报样式，直到羊救回
- [ ] **Step 4:** MCP 或手动：造狼 → 开火 → 确认血条与飘字可读
- [ ] **Step 5:** Commit：`feat: add wolf HP bars and damage numbers`

**验收：** 新玩家不用猜「这只狼快死了吗 / 羊危不危险」。

---

### Task 2: 一局目标感（战役模式 + 无尽模式切换）

**Files:**
- Modify: `scripts/autoload/GameManager.gd`, `scripts/autoload/Data.gd`, `scripts/ui/menu.gd`, `scripts/ui/hud.gd`
- Create: `design/balance-sheet.md`（波次表章节）

**Interfaces:**
- Consumes: `Data.get_wave_config(wave)`, `WAVE_INTERVAL`
- Produces: `GameMode.CAMPAIGN | ENDLESS`；战役通关 `end_game(true)` 于波 10/15；无尽保留现逻辑

- [ ] **Step 1:** `Data` 增加 `CAMPAIGN_WAVE_COUNT := 10` 与明确的波 1–10 表（非纯缩放）
- [ ] **Step 2:** 菜单增加「战役 / 无尽」按钮（默认战役）
- [ ] **Step 3:** 战役：清完第 N 波且场上无狼 → 胜利；无尽：仅失败结束
- [ ] **Step 4:** HUD 显示「波次 3/10」或「无尽 · 波 12」
- [ ] **Step 5:** Commit：`feat: campaign vs endless game modes`

**验收：** 战役有通关爽感；无尽留给肝帝。

---

### Task 3: 经济节奏（提前开波奖励 + 兴趣替代）

**Files:**
- Modify: `GameManager.gd`, `hud.gd`, `main.gd`（StartWave / 倒计时）
- Update: `design/balance-sheet.md`

**Interfaces:**
- Produces: `claim_early_wave_bonus() -> int`；每波结束按剩余金的 `min(floor(gold*0.05), 25)` 发「草料津贴」（利息替代，贴合牧场主题）

- [ ] **Step 1:** 倒计时未结束点「提前出波」→ 按剩余秒数发金（例：剩余秒×1，上限 20）
- [ ] **Step 2:** 波次间隙发放草料津贴并 HUD 提示
- [ ] **Step 3:** 调整起始金与塔价，使「第 1 波前可放 1–2 塔，第 3 波前能升 1 次」
- [ ] **Step 4:** 打 3 局记录金币曲线，写入 balance-sheet
- [ ] **Step 5:** Commit：`feat: early-wave bonus and end-of-wave stipend`

**验收：** 玩家会纠结「再摆一塔还是提前开波拿钱」。

---

### Task 4: 危机事件（强制改阵，不为堆数值）

**Files:**
- Create: `scripts/systems/wave_events.gd`
- Modify: `wolf_spawner.gd`, `GameManager.gd`, `Data.gd`

**Interfaces:**
- Produces: `WaveEvent` 枚举：`NONE`, `RUSH`（出怪间隔×0.5）, `ALPHA`（本波 1 只高血标记狼）, `FOG`（塔射程×0.85，持续本波）
- 战役波 3/6/9 绑定固定事件；无尽每 5 波随机

- [ ] **Step 1:** 实现 `WaveEvents.apply(wave_index, config) -> Dictionary`
- [ ] **Step 2:** Spawner / TowerBase 读取事件修正
- [ ] **Step 3:** HUD 波开始时大字预告事件名 2 秒
- [ ] **Step 4:** 玩一局确认事件改变站位选择（例如冲锋波需冰/电控场）
- [ ] **Step 5:** Commit：`feat: wave crisis events`

**验收：** 同一套塔阵不能无脑通关所有波。

---

### Task 5: 音效与打击感（最小可感知集）

**Files:**
- Create: `scripts/autoload/AudioManager.gd`, `assets/audio/`（可用免费 CC0：Kenney / OpenGameArt）
- Modify: `project.godot`（autoload）, `projectile.gd`, `cannonball.gd`, `main.gd`, `wolf.gd`

**Interfaces:**
- Produces: `AudioManager.play(sfx_id)`, `play_bgm(track)`

- [ ] **Step 1:** 接入 6 个 SFX：建塔、射箭、爆炸、击杀、羊被抓警报、UI 点击
- [ ] **Step 2:** 轻量循环 BGM（牧场白天 / 夜晚两轨可后补）
- [ ] **Step 3:** 设置里可开关音乐/音效（简单 CheckBox 即可）
- [ ] **Step 4:** Commit：`feat: minimal combat audio`

**验收：** 闭眼也能听出「在打架 / 羊危险了」。

---

### Task 6: 平衡表与验证局（阶段 A 收口）

**Files:**
- Create: `design/balance-sheet.md`
- Modify: `Data.gd`（只改被验证推翻的数）

- [ ] **Step 1:** 表格化：塔 DPS、成本、狼 TTK、波次组成、事件修正
- [ ] **Step 2:** 规定验证局：新手无升级通关波 3；正常操作通关波 10；无尽期望存活 15–25 波
- [ ] **Step 3:** 用 Godot MCP `runtime exec` 抽样查 `GameManager.gold` / 狼数量
- [ ] **Step 4:** Commit：`docs: balance sheet and verification targets`

---

### Task 7:（阶段 B）第二张地图 + 第二出生点

**Files:**
- Create: `scenes/maps/map_riverside.tscn`（或等价）
- Modify: `fence.gd` 配置、`cave` 多点、`menu` 选图

**借鉴：** Template 的「多 maps 字典」；本项目用不同缺口数量/双洞，而不是 Path2D 单行道。

- [ ] **Step 1:** 设计「双缺口、双洞」布局草图
- [ ] **Step 2:** 复用 Fence/Spawner，参数化缺口与 spawn 点
- [ ] **Step 3:** 菜单选图；确认 pathfinding 在双洞下仍连通
- [ ] **Step 4:** Commit：`feat: second map with dual caves`

---

### Task 8:（阶段 B）难度与狼种扩展

**Files:**
- Modify: `Data.gd` WOLVES / 难度倍率
- Optional: 新狼「钻隙者」（更快、更脆）、「嚎叫者」（周围加速）

- [ ] **Step 1:** 简单/普通/困难倍率（狼 HP、金、出波间隔）
- [ ] **Step 2:** 新增 1 种有机制的狼（不要纯数值皮）
- [ ] **Step 3:** Commit：`feat: difficulty modes and one specialty wolf`

---

## 4. 优先级与时间盒（建议）

```
Week 1: Task 1–3（反馈 + 战役目标 + 经济）
Week 2: Task 4–6（危机 + 音效 + 平衡收口）→ 可玩垂直切片
Week 3+: Task 7–8（地图与难度）
```

**阶段 A 完成定义（DoD）：**

1. 战役模式可胜可负，HUD 目标清晰  
2. 狼有血条、击中有反馈、羊危有警报  
3. 提前开波有收益，至少 1 种危机事件改变策略  
4. 有基础音效；`balance-sheet.md` 存在且过一轮验证局  

---

## 5. 明确不做（本计划范围外）

- 可控牧羊人 / 主动技能英雄  
- 联网对战、排行榜云存档  
- 整页复制 Quiver/Template 工程  
- 大规模程序化地图生成  

---

## 6. 下一步（需你确认）

请回复你更倾向哪条执行路径：

1. **按推荐直接开 Sprint A（Task 1 起做）**  
2. **先只要战役/反馈，音效与事件后置**  
3. **优先第二张地图（跳到阶段 B）**  

确认后按本计划逐 Task 实现；实现前请先用 Godot 打开本项目并启用 MCP，便于边做边验。
