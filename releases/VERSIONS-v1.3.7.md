# PiPocket 交付版本清单 — v1.3.7 (247)

> 生成：2026-10-12。本批 = **用户手机实测报障修复：打字时输入框离键盘太高**（空隙 114dp → 47dp）。
> 前置 v1.3.6 / 246（A25 工具卡两条判据全 PASS）；引擎资产未动（assetVersion 10 / pi 1.1.0）。

## 1. 版本与产物

| 项 | 值 |
|---|---|
| versionName / versionCode | **1.3.7 / 247** |
| 产物 | `pipocket-v1.3.7-arm64-release.apk` · **75,217,898 B** |
| sha256 | `EDFF9FCFAABF87A19B5366264A7D3E52CE21D2B7B2B074BB8D96BA4E918E09E8`（`releases/` 与构建镜像同哈希；`testzip()` None） |
| 装机 | 手机 `3B1647011PA00000` ✅ `1.3.7/247`（本轮）；平板 ⏸ 未装（设备未连接，仍 v1.3.6/246） |
| 闸门 | `dart analyze` **0**；逻辑测试 **52/52** |

## 2. 根因与修法

**用户报障（手机）**：在输入框打字（键盘弹起）时，输入框离键盘太高，中间一大条空白。

**根因（FACT，回源 `main.dart` / `chat_page.dart`）**：
- 壳层手机分支是 `Column(Expanded(页面), PiBottomNav)`（`main.dart:151-153`），`PiBottomNav` 恒占 **66dp**；
- 聊天页底部又按 `MediaQuery.viewInsetsOf(context).bottom` 把「统计条 + 输入区」整体上移（`chat_page.dart:1674-1678`），
  而壳层已关闭全局 IME 缩放（`main.dart:192 resizeToAvoidBottomInset: false`）；
- ⇒ 键盘弹起时，输入区在**已缩短 66dp 的可用高度**里再上移一次键盘高度 ⇒ **多出一个导航条高度的空隙**（IME inset 被消费两次）。

**修法（外科手术式，`main.dart` 手机分支一行条件）**：键盘弹起（`viewInsets.bottom > 0`）时**底部导航不占位**：
```dart
if (MediaQuery.viewInsetsOf(context).bottom == 0) PiBottomNav(index: _index, onSelect: _select),
```
与既有约定一致（IME 只由聊天页消费一次）；横屏走 `PiRail`（自己消费 viewInsets，见 `nav.dart:102`），不受影响。

## 3. 真机验证（手机，v1.3.7/247；证据 `_scratch/v137-2026-10-12/`）

**像素量化**（`PIL` 逐行扫描：键盘暗区顶边 vs 输入框底边框；两张图按各自宽度折算 dp）：

| 图 | 尺寸 | 键盘顶 | 输入框底边 | 空隙 |
|---|---|---|---|---|
| 用户原图（报障） | 1380×3036（3.833 px/dp） | 1878 | 1440 | 438px ≈ **114.3 dp** |
| 修后 v1.3.7 | 1440×3168（4.0 px/dp） | 1960 | 1771 | 189px ≈ **47.2 dp** |

⇒ **净减少 ≈ 67dp = 正好一个 `PiBottomNav` 高度（66dp）**，与根因吻合；剩余 47dp = **统计条**（设计上排在输入框下方），非多余空白。

**语义树佐证**：键盘未弹起时底部导航 4 项在树里；点输入框后 **4 项全部消失**（`p_kbd_fix.txt`：`['引擎','会话','聊天','设置'] → []`）。
截图 `shots_phone/kbd_before.png` / `kbd_after.png`（目视复核）。

## 4. 残余

- **平板未装 v1.3.7**（设备未连接）——该修复对平板宽屏无影响（平板走 `PiRail`，不经过手机分支），但仍建议下次连上时补装并复核。
- 若用户希望输入框**完全贴键盘**（连统计条也让位），需再改一处：键盘弹起时隐藏统计条 —— **属排版决策，等用户拍板**。
- a11y 语义缺口（手机运行期工具卡不进语义树）：`TODO.md` §A26（低优先）。
