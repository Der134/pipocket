package com.pipocket.pipocket

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.attribute.BasicFileAttributes

// No JUnit dependency: executable assertions in the existing JVM test source set.
fun main() {
    var passed = 0
    fun test(name: String, body: () -> Unit) {
        body(); passed++; println("PASS $name")
    }
    fun rejected(body: () -> Unit) {
        check(runCatching(body).isFailure) { "Expected rejection" }
    }
    test("safe_entry_names") {
        listOf("", ".", "..", "../x", "a/b", "a\\b", "a:b", "a\u0000b", "a\nb", "x".repeat(241))
            .forEach { rejected { SafeImporter.safeEntryName(it) } }
        check(SafeImporter.safeEntryName("中文-é-😀") == "中文-é-😀")
    }
    val root = Files.createTempDirectory("pipocket-import-test-").toFile()
    try {
        val source = object : ImportSource {
            var entries = listOf(ImportEntry("a", "same.txt", false), ImportEntry("b", "same.txt", false))
            var failRead = false
            override fun children(id: String, limit: Int) = entries.take(limit)
            override fun open(id: String): java.io.InputStream {
                if (failRead) throw java.io.IOException("controlled read failure")
                return id.byteInputStream()
            }
        }
        val identity: (File) -> ImportNode? = { f ->
            if (!Files.exists(f.toPath(), LinkOption.NOFOLLOW_LINKS)) null else {
                val a = Files.readAttributes(f.toPath(), BasicFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
                ImportNode(a.fileKey()?.toString() ?: a.creationTime().toString(), a.isDirectory, a.isSymbolicLink)
            }
        }
        var failRename = false
        val ops = object : ImportFileOps(identity) {
            override fun rename(from: File, to: File): Boolean {
                if (failRename && from.name.startsWith(".staging-")) return false
                return super.rename(from, to)
            }
        }
        val importer = SafeImporter(root, source, ops)
        fun noStaging() = check(File(root, "imported").listFiles()!!.none { it.name.startsWith(".staging-") })
        test("duplicate_names_do_not_overwrite") {
            val result = importer.importTree("root", "project")
            check(result.stats.copiedFiles == 2 && result.stats.copiedBytes == 2L)
            check(result.directory.listFiles()!!.map { it.readText() }.toSet() == setOf("a", "b"))
        }
        val old = File(root, "imported/project")
        fun oldHash() = old.listFiles()!!.sortedBy { it.name }.map {
            it.name to java.security.MessageDigest.getInstance("SHA-256").digest(it.readBytes()).toList()
        }
        val baseline = oldHash()
        test("invalid_root_preserves_old") {
            rejected { importer.importTree("root", "..") }; check(oldHash() == baseline); noStaging()
        }
        test("read_failure_preserves_old") {
            source.failRead = true
            rejected { importer.importTree("root", "project") }
            source.failRead = false; check(oldHash() == baseline); noStaging()
        }
        test("file_limit_preserves_old") {
            rejected { SafeImporter(root, source, ops, maxFiles = 1).importTree("root", "project") }
            check(oldHash() == baseline); noStaging()
        }
        test("depth_limit_preserves_old") {
            val before = source.entries; source.entries = listOf(ImportEntry("dir", "nested", true))
            rejected { SafeImporter(root, source, ops, maxDepth = 2).importTree("root", "project") }
            source.entries = before; check(oldHash() == baseline); noStaging()
        }
        test("rename_failure_restores_old") {
            failRename = true; rejected { importer.importTree("root", "project") }; failRename = false
            check(oldHash() == baseline); noStaging()
        }
        test("invalid_child_preserves_old") {
            val before = source.entries; source.entries = listOf(ImportEntry("bad", "../escape", false))
            rejected { importer.importTree("root", "project") }
            source.entries = before; check(oldHash() == baseline); noStaging()
        }
        test("successful_replace_removes_backup") {
            importer.importTree("root", "project"); noStaging()
            check(File(root, "imported").listFiles()!!.none { it.name.startsWith(".old-") })
        }
        test("symlink_metadata_is_rejected") {
            val link = File(root, "imported/link")
            val links = ImportFileOps { f -> if (f == link) ImportNode("link", true, true) else identity(f) }
            rejected { SafeImporter(root, source, links).importTree("root", "link") }
            check(oldHash() == baseline); noStaging()
        }
        test("directory_replacement_metadata_is_rejected_before_commit") {
            var replaced = false
            val changes = ImportFileOps { f -> identity(f)?.let {
                if (replaced && f == old) it.copy(key = "replacement") else it
            } }
            rejected { SafeImporter(root, source, changes, progress = { replaced = true })
                .importTree("root", "project") }
            check(oldHash() == baseline); noStaging()
        }
        test("backup_cleanup_failure_is_success") {
            val broken = ImportFileOps { f ->
                if (f.name.startsWith(".old-") && f.exists()) throw java.io.IOException("cleanup failure")
                identity(f)
            }
            val result = SafeImporter(root, source, broken).importTree("root", "project")
            check(result.directory == old)
            check(result.cleanupWarnings.isNotEmpty())
        }
    } finally { root.deleteRecursively() }
    println("IMPORT_TESTS $passed/$passed")
}
