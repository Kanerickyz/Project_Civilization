# 俯视平面格战场（已实现）

> **已实现。** 皇室战争式纯 2D 俯视方格，**不是**斜 45°。

## 规格

| 项 | 值 |
|----|-----|
| 尺寸 | 5 列 × 8 行 |
| 朝向 | 己方在下（低 y），敌方在上（高 y） |
| 绘制 | `FlatBoardView` 色块 + 短标签/血量 |
| 交互 | 点击格放置（经营/部署） |

## 实现

- `scripts/map/flat_board_view.gd`
- 逻辑状态：`scripts/game/match_state.gd`

## 不做

- 斜 45° 投影、SubViewport 3D/伪 3D 地形包
