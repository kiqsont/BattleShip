# Battle Ship · 海战棋

刚上大学时很喜欢漫画《噬谎者》，里面有个海战棋的游戏，直接用Qt搞了一个，现在这个年代 token 滞销了就拿出来翻新了一版，直接 vibe 实现以前不知道怎么搞的拖拽布局很舒服，了却当初遗憾

用 **C++17 + Qt 5 Widgets** 写的单机双人回合制海战棋。两位玩家共用一台设备，各守一片 10 × 10 海域、各布置 9 艘舰，轮流点击对方海域开火，先打光对方舰队者获胜。

特色是「**一同扫射**」：每击沉一艘舰攒 1 次额度，1 次额度可同时打 5 格，额度能累积、能一次用完。对战页顶栏还有「**对局情况**」，随时翻看双方舰队还剩几艘、哪几艘已经沉了。没有 AI、没有联机、没有存档，也没有任何第三方依赖。

| 布阵阶段 | 对战阶段 |
| :---: | :---: |
| <img src="docs/images/preview_placement.png" width="300" alt="布阵界面"> | <img src="docs/images/preview_battle.png" width="300" alt="对战界面"> |

> 视觉是黑白漫画风：墨（近黑）、纸（暖白）、朱红（点缀）三色，素材来自 `resources/Image/`。

---

## Flutter 移动端版本

除了本分支的 Qt 桌面版，仓库还有一个 **Flutter / Dart 移植版**，面向 Android / iOS 双人同设备对战（亦可构建 Web）。玩法与本版完全一致：10 × 10 海域、每方 9 艘舰、击沉攒「一同扫射」、1 次额度打 5 格；视觉同样是墨 / 纸 / 朱红三色。

| | Qt 桌面版（本分支） | Flutter 移动端 |
| --- | --- | --- |
| 分支 | `main` | `flutter-mobile`（独立 orphan 分支，**不含任何 Qt 源码、不继承 Qt 提交历史**，只含 Flutter 工程与 `docs/`） |
| 技术栈 | C++17 + Qt 5 Widgets | Flutter / Dart + `provider`（`ChangeNotifierProvider<GameSession>`） |
| 平台 | Windows 64 位 | Android / iOS（可构建 Web） |
| 状态通知 | `GameSession` 的 5 个 Qt signal | `ChangeNotifier.notifyListeners()` + `Consumer` |
| 进度 | 无存档，本次运行内存保留 | 同样无存档，退出 App 清零；主菜单可「继续对战 / 重置游戏」 |

切换与运行（切分支前请先提交本地改动）：

```bash
git switch flutter-mobile     # 根目录 README.md 会随之切换成 Flutter 版说明
flutter pub get
flutter run
```

Windows 下另有两个双击即可运行的一键脚本：`scripts/launch_android.bat`（启动模拟器并打开 App）与 `scripts/build_apk.bat`（构建 release APK 到 `dist/`，支持 `debug` / `nopause` 参数）。

Flutter 版在移植后继续演进的界面细节（本 Qt 版没有）：对战页两种版式（模式 1 单盘交替 / 模式 2 双盘同屏，上盘固定 P1、下盘固定 P2 攻击记录）、长按眼睛查看己方被攻击记录、命中格显示 B/C/D/S 舰型字母、落空改为灰色 ×、一同扫射的格子统一盖灰色圆圈并在圈内写「本轮命中总数」（不泄露命中位置）、扫射次数步进不得超过当前额度。

> 环境要求、脚本参数、玩法图例、工程结构与已知限制见 `flutter-mobile` 分支的 `README.md`。两份 README 各自独立，改一份不会同步到另一份。

---

## 浏览器 / Web 版（Windows / macOS）

把 Flutter 移植版直接编译成 Web 应用，再用一个 Go 启动器把全部 Web 资源内嵌进去：双击即在本机拉起一个临时静态服务，并自动用默认浏览器打开游戏；关掉窗口即停止。无需安装 Qt / Python / Node，也不依赖联网。同一份源码交叉编译出三个平台的制品。

- **下载**：[Releases · v1.0.1](https://github.com/kiqsont/BattleShip/releases/tag/v1.0.1)
  - **Windows 64 位**：[`BattleShip-1.0.1-web-win64.zip`](https://github.com/kiqsont/BattleShip/releases/download/v1.0.1/BattleShip-1.0.1-web-win64.zip) → 解压后双击 `BattleShip-1.0.1-web.exe`。
  - **macOS 13+**：[`BattleShip-1.0.1-web-macos.zip`](https://github.com/kiqsont/BattleShip/releases/download/v1.0.1/BattleShip-1.0.1-web-macos.zip) → 解压后双击 `BattleShip.app`；内含 Apple Silicon 与 Intel 两个架构，启动脚本自动选择。
- **技术栈**：Flutter Web（Dart / `provider`，与移动端同一套代码）+ Go 内嵌启动器（`//go:embed` 把全部 Web 资源打进可执行文件，纯静态、无外部依赖）。`tools/build_mac_app.py` 负责组装 `.app` bundle 与打包。
- **可离线**：中文字体 Noto Sans SC 与 canvaskit 均已内置，断网也能玩；中文渲染不依赖在线字体。
- **版式**：布阵页的舰种与操作按钮位于棋盘**右侧**（窄屏自动改为棋盘下方横栏）。
- **限制与注意**：
  - macOS 版需要 **macOS 13 (Ventura) 或更高**——这是 Go 1.27 生成的二进制下限，与配置无关；macOS 11 / 12 上无法启动。
  - `.app` 未做开发者签名，首次打开会被 Gatekeeper 拦一次，右键 →「打开」放行即可；若双击无反应，可用包内的 `启动游戏.command` 备用。
  - 重复双击不会启动多个实例，程序会复用已在运行的那个。
  - Web 产物本身是纯静态站点，也可自行部署到任意静态托管。

---

## 玩法

### 舰队编制

每方 9 艘舰，共占 20 格。一艘舰的**每一格都被揭开**才算击沉。

| 舰种 | 长度 | 数量 | 占格 |
| --- | ---: | ---: | ---: |
| 战舰 Battleship | 4 | 1 | 4 |
| 巡洋舰 Cruiser | 3 | 2 | 6 |
| 驱逐舰 Destroyer | 2 | 4 | 8 |
| 潜水艇 Submarine | 1 | 2 | 2 |
| **合计** | — | **9** | **20** |

这张表在 `src/core/Rules.h` 的 `kFleet` 里定义，界面侧栏的剩余数、规则页的编制表都由它派生。

### 一局怎么走

1. **布置**：主菜单点 `Player1` 或 `Player2`，分别进入各自的海域布阵（布置时请让对方回避）。
   - 先在右侧舰队面板选方向：点一下方向按钮顺时针转 90°，上 → 右 → 下 → 左。
   - 把舰种从侧栏**拖到棋盘**上松手即落子；拖动时棋盘显示半透明虚影，合法为墨灰、非法为朱红。
   - 放错了直接在棋盘上**抓住那艘舰拖到别处**换位置；拖回侧栏底部的虚线框则整艘收回。
   - 不想手动摆就点「随机」：清空当前一方的布置并随机摆好整支舰队（位置、朝向都随机），可反复点换一套，之后仍可拖放微调。
   - 越界或与已有舰重叠会被拒绝，且不会留下半截船体。9 艘放完点「保存」，两方都布好后回主菜单点「开始」。
2. **开战**：`Player1` 先手。对战页上下两块棋盘，行动条标题染成朱红的一方正在行动。
3. **进攻**：只能点**对方**那片海域，点自己的棋盘没有效果。同一格一局只记录一次，重复点击无效。

### 开火结果（单发）

| 结果 | 画面 | 后续 |
| --- | --- | --- |
| **落空** | 红叉（Miss） | **换对方行动**，且本方累积的扫射额度清零 |
| **命中** | 揭开并显示舰型 | 继续进攻，**不**获得扫射额度 |
| **击沉** | 该舰所有格揭开 | 继续进攻，攻击方 **+1 次一同扫射** |
| 重复点击已揭开的格 | — | 被忽略（`AlreadyResolved`） |

### 一同扫射（Volley）

- 在行动条输入框填**次数**（不是格数），点「瞄准」；每 1 次 = 选 5 格，例如填 2 就要选 10 格。
- 依次点选目标格（再点一次可取消选中），点「开火」齐射，点「取消」退回单发。
- **0 命中** → 额度清零 + 换手；**有命中** → 保持行动权。
- 扫射打过的格子**一律用 `togeShoot.png` 遮盖**：不区分命中、击沉还是落空，也不显示舰型。
  本次命中几格只看行动条上的「击中 n」；这与重构前（首个提交）的行为一致。

### 胜负

对方 9 艘舰全部击沉即获胜，判给攻击方，之后不再接受任何操作。中途可随时点「返回主菜单」退出，已布置的舰队会保留。

游戏内「规则说明」页有同样的六章节手册（目标 / 舰队编制 / 布置海域 / 轮流进攻 / 一同扫射 / 版面图例），带漫画原作插图和图例。

---

## 快速开始

### 直接运行（Windows 64 位 / Android）

桌面版与移动端**同版本号、同页发布**：版本号以 Release tag 为准（当前 `v1.0.1`），两个分支各自出包，资产名分别是 `BattleShip-1.0.1-win64.exe` 与 `BattleShip-1.0.1-android.apk`。

- **Windows**：从 [Releases · v1.0.1](https://github.com/kiqsont/BattleShip/releases/tag/v1.0.1) 下载 `BattleShip-1.0.1-win64.exe`。**只有一个 exe，双击即玩**：无需安装、无需 Qt 环境、无需手动解压；运行时把随附的运行库释放到系统临时目录，退出后自动清理。首次启动会有几秒释放过程。
- **Android**：同一页下载 `BattleShip-1.0.1-android.apk`，`adb install -r` 或直接传输安装即可（minSdk 24，即 Android 7.0+；签名沿用 Flutter 模板的 debug keystore，可安装但不可上架商店）。APK 由 `flutter-mobile` 分支构建，应用内版本同为 `1.0.1`。

> 仓库已公开，无需登录即可下载。exe 由 Qt 5.14.2 / MinGW 7.3 64-bit 从 main 分支源码 Release 编译（`scripts/build_exe.ps1` 打包）；APK 由 `flutter-mobile` 分支编译（`scripts/build_apk.bat` 打包）；两者更新内容与 SHA-256 见 Release 说明。

### 从源码构建

环境：Qt 5.12+（`Core Gui Widgets`，推荐 5.14.2）、支持 C++17 的编译器、CMake ≥ 3.16（或 qmake）。

```bash
# CMake（推荐）；把 CMAKE_PREFIX_PATH 换成自己的 Qt 安装路径
cmake -G "MinGW Makefiles" -DCMAKE_PREFIX_PATH=D:/Qt/5.14.2/mingw73_64 -B build
cmake --build build
(cd build && ctest --output-on-failure)

# qmake（兼容路径，产物在 release/ 或 debug/）
qmake BattleShip.pro
mingw32-make
```

`BattleShip.pro` 与 `CMakeLists.txt` 的源文件清单需手工保持同步——新增源文件时两处都要加。

测试是 QtTest，共 50 例，直接链接静态库、无需显示器（`tst_ui` 用 `-platform offscreen`）：

| 目标 | 用例 | 覆盖 |
| --- | ---: | --- |
| `tst_board` | 10 | 布置/越界/重叠、整艘删除、命中与击沉、编制剩余数、齐射遮盖标记、随机布阵 |
| `tst_gamesession` | 10 | 回合、额度、齐射、胜负归属、重开清空、齐射格标记 |
| `tst_fleet` | 6 | 舰队存量汇总：空盘、满编、排序、击沉、受创、全沉 |
| `tst_ui` | 24 | 页面导航、拖放落子与虚影、方向轮换、点击连通性、布局、齐射贴图、随机按钮、对局情况浮窗 |

### 打包成单文件 exe

双击 `scripts\build_exe.bat`，或直接跑脚本：

```
.\scripts\build_exe.ps1                                    # 产出 dist\BattleShip-1.0.0-win64.exe
.\scripts\build_exe.ps1 -Version 1.0.1                     # 换版本号
.\scripts\build_exe.ps1 -QtDir D:\Qt\5.14.2\mingw73_64      # 指定 Qt
```

流程：CMake Release 构建 → `windeployqt` 收集运行库 → 把这些文件作为 RCDATA 资源编进 Win32 启动器。
因此**不需要 7-Zip / NSIS / Enigma Virtual Box 之类的打包工具**，只要求本机已有 Qt + MinGW + CMake。

产物不依赖任何外部文件：启动时把 22 个运行库释放到 `%TEMP%\BattleShip-XXXXXXXX`，拉起主程序，
退出后删除该目录。脚本结束时会打印体积与 SHA-256，可直接贴进 Release 说明。

- 启动器：`tools/sfx/launcher.cpp`（纯 Win32，不链接 Qt）
- 打包脚本：`scripts/build_exe.ps1`

### 发布到 GitHub Release

```
$env:GITHUB_TOKEN = "ghp_xxx"        # Personal Access Token，勾 repo 权限
.\scripts\release.ps1 -Version 1.0.1 -Notes "修复了什么"
.\scripts\release.ps1 -Version 1.0.1 -DryRun   # 只打印计划，不发请求
```

也可以双击 `scripts\release.bat`。脚本走 GitHub REST API，不依赖 `gh` CLI：
找到或创建 tag `v<version>` 的 Release → **删掉同名旧资产** → 上传 `dist\BattleShip-<version>-win64.exe` → 打印下载地址。
换版本号时记得同步 `-Version`；同版本号会覆盖原有资产。

---

## 架构

### 分层

```
┌──────────────────────────────────────────────────────────────┐
│  src/ui/                        纯展示：只渲染状态、把点击翻译成意图 │
│  MainWindow ──┬── MenuPage ── MenuButton                      │
│               ├── PlacementView ── BoardWidget ── CellButton   │
│               │                 └── ShipPalette / ShipDrag      │
│               ├── BattleView ── TurnBar / BoardWidget          │
│               └── RulesView                                    │
│  横切：Theme（颜色字体） / Pixmaps（贴图） / GameControls（控件样式） │
└───────────────────────────┬──────────────────────────────────┘
                   调用方法 ↓  │  ↑ 信号（单向依赖：ui → core）
┌───────────────────────────▼──────────────────────────────────┐
│  src/core/                       纯逻辑：只依赖 QtCore，可单测    │
│  GameSession ── Board[2] ── Ship[*]                           │
│  常量与值类型：Rules / Types                                    │
└──────────────────────────────────────────────────────────────┘
```

三条设计约束：

1. `core/` 不 `#include <QWidget>`、不弹窗，错误一律用枚举返回（`PlacementError` / `ShotResult`）。
2. `ui/` 不持有规则状态——「能不能放、还剩几次、该谁走」一律问 `GameSession` 或 `Board`。
3. 跨页跳转只经 `MainWindow` 的 `QStackedWidget`，View 之间互不 `#include`。

`GameSession` 是 core 里唯一的 `QObject`；`Board` / `Ship` 是纯数据，视图按需轮询 `view()`。因此逻辑层可以脱离界面被单元测试直接构造。

### 构建目标

| 目标 | 类型 | 内容 |
| --- | --- | --- |
| `battleship_core` | STATIC | `core/` 全部文件，链接 `Qt5::Core` |
| `battleship_ui` | STATIC | `ui/` 全部文件，链接 `battleship_core` + `Qt5::Widgets` |
| `BattleShip` | WIN32 可执行 | 仅 `src/main.cpp` + `resources/res.qrc` |

### 目录

```
src/
├── main.cpp                  入口：设全局字族 → 显示 MainWindow
├── core/
│   ├── Types.h/.cpp          棋盘尺寸、枚举（Side/ShipType/Direction/ShotResult）、Coord 几何
│   ├── Rules.h/.cpp          舰队编制 kFleet、编制查询、每次扫射 5 格
│   ├── Ship.h/.cpp           单舰：船头 + 朝向 + 命中数
│   ├── Board.h/.cpp          10×10 棋盘：布置/随机布阵/删除/开火/只读视图
│   └── GameSession.h/.cpp    对局状态机：回合、扫射额度、选中格、胜负
└── ui/
    ├── MainWindow            四页导航 + 纸面背景
    ├── MenuPage/MenuButton   主菜单（响应式两套版式）
    ├── PlacementView         布阵页：棋盘 + 舰队侧栏 + 拖放
    ├── ShipPalette/ShipDrag  侧栏、拖拽载荷与落点换算
    ├── BattleView/TurnBar    对战页、两侧行动条
    ├── BoardWidget/CellButton 棋盘控件（布置页复用为拖放目标）与单格自绘
    ├── RulesView             可滚动规则手册
    └── Theme/GameControls/Pixmaps  视觉主题、控件样式、贴图缓存
resources/                    res.qrc + Image/*.png（Qt 资源系统，前缀 :/）
tests/                        tst_board / tst_gamesession / tst_ui
docs/                         PROJECT_KNOWLEDGE_BASE.md、REFACTORING_PLAN.md
```

### 核心模型与状态机

- **Ship** 不存格子数组，用「船头坐标 + 朝向 + 舰种长度」现算船体；`Board` 用 `m_owner[100]` 记录每格归属、用 `m_resolved[100]` 记录是否已揭开，删除整艘时会同步修正后续下标。
- **`GameSession::Phase`**：`Placement ──beginBattle()──► Battle ──对方全灭──► Finished`。注意页面切换与 Phase 不是一回事：布阵页只改 `Board`，点「开始」才进入 `Battle`。
- **core → UI 只靠 5 个信号**：`battleStarted()`、`turnChanged(side)`、`cellChanged(boardOwner, coord)`（只刷一格）、`sideStateChanged(side)`（刷行动条）、`finished(winner)`。

一次普通点击的数据流：

```
CellButton 点击 → BoardWidget → BattleView::onCellActivated()
    → GameSession::fireAt(当前方, 坐标) → Board::shoot()
    → emit cellChanged / sideStateChanged → BattleView 刷新对应格与行动条
    → 落空则 emit turnChanged → 全量刷新；全灭则 emit finished → 弹出胜负
```

### 几个值得留意的实现点

- **改玩法只动常量**：舰队编制、舰长、棋盘尺寸、每次扫射格数分别集中在 `Rules.h` / `Types.cpp` / `Types.h` / `Rules.h`。
- **随机布阵也走 core**：`Board::randomizeFleet()` 按舰长降序、从当前全部合法落点里等概率挑一个逐艘落子，先在临时棋盘排好再整体替换；与手动拖放共用 `canPlace()`，规则不会分叉。
- **落点虚影只改视觉**：拖动时备份被盖住的格子外观，松手前不写 `Board`；合法性只有一个判断入口 `PlacementView::checkDrop()`。
- **拖动已放置的舰**会记住「抓住的是船体第几格」（`grabOffset`），落点减去偏移得到新船头，位置不会跳。
- **齐射格整片遮盖**：`Board` 记录哪几格是「一同扫射」揭开的（`CellView::volley`），`CellButton` 对它们一律画 `togeShoot.png`，不显示命中内容、落空红叉或舰型。
- **视觉单一来源**：颜色、字体、纸面绘制都收敛在 `Theme.cpp`；贴图统一由 `Pixmaps` 缓存缩放；`CellButton` 只持有外部写入的 `CellVisual`，不碰游戏状态。

---

## 文档与已知限制

深入资料：

- `docs/PROJECT_KNOWLEDGE_BASE.md` —— 项目单一事实来源：规则权威清单、状态机、逐模块说明、常见改动索引、技术债。
- `docs/REFACTORING_PLAN.md` —— 重构全过程与旧版缺陷记录。
- `docs/Battle Ship.docx` —— 原始设计文档，规则出处。

限制：

- 单机双人同设备，无 AI、无联机、无存档；构建配置以 Windows 为主。
- **开战前请双方都放满 9 艘舰**。当前代码不强制放满，而空舰队开战时胜负判定不会触发（详见知识库 §13.1）；这是已知待修项。
- 齐射过程中击沉的舰不再累积扫射额度（设计文档未明确的边界）。
- 无 CI，测试需本地 `ctest`；Qt6 迁移未做。
