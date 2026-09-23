#!/data/data/com.termux/files/usr/bin/bash
# ISSUE-054: assemble a usable Android SDK for Gradle/AGP on-device (no sdkmanager).
# usage: setup-gradle-sdk.sh [--force]
# deps: gradle + aidl installed via apt; metadata in $TOOLS (default /sdcard/AndroidDev/.tools):
#   android-36.jar / core-lambda-stubs.jar / sdk-meta/{platform,build-tools,licenses}
# TOOLS 可用环境变量覆盖（测试用）。
set -u
export HOME=/data/data/com.termux/files/home
export PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin:$PATH
TOOLS=${TOOLS:-/sdcard/AndroidDev/.tools}
SDK=$HOME/android-sdk
BT=$SDK/build-tools/36.0.0
FORCE=0
[ "${1:-}" = "--force" ] && FORCE=1

die() { echo "FATAL: $*" >&2; exit 2; }

# 前置检查：工具链与元数据必须齐，缺什么就报什么（避免组装出半成品 SDK）
command -v gradle >/dev/null 2>&1 || die "gradle 未安装。先跑：
  apt-get -o Acquire::http::Proxy=false -o Acquire::https::Proxy=false install -y gradle"
command -v aidl >/dev/null 2>&1 || die "aidl 未安装。先跑：
  apt-get -o Acquire::http::Proxy=false -o Acquire::https::Proxy=false install -y aidl"
[ -f "$TOOLS/android-36.jar" ] || die "缺 $TOOLS/android-36.jar（API36 android.jar）"
[ -f "$TOOLS/core-lambda-stubs.jar" ] || die "缺 $TOOLS/core-lambda-stubs.jar"
[ -d "$TOOLS/sdk-meta/platform" ] || die "缺 $TOOLS/sdk-meta/platform（平台元数据）"
[ -d "$TOOLS/sdk-meta/build-tools" ] || die "缺 $TOOLS/sdk-meta/build-tools（构建工具元数据）"

if [ -f "$SDK/.ready" ] && [ "$FORCE" != 1 ]; then
  echo "SDK 已就绪：$SDK（--force 可重建）"
  exit 0
fi

rm -rf "$SDK"
mkdir -p "$SDK/platforms/android-36" "$BT/lib" "$SDK/licenses"

# platform：官方 android.jar + 真实元数据（build.prop 等，缺了 AGP 会报 "Build properties not found"）
cp "$TOOLS/android-36.jar" "$SDK/platforms/android-36/android.jar"
cp "$TOOLS"/sdk-meta/platform/* "$SDK/platforms/android-36/"

# build-tools：元数据 + lambda stubs + 库 jar，二进制用 Termux 的 aarch64 版本软链
cp "$TOOLS"/sdk-meta/build-tools/* "$BT/"
cp "$TOOLS/core-lambda-stubs.jar" "$BT/core-lambda-stubs.jar"
cp -f "$PREFIX/share/java/d8.jar" "$BT/lib/d8.jar"
cp -f "$PREFIX/share/java/apksigner.jar" "$BT/lib/apksigner.jar"
for f in aapt aapt2 aidl d8 dx zipalign apksigner; do ln -sf "$PREFIX/bin/$f" "$BT/$f"; done
# AGP 只校验存在性的三个历史工具：给占位脚本即可（不会被真正调用）
for f in dexdump split-select llvm-rs-cc; do
  printf '#!/data/data/com.termux/files/usr/bin/sh\nexit 0\n' > "$BT/$f"
  chmod 755 "$BT/$f"
done

# licenses：AGP 对已装组件通常不查，但补齐以防自动下载时卡住
if [ -d "$TOOLS/sdk-meta/licenses" ]; then
  cp "$TOOLS"/sdk-meta/licenses/* "$SDK/licenses/" 2>/dev/null
fi

touch "$SDK/.ready"
echo "SDK ready: $SDK"
echo "platform: $(ls "$SDK/platforms/android-36" | tr '\n' ' ')"
echo "build-tools: $(ls "$BT" | tr '\n' ' ')"
