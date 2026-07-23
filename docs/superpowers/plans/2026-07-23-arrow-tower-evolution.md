# 箭塔三阶进化 + Agnes 特效 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 落地箭塔线三阶进化（数值三选一换类型 → 元素/荆棘/投石 → 顶级华丽弹药），并用 Agnes API 生成对应塔图与攻击特效。

**Architecture:** `Data` 提供 `TOWER_DEFS` + 升级图；`TowerBase` 用 `tier/stat_path/branch/tower_type` 驱动；变形塔用独立脚本或 `attack_profile` 切换弹道；美术经 `tools/generate_sprites.py` 写入 `assets/sprites/`。

**Tech Stack:** Godot 4.3+ GDScript · Agnes Images API · 现有 chroma/resize 管线

## Global Constraints

- API Key 仅从 `agenesAPIKey` / 环境变量读取，禁止提交密钥
- 建造栏仍只有 arrow/cannon/shock；高级塔仅升级获得
- 第一批只做 **箭塔血统**；炮/电保持可建造与旧升级或最小兼容，不挡箭塔验收
- 参考规格：`docs/superpowers/specs/2026-07-23-tower-evolution-design.md`

---

### Task 1: Agnes 出图 — 箭塔 T1/T2 与核心 VFX

**Files:**
- Modify: `tools/generate_sprites.py`（新增 AssetSpec）
- Create: `assets/sprites/tower_arrow_speed.png` 等、`assets/sprites/vfx/*.png`

- [ ] **Step 1:** 在 `ASSETS` / `VFX_ASSETS` 增加规格文档 §8 列表
- [ ] **Step 2:** 运行 `python tools/generate_sprites.py --only tower_arrow_speed tower_arrow_range tower_arrow_power tower_thorn tower_catapult`
- [ ] **Step 3:** 运行弹道与 VFX：`arrow_fast` `arrow_heavy` `thorn_spike` `catapult_rock` + `vfx_arrow_trail_fast` `vfx_arrow_impact_heavy` `vfx_thorn_burst` `vfx_catapult_dust`
- [ ] **Step 4:** 目视检查抠图与尺寸；失败项重跑 `--only`
- [ ] **Step 5:** Commit：`assets: generate arrow-line tower and vfx sprites`

---

### Task 2: Data 升级图（箭塔）

**Files:**
- Modify: `scripts/autoload/Data.gd`
- Test: 编辑器中打印 `Data.get_upgrade_options("arrow", ...)`

- [ ] **Step 1:** 增加 `TOWER_DEFS`（至少含 arrow 血统各 type）与 `get_tower_def(type)`
- [ ] **Step 2:** 实现 `get_upgrade_options(tower) -> Array[Dictionary]`（按 tier/stat/branch）
- [ ] **Step 3:** 定义升级费用常量与 T1/T2/T3 数值修正表
- [ ] **Step 4:** 保留 cannon/shock 旧条目可建造，升级可暂用旧逻辑或灰显「后续」
- [ ] **Step 5:** Commit：`feat: arrow tower evolution data graph`

---

### Task 3: TowerBase 进化 API

**Files:**
- Modify: `scripts/towers/tower_base.gd`
- Modify: `scripts/ui/tower_manage_picker.gd`, `scripts/main.gd`

- [ ] **Step 1:** 字段：`base_line`, `tier`, `stat_path`, `branch`；废弃互斥 `upgrade_path` 对箭塔的依赖
- [ ] **Step 2:** `apply_evolution(option_id)`：扣金、改数值、换 `tower_type`、换贴图、刷新 range
- [ ] **Step 3:** 环形 UI 改为读 `Data.get_upgrade_options`
- [ ] **Step 4:** 手动：建箭塔 → 一升三种各测一座
- [ ] **Step 5:** Commit：`feat: tower evolution apply and picker options`

---

### Task 4: 攻击表现 — 速射/长弓/重箭 + VFX

**Files:**
- Modify: `scripts/towers/arrow_tower.gd`, `scripts/towers/projectile.gd`, `scripts/systems/vfx_manager.gd`

- [ ] **Step 1:** 按 `tower_type` / `attack_profile` 选弹道贴图与 scale
- [ ] **Step 2:** 接入 `arrow_trail_fast` / `arrow_impact_heavy`
- [ ] **Step 3:** 元素命中仍走现有 fire/ice/lightning
- [ ] **Step 4:** 游戏内开火目视确认
- [ ] **Step 5:** Commit：`feat: arrow tier1 attack visuals`

---

### Task 5: 变形 — 荆棘塔 & 投石塔

**Files:**
- Create: `scripts/towers/thorn_tower.gd`, `scenes/towers/thorn_tower.tscn`（或同场景换脚本）
- Create: `scripts/towers/catapult_tower.gd`, `scenes/towers/catapult_tower.tscn`
- Modify: `TowerBase.apply_evolution` 支持换脚本/scene 或组件式 `attack_behavior`

**推荐：** 进化时不换场景根节点，只换 `attack_behavior` 节点脚本，避免丢位置/碰撞。

- [ ] **Step 1:** 荆棘：范围短间隔多目标轻伤 + slow + `thorn_burst`
- [ ] **Step 2:** 投石：慢速抛物/直线落点 AoE + `catapult_dust`
- [ ] **Step 3:** T2 选 morph 后攻击方式立即变化
- [ ] **Step 4:** Commit：`feat: thorn and catapult morph towers`

---

### Task 6: Tier 3 顶级 + Agnes apex 图

**Files:**
- Modify: `Data.gd`, `arrow_tower`/`projectile`/`vfx_manager`
- Generate: apex 塔图 + `apex_arrow_bloom` VFX

- [ ] **Step 1:** API 生成首批 apex 贴图（至少：一元素箭顶级 + 荆棘补元素各 1）
- [ ] **Step 2:** T3 数值与华丽 VFX 接线
- [ ] **Step 3:** 满升路径验收（数值线→元素→apex；数值线→荆棘→元素）
- [ ] **Step 4:** Commit：`feat: arrow apex tier and glam vfx`

---

### Task 7: 验收与文档回写

- [ ] **Step 1:** 对照规格 §10 清单打勾
- [ ] **Step 2:** 更新 `design/game-concept.md` 升级章节（与旧「互斥二选一」对齐新树）
- [ ] **Step 3:** Godot MCP（若可用）`editor errors` 为 0
- [ ] **Step 4:** Commit：`docs: sync GDD with tower evolution`

---

## 执行顺序

Task 1（出图）可与 Task 2（数据）并行；Task 3 依赖 Task 2；Task 4–6 依赖 Task 3；Task 7 收口。
