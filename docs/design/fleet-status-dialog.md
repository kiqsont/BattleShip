# 对局态势浮窗 · 设计规格（待确认）

> 设计稿：`docs/design/fleet-status-dialog.html`（可直接在浏览器打开，1:1 还原 660×900 窗口）
> 状态：**已实现**（分支 `feature/fleet-status-dialog`）。版式取方案 A，双方均显示受创格数，
> 按钮文案 `对局情况`，不加其它信息。实现截图见 `fleet-status-dialog-implemented.png`。

## 1. 目标与入口

- 对战页顶栏右侧、「返回主菜单」**左侧**新增按钮 `查看当前对局情况`（118 × 30，与返回按钮同高同风格）。
- 点击后弹出一层只读浮窗，展示**双方舰队存量**：每种舰还剩几艘、哪几艘已沉、每艘挨了几发。
- 关闭后回到原对局，不改动任何对局状态（纯查询，不推进回合、不清空选格）。

## 2. 交互

| 行为 | 约定 |
| --- | --- |
| 打开 | 战场压 45% 墨色遮罩，浮窗居中；浮窗为模态，遮罩期间棋盘不可点 |
| 关闭 | 底部「关闭」按钮 / `Esc` / 点遮罩空白处（三选一，默认三者都支持） |
| 刷新 | 打开瞬间读取一次快照即可；对局在浮窗打开期间不会变化 |
| 其它 | 不打断扫射瞄准状态；关窗后选格、次数原样保留 |

## 3. 信息架构

### 方案 A（推荐）· 战报表格
三列：`舰型 | PLAYER 1 | PLAYER 2`，四行对应舰种，底部给每方汇总。

```
舰型               PLAYER 1        PLAYER 2
B 战舰 4格×1     ▮▮▮▮(沉)        ▮▮▯▯
C 巡洋舰 3格×2     ▮▮▮(沉) ▮▯▯     ▮▯▯ ▯▯▯
D 驱逐舰 2格×4     ▮▮(沉) ▮▯ ▮▯ ▯▯  ▯▮ ▯▯ ▯▯ ▯▯
S 潜水艇 1格×2     ▯ ▯             ▮(沉) ▯
剩余舰             6/9             8/9
                  已沉 3 · 中弹 10 格   已沉 1 · 中弹 6 格
```

### 方案 B · 双方分栏卡片
每方一块，标题右侧 `剩余 x/9` + `已沉 y`，行内为 `舰种 … 剩余/编制 + 舰体条码`。

两种方案共用同一套「舰体条码」画法：

- 一艘舰 = 若干格，格数 = 该舰长度（1 / 2 / 3 / 4）。
- 每格 7 × 14 px，格间 1 px，舰与舰之间空 6 px。
- **实心 = 已被命中**；**空心 = 尚未被击中**；整艘被划一道 2 px 朱红斜杠 = **已沉**。

## 4. 视觉规格

| 项 | 值 |
| --- | --- |
| 浮窗宽 | 420 px（窗口 660 时约 64%） |
| 内边距 | 上 20 / 左右 24 / 下 16 |
| 圆角 / 描边 | 6 px；1 px `rgba(22,19,15,.32)` |
| 标题 | 22 px 加粗，字距 1.4；副标题 `FLEET STATUS` 10 px 字距 2.4 |
| 表头 | 10 px 字距 1.8，辅助色 |
| 舰型名 | 13 px 半粗；长度 `4 格 × 1` 10.5 px 等宽 |
| 汇总数字 | 19 px 等宽加粗，`/9` 为 12 px 辅助色 |
| 关闭按钮 | 64 × 30，纸底 + 发丝线，悬停转朱红实色 |

色值全部取自 `ui/Theme.h`：`ink #16130F`、`inkSoft #3F3932`、`muted #8D857A`、
`paper #FAF8F2`、`sealRed #B0382A`、发丝线 26% 墨、遮罩 45% 墨。**不引入新颜色，不加阴影。**

字母标 `B / C / D / S` 沿用 `resources/Image/{B,C,D,S}.png` 的网点质感，浮窗里以 CSS/`QPainter`
画同款：24 × 24 方格 + 3 px 网点底纹 + 1 px 描边。

## 5. 数据来源

全部为已有状态，**不需要改动 `GameSession` 的对局规则**：

```cpp
struct ShipLine { ShipType type; int hits; bool sunk; };  // 一艘舰
struct SideFleet {
    int remaining;      // 未沉舰数
    int total;          // 编制总数 9
    int hitCells;       // Σ hitCount
    int sunk;           // 已沉舰数
    std::vector<ShipLine> ships;   // 按舰种排序，供画条码
};
SideFleet summarize(const Board& board);   // 纯函数，放 core，可单测
```

- 剩余 / 已沉：`Board::ships()` 里 `Ship::isSunk()`
- 中弹格数：所有 `Ship::hitCount()` 之和（= 已揭开且为舰的格数）
- 编制总数：`rules::totalShipCount()`
- 行动方：`GameSession::currentSide()`（用于标题右侧「PLAYER n 行动中」）
- 回合数：**当前没有该数据**，设计稿不做回合显示

## 6. 实现落点（确认版式后执行）

| 文件 | 变更 |
| --- | --- |
| `src/core/FleetSummary.h/.cpp` | 新增 `summarize(const Board&)` 纯函数与两个结构体 |
| `src/ui/FleetStatusDialog.h/.cpp` | 新增自绘 `QDialog`：纸面背景、发丝线、舰体条码 `paintEvent` |
| `src/ui/BattleView.cpp/.h` | 顶栏加按钮（118 × 30），点击打开浮窗；`startBattle()` 里无需额外清理 |
| `BattleShip.pro` / `CMakeLists.txt` | 登记新文件 |
| `tests/tst_board.cpp` 或新增 `tst_fleetsummary.cpp` | 汇总函数单测（空盘、全沉、部分受损、中弹格数） |
| `tests/tst_ui.cpp` | 按钮存在且可点、点击后浮窗可见且文案正确、关闭后回到原状态 |

## 7. 已确认

1. **版式**：方案 A 战报表格。
2. **信息口径**：双方都显示受创格数，不做隐藏。
3. **按钮文案**：`对局情况`（88 × 30），tooltip 补全说明。
4. 不加「扫射次数」「已揭开格数」等额外信息。

## 8. 实施结果

| 文件 | 内容 |
| --- | --- |
| `src/core/FleetSummary.h/.cpp` | `summarize(const Board&)`：逐舰命中、剩余、已沉、中弹格数，按编制表排序 |
| `src/ui/FleetStatusDialog.h/.cpp` | 自绘模态浮窗：45% 墨遮罩 + 420×380 纸面卡片 + 舰体条码；Esc / 点遮罩 / 关闭按钮三条退出路径 |
| `src/ui/BattleView.*` | 顶栏新增「对局情况」（88×30），`showFleetStatus()` 以窗口模态打开 |
| `tests/tst_fleet.cpp` | 6 例：空盘、满编、排序、击沉、受创、全沉 |
| `tests/tst_ui.cpp` | 3 例：按钮可点并弹窗、双方数据正确、Esc 关闭且对局状态不变 |

构建验证：`ctest` 4 个测试目标全绿（tst_ui 26 例）。
注：舰种名沿用 `shipTypeName()`，战列舰在游戏里显示为「战舰」，浮窗与此保持一致。
