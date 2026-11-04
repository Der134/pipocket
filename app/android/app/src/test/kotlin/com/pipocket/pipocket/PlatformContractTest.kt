package com.pipocket.pipocket

import java.io.File

fun main(args: Array<String>) {
    val root = File(args.single())
    val activity = File(root, "app/src/main/kotlin/com/pipocket/pipocket/MainActivity.kt").readText()
    var failed = 0
    fun verify(name: String, good: Boolean) {
        println("${if (good) "PASS" else "FAIL"} $name")
        if (!good) failed++
    }
    verify("unsafe_live_directory_delete_removed", !activity.contains("dest.deleteRecursively()"))
    verify("picker_uses_bounded_background_helper", activity.contains("SafePickedFile.copy"))
    val manifest = File(root, "app/src/main/AndroidManifest.xml").readText()
    verify("backup_disabled", manifest.contains("android:allowBackup=\"false\""))
    verify("both_backup_rules_declared", manifest.contains("@xml/backup_rules") &&
        manifest.contains("@xml/data_extraction_rules"))
    val gradle = File(root, "app/build.gradle.kts").readText()
    verify("debug_isolated", gradle.contains("applicationIdSuffix = \".debug\"") &&
        gradle.contains("versionNameSuffix = \"-debug\""))
    verify("debug_certificate", gradle.substringAfter("buildTypes {").substringBefore("release {")
        .contains("signingConfigs.getByName(\"debug\")"))
    verify("fgs_waits_for_completion", activity.contains("FgsCompletion") && !activity.contains("EngineForegroundService.start(this)"))
    verify("orphan_management_bridge", activity.contains("\"listImportRecovery\"") && activity.contains("\"resolveImportRecovery\""))
    check(failed == 0) { "PLATFORM_CONTRACTS $failed failed" }
    println("PLATFORM_CONTRACTS 8/8")
}
