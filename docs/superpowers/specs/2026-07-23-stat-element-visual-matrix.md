# Design: 分路×元素 + 变形×元素 视觉矩阵（方案 B）

## Goal
同一元素挂在不同 T1 分路 / 变形塔上时，**塔外观与弹药**都必须可区分。

## Naming
- 分路×元素塔：`tower_{line}_{stat}_{elem}.png`（stat=`speed|range|power`）
- 分路×元素弹：`{line}_{stat}_{elem}.png`（箭）或 `cannonball_{stat}_{elem}.png` / `shock_{stat}_{elem}.png`
- 变形×元素塔：`tower_{morph}_{elem}.png`
- 变形×元素弹：`{morph}_{elem}.png`

## Fallback
combo → morph/stat 单图 → `tower_{line}_upgrade_{elem}` → 染色

## Scope
- Arrow: speed/range/power × fire/ice/lightning + thorn/catapult × 3
- Cannon: × explosive/poison/shock + grenade/gas × 3
- Shock: × stun/slow/burn + chain/stasis × 3
