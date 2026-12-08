# 「对局情况」移动端版式 · 定稿（A + D + 放大浮窗）

> 设计稿：`docs/design/fleet-status-mobile.html`（浏览器打开，`?only=A|D|E|F` 可单帧渲染）
> 截图：`fleet-status-mobile-a-below.png`、`-d-rail.png`、`-e-dialog-mode1.png`、`-f-dialog-mode2.png`
> 状态：**已实现**（模式 1 A + 模式 2 D + 两种模式共用的放大浮窗）。
> 实现截图：`fleet-status-mobile-impl-mode1.png`、`-impl-mode1-dialog.png`、
> `-impl-mode2.png`、`-impl-mode2-dialog.png`。

对齐桌面版提交 `55bf0ca`（`docs/design/fleet-status-dialog.md`）：同一套信息口径、同一套「舰体条码」
语义（实心 = 命中、空心 = 未中、整艘朱红斜杠 = 沉没），不引入新颜色、不暴露未命中格位。

**已定：模式 1 用 A（棋盘正下方条卡）；模式 2 用 D（左竖列底部数字面板）；两种模式都点「对局情况」放大。**
（此前的 B 棋盘上方 / C 模式 2 横条已弃用，稿子已从 HTML 删除。）

## 1. 四张稿

| 稿 | 内容 | 关键尺寸 |
| --- | --- | --- |
| **A** | 模式 1：棋盘正下方条卡 | 374 × 152，距棋盘 8px |
| **D** | 模式 2：「取消」下方数字面板 | 68 × 97，上方隔一条 56px 细横线 |
| **E** | 模式 1 + 放大浮窗 | 浮窗 340 × 300，遮罩 45% 墨 |
| **F** | 模式 2 + 放大浮窗 | 同一份浮窗，仅背景盘不同 |

## 2. A · 模式 1 条卡

- 外壳：374 宽、圆角 6、1px 26% 墨描边、纸面底；内边距 上 7 / 左右 10 / 下 8。
- 标题行（**点击入口**）：左「对局情况 ›」13px/700 + 朱红小箭头 `›`；右「● PLAYER n 行动中」9.5px 等宽。
- 表格 `--cols: 96 / 129 / 129`，四行 战舰 4×1、巡洋舰 3×2、驱逐舰 2×4、潜水艇 1×2，行高 21。
  - 舰型格：16×16 字母标（B/C/D/S 网点底纹）+ 舰名 11px/600 + 长度 8.5px 等宽辅助色。
  - 条码：每格 6×12、圆角 1.5、格间 1px、舰间 4px；整艘沉没时降透明度 + 一道朱红斜杠。
- 汇总行：`剩余舰 | 6/9 沉 3 · 中弹 11 格 | 8/9 沉 1 · 中弹 7 格`，数字 13px 等宽/700。
- 摆位：与棋盘间距 8px，整组（棋盘 + 条卡）在棋盘区垂直居中；棋盘仍是 374，**一格不缩**。

## 3. D · 模式 2 数字面板

- **位置：紧接「取消」按钮下方**，中间用一条细横线断开 —— 与上面三个按钮（瞄准 / 开火 / 取消）同宽、同一竖列，读起来是「操作区 / 分隔 / 战况」三段的收尾，而不是被屏幕底边裁掉的一块。
- 竖向间距：「取消」底边 → 横线 16px，横线 → 面板 15px，合计 32px ≈ **一个「瞄准」按钮的高度**（30px）。
- 细分隔线：56 × 1，26% 墨，居中（比 68px 的按钮窄一点，纯粹做区隔、不抢视线）。
- 面板：68 × 97，与按钮同宽（x = 4…72），圆角 5、1px 26% 墨描边、纸面底。
- 内容：标题「对局情况 ›」8.5px/600 + 每方三行 —— `P1  6/9`、`沉 3`、`中弹 11 格`。
- 为什么不画条码：76px 内一行 8 格条码就要 48px，加舰型字母已出框；只给数字最稳。
- 面板以下到屏幕底部留白（左列不再放东西），棋盘仍是 314，一格不占。
- 点击入口：整块面板（68×97，大于 44px 触摸下限）。

## 4. E / F · 放大浮窗

两种模式**共用同一个浮窗**，不区分版式。

| 项 | 值 |
| --- | --- |
| 遮罩 | `rgba(22,19,15,.45)`，覆盖整屏（含 AppBar） |
| 卡片 | 340 × ≈300，圆角 8，1px 32% 墨描边，纸面三段渐变 |
| 内边距 | 上 16 / 左右 18 / 下 14 |
| 标题 / 副标题 | 对局情况 19px-700 字距 1.4 / `FLEET STATUS` 9px 等宽字距 2.2 |
| 行动方 | 右上 `● PLAYER n 行动中` 9px 等宽朱红（与桌面版一致） |
| 分隔线 | 标题下 1px 26% 墨 |
| 表格 | `--cols: 92 / 106 / 106`，行高 27，条码格 7×14（比条卡大一号） |
| 舰型格 | 18×18 字母标、舰名 12px、长度 9px 等宽 |
| 汇总 | 剩余 `6/9` 16px-700，下挂一行 `沉 3 · 中弹 11 格` 9px |
| 页脚 | 左「只读 · 不显示未命中格位」9px 辅助色；右「关闭」64×30 |

关闭：右下「关闭」或点遮罩空白处（Flutter 里 `showDialog(barrierDismissible: true)` 直接给到）。
打开期间棋盘、左侧按钮全部被遮罩挡住，天然不可点；矮屏时内容区 `SingleChildScrollView`。

## 5. 数据来源（Flutter 侧，纯只读）

新增 `lib/core/fleet_summary.dart`，一比一对应 Qt 的 `src/core/FleetSummary.h/.cpp`：

```dart
class ShipLine { final ShipType type; final int length; final int hits; bool get isSunk => hits >= length; }
class SideFleet {
  final List<ShipLine> ships;  // 按编制表排序：战舰→巡洋舰→驱逐舰→潜水艇
  final int total, remaining, sunk, hitCells;
}
SideFleet summarizeFleet(Board board);   // 纯函数，不碰 GameSession
```

- 剩余 / 已沉：`board.ships` 上的 `Ship.isSunk`；中弹格数：Σ `Ship.hitCount`；
- 编制总数：`totalShipCount()`（当前 9）；行动方：`GameSession.current`；
- **不改 `GameSession`、不加回合数**，与桌面版一致。

## 6. 实现落点

| 文件 | 变更 |
| --- | --- |
| `lib/core/fleet_summary.dart` | 新增 `ShipLine` / `SideFleet` / `summarizeFleet` |
| `lib/widgets/fleet_status_card.dart` | 一个可复用的表格组件 + 两种密度：`dense`（A 条卡：行高 21、格 6×12、字号 11）与 `roomy`（浮窗：行高 27、格 7×14、字号 12）；另加 `FleetStatusMini`（D 的数字面板） |
| `lib/widgets/fleet_status_dialog.dart` | `showFleetStatusDialog(context, session)`：45% 墨 `barrierColor` + 340 宽纸面卡片，内容直接复用表格组件的 `roomy` 密度 |
| `lib/pages/battle_page.dart` | ① 模式 1 改 `LayoutBuilder`：`boardSize = min(w-16, h-152-24)`，把「棋盘 + 条卡」当一组垂直居中；② 模式 2 在「取消」后插入 `Divider(width: 56, height: 1)` + `FleetStatusMini`（不再用 `Spacer` 推到底）；③ 两处都套 `InkWell`,点击 → `showFleetStatusDialog` |
| `test/fleet_summary_test.dart` | 对齐 Qt `tst_fleet` 6 例：空盘 / 满编 / 排序 / 击沉 / 受创 / 全沉 |
| `test/fleet_status_widget_test.dart` | 点击条卡弹窗、点击面板弹窗、点遮罩关闭且对局状态不变 |

小屏兜底：浮窗宽度 `min(340, 屏宽-24)`；高度不够时内容区滚动；A 在高度 ≤640 时藏标题行、行高压 20；
D 在矮屏上底距退化为 8（不与棋盘齐平，避免面板顶到按钮）。**优先级：先压面板，最后才压棋盘。**

## 7. 待确认

1. 浮窗尺寸 340×300、字号与条码格 7×14 是否 OK（截图 E/F 已是这个尺寸）。
2. 浮窗要不要保留「PLAYER n 行动中」红点（A 条卡里已有同一个标记）。
3. 是否需要在页脚补一句「轻点空白处也可关闭」。


## 8. 实施结果

| 文件 | 内容 |
| --- | --- |
| `lib/core/fleet_summary.dart` | `ShipLine` / `SideFleet` / `summarizeFleet(Board)`；排序用「类型权重 + 原下标」双键，等价 Qt 的 `stable_sort`；纯只读 |
| `lib/widgets/fleet_status_card.dart` | `FleetStatusTable`（`dense` / `roomy` 两档尺寸）、`FleetStatusCard`（模式 1 条卡）、`FleetStatusMini`（模式 2 数字面板）、`FleetStatusLiveTag`（行动方红点） |
| `lib/widgets/fleet_status_dialog.dart` | `showFleetStatusDialog(...)`：45% 墨 `barrierColor`、`barrierDismissible: true`（**轻点空白处即关闭**）+ 340px 纸面卡片 |
| `lib/widgets/battle_views.dart` | `AlternatingBoardView` 新增 `footer` / `footerExtent` / `footerGap`：先从可用高度里扣掉条卡，再让棋盘长成正方形 |
| `lib/pages/battle_page.dart` | 模式 1 挂条卡；模式 2 在「取消」后加 16 + 56×1 分隔线 + 15 + 数字面板；两处点击都打开同一个浮窗 |
| `test/fleet_summary_test.dart` | 7 例：空盘 / 满编 / 排序 / 击沉 / 受创 / 全沉 / 只读不写盘 |
| `test/fleet_status_widget_test.dart` | 4 例：条卡高度与常量一致且可点开、点空白处关闭且对局状态不变、关闭按钮、模式 2 面板位置与点击 |

构建验证：`flutter analyze` 无告警；`flutter test` 新增 11 例全绿。

### 与设计稿的偏差（都是实现约束逼出来的）

| 项 | 设计稿 | 实现 | 原因 |
| --- | --- | --- | --- |
| 条卡高度 | 152 | **153** | 汇总行留 20px（1px 上边线 + 5px 内距）才能容下 13px 数字与 9px 说明的基线对齐；`FleetStatusCard.denseHeight` 是唯一来源，模式 1 靠它反算棋盘 |
| 表格列宽 | 96 / 129 / 129 定宽 | 同比例的**弹性**列 | 定宽在 360 屏或卡片自带描边时会挤出 2px；弹性能自适应，条码格本身仍按 6×12 / 7×14 固定 |
| 浮窗汇总行 | ≈34 | **38** | 中文 9px 说明与 16px 数字堆叠时行高比 CSS 大；且说明文字已设 `maxLines: 1` + 不换行，宁可整体 `FittedBox` 缩一点也不让「格」字掉行 |
| 卡片描边 | 1px 26% 墨 | 发丝线（15% 墨） | 与全 App 其它描边统一；浮窗用 32% 墨（`AppColors.overlayLine`）压住遮罩 |
| 字号自适配 | 未提 | 条卡 / 面板限幅 1.1×，浮窗 1.25× | 数据行高固定，字号无限放大必溢出；浮窗反而有余量所以放宽 |

### 顺手修掉的旧债

`test/placement_page_test.dart::方向按钮点按循环切换` 在本轮改动**之前**就已失败：用例假设开局是
`↓ 向下`，但布舰页初始 `Direction.down` 的文案是 `↑ 向上`（`directionLabel` 按**船头朝向**标）。
现已改成走完整一圈并注明枚举顺序：`↑ 向上 → → 向右 → ← 向左 → ↓ 向下 → ↑ 向上`。
`flutter test` 全绿（45 例）。
