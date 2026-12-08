# 实施计划 · 对局情况浮窗

已确认：**方案 A（战报表格）**；双方都显示受创格数；按钮文案 `对局情况`；不加其它信息。

顺序：先红后绿，每个任务都能单独验证。

## 任务 1 · core 汇总纯函数（RED → GREEN）

- 新增 `src/core/FleetSummary.h` / `.cpp`：

```cpp
struct ShipLine { ShipType type; int length; int hits; bool sunk() const; };
struct SideFleet {
    std::vector<ShipLine> ships;   // 按 kAllShipTypes 顺序，同型按棋盘顺序
    int total = 0, remaining = 0, sunk = 0, hitCells = 0;
};
SideFleet summarize(const Board& board);
```

- 新增 `tests/tst_fleet.cpp`，先写 5 个用例（空盘 / 满编未打 / 击沉战列舰 / 巡洋舰受创 / 全沉），
  在 `tests/CMakeLists.txt` 注册。验证：`ctest -R tst_fleet` 先红，实现后转绿。

## 任务 2 · 浮窗本体（`src/ui/FleetStatusDialog.*`）

- `QDialog` + `FramelessWindowHint` + `WA_TranslucentBackground`，铺满父窗口；
  `paintEvent` 画 45% 墨遮罩 → 420×384 圆角卡片（沿用 `theme::paintPaper`）→ 标题 / 表头 / 四行舰体 / 汇总 / 页脚。
- 舰体条码：7×14 格、实心=命中、2 px 朱红斜杠=沉没；字母标用 `pixmaps::shipIcon()` 缩到 24×24。
- 关闭：底部 `ThemeButton("关闭")` + `Esc` + 点遮罩空白处。
- 暴露 `fleet(Side)`、`currentSide()`、`cardRect()` 供测试断言，不引入额外状态。

## 任务 3 · 接进对战页（`src/ui/BattleView.*`）

- 顶栏在「返回主菜单」左侧加 `ThemeButton("对局情况")`，固定宽 88、高 30。
- 点击 → `new FleetStatusDialog(*m_session, this)`、`WA_DeleteOnClose`、`open()`（窗口模态，棋盘不可点）。

## 任务 4 · 测试与构建

- `tests/tst_ui.cpp` 增加：按钮存在、点击后浮窗出现且数据与 session 一致、`Esc` 可关。
- `CMakeLists.txt` 与 `BattleShip.pro` 两处同步登记新文件（README 明确要求手工同步）。
- 验收：`cmake --build build/desktop && ctest --output-on-failure` 全绿；
  另用离屏截图人工核对版式与设计稿一致。

## 风险 / 注意

- `shipTypeName()` 里战列舰叫「战列」…实际为 **战舰**，浮窗统一用它，避免与规则页不一致。
- 浮窗不修改 `GameSession`：`summarize()` 只读 `Board`，不触发任何 signal。
- 父窗口最小 620×660，卡片 420×384 在最小尺寸下依然完整可见。
