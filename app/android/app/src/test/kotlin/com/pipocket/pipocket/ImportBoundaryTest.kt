package com.pipocket.pipocket

import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.attribute.BasicFileAttributes
import java.util.Properties
import java.util.UUID

fun main() {
    var passed = 0
    fun test(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    val root = Files.createTempDirectory("pipocket-boundary-").toFile()
    val identity: (File) -> ImportNode? = { f ->
        if (!Files.exists(f.toPath(), LinkOption.NOFOLLOW_LINKS)) null else {
            val a = Files.readAttributes(f.toPath(), BasicFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
            ImportNode(a.fileKey()?.toString() ?: a.creationTime().toString(), a.isDirectory, a.isSymbolicLink)
        }
    }
    var directories = false
    var requested = 0
    var failRead = false
    val source = object : ImportSource {
        override fun children(id: String, limit: Int): List<ImportEntry> {
            requested = limit
            if (directories && id != "root") return emptyList()
            return (0 until minOf(10, limit)).map { ImportEntry("$it", "entry$it", directories) }
        }
        override fun open(id: String): java.io.InputStream {
            if (failRead) throw IOException("primary read failure")
            return ByteArray(8).inputStream()
        }
    }
    val ops = ImportFileOps(identity)
    val imported = File(root, "imported").apply { mkdir() }
    val old = File(imported, "project").apply { mkdir() }
    File(old, "canary").writeText("old-copy")
    fun intact() = check(File(old, "canary").readText() == "old-copy")
    fun clean() = check(imported.listFiles()!!.none { it.name.startsWith(".staging-") })
    try {
        test("single_file_byte_limit") {
            val e = runCatching { SafeImporter(root, source, ops, maxTotalBytes = 4).importTree("root", "project") }.exceptionOrNull()
            check(e is ImportFailure && e.stats.limitHit); intact(); clean()
        }
        test("total_byte_limit") {
            val e = runCatching { SafeImporter(root, source, ops, maxTotalBytes = 12).importTree("root", "project") }.exceptionOrNull()
            check(e is ImportFailure && e.stats.limitHit && e.stats.copiedBytes <= 12); intact(); clean()
        }
        test("directory_entries_and_children_are_bounded") {
            directories = true
            val e = runCatching { SafeImporter(root, source, ops, maxEntries = 2).importTree("root", "project") }.exceptionOrNull()
            check(e is ImportFailure && e.stats.limitHit && requested <= 3); directories = false
            intact(); clean()
        }
        test("children_truncation_is_rejected_not_committed") {
            val error = runCatching { SafeImporter(root, source, ops, maxEntries = 2)
                .importTree("root", "project") }.exceptionOrNull()
            check(error is ImportFailure && error.stats.entries == 2 && error.stats.limitHit)
            intact(); clean()
        }
        test("staging_cleanup_preserves_primary_error") {
            failRead = true
            val broken = object : ImportFileOps(identity) {
                override fun delete(file: File): Boolean = if (file.name.startsWith(".staging-")) false else super.delete(file)
            }
            val e = runCatching { SafeImporter(root, source, broken).importTree("root", "project") }.exceptionOrNull()
            check(e is ImportFailure && e.cause?.message == "primary read failure" && e.cleanupWarnings.isNotEmpty())
            intact(); failRead = false
            check(SafeImporter(root, source, ops).recover().isEmpty()); clean()
        }
        test("recover_killed_transaction_restores_old_and_removes_staging") {
            val id = UUID.randomUUID().toString()
            check(old.renameTo(File(imported, ".old-$id")))
            File(imported, ".staging-$id").apply { mkdir(); File(this, "partial").writeText("partial") }
            val p = Properties().apply { setProperty("name", "project"); setProperty("hadOld", "true") }
            File(imported, ".import-$id").outputStream().use { p.store(it, null) }
            check(SafeImporter(root, source, ops).recover().isEmpty()); intact(); clean()
        }
        test("recover_committed_transaction_keeps_new_and_removes_backup") {
            val id = UUID.randomUUID().toString()
            File(imported, ".old-$id").apply { mkdir(); File(this, "old").writeText("old") }
            File(imported, ".staging-$id").mkdir()
            File(imported, ".import-$id").outputStream().use {
                Properties().apply { setProperty("name", "project"); setProperty("hadOld", "true") }.store(it, null)
            }
            check(SafeImporter(root, source, ops).recover().isEmpty()); intact(); clean()
            check(!File(imported, ".old-$id").exists())
        }
        test("recovery_failure_retains_journal_and_reports_unknown") {
            val id = UUID.randomUUID().toString()
            val journal = File(imported, ".import-$id")
            journal.outputStream().use {
                Properties().apply { setProperty("name", "missing"); setProperty("hadOld", "true") }.store(it, null)
            }
            val warnings = SafeImporter(root, source, ops).recover()
            check(warnings.any { it.startsWith("UNKNOWN") } && journal.exists()); intact()
        }
    } finally { root.deleteRecursively() }
    println("BOUNDARY_TESTS $passed/$passed")
}
