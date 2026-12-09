# BattleShip · 海战棋（Flutter 移动端）

Qt/C++ 桌面版海战棋的 Flutter 移植版。**双人同设备**、回合制、无 AI、无联机、无存档：两人各守一片 10×10 海域、各布置 9 艘舰，轮流点对方海域开火，先打光对方舰队者获胜。特色是「**一同扫射**」——每击沉一艘舰攒 1 次额度，1 次额度可同时打 5 格，额度可累积、可一次用完。

视觉沿用原版的黑白漫画风：墨（近黑）、纸（暖白）、朱红（点缀）三色，棋盘与所有标记都用 `CustomPainter` 自绘，不依赖平台控件。

> **下载**：APK 与桌面版 exe 放在同一个 Release —— [Releases · v1.0.1](https://github.com/kiqsont/BattleShip/releases/tag/v1.0.1)，
> Android 资产名 `BattleShip-1.0.1-android.apk`（文件名跟 tag 对齐，APK 应用内版本 1.0.1；签名沿用 Flutter 模板的 debug keystore，可直接安装但不能上架应用商店）。

> **分支约定**：`main` 是 Qt 5 / C++17 桌面版（有自己的 README）；`flutter-mobile` 是独立的 orphan 分支，只含 Flutter 工程与 `docs/`，**不含任何 Qt 源码、不继承 Qt 的提交历史**。切换分支时根目录的 `README.md` 会跟着切换，本文即 Flutter 版说明。

---

## 目录

- [环境准备](#环境准备)
- [一键脚本（Windows）](#一键脚本windows)
- [常用命令与出包](#常用命令与出包)
- [玩法规则](#玩法规则)
- [对战页两种模式](#对战页两种模式)
- [进度与只读查看](#进度与只读查看)
- [布阵操作](#布阵操作)
- [工程结构](#工程结构)
- [测试与验证](#测试与验证)
- [已知限制](#已知限制)

---

## 环境准备

| 项 | 要求 |
| --- | --- |
| Flutter | stable，`Dart >=3.4.0 <4.0.0`（见 `pubspec.yaml`） |
| Android | Android SDK（platform-tools + emulator + build-tools）、一个 AVD；`minSdk 24` / `targetSdk 36` 由 Flutter SDK 决定 |
| iOS | macOS + Xcode，执行 `flutter build ipa` |
| 依赖 | 只有 `provider ^6.1.2`（状态管理）与 `flutter_lints`，无其他第三方库 |
| 本机路径 | Flutter `D:\env\flutter`、Android SDK `D:\Android\android-sdk`、AVD `Qt_for_Android_VM`（镜像临时放在项目 `avd/`，不入库） |

**国内镜像必须设置**，否则 Gradle 会回落到境外源下载 Flutter 引擎包并卡住：

```bash
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export PUB_HOSTED_URL=https://pub.flutter-io.cn
```

两个 `.bat` 脚本已经在内部设好；命令行手动构建时请自行 export。`pubspec.lock` 中的依赖地址保持国内镜像，不要随意改写。

首次拉取后：

```bash
cd /d/Program/Qt/BattleShip        # 换成你的实际路径
export PATH="/d/env/flutter/bin:$PATH"
flutter pub get
flutter run                        # 连接设备 / 模拟器后直接跑
```

---

## 一键脚本（Windows）

两个脚本都是 CRLF 行尾、双击即可运行，风格一致，顶部 CONFIG 区集中放路径，换机器只改那里。

### `scripts/launch_android.bat` —— 启动模拟器并打开 App

流程：检查 AVD 是否在线 → 未运行则冷启动模拟器（`-no-snapshot`）→ 等待 adb 连接与 Android 开机 → 未安装时用 `build/app/outputs/flutter-apk/app-debug.apk` 安装 → 冷启动 `com.example.battleship.battleship_app`。

```bat
scripts\launch_android.bat                    :: 常规启动（已装则跳过安装）
scripts\launch_android.bat reinstall          :: 强制用最新 debug APK 覆盖安装
scripts\launch_android.bat nopause            :: 结束不暂停，供其它脚本调用
scripts\launch_android.bat reinstall nopause  :: 参数可组合
```

- 全过程写日志到 `build\launch_log.txt`；双击后窗口一闪或启动异常时先看这个日志。
- 模拟器窗口可能不自动置前，到任务栏点「Android Emulator」或按 Win+Tab。
- CONFIG 可改 `ANDROID_SDK` / `ANDROID_AVD_HOME` / `AVD_NAME` / `PACKAGE` / `APK`。

### `scripts/build_apk.bat` —— 打包一个可安装的 APK

流程：定位 Flutter SDK → 设国内镜像 → 从 `pubspec.yaml` 读版本号 → `flutter build apk --<mode>` → 把产物复制到 `dist/`。

```bat
scripts\build_apk.bat                 :: 默认 release
scripts\build_apk.bat debug           :: debug 包
scripts\build_apk.bat release nopause :: release + 不暂停（CI / 调用方）
```

输出 `dist\BattleShip-v<版本>-<模式>.apk`（当前为 `dist\BattleShip-v1.0.1-3-release.apk`，约 45 MB），日志 `build\build_apk_log.txt`，Flutter 原始产物仍留在 `build\app\outputs\flutter-apk\`。`dist/`、`*.apk`、`build/` 都在 `.gitignore` 里，不入库。

安装到已连接的设备：

```bash
adb install -r dist/BattleShip-v1.0.1-3-release.apk
```

发布到 GitHub Release（走 REST API，不依赖 gh CLI，需要 `GITHUB_TOKEN`）：

```powershell
$env:GITHUB_TOKEN = "ghp_xxx"
# 追加到已有的桌面版 Release（APK 与 exe 同页）
.\scripts\release_apk.ps1 -Version 1.0.1 -Tag v1.0.1 -NotesFile .\docs\release-notes-v1.0.1-mobile.md
# 不带 -Tag 则按 -Version 找/建 v<Version> 的 Release
.\scripts\release_apk.ps1 -Version 1.0.1 -DryRun    # 只看计划，不发请求
```

---

## 常用命令与出包

```bash
export PATH="/d/env/flutter/bin:$PATH"
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export NO_PROXY="localhost,127.0.0.1,::1"

flutter pub get
flutter analyze                    # 0 issues
flutter test                       # 34 个用例定义
flutter build apk --debug          # build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --release        # 或直接用 scripts/build_apk.bat
flutter build web --release        # build/web
flutter build ipa                  # 仅 macOS + Xcode
```

Web 本机预览：

```bash
python -m http.server 8080 --bind 127.0.0.1 --directory build/web
# 浏览器打开 http://127.0.0.1:8080/
```

包信息：`applicationId = com.example.battleship.battleship_app`，版本号来自 `pubspec.yaml` 的 `version: 1.0.0+1`（versionName 1.0.0 / versionCode 1）。

> **发布前必读**：`android/app/build.gradle.kts` 里 release 目前仍用 Flutter 模板的 debug keystore 签名，包能装到手机 / 模拟器，但**不能上架应用商店**。正式发布需生成自己的 keystore、配置 `android/key.properties`（已在 `.gitignore`）并替换 `signingConfig`。当前 APK 是包含全部 ABI 的单包，需要更小体积可加 `--split-per-abi`。

---

## 玩法规则

规则与 Qt 版完全一致，权威常量集中在 `lib/core/rules.dart`、`lib/core/types.dart`。

### 舰队编制

每方 9 艘舰、共占 20 格；一艘舰的**每一格都被揭开**才算击沉。命中格上的字母与编制表同源（`B`/`C`/`D`/`S`）。

| 舰种 | 代号 | 长度 | 数量 | 占格 |
| --- | :---: | ---: | ---: | ---: |
| 战舰 Battleship | B | 4 | 1 | 4 |
| 巡洋舰 Cruiser | C | 3 | 2 | 6 |
| 驱逐舰 Destroyer | D | 2 | 4 | 8 |
| 潜水艇 Submarine | S | 1 | 2 | 2 |
| **合计** | — | — | **9** | **20** |

改玩法只改 `kFleet`；棋盘尺寸在 `types.dart` 的 `kBoardSize`，每次扫射格数在 `rules.dart` 的 `kCellsPerVolley`。

### 一局怎么走

1. **布置**：主菜单点 `Player 1 布阵` / `Player 2 布阵`（布置时请让对方回避），按编制表摆满 9 艘；可点「随机布阵」一键摆好，再拖放微调，最后点「完成布阵」。代码只要求双方各至少布置一艘舰即可开战，但按规则玩请放满 9 艘。
2. **开战**：主菜单点「开始对战」（对局进行中变成「继续对战」，本局结束变成「查看战果」），Player 1 先手。
3. **进攻**：只能点**对方**海域，同一格一局只记录一次，重复点击忽略。
4. **胜负**：对方 9 艘全灭即获胜，之后不再接受操作。中途「返回主菜单」进度会保留。

### 单发开火结果

| 结果 | 棋盘上的图案 | 后续 |
| --- | --- | --- |
| 落空 | 小的灰色 **×** | **换对方行动**，且本方累积的扫射额度清零 |
| 命中 | 朱红**圆角方块 + 白色舰型字母** B/C/D/S | 继续进攻，不获得额度 |
| 击沉 | 整艘舰公开（朱红块 + 白字） | 继续进攻，攻击方 **+1 次一同扫射** |
| 重复点已揭开的格 | — | 忽略（`ShotResult.alreadyResolved`） |

### 一同扫射（Volley）

- 用 `- / +` 选**次数**（不是格数），每 1 次 = 选 5 格；例如填 2 就要选 10 格。**次数上限恒等于当前已累积的额度**，额度为 0 时按钮全禁用；瞄准后次数锁定；状态机 `armVolley()` / `fireVolley()` 还会二次拒绝超额，不可能超支开火。
- 点「瞄准」→ 依次点选目标格（再点一次取消选中，选中的格子显示朱红边框）→ 点「开火」；「取消」退回单发。
- **0 命中** → 额度清零 + 换手；**有命中** → 保持行动权。
- 发射后，这轮打过的每一格**一律盖成灰色空心圆圈**：不区分命中、击沉、落空，不显示舰型，也看不出具体哪格命中。**圈里的数字 = 这一轮一共命中几格**，每一轮各自记录、历史轮次互不覆盖；状态行 / 左竖列同步常驻「击中 n」，下次点格子、瞄准、取消或换手时清除。

图例速查：深色块 = 我方舰体 · 灰色 × = 落空 · 朱红圆角方块 + 白字 = 命中 · 灰色圆圈 + 数字 = 齐射遮盖 · 朱红边框 = 已选中的齐射目标。游戏内「规则说明」页有完整的六章手册（目标 / 舰队编制 / 布置海域 / 轮流进攻 / 一同扫射 / 版面图例）。

---

## 对战页两种模式

点对战页的模式按钮切换（按钮显示**当前**是「模式1」还是「模式2」，长按按钮会弹出目标模式与说明）。**两种模式共用同一套对局状态与射击规则**，切换只改布局，不重置对局、选点或扫射状态。

| | 模式 1 · 交替 | 模式 2 · 同屏 |
| --- | --- | --- |
| 棋盘 | 单块，随换手切到新的攻击目标 | 两块攻击记录盘紧贴，中间一条墨黑分隔线 |
| 归属 | — | **上 = Player 1 攻击记录，下 = Player 2 攻击记录**，位置与数据源固定，换手只切哪块可点，绝不整体对调 |
| 状态与动作 | 顶部横排状态行 + 底部动作栏 | 全部收进**左侧 76px 竖列**：谁行动 / 模式 / 扫射次数 / 击中 n / `- 1 +` / 瞄准 / 开火 / 取消；顶部和底部都不渲染，两整行高度让给棋盘 |
| 眼睛按钮 | 有，**只有长按**才切到「我方被攻击记录」，松手立刻恢复；单击完全无效 | 无 |
| 对局情况 | 棋盘**正下方**常驻条卡：四行逐舰条码 + 双方剩余/已沉/中弹格数，点整张卡放大 | 「取消」下方一条细横线隔开的**数字面板**（76px 画不出条码，只报数字），点整块放大 |

两种模式都能随时看**双方舰队存量**：「对局情况」只统计已公开信息——逐舰给出长度与命中格数（实心 = 命中、整艘朱红斜杠 = 沉没），外加每方 `剩余 / 已沉 / 中弹格数`。数据来自纯只读的 `summarizeFleet()`，打开面板不推进回合、不清空选点；点开放大浮窗后，**点浮窗外的空白处**或按「关闭」都能退出。想看自己的完整舰位请回主菜单（见下）。

**对战页一律不显示任何一方的黑色部署舰位**（两人递手机会泄密）。眼睛按钮只是把「攻击记录盘」从对方海域切到自己海域，两态都只画红色命中 / 灰色落空 / 已击沉的公开船型 / 带命中数的齐射灰圈，绝不显示黑色舰位。想看自己完整的黑色舰队，请回主菜单点 `Player 1` / `Player 2` 进入**只读查看页**：能看到自己的黑色舰体和被攻击记录，但页脚显示「布局已锁定 · 已放 9/9 艘 · 被击沉 n 艘」，不能改动布局。

---

## 进度与只读查看

`GameSession` 是 App 生命周期内的唯一实例（根部的 `ChangeNotifierProvider`），布阵、对战、返回主菜单都共用它，因此**进度在本次运行期间始终保留**：主菜单的「开始对战」会变成「继续对战」。

退出 App 后进度自然清零——**没有 `shared_preferences`、没有磁盘存档、没有序列化 restore**，也不要为此再加持久化层。需要清空时点主菜单「重置游戏」（有二次确认），会同时清掉双方布局、揭开状态、齐射遮盖与额度。

---

## 布阵操作

- 版式自适应：宽屏用**左侧竖栏**、窄而高的手机竖屏用**棋盘下方横栏**，自动选让棋盘边长更大的那种；整页不滚动，棋盘尽量撑满。
- 从舰种栏**拖舰到棋盘**落子，拖动时显示整艘舰的落点虚影（可放 = 墨色，不可放 = 朱红）；备用交互是「点按钮选舰 → 点棋盘落子」。
- 已放好的舰：按住任意一格可**整艘拖走**（抓哪格、落下时那格就到目标位置），点一下可选中移动，长按收回整艘；越界或重叠会被拒绝，不会留下半截船体。
- 方向按钮点按循环切换，文案按**船头（箭头）朝哪**标（`↑ 向上` / `→ 向右` …）；`Direction` 枚举本身是船体延伸方向，两者相反，这是沿用 Qt 版 `Pixmaps::shipHead` 的约定。船头画成「短宽三角头 + 满宽矩形柄」的箭头，尖端指向延伸方向的反方向。
- 不想手摆就点「随机布阵」，9 艘一次摆满，可反复换一套，之后仍能拖放微调。

---

## 工程结构

```
项目根/
├── lib/
│   ├── main.dart             入口：ChangeNotifierProvider<GameSession> → MenuPage
│   ├── core/                 纯 Dart，不依赖 Flutter，可独立单测
│   │   ├── types.dart        棋盘尺寸、Side/ShipType/Direction/Coord、舰型字母、方向文案
│   │   ├── rules.dart        kFleet 编制表、kCellsPerVolley（改玩法只动这里）
│   │   ├── ship.dart         单舰：船头 + 朝向 + 命中数
│   │   ├── board.dart        10×10 棋盘：布置 / 随机 / 删除 / 开火 / CellView / 齐射遮盖
│   │   ├── game_session.dart 状态机：Phase、回合、扫射额度、选中格、胜负、resetGame
│   │   └── battle_layout.dart 对战页两种版式枚举（也刻意不依赖 Flutter）
│   ├── pages/                menu / placement / battle / rules 四个页面
│   ├── widgets/
│   │   ├── board_grid.dart   CustomPainter 自绘棋盘与所有格子图案
│   │   ├── battle_views.dart 模式1 交替盘 / 模式2 双盘布局与模式切换按钮
│   │   └── ship_palette.dart / ship_drag.dart  舰种栏、拖放载荷与落点换算
│   └── theme/                app_colors / app_theme（颜色、字体的单一来源）
├── assets/images/            沿用 Qt 版原始贴图素材
├── test/                     board_test / game_session_test / placement_page_test
├── scripts/                  launch_android.bat / build_apk.bat
├── docs/                     PROJECT_KNOWLEDGE_BASE.md / REFACTORING_PLAN.md
└── pubspec.yaml              版本 1.0.0+1，依赖 provider
```

架构要点（对应 Qt 版 `src/core` + `src/ui` 分层）：

- `core/` 不 import Flutter，错误一律用枚举返回；Qt 版 `GameSession` 的 5 个 signal 在这里收敛为 `ChangeNotifier.notifyListeners()`，页面用 `Consumer` 重建。
- 视图不持有规则状态：`Board.view(coord)` 返回只读 `CellView`，由页面统一的 `visualFor` 把它翻译成 `CellVisual(kind, headDirection, shipType, volleyHits)`，`BoardGrid` 只负责画，绝不碰对局数据。对战页与只读查看页共用这套翻译规则，保证图案一致。
- 齐射遮盖与逐轮命中数记录在 `Board` 上（`CellView.volley` / `volleyHits`），绘制层优先按它画灰圈；命中位置不会泄露到界面。
- 模式 2 的 `planDualLayout()` 选更大棋盘的拼法，两盘紧贴 + 墨黑分隔线，归属固定绑定。

---

## 测试与验证

`test/` 下共 **34 个用例**：`board_test.dart` 10 项（布置 / 越界 / 重叠 / 命中击沉 / 齐射遮盖 / 逐轮命中数 / 清空）、`game_session_test.dart` 10 项（回合 / 额度 / 超额拒绝 / 齐射 / 胜负 / 重开）、`placement_page_test.dart` 14 项（拖放落子 / 点选备用交互 / 船头箭头 / 响应式版式 / 抓取偏移）。

```bash
flutter analyze    # 静态分析，当前 0 issues
flutter test
flutter build apk --debug
```

> 本机 `flutter_tester` 偶发 WebSocket 握手失败，导致 `flutter test` 起不来；此时以 `flutter analyze` + 构建成功 + 模拟器实机验证为准，`core/` 里的纯逻辑还可以脱离 Flutter 用独立 Dart VM 直接跑断言。实机截图与验证脚本产物放在 `build/`（不入库）。

---

## 已知限制

- 单机双人同设备，无 AI、无联机、无磁盘存档；进度只在本次运行内存里。
- 开战门槛只要求「双方各至少布置一艘舰」，未强制放满 9 艘；按规则玩请摆满或用「随机布阵」。
- **release 包用 debug keystore 签名**，可安装、不可上架；发布前需配置自己的 keystore。
- 单 APK 含全部 ABI（约 45 MB）；需要瘦身可加 `--split-per-abi`。
- 两个 `.bat` 脚本的 SDK 路径写死本机，换机器改顶部 CONFIG；iOS 构建需 macOS + Xcode。
- 无 CI；`flutter test` 受上述 tester 故障影响时改用 analyze / build / 实机验证。
- 项目内 `avd/` 是临时存放的模拟器镜像，`dist/`、`build/`、`.workbuddy/` 都不入库；完工后可直接清理 `avd/`。

---

## 相关文档

- `docs/PROJECT_KNOWLEDGE_BASE.md` —— 项目单一事实来源：规则权威清单、状态机、逐模块说明、改动索引。
- `docs/REFACTORING_PLAN.md` —— Qt 版重构全过程与旧版缺陷记录。
- Qt 桌面版的构建与架构说明：切到 `main` 分支查看该分支的 `README.md`。
