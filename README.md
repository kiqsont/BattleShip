# BattleShip（Flutter 移动端）

Qt 版海战棋的 Flutter 移植，保留原版**双人同设备**玩法：9 艘舰 → 击沉得扫射 → 一次扫射 5 格；无 AI、无联网、无交接遮罩（直接把手机递给对方即可）。

本分支只包含 Flutter 工程与 `docs/`（来自 `master` 的项目文档），不含任何 Qt 源码，也不继承 Qt 的提交历史；`master` 分支是 Qt 桌面版。

## 一键启动（Windows）

双击 [`scripts/launch_android.bat`](scripts/launch_android.bat)，脚本会：

1. 检查 AVD `Qt_for_Android_VM` 是否已在线，未运行则启动模拟器；
2. 等待 adb 连接与 Android 开机完成；
3. 未安装时用 `build/app/outputs/flutter-apk/app-debug.apk` 安装；
4. 冷启动 `com.example.battleship.battleship_app`；模拟器窗口若未自动置前，请到任务栏点击「Android Emulator」（系统可能拦截自动置前）。

带参数运行：

```bat
scripts\launch_android.bat                  :: 常规启动（已装则跳过安装）
scripts\launch_android.bat reinstall        :: 强制用最新 APK 覆盖安装
scripts\launch_android.bat nopause          :: 结束不暂停，供其他脚本调用
```

> 脚本运行全过程会写入 `build\launch_log.txt`；若双击后窗口一闪或启动异常，可查看该日志定位问题。

脚本顶部「配置」区可修改 `ANDROID_SDK` / `AVD_NAME` / `PACKAGE` / `APK`；本机为 `D:\Android\android-sdk`、`Qt_for_Android_VM`。

## 常用命令（在仓库根目录执行）

```bash
export PATH="/d/env/flutter/bin:$PATH"
export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
export PUB_HOSTED_URL=https://pub.flutter-io.cn
export NO_PROXY="localhost,127.0.0.1,::1"

flutter pub get
flutter analyze                  # 0 issues
flutter test                     # 31 项
flutter build apk --debug         # build/app/outputs/flutter-apk/app-debug.apk
flutter build web --release       # build/web
```

> 出包**必须**带国内镜像变量，否则 Gradle 会回落到境外源下载 Flutter 引擎包并卡住。
> Web 本机预览：`python -m http.server 8080 --bind 127.0.0.1 --directory build/web`，浏览器打开 `http://127.0.0.1:8080/`。
> iOS 需 macOS + Xcode 执行 `flutter build ipa`；release APK 目前复用 debug 签名，正式发布需配置 keystore。

## 布阵操作

- 宽屏用左侧栏、窄屏用棋盘下方按钮栏；把舰拖到棋盘落子，也可「点按钮选舰 → 点棋盘」。
- 方向按钮表示船体延伸方向；船头是「短宽三角头 + 矩形柄」的箭头，尖端指向延伸方向的反方向。
- 已放好的舰：按住任意一格可整艘拖走（抓哪格、落下时那格就到目标位置）；点一下可选中移动；长按收回。
- 「随机」摆满 9 艘 → 「完成布阵」→ 双方轮流射击。

项目背景与重构说明见 `docs/PROJECT_KNOWLEDGE_BASE.md`、`docs/REFACTORING_PLAN.md`。
