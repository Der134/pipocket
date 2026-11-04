package com.pipocket.pipocket

import android.app.Instrumentation
import android.content.Intent
import android.os.Bundle
import java.io.File
import java.io.FileOutputStream
import java.util.Properties
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

// Native-only device probe: never starts the coding engine or sends prompts.
class FgsProbe : Instrumentation() {
    private var fixtureAction: String? = null
    override fun onCreate(arguments: Bundle?) {
        fixtureAction = arguments?.getString("importFixture")
        super.onCreate(arguments)
        start()
    }
    private fun report(text: String) {
        sendStatus(0, Bundle().apply { putString("stream", "FGS_PROBE $text\n") })
    }
    private fun request(start: Boolean, submit: Boolean = true): String? {
        val latch = CountDownLatch(1)
        var error: String? = "UNKNOWN: no callback"
        var id = -1L
        runOnMainSync {
            id = EngineForegroundService.completions.begin(this, start) { value -> error = value; latch.countDown() }
            if (submit) {
                if (start) EngineForegroundService.start(targetContext, id)
                else EngineForegroundService.stop(targetContext, id)
            }
        }
        check(latch.await(3, TimeUnit.SECONDS)) { "No native completion" }
        if (!submit) runOnMainSync { EngineForegroundService.completions.complete(id) }
        return error
    }
    override fun onStart() {
        try {
            check(targetContext.packageName.endsWith(".debug"))
            if (fixtureAction?.startsWith("picker-") == true) {
                val mode = fixtureAction!!.removePrefix("picker-")
                val name = "probe-3d2-$mode"
                val root = File(targetContext.getExternalFilesDir(null), "imported")
                check(root.isDirectory || root.mkdirs())
                val dest = File(root, name)
                check(!dest.exists()) { "Test destination already exists" }
                val outside = File(targetContext.cacheDir, name)
                if (mode == "symlink") {
                    check(outside.mkdir()); File(outside, "keep").writeText("probe original")
                    android.system.Os.symlink(outside.path, dest.path)
                } else { check(dest.mkdir()); File(dest, "keep").writeText("probe original") }
                val done = CountDownLatch(1)
                var failure: String? = null
                val monitor = addMonitor(MainActivity::class.java.name, null, false)
                targetContext.startActivity(Intent(targetContext, MainActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                val activity = waitForMonitorWithTimeout(monitor, 15000) as? MainActivity
                    ?: error("Test Activity did not resume")
                removeMonitor(monitor)
                runOnMainSync {
                    val field = MainActivity::class.java.getDeclaredField("pendingDirImportResult")
                    field.isAccessible = true
                    field.set(activity, object : io.flutter.plugin.common.MethodChannel.Result {
                        override fun success(result: Any?) { failure = if (result == null) "cancelled" else null; done.countDown() }
                        override fun error(code: String, message: String?, details: Any?) { failure = message; done.countDown() }
                        override fun notImplemented() { failure = "not implemented"; done.countDown() }
                    })
                    val tree = android.provider.DocumentsContract.buildDocumentUri("com.pipocket.probe3d2.documents", mode)
                    activity.startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                        .putExtra(android.provider.DocumentsContract.EXTRA_INITIAL_URI, tree), 4102)
                }
                report("picker_waiting=$mode")
                check(done.await(180, TimeUnit.SECONDS)) { "Picker not completed" }
                val expectedFailure = mode in listOf("dot", "parent", "symlink", "readfail", "oversize")
                if (expectedFailure) {
                    check(failure != null && failure != "cancelled") { "Expected rejection" }
                    check(File(if (mode == "symlink") outside else dest, "keep").readText() == "probe original")
                } else check(failure == null) { failure!! }
                val remnants = root.listFiles()!!.filter { it.name.startsWith(".staging-") || it.name.startsWith(".import-") }
                report("picker_result=$mode error=$failure residuals=${remnants.size}")
                if (mode == "symlink") { check(dest.delete()); check(outside.deleteRecursively()) }
                else check(dest.deleteRecursively())
                finish(0, Bundle()); return
            }
            if (fixtureAction?.startsWith("saf-") == true) {
                val base = File(targetContext.cacheDir, "probe-3c1-import")
                base.mkdirs()
                val old = File(base, "imported/probe-copy/keep.txt")
                val source = object : ImportSource {
                    override fun children(id: String, limit: Int) = listOf(ImportEntry("file", "new.txt", false))
                    override fun open(id: String): java.io.InputStream = object : java.io.InputStream() {
                        private var count = 0
                        override fun read(): Int {
                            if (++count > 8192) {
                                if (fixtureAction == "saf-kill") {
                                    report("kill_during_copy old=${old.readText()}")
                                    android.os.Process.killProcess(android.os.Process.myPid())
                                }
                                throw java.io.IOException("probe read failure")
                            }
                            return 65
                        }
                    }
                }
                val ops = ImportFileOps { file ->
                    try {
                        val stat = android.system.Os.lstat(file.path)
                        ImportNode("${stat.st_dev}:${stat.st_ino}",
                            android.system.OsConstants.S_ISDIR(stat.st_mode),
                            android.system.OsConstants.S_ISLNK(stat.st_mode))
                    } catch (e: android.system.ErrnoException) {
                        if (e.errno == android.system.OsConstants.ENOENT) null else throw e
                    }
                }
                val importer = SafeImporter(base, source, ops)
                if (fixtureAction == "saf-recover") {
                    check(old.readText() == "probe original")
                    val warnings = importer.recover()
                    check(warnings.isEmpty()) { warnings.joinToString() }
                    check(old.readText() == "probe original")
                    check(importer.listRecovery().isEmpty())
                    report("recovered old_unchanged=true residuals=0")
                    check(base.deleteRecursively())
                } else {
                    old.parentFile!!.mkdirs()
                    old.writeText("probe original")
                    try {
                        importer.importTree("root", "probe-copy")
                        error("Expected import failure")
                    } catch (e: ImportFailure) {
                        check(old.readText() == "probe original")
                        check(importer.listRecovery().isEmpty())
                        report("read_failure old_unchanged=true residuals=0 message=${e.message}")
                        check(base.deleteRecursively())
                    }
                }
                finish(0, Bundle())
                return
            }
            if (fixtureAction != null) {
                val root = File(targetContext.getExternalFilesDir(null), "imported")
                val fixture = File(root, ".staging-probe-3b1-20261104")
                val journal = File(root, ".import-9e18b7da-3e2c-4b20-a469-6cbd5e3b1a11")
                when (fixtureAction) {
                    "create" -> {
                        check(!fixture.exists()) { "Fixture already exists" }
                        check(root.isDirectory || root.mkdirs())
                        check(fixture.mkdir())
                        report("fixture_created=${fixture.exists()}")
                    }
                    "verifyGone" -> report("fixture_gone=${!fixture.exists()}")
                    "createJournal" -> {
                        check(!journal.exists()) { "Journal fixture already exists" }
                        check(root.isDirectory || root.mkdirs())
                        check(journal.createNewFile())
                        FileOutputStream(journal).use { output ->
                            Properties().apply {
                                setProperty("name", "probe-recovery-3b1")
                                setProperty("hadOld", "true")
                            }.store(output, "isolated recovery probe")
                            output.fd.sync()
                        }
                        report("journal_created=${journal.exists()}")
                    }
                    "verifyJournalGone" -> report("journal_gone=${!journal.exists()}")
                    else -> error("Unknown fixture action")
                }
                finish(0, Bundle())
                return
            }
            report("begin")
            runOnMainSync {
                targetContext.startActivity(Intent(targetContext, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            Thread.sleep(1000)
            check(request(false) == null); report("stop_before_start=confirmed")
            check(request(true) == null); report("start=confirmed")
            Thread.sleep(20000) // Host observes dumpsys while the confirmed service is alive.
            check(request(false) == null); report("stop_after_destroy=confirmed")
            check(request(true, false)?.contains("UNKNOWN") == true); report("timeout=UNKNOWN")
            finish(0, Bundle().apply { putString("stream", "FGS_PROBE PASS\n") })
        } catch (error: Throwable) {
            finish(1, Bundle().apply { putString("stream", "FGS_PROBE FAIL ${error.javaClass.simpleName}: ${error.message}\n") })
        }
    }
}
