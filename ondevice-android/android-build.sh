#!/data/data/com.termux/files/usr/bin/bash
# ISSUE-052: minimal Android APK builder for Termux (no Gradle).
# Supports Java and/or Kotlin (framework APIs only; no androidx/AAR).
# usage: android-build.sh [project-dir]   (default: current dir)
# project must contain: AndroidManifest.xml, res/, src/**/*.java|*.kt
# output: <project>/build/app-debug.apk
# log:    <project>/.build/build.log ; exit code: <project>/.build/last_exit
set -u
export HOME=/data/data/com.termux/files/home
export PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin:$PATH

# 工具与 SDK stub：优先用部署在共享存储的 API 36 jar，缺失时回退 Termux 自带旧 stub
# （TOOLS 可用环境变量覆盖，便于在 run-as/无 /sdcard 挂载的环境里测试）
TOOLS=${TOOLS:-/sdcard/AndroidDev/.tools}
AJAR=$TOOLS/android-36.jar
[ -f "$AJAR" ] || AJAR=$PREFIX/share/java/android.jar
# javac 编译 lambda 需要 LambdaMetafactory（AGP 用同款 core-lambda-stubs.jar）
LAMBDA=$TOOLS/core-lambda-stubs.jar
[ -f "$LAMBDA" ] || LAMBDA=
STDLIB=$PREFIX/opt/kotlin/lib/kotlin-stdlib.jar
FRES=/system/framework/framework-res.apk
KS=$HOME/.android/debug.keystore
PROJ=${1:-$PWD}
BUILD="$PROJ/.build"

mkdir -p "$BUILD" "$PROJ/build"
LOG="$BUILD/build.log"
: > "$LOG"

{
  echo "=== android-build $(date '+%F %T') ==="
  echo "project: $PROJ"
  echo "android.jar: $AJAR"
  cd "$PROJ" || { echo "FATAL: project dir not found"; echo 2 > "$BUILD/last_exit"; exit 2; }
  [ -f AndroidManifest.xml ] || { echo "FATAL: AndroidManifest.xml missing"; echo 2 > "$BUILD/last_exit"; exit 2; }

  rm -rf "$BUILD/gen" "$BUILD/obj" "$BUILD/dex" "$BUILD/base.apk" "$BUILD/aligned.apk" "$PROJ/build/app-debug.apk"
  mkdir -p "$BUILD/gen" "$BUILD/obj" "$BUILD/dex"

  KSRC=$(find src -name '*.kt' 2>/dev/null)
  CP="$AJAR${LAMBDA:+:$LAMBDA}"

  echo "[1/7] aapt: compile resources + R.java"
  aapt package -f -m -J "$BUILD/gen" -M AndroidManifest.xml -S res -I "$FRES" -F "$BUILD/base.apk" || { echo "FAIL step 1 (aapt)"; echo 11 > "$BUILD/last_exit"; exit 11; }

  # R.java 由上一步生成，这里再收集一次 java 源清单
  JSRC=$(find src "$BUILD/gen" -name '*.java' 2>/dev/null)
  if [ -n "$JSRC" ]; then
    echo "[2/7] javac: compile java ($(echo "$JSRC" | wc -l) files)"
    javac -source 8 -target 8 -Xlint:-options -bootclasspath "$CP" -classpath "$CP" -d "$BUILD/obj" $JSRC || { echo "FAIL step 2 (javac)"; echo 12 > "$BUILD/last_exit"; exit 12; }
  else
    echo "[2/7] javac: no .java sources, skipped"
  fi

  # Kotlin 后编译，classpath 带上 javac 产物 → Kotlin 可调用 Java，反向不支持
  if [ -n "$KSRC" ]; then
    echo "[3/7] kotlinc: compile kotlin ($(echo "$KSRC" | wc -l) files)"
    kotlinc -jvm-target 1.8 -classpath "$CP:$BUILD/obj" -d "$BUILD/obj" $KSRC || { echo "FAIL step 3 (kotlinc)"; echo 19 > "$BUILD/last_exit"; exit 19; }
  else
    echo "[3/7] kotlinc: no .kt sources, skipped"
  fi

  DEXIN=$(find "$BUILD/obj" -name '*.class')
  [ -n "$KSRC" ] && DEXIN="$DEXIN $STDLIB"   # 有 Kotlin 时把 stdlib 一并 dex 进包
  echo "[4/7] d8: class -> dex"
  d8 --release --lib "$AJAR" --min-api 24 --output "$BUILD/dex" $DEXIN || { echo "FAIL step 4 (d8)"; echo 13 > "$BUILD/last_exit"; exit 13; }

  echo "[5/7] aapt add: classes*.dex into apk"
  (cd "$BUILD/dex" && aapt add "$BUILD/base.apk" classes*.dex) || { echo "FAIL step 5 (aapt add)"; echo 14 > "$BUILD/last_exit"; exit 14; }

  echo "[6/7] zipalign"
  zipalign -f 4 "$BUILD/base.apk" "$BUILD/aligned.apk" || { echo "FAIL step 6 (zipalign)"; echo 15 > "$BUILD/last_exit"; exit 15; }

  echo "[7/7] apksigner"
  if [ ! -f "$KS" ]; then
    mkdir -p "$(dirname "$KS")"
    keytool -genkeypair -keystore "$KS" -alias androiddebugkey -keyalg RSA -keysize 2048 \
      -validity 10000 -storepass android -keypass android \
      -dname "CN=Android Debug,O=Android,C=US" || { echo "FAIL keystore"; echo 16 > "$BUILD/last_exit"; exit 16; }
  fi
  apksigner sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias androiddebugkey --out "$PROJ/build/app-debug.apk" "$BUILD/aligned.apk" || { echo "FAIL step 7 (apksigner)"; echo 17 > "$BUILD/last_exit"; exit 17; }
  apksigner verify "$PROJ/build/app-debug.apk" || { echo "FAIL verify"; echo 18 > "$BUILD/last_exit"; exit 18; }

  echo "=== BUILD OK ==="
  ls -la "$PROJ/build/app-debug.apk"
  echo 0 > "$BUILD/last_exit"
  exit 0
} >> "$LOG" 2>&1
