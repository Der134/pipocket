#!/data/data/com.termux/files/usr/bin/bash
# ISSUE-051: generic minimal Android APK builder for Termux (no Gradle).
# usage: android-build.sh [project-dir]   (default: current dir)
# project must contain: AndroidManifest.xml, res/, src/**/*.java
# output: <project>/build/app-debug.apk
# log:    <project>/.build/build.log ; exit code: <project>/.build/last_exit
set -u
export HOME=/data/data/com.termux/files/home
export PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin:$PATH

AJAR=$PREFIX/share/java/android.jar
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
  cd "$PROJ" || { echo "FATAL: project dir not found"; echo 2 > "$BUILD/last_exit"; exit 2; }
  [ -f AndroidManifest.xml ] || { echo "FATAL: AndroidManifest.xml missing"; echo 2 > "$BUILD/last_exit"; exit 2; }

  rm -rf "$BUILD/gen" "$BUILD/obj" "$BUILD/dex" "$BUILD/base.apk" "$BUILD/aligned.apk" "$PROJ/build/app-debug.apk"
  mkdir -p "$BUILD/gen" "$BUILD/obj" "$BUILD/dex"

  echo "[1/6] aapt: compile resources + R.java"
  aapt package -f -m -J "$BUILD/gen" -M AndroidManifest.xml -S res -I "$FRES" -F "$BUILD/base.apk" || { echo "FAIL step 1"; echo 11 > "$BUILD/last_exit"; exit 11; }

  echo "[2/6] javac: compile java"
  javac -source 8 -target 8 -Xlint:-options -bootclasspath "$AJAR" -classpath "$AJAR" -d "$BUILD/obj" $(find src "$BUILD/gen" -name '*.java') || { echo "FAIL step 2"; echo 12 > "$BUILD/last_exit"; exit 12; }

  echo "[3/6] d8: class -> dex"
  d8 --release --lib "$AJAR" --min-api 24 --output "$BUILD/dex" $(find "$BUILD/obj" -name '*.class') || { echo "FAIL step 3"; echo 13 > "$BUILD/last_exit"; exit 13; }

  echo "[4/6] aapt add: classes.dex into apk"
  (cd "$BUILD/dex" && aapt add "$BUILD/base.apk" classes.dex) || { echo "FAIL step 4"; echo 14 > "$BUILD/last_exit"; exit 14; }

  echo "[5/6] zipalign"
  zipalign -f 4 "$BUILD/base.apk" "$BUILD/aligned.apk" || { echo "FAIL step 5"; echo 15 > "$BUILD/last_exit"; exit 15; }

  echo "[6/6] apksigner"
  if [ ! -f "$KS" ]; then
    mkdir -p "$(dirname "$KS")"
    keytool -genkeypair -keystore "$KS" -alias androiddebugkey -keyalg RSA -keysize 2048 \
      -validity 10000 -storepass android -keypass android \
      -dname "CN=Android Debug,O=Android,C=US" || { echo "FAIL keystore"; echo 16 > "$BUILD/last_exit"; exit 16; }
  fi
  apksigner sign --ks "$KS" --ks-pass pass:android --key-pass pass:android \
    --ks-key-alias androiddebugkey --out "$PROJ/build/app-debug.apk" "$BUILD/aligned.apk" || { echo "FAIL step 6"; echo 17 > "$BUILD/last_exit"; exit 17; }
  apksigner verify "$PROJ/build/app-debug.apk" || { echo "FAIL verify"; echo 18 > "$BUILD/last_exit"; exit 18; }

  echo "=== BUILD OK ==="
  ls -la "$PROJ/build/app-debug.apk"
  echo 0 > "$BUILD/last_exit"
  exit 0
} >> "$LOG" 2>&1
