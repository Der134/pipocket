# ISSUE-042 手机窄屏自适应——OPPO 360dp 上按钮错位 / 内容被裁到屏幕外

## 【做什么】

`ui-spec.md` §1 早就锁定「竖屏或窄屏（<700dp）：NavigationRail 折叠为底部
`NavigationBar`；聊天页退化为单列」，但实现只按平板（Xiaomi Pad 7S Pro）写过，
从未在手机上验收。OPPO PMA110（1440×3168 / density 640 → **360dp 宽**）实测：

- 左侧 `NavigationRail` 固定吃掉 ~80dp，内容区只剩 ~280dp；
- 引擎页**状态行**（状态 + `node/pi` 版本）、**操作按钮行**（安装资产 / 启动引擎）、
  自检卡**三按钮行**超出宽度 → 右侧被裁到屏幕外（"启动引擎"、"连通性自检"看不见）；
- 聊天页顶部（两个 chip + 用量 + ⋯ 菜单）溢出；
- 设置页「内置工具」`GridView.count(crossAxisCount:2, childAspectRatio:3.4)`：
  窄屏每格只剩 ~88dp，`Switch` 单个就要 52dp → 开关压住工具名、上下互相重叠。

## 修复

| 文件 | 改动 |
|---|---|
| `main.dart` | `LayoutBuilder` 判定 `maxWidth < 700`：窄屏用底部 `NavigationBar`（4 项），宽屏保留 `NavigationRail`；两者共享 `_index` |
| `pages.dart` | 引擎页状态行 / 操作按钮行 / 自检三按钮行改 `Wrap`（错误文本、installMsg 另起一行），不再右侧裁切 |
| `chat_page.dart` | 顶部 chip + 用量改 `Wrap`，⋯ 菜单固定右侧 |
| `widgets.dart` | `ModelChip` 限宽 240dp + 单行省略号（长模型名不撑爆行） |
| `settings_page.dart` | 内置工具改 `LayoutBuilder`+`Wrap`：卡内 <460dp 单列、≥460dp 双列；外观「App 主题颜色」`Text` 改 `Expanded` |
| `provider_card.dart` | 「高级设置」标题行 `Text` 改 `Expanded`（可换行） |
| `dir_picker.dart` | 权限横幅按钮行改 `Wrap` |

## 【验收标准 checkbox】

- [x] `dart analyze` 零问题
- [x] release 构建（55.0MB）+ OPPO 覆盖安装，同签名（SHA-256 `450abf95…0b556`），凭证保留
- [x] 手机 360dp：引擎 / 会话 / 聊天 / 设置四页 + 引擎页底部自检卡 + 设置页底部
      **无横向裁切、按钮不重叠、底部导航可用**（截图 `_scratch/p42_*.png`）

## 【被什么阻塞】

无。

## 事实依据

- `docs/ui-spec.md` §1（<700dp 折叠为底部 NavigationBar，聊天页单列）。
- 设备 `wm size` = 1440x3168、`wm density` = 640 → 360dp 逻辑宽。
- 修复前截图 `_scratch/oppo_{engine,sess,chat,set}.png`；修复后 `_scratch/p42_*.png`。
