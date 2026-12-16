# 俯视平面格战场（已实现）

> **已实现。** 皇室战争式纯 2D 俯视方格，**不是**斜 45°。

## 规格

| 项 | 值 |
|----|-----|
| 尺寸 | 7 列 × 12 行（建筑落点 / 部署参考格） |
| 朝向 | 己方在下（低 y），敌方在上（高 y） |
| 部署 | 点击半场空格放置**建筑**；单位不占格 |
| 自动战 | 单位按**连续世界坐标**自由移动（类 AOE4），不 hop、不锁格；格线弱化作参考 |
| 绘制 | `FlatBoardView` 色块 + AoE4 图标/血量 |

## 实现

- `scripts/map/flat_board_view.gd`
- 逻辑状态：`scripts/game/match_state.gd`（`pos` + `cell`）
- 自动战：`scripts/game/auto_combat.gd`
- 打击感（纯表现）：`scripts/game/combat_hit_juice.gd` + `assets/shaders/hit_flash.gdshader`
  - 命中：镜头/画布震动（幅度随伤害）
  - 受击：CanvasItem 白闪罩层（shader 同语义）
  - 远程（`attack_range > 1.55`）：箭/弹矢三角形投掷物；结算仍即时，投掷物仅演出

## 不做

- 斜 45° 投影、完整导航网格、地形碰撞
- Light2D、3D 相机震动、伤害飘字
