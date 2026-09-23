#!/data/data/com.termux/files/usr/bin/bash
# ISSUE-054: Gradle/AGP build for on-device Android projects.
# usage: gradle-build.sh <project-dir>
# - 工程在 /sdcard：暂存到 ~/gradle-work/<name> 构建（Gradle 直接跑在 FUSE 共享存储上不可靠），
#   产物回写到 <project>/build/app-debug.apk
# - 工程已在 Termux 私有目录：原地构建
# log: <project>/.build/build.log ; exit: <project>/.build/last_exit
#   0=成功 2=不是 Gradle 工程 3=SDK 未就绪 4=回环被 VPN 阻断 11=gradle 失败 12=APK 未生成
set -u
export HOME=/data/data/com.termux/files/home
export PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin:$PATH
SDK=$HOME/android-sdk
PROJ=${1:?usage: gradle-build.sh <project-dir>}
BUILD="$PROJ/.build"
LOG="$BUILD/build.log"
mkdir -p "$BUILD"
: > "$LOG"

{
  echo "=== gradle-build $(date '+%F %T') ==="
  echo "project: $PROJ"

  if [ ! -f "$PROJ/settings.gradle.kts" ] && [ ! -f "$PROJ/settings.gradle" ]; then
    echo "FATAL: settings.gradle(.kts) 不存在——这是 Gradle 工程才用的脚本；"
    echo "       Java/Kotlin 框架-only 工程请用 ~/bin/android-build.sh"
    echo 2 > "$BUILD/last_exit"; exit 2
  fi
  if [ ! -f "$SDK/.ready" ]; then
    echo "FATAL: SDK 未就绪。先跑 ~/bin/setup-gradle-sdk.sh"
    echo 3 > "$BUILD/last_exit"; exit 3
  fi

  # 前置自检：Gradle 的（单次）守护进程必须走 127.0.0.1 TCP；VPN（如 FlClash）开着且未放行
  # Termux 时回环会被阻断，表现为晦涩的 "Could not connect to the Gradle daemon"。
  # 这里提前测出并给出可执行的处理办法（python3 是 Termux 常备件，没有就跳过自检）。
  if command -v python3 >/dev/null 2>&1; then
    if ! python3 - <<'PY' >/dev/null 2>&1
import socket, threading
srv = socket.socket(); srv.bind(('127.0.0.1', 0)); srv.listen(1)
port = srv.getsockname()[1]
def accept():
    try:
        c, _ = srv.accept(); c.close()
    except Exception:
        pass
threading.Thread(target=accept, daemon=True).start()
c = socket.socket(); c.settimeout(3)
c.connect(('127.0.0.1', port)); c.close()
PY
    then
      echo "FATAL: 127.0.0.1 回环连接失败——Gradle 守护进程需要回环 TCP。"
      echo "       常见原因：FlClash 等 VPN 开着且未放行 Termux（表现为 Could not connect to the Gradle daemon）。"
      echo "       处理：关闭 VPN，或在 FlClash 里把 Termux 加入分应用代理白名单（或改规则放行回环），然后重试。"
      echo 4 > "$BUILD/last_exit"; exit 4
    fi
  fi

  # 路径分流：/sdcard 工程先同步到私有目录；已在私有目录的（测试用）直接构建
  case "$PROJ" in
    /data/data/com.termux/*) WORK="$PROJ" ;;
    *) WORK="$HOME/gradle-work/$(basename "$PROJ")" ;;
  esac
  if [ "$WORK" != "$PROJ" ]; then
    echo "[sync] $PROJ -> $WORK"
    mkdir -p "$WORK"
    # -u：只覆盖比暂存区新的文件，保住 build/ 增量；删掉日志目录避免污染
    cp -ru "$PROJ/." "$WORK/" 2>/dev/null || cp -r "$PROJ/." "$WORK/"
    rm -rf "$WORK/.build"
  fi

  echo "[build] gradle --no-daemon assembleDebug (workdir=$WORK)"
  # setsid 脱离会话后再跑：Gradle 的单次守护进程在 adb shell/前台会话下会连不上（实测），
  # 探针用 setsid 成功，这里沿用；wait 保证同步拿退出码
  ( cd "$WORK" && setsid nohup gradle --no-daemon --console=plain assembleDebug & GPID=$!; wait "$GPID" )
  RC=$?
  if [ "$RC" -ne 0 ]; then
    echo "FAIL gradle assembleDebug（exit=$RC，看上面的 Gradle 输出）"
    echo 11 > "$BUILD/last_exit"; exit 11
  fi

  APK="$WORK/app/build/outputs/apk/debug/app-debug.apk"
  [ -f "$APK" ] || { echo "FAIL: APK 未生成（$APK）"; echo 12 > "$BUILD/last_exit"; exit 12; }
  mkdir -p "$PROJ/build"
  cp -f "$APK" "$PROJ/build/app-debug.apk"

  echo "=== BUILD OK ==="
  ls -la "$PROJ/build/app-debug.apk"
  echo 0 > "$BUILD/last_exit"
  exit 0
} >> "$LOG" 2>&1
