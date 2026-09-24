#!/data/data/com.termux/files/usr/bin/bash
# 手机端安卓开发依赖一键补全（对照平板 ISSUE-051/052/053 的工具链清单）。
# 两种触发方式都行：
#   ① 在 Termux 里直接 `bash /sdcard/AndroidDev/setup-phone-dev.sh`
#   ② 由 PiPocket↔Termux 桥发 TERMUX_RUN 广播跑 ~/bin/setup-phone-dev.sh
# 日志流式写 /sdcard/AndroidDev/.probe/setup.log，PC 侧 adb 轮询就能看进度。
export HOME=/data/data/com.termux/files/home
export PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin:$PATH
export DEBIAN_FRONTEND=noninteractive
LOG=/sdcard/AndroidDev/.probe/setup.log
mkdir -p /sdcard/AndroidDev/.probe "$HOME/bin"
exec > "$LOG" 2>&1

# 平板验证过的清单：轻量直编路线(android-build.sh) 与 Gradle 路线都要用到的包。
# 不收 android-tools（设备上的 adb 对自己没用）。
PKGS="openjdk-17 ecj aapt d8 dx apksigner zipalign aidl git kotlin"

echo "=== phone android-dev setup $(date '+%F %T') ==="
# 2026-09-25 手机实测：packages-cf.termux.dev 直连 1s 拿到 Packages 索引，无需代理。
# 真要失败时才需要平板那招：FlClash + `-o Acquire::http::Proxy=false` 绕开失效代理。
apt-get update -o Acquire::http::Proxy=false -o Acquire::Retries=2 2>&1 | tail -3

echo "--- availability"
HAVE=""
for p in $PKGS; do
  c=$(apt-cache policy "$p" 2>/dev/null | awk '/Candidate:/{print $2}')
  printf '%-12s %s\n' "$p" "${c:-N/A}"
  [ -n "$c" ] && [ "$c" != "(none)" ] && HAVE="$HAVE $p"
done

echo "--- install:$HAVE"
# 一次装：共享依赖只解一次；个别包名不存在时上面的过滤已经兜住了。
apt-get install -y --no-install-recommends $HAVE 2>&1 | tail -20
echo "INSTALL_RC=$?"

echo "--- copy scripts to ~/bin"
cp -f /sdcard/AndroidDev/android-build.sh /sdcard/AndroidDev/gradle-build.sh \
      /sdcard/AndroidDev/setup-gradle-sdk.sh /sdcard/AndroidDev/setup-phone-dev.sh "$HOME/bin/"
chmod +x "$HOME"/bin/*.sh
ls -1 "$HOME/bin"

echo "=== verify ==="
java -version 2>&1 | head -1
javac -version 2>&1 | head -1
for c in javac aapt aapt2 d8 dx zipalign apksigner aidl kotlinc git; do
  printf '%-10s %s\n' "$c" "$(command -v $c || echo MISSING)"
done
kotlinc -version 2>&1 | head -1
ls -la /sdcard/AndroidDev/.tools/android-36.jar 2>&1 | tail -1
echo "DONE $(date '+%T')"

# Gradle 伪 SDK（大下载，单独跑，失败不影响轻量路线）：
# bash ~/bin/setup-gradle-sdk.sh >> /sdcard/AndroidDev/.probe/gradle-sdk.log 2>&1
