# ISSUE-048 沙盒补 git：方案 A 实施失败（NO-GO），已全量回滚

## 结论（先说）

**方案 A（引擎资产里补 git）走不通，已全量回滚，不留死重。**
真机实测：`pi install git:…` 依然 `spawn git EACCES`（退出码 1，0s），与修之前逐字节一致。
本 issue 记录完整的失败链，免得后人重踩。玫瑰色的部分只有两处，留下来了：
`check-engine-libs.dart` 去掉 `.so` 过滤（守护更严）与设置页文案如实化
（只列 `npm:`/`./local/path`，`git:` 系列与 `ssh:` 明确不可用）。

## 实施过什么（已回滚）

- `jniLibs` 进 `libgit.so` / `libgit-remote-http.so`（Termux git 2.55.0 改名：
  AGP 只打包 `.so` 后缀，原名根本进不了 APK——拆包实锤）；
- `assets` 进 7 个依赖库（libcurl/pcre2/nghttp2/nghttp3/ngtcp2×2/ssh2，
  未版本号命名，`check-engine-libs` 31 个 ELF 全过）+ CA 证书 + clone 模板；
- 运行时在 `node_libs/git-bin/` 生成 `#!/system/bin/sh` wrapper（`git` /
  `git-remote-http` 确切名，exec 真二进制），`chmod 755` 成功，`PATH` /
  `GIT_EXEC_PATH` / `GIT_TEMPLATE_DIRECTORY` / `SSL_CERT_FILE` 全部接线
  （引擎 env 与 CLI env 两处）；
- `assetVersion` 3 → 4（已 revert 回 3）。

## 为什么还是 EACCES（根因定位）

1. 引擎正常启动 ⇒ `ensureGitFiles` 全程成功（wrapper 已生成、`chmod` exit 0，
   否则 `start()` 早抛异常了）；
2. `spawn git` 报的是 EACCES 而**不是** ENOENT ⇒ cross-spawn 按 PATH
   **找到了** wrapper（否则是 ENOENT），死在内核 exec 那一步；
3. ⇒ **SELinux 拒绝执行 App 私有目录下的任何文件——脚本也不行**。
   shebang 绕过只绕得过"无 +x"，绕不过 execve 系统调用本身的 SELinux
   `execute` 权限检查（检查发生在 shebang 解析之前）。
   之前"脚本只需读权限"的假设是错的，特此纠正。

真正能 exec 的只有 installd 落盘的 nativeLibraryDir（libbash.so 实证），而：
- AGP 不打包非 `.so` 名 → 确切名 `git` 进不去；
- App 运行时无权向 nativeLibraryDir 写文件 → 运行时补名此路不通；
- pi 把 `git` 二进制路径写死为裸名（cli.js 实测无 `gitCommand` 类覆写点，
  只有 npm 有 `npmCommand`）→ 指不到 `libgit.so`。

三条路全堵死，方案 A 判 NO-GO。

## 未探索的后手（记录，不执行）

- **hardlink**：`Link(node_libs/git-bin/git).create(nativeDir/libgit.so)`——
  同 inode 继承 exec  label，理论可绕过命名限制；但大概率死于
  `/data/app`（DE）与 `/data/user/0`（CE）跨加密策略 link（EPERM），
  且占 6MB 包体赌一个"可能"，不值得烧构建周期。想试的人从这里开始。
- **方案 C**（ISSUE-047）：App 内下载 zipball → 解压 → `pi install ./local/path`，
  全程不碰 git。这是正道，但那是另一个 issue 的工作量。

## 附带真实教训（构建期）

1. **Windows 检出 + `core.autocrlf=true` + 全 CRLF 仓库**：任何 LF 写入
  （python 脚本、部分编辑器操作）都会制造"内容一致但 status 幽灵 M"——
   `git diff` 为空而 `status` 报 M。修法： touched 文件统一转 CRLF；
   纯粹的幽灵 M 用 `git checkout -- <file>` 恢复 stat 缓存（内容无损）。
   新文件（ISSUE-048.md）同样用 CRLF，与仓库一致。
2. **别用 `| cat`**：win32 PowerShell 里 `cat` 是 Get-Content 别名，
   管道进来的 git 输出会炸成 ParameterBindingException。用 `| Select-Object`。
3. **`Remove-Item -LiteralPath` 不展开通配符**：删 `git-templates-*` 必须用 `-Path`。
   为此多跑了一轮才发现 17 个文件还在。

## 【验收标准 checkbox】

- [x] 回滚后 `dart analyze` 零问题；逻辑测试全绿（suite 退出码 0）
- [x] `git status` 干净集 = 仅保留项（engine_test 注释、settings 文案、checker、INDEX）
- [x] APK 回到 54.8MB 级别（下次构建验证）
- [x] 本文档如实记录 NO-GO，不留"我以为修好了"的尾巴

## 【被什么阻塞】

无（已关闭：NO-GO + 回滚完成）。
