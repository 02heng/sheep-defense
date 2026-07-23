# Sheep Defense — 塔三阶进化系统设计

**日期:** 2026-07-23  
**状态:** 待用户确认规格文件后进入实施  
**范围:** 升级树重构 + Agnes API 美术；第一批优先箭塔整条线

---

## 1. 目标

把现有「属性 / 元素二选一锁死」改为 **三阶永久进化树**：

1. 建造仅 3 座基础塔（箭 / 炮 / 电）
2. **一升**：攻速 / 射程 / 攻击力 **三选一永久**，并 **更换塔类型**（新名 + 新贴图 + 攻击表现微调）
3. **二升**：加元素 **或** 改攻击方式（变形塔），再次换类型
4. **三升**：已有元素 → 强化弹药（华丽 + 高伤）；无元素 → 补元素 → 均为 **顶级塔**

美术与攻击特效一律经 Agnes API（密钥读自 Cursor `settings.json` 的 `agenesAPIKey`，禁止写入仓库）。

---

## 2. 非目标（本规格不做）

- 建造栏直接放置荆棘/投石等高级塔
- 一升可重置或多项叠加
- 炮塔线 / 电塔线完整美术与脚本（第二批；本规格只定表，实施跟在箭塔后）
- 联网、局外解锁

---

## 3. 核心数据模型

每座塔运行时字段（在 `TowerBase` / `Data` 中落地）：

| 字段 | 含义 |
|------|------|
| `base_line` | `"arrow"` / `"cannon"` / `"shock"`（建造血统，不变） |
| `tier` | `0` 基础 · `1` 数值特化 · `2` 元素或变形 · `3` 顶级 |
| `stat_path` | `""` / `"speed"` / `"range"` / `"damage"`（一升锁定） |
| `branch` | `""` / `"element:<key>"` / `"morph:<key>"`（二升锁定） |
| `tower_type` | **当前展示与脚本身份**（每次升级会变，如 `arrow` → `arrow_speed` → `thorn`） |

`Data.TOWER_DEFS`（或等价）按 `tower_type` 存：显示名、cost/upgrade_cost、stats、sprite、attack_profile、vfx_ids、下一阶可选 `upgrades[]`。

升级时：

1. 扣金 → 应用数值修正 → **切换 `tower_type`**
2. 换贴图、必要时换攻击脚本/弹道预制
3. 刷新环形升级 UI 选项

---

## 4. 箭塔线（第一批实施）

### 4.1 Tier 0 — 建造

| tower_type | 中文名 | 机制 |
|------------|--------|------|
| `arrow` | 木箭塔 | 现有单目标箭矢 |

### 4.2 Tier 1 — 三选一（永久 + 换类型）

| 选项 id | 新 tower_type | 中文名 | 数值倾向 | 攻击微调 |
|---------|---------------|--------|----------|----------|
| `stat:speed` | `arrow_speed` | 速射塔 | 攻速↑↑，伤害略降 | 短箭连射拖尾 |
| `stat:range` | `arrow_range` | 长弓塔 | 射程↑↑ | 细长箭 + 远距闪光 |
| `stat:damage` | `arrow_power` | 重箭塔 | 伤害↑↑，攻速略降 | 粗箭 + 命中震颤 |

### 4.3 Tier 2 — 元素或变形

| 选项 id | 新 tower_type | 说明 |
|---------|---------------|------|
| `morph:thorn` | `thorn` | 荆棘塔：近中距多刺，减速 |
| `morph:catapult` | `catapult` | 投石塔：抛物线砸地小 AoE |
| `element:fire` | `{prev}_fire` 或统一 `arrow_*_fire` | 火箭 DoT |
| `element:ice` | `..._ice` | 冰箭减速 |
| `element:lightning` | `..._lightning` | 雷箭连锁 |

命名约定（实施时固定一种）：

- 元素且未变形：`arrow_{stat}_{element}`，如 `arrow_speed_fire`
- 已变形：`thorn` / `catapult`（元素留到三升再变成 `thorn_fire` 等）

### 4.4 Tier 3 — 顶级

| 前置 | 选项 | 结果 |
|------|------|------|
| 已有元素 | 强化弹药 | `..._apex`：伤害↑、专用华丽 VFX |
| 变形且无元素 | 补火/冰/雷之一 | `thorn_fire` 等 + 华丽 VFX |
| 已顶级 | 无 | 仅可卖出 |

---

## 5. 炮塔线 / 电塔线（定表，第二批）

### 炮（Cannon）

- T1：`cannon_speed` 连发炮 · `cannon_range` 远程炮 · `cannon_power` 重炮塔  
- T2 变形：`grenade` 榴弹 · `gas_cannon` 毒气炮；元素：explosive / poison / shock  
- T3：强化弹药或补元素 → 顶级  

### 电（Shock）

- T1：`shock_speed` 快脉冲 · `shock_range` 广域 · `shock_power` 强脉冲  
- T2 变形：`chain_shock` 链电 · `stasis` 静滞；元素：stun / slow / burn  
- T3：同上  

---

## 6. UI / 交互

- 建造栏：**仅** 三基础塔贴图  
- 点塔 → 环形菜单按 `tier` 生成选项（卖出始终可有）  
- 选项展示：塔类型预览图（API 生成）+ 费用 + 一行说明  
- 升级成功后：立即换 `tower_type` 贴图，并 `show_hint("已进化为xxx")`  

---

## 7. 攻击与 VFX

- `VFXManager.spawn` 按 `attack_profile.vfx_*` 取资源；无图时回退程序化特效  
- 箭塔线第一批 VFX（API）：

| id | 文件 | 用途 |
|----|------|------|
| `arrow_trail_fast` | `vfx/arrow_trail_fast.png` | 速射拖尾 |
| `arrow_impact_heavy` | `vfx/arrow_impact_heavy.png` | 重箭命中 |
| `thorn_burst` | `vfx/thorn_burst.png` | 荆棘爆发 |
| `catapult_dust` | `vfx/catapult_dust.png` | 投石尘爆 |
| `apex_arrow_bloom` | `vfx/apex_arrow_bloom.png` | 顶级华丽命中 |

火/冰/雷可复用现有 `fire_hit` / `ice_hit` / `lightning`，顶级再各出一张华丽变体（可第二小批）。

---

## 8. Agnes 出图清单（箭塔第一批）

密钥：环境变量或 `settings.json` → `agenesAPIKey`（脚本已有）。

**塔贴图（建议 80×80 最终）：**

- T1：`tower_arrow_speed.png`, `tower_arrow_range.png`, `tower_arrow_power.png`
- T2 变形：`tower_thorn.png`, `tower_catapult.png`
- T2 元素：可先用现有 `tower_arrow_upgrade_fire/ice/lightning` 映射，缺则补生成
- T3：优先 3–6 张 apex（如 `tower_arrow_speed_fire_apex.png`, `tower_thorn_fire.png`…）按实施计划裁剪批次

**弹道：** `arrow_fast.png`, `arrow_heavy.png`, `thorn_spike.png`, `catapult_rock.png`

风格：与现有像素风 / 洋红抠图管线一致（`generate_sprites.py`）。

---

## 9. 兼容与迁移

- 旧存档无；局内已放置塔：`tier=0`，旧 `upgrade_path` 逻辑删除或适配为新树  
- `Data.TOWERS` 旧结构迁移为 `TOWER_DEFS` + `UPGRADE_GRAPH`，避免散落硬编码  

---

## 10. 验收（箭塔线）

1. 只能建造三种基础塔  
2. 一升三选一后类型名、贴图、数值永久分化，不可改选另一数值线  
3. 二升可选荆棘/投石或火冰雷，类型与攻击方式正确切换  
4. 三升：无元素则补元素；有元素则弹药华丽强化且伤害更高  
5. 攻击特效用 API 图，尺寸克制（沿用全局 VFX 缩放）  
6. Godot 无脚本错误；MCP 或手动打一局走完箭塔满升  

---

## 11. 已确认决策

| 项 | 决定 |
|----|------|
| 一升 | 攻速/射程/攻击力三选一永久 |
| 换类型 | 每升都换塔类型（名+图+攻击） |
| 二升 | 保留「元素」与「变形」两条 |
| 变形名单（箭） | 荆棘、投石 |
| 实施顺序 | 先箭塔整条线（含特效），再炮/电 |

---

## 自检

- [x] 无 TBD 占位关键路径  
- [x] 与「不做建造栏高级塔」一致  
- [x] 密钥不入库  
- [x] 炮/电仅定表不阻塞箭塔实施  
