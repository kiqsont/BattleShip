# BattleShip 移动端 v1.1.0

`BattleShip-1.0.1-android.apk` · 45.56 MB · Android 5.0+（minSdk 21）

> 文件名跟 Release tag 对齐；APK 应用内版本是 1.1.0。

> 与桌面版 exe 一起挂在 [Release v1.0.1](https://github.com/kiqsont/BattleShip/releases/tag/v1.0.1) 下。

- SHA-256：`227dd141c2a4d49734e4f1855dc913e234bb287f61c0739ed800ae11434720f0`
- 由 `flutter-mobile` 分支源码编译（Flutter 3.47 stable / release）
- 签名沿用 Flutter 模板的 debug keystore：**可直接安装，但不能上架应用商店**

## 本次新增：对战页「对局情况」

两种版式都能随时看到**双方舰队存量**，只统计已公开的信息，不显示任何未命中的舰位：

- **模式 1**：棋盘正下方常驻条卡，四行逐舰条码（实心 = 命中、整艘朱红斜杠 = 沉没）
  + 双方 `剩余 / 已沉 / 中弹格数`。点整张卡放大
- **模式 2**：「取消」下方一条细横线隔开的数字面板（76px 宽画不出条码，只报数字）。
  点整块放大
- **放大浮窗**：两种模式共用一份，45% 墨遮罩 + 340px 纸面卡片，条码格与字号放大一档；
  **点浮窗外的空白处**或按「关闭」退出

打开面板不推进回合、不清空齐射选点，纯只读。

## 其它

- 顺手修了布舰页「方向按钮」的回归用例（文案按船头朝向标，初始应是「↑ 向上」）
- 全量 `flutter test` 45 例通过，`flutter analyze` 无告警

## 安装

```bash
adb install -r BattleShip-1.0.1-android.apk
```
