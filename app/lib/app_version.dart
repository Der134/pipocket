// PiPocket 自身版本常量（ISSUE-064 T3 的版本同步纪律，phase-83 B11 落地）。
//
// ⚠️ 必须与 `app/pubspec.yaml` 的 `version: x.y.z+N` **同步**：改一处要改三处
//    （pubspec 的 x.y.z、pubspec 的 +N、本文件的两个常量）。
//
// 为什么需要它：手机档渲染的是 PiBottomNav / iconOnly rail，`main.dart` 的 rail
// 版本位**在手机上看不到**，此前手机上没有任何地方能自证装的是哪一版（只能靠
// `adb shell dumpsys package`）。设置页「关于」卡是手机侧唯一的版本可见位。

/// 形如 `v1.1.6`，与 pubspec.yaml 的 `version:` 主段一致。
const String kAppVersion = 'v1.2.20';

/// 与 pubspec.yaml 的 `+N`（versionCode）一致。
const int kAppVersionCode = 209;
