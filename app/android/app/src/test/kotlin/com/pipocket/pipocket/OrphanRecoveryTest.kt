package com.pipocket.pipocket

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.attribute.BasicFileAttributes
import java.util.Properties
import java.util.UUID

fun main() {
    val root = Files.createTempDirectory("pipocket-orphans-").toFile()
    val ops = ImportFileOps { f ->
        if (!Files.exists(f.toPath(), LinkOption.NOFOLLOW_LINKS)) null else {
            val a = Files.readAttributes(f.toPath(), BasicFileAttributes::class.java, LinkOption.NOFOLLOW_LINKS)
            ImportNode(a.fileKey()?.toString() ?: a.creationTime().toString(), a.isDirectory, a.isSymbolicLink)
        }
    }
    val source = object : ImportSource {
        override fun children(id: String, limit: Int) = emptyList<ImportEntry>()
        override fun open(id: String) = error("No files")
    }
    val importer = SafeImporter(root, source, ops)
    var passed = 0
    fun test(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    val imported = File(root, "imported").apply { mkdir() }
    try {
        test("orphan_staging_explicit_cleanup_allows_next_import") {
            File(imported, ".staging-orphan").mkdir()
            check(runCatching { importer.importTree("root", "project") }.isFailure)
            val item = importer.listRecovery().single()
            importer.resolveRecovery(item.name, item.key, "delete")
            check(importer.importTree("root", "project").directory.isDirectory)
        }
        test("unproven_old_is_preserved_until_user_action") {
            File(imported, ".old-orphan").apply { mkdir(); File(this, "canary").writeText("old") }
            check(importer.recover().isNotEmpty())
            val item = importer.listRecovery().single()
            check(File(imported, item.name).exists())
            importer.resolveRecovery(item.name, item.key, "restore", "restored")
            check(File(imported, "restored/canary").readText() == "old")
        }
        test("failed_journal_is_retained_retryable_and_explicitly_discardable") {
            val id = UUID.randomUUID().toString()
            val journal = File(imported, ".import-$id")
            journal.outputStream().use { Properties().apply {
                setProperty("name", "missing"); setProperty("hadOld", "true")
            }.store(it, null) }
            check(importer.recover().single().contains("UNKNOWN") && journal.exists())
            check(importer.recover().isNotEmpty() && journal.exists())
            val item = importer.listRecovery().single()
            importer.resolveRecovery(item.name, item.key, "delete")
            check(importer.recover().isEmpty())
        }
        test("stale_identity_cannot_delete_replaced_item") {
            File(imported, ".staging-replaced").mkdir()
            val item = importer.listRecovery().single()
            check(runCatching { importer.resolveRecovery(item.name, "different-inode", "delete") }.isFailure)
            check(File(imported, item.name).exists())
            importer.resolveRecovery(item.name, item.key, "delete")
        }
        test("malformed_journal_can_be_explicitly_removed_without_guessing_paths") {
            File(imported, ".import-broken").writeText("broken record")
            check(importer.recover().isNotEmpty())
            val item = importer.listRecovery().single()
            importer.resolveRecovery(item.name, item.key, "delete")
            check(importer.listRecovery().isEmpty())
        }
    } finally { root.deleteRecursively() }
    println("ORPHAN_TESTS $passed/$passed")
}
