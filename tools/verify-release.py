"""Fail-closed APK gate. No delivery file is written until every check passes."""
import argparse
import hashlib
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile


def fail(message):
    raise RuntimeError(message)


def run(*args):
    result = subprocess.run(args, capture_output=True, text=True, errors="replace")
    if result.returncode:
        detail = (result.stderr or result.stdout).strip().splitlines()
        fail(f"{' '.join(map(str, args))}: {' | '.join(detail[-3:])}")
    return result.stdout


def sha(path):
    with open(path, "rb") as source:
        return hashlib.file_digest(source, "sha256").hexdigest()


def verify(args):
    apk = pathlib.Path(args.apk)
    if not apk.is_file() or not pathlib.Path(args.previous).is_file():
        fail("source or previous APK missing")
    log = pathlib.Path(args.build_log).read_text(encoding="utf-8", errors="replace")
    if not re.search(r"BUILD SUCCESSFUL|Built build[/\\]app[/\\]outputs", log):
        fail("build success evidence missing")
    digest = sha(apk)
    if digest == sha(args.previous):
        fail("candidate hash equals previous release")
    with zipfile.ZipFile(apk) as archive:
        if archive.testzip() is not None:
            fail("APK ZIP CRC failed")
        names = archive.namelist()
        if not any(name.startswith("lib/arm64-v8a/") for name in names):
            fail("arm64 library missing")
    sdk = pathlib.Path(args.sdk) / "build-tools" / args.build_tools
    aapt = sdk / "aapt.exe"
    badging = run(str(aapt), "dump", "badging", str(apk))
    if args.release and "application-debuggable" in badging:
        fail("release APK is debuggable")
    if args.release:
        abi = re.search(r"^native-code:.*$", badging, re.MULTILINE)
        if not abi or abi.group(0).strip() != "native-code: 'arm64-v8a'":
            fail("release APK must contain only arm64-v8a")
    expected = (
        f"name='{args.package}'", f"versionCode='{args.version_code}'",
        f"versionName='{args.version_name}'", f"sdkVersion:'{args.min_sdk}'",
        f"targetSdkVersion:'{args.target_sdk}'", "native-code: 'arm64-v8a'",
    )
    for item in expected:
        if item not in badging:
            fail(f"badging mismatch: {item}")
    manifest = run(str(aapt), "dump", "xmltree", str(apk), "AndroidManifest.xml")
    for permission in ("android.permission.MANAGE_EXTERNAL_STORAGE",
                       "android.permission.READ_EXTERNAL_STORAGE",
                       "android.permission.WRITE_EXTERNAL_STORAGE",
                       "android.permission.REQUEST_INSTALL_PACKAGES"):
        if permission in manifest:
            fail(f"unwanted permission: {permission}")
    for item in (
        "android.permission.INTERNET", "android.permission.FOREGROUND_SERVICE",
        "android.permission.FOREGROUND_SERVICE_SPECIAL_USE",
        "android.permission.POST_NOTIFICATIONS", "EngineForegroundService",
        "android:fullBackupContent", "android:dataExtractionRules",
    ):
        if item not in manifest:
            fail(f"manifest missing: {item}")
    if not re.search(r"android:allowBackup[^\n]*\)0x0", manifest):
        fail("allowBackup is not false")
    if not re.search(r"android:foregroundServiceType[^\n]*0x40000000", manifest):
        fail("FGS type is not specialUse")
    resources = run(str(aapt), "dump", "resources", str(apk))
    for item in ("backup_rules", "data_extraction_rules"):
        if item not in resources:
            fail(f"backup exclusion resource missing: {item}")
    align = run(str(sdk / "zipalign.exe"), "-c", "-P", "16", "-v", "4", str(apk))
    if "Verification successful" not in align:
        fail("16KB alignment not confirmed")
    certificates = run(str(sdk / "apksigner.bat"), "verify", "--print-certs", str(apk))
    if args.release:
        if not args.expected_cert_sha256:
            fail("release certificate identity required")
        if "CN=Android Debug" in certificates:
            fail("debug certificate forbidden for release")
        actual = re.search(r"Signer #1 certificate SHA-256 digest: ([0-9a-fA-F]+)", certificates)
        if not actual or actual.group(1).lower() != args.expected_cert_sha256.lower():
            fail("release certificate identity mismatch")
    if args.device_serial:
        adb = pathlib.Path(args.sdk) / "platform-tools" / "adb.exe"
        package_path = run(str(adb), "-s", args.device_serial, "shell", "pm", "path", args.package).strip()
        if not package_path.startswith("package:"):
            fail("package not installed on device")
        with tempfile.TemporaryDirectory(prefix="pipocket-release-check-") as temp:
            pulled = pathlib.Path(temp) / "base.apk"
            run(str(adb), "-s", args.device_serial, "pull", package_path[8:], str(pulled))
            if sha(pulled) != digest:
                fail("device installed APK differs from candidate")
    else:
        fail("device serial required for final delivery check")
    output = pathlib.Path(args.output)
    if output.exists():
        fail("delivery path already exists")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(prefix=".pipocket-delivery-", dir=output.parent,
                                     delete=False) as temporary:
        partial = pathlib.Path(temporary.name)
    try:
        shutil.copyfile(apk, partial)
        if sha(partial) != digest:
            fail("delivery copy hash differs")
        os.link(partial, output)
    finally:
        partial.unlink(missing_ok=True)
    print(f"PASS sha256={digest} package={args.package} output={output}")


def main():
    parser = argparse.ArgumentParser()
    for name in ("apk", "previous", "build-log", "output", "sdk", "package",
                 "version-code", "version-name", "device-serial"):
        parser.add_argument("--" + name, required=True)
    parser.add_argument("--build-tools", default="36.0.0")
    parser.add_argument("--min-sdk", default="24")
    parser.add_argument("--target-sdk", default="36")
    parser.add_argument("--release", action="store_true")
    parser.add_argument("--expected-cert-sha256")
    args = parser.parse_args()
    try:
        verify(args)
    except Exception as error:
        print(f"FAIL {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
