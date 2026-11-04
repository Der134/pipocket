package com.pipocket.pipocket

import java.io.File
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.Properties
import java.io.FileOutputStream

data class ImportEntry(val id: String, val name: String, val directory: Boolean)
interface ImportSource {
    fun children(id: String, limit: Int): List<ImportEntry>
    fun open(id: String): InputStream
}
data class ImportNode(val key: String, val directory: Boolean, val link: Boolean)
open class ImportFileOps(val node: (File) -> ImportNode?) {
    open fun delete(file: File): Boolean = file.delete()
    open fun rename(from: File, to: File): Boolean = from.renameTo(to)
    open fun openNew(file: File): OutputStream {
        check(file.createNewFile())
        return file.outputStream()
    }
}
data class ImportStats(var copiedFiles: Int = 0, var copiedBytes: Long = 0,
    var failedFiles: Int = 0, var limitHit: Boolean = false, var depth: Int = 0, var entries: Int = 0)
data class ImportResult(val directory: File, val stats: ImportStats, val cleanupWarnings: List<String> = emptyList())
data class ImportRecoveryItem(val name: String, val kind: String, val key: String)
class ImportFailure(val stats: ImportStats, cause: Exception, val oldCopyState: String = "UNKNOWN",
    val cleanupWarnings: MutableList<String> = mutableListOf()) : IOException(when (oldCopyState) {
        "PRESERVED" -> "导入失败，旧副本已保留"
        "BACKUP_RETAINED" -> "导入失败，旧副本保存在恢复目录，尚未恢复"
        "NONE" -> "导入失败，原目标不存在"
        else -> "导入失败，旧副本状态未确认（UNKNOWN）"
    }, cause)

class SafeImporter(base: File, private val source: ImportSource,
    private val ops: ImportFileOps, private val maxFiles: Int = 5000,
    private val maxDepth: Int = 64, private val maxTotalBytes: Long = 512L * 1024 * 1024,
    private val maxEntries: Int = 20000, private val progress: (Int) -> Unit = {},
    private val warning: (String) -> Unit = { System.err.println(it) }) {
    companion object {
        fun safeEntryName(name: String): String {
            require(name.isNotEmpty() && name != "." && name != ".." &&
                name.none { it == '/' || it == '\\' || it == ':' || it.isISOControl() } &&
                name.toByteArray(Charsets.UTF_8).size <= 240) { "无效或过长的文件名" }
            return name
        }
    }
    private val base = base.canonicalFile
    private val guards = mutableMapOf<File, ImportNode>()
    private fun directory(file: File) {
        val actual = ops.node(file)
        require(actual != null && actual.directory && !actual.link) { "目录不存在或为符号链接" }
        val expected = guards.putIfAbsent(file, actual)
        require(expected == null || expected == actual) { "导入目录已被替换" }
    }
    private fun child(parent: File, name: String): File {
        directory(parent)
        val raw = File(parent, safeEntryName(name))
        require(ops.node(raw)?.link != true) { "拒绝符号链接" }
        val canonical = raw.canonicalFile
        require(canonical.path.startsWith(parent.canonicalPath + File.separator) &&
            canonical.parentFile == parent.canonicalFile) { "目标超出父目录" }
        return canonical
    }
    private fun makeDirectory(parent: File, name: String): File {
        val file = child(parent, name)
        check(file.mkdir()) { "无法创建独占目录" }
        directory(file)
        return file
    }
    private fun removeTree(file: File) {
        val parent = requireNotNull(file.parentFile)
        val checked = child(parent, file.name)
        val node = ops.node(checked) ?: return
        require(!node.link)
        if (node.directory) {
            directory(checked)
            for (entry in checked.listFiles() ?: throw IOException("无法枚举清理目录")) removeTree(entry)
            directory(checked)
        }
        check(ops.delete(checked)) { "无法清理临时导入目录" }
        guards.remove(checked)
    }
    private fun validateTree(file: File) {
        val checked = child(requireNotNull(file.parentFile), file.name)
        if (ops.node(checked)?.directory == true) {
            directory(checked)
            for (entry in checked.listFiles() ?: throw IOException("无法枚举旧目录")) validateTree(entry)
        }
    }
    private fun cleanup(file: File, warnings: MutableList<String>): Boolean = try {
        removeTree(file); true
    } catch (error: Exception) {
        val text = "UNKNOWN：导入清理未完成（${file.name}，${error.javaClass.simpleName}）"
        warnings.add(text); warning(text); false
    }
    fun listRecovery(): List<ImportRecoveryItem> = synchronized(SafeImporter::class.java) {
        guards.clear(); directory(base)
        val root = child(base, "imported")
        if (ops.node(root) == null) return@synchronized emptyList()
        directory(root)
        (root.listFiles() ?: throw IOException("无法枚举恢复目录")).mapNotNull { file ->
            val kind = when {
                file.name.startsWith(".staging-") -> "staging"
                file.name.startsWith(".old-") -> "old"
                file.name.startsWith(".import-") -> "journal"
                else -> return@mapNotNull null
            }
            val node = ops.node(file) ?: return@mapNotNull null
            ImportRecoveryItem(file.name, kind, node.key)
        }
    }
    // Only called after an explicit user confirmation; identity prevents stale dialog actions.
    fun resolveRecovery(name: String, key: String, action: String, target: String? = null) =
        synchronized(SafeImporter::class.java) {
            guards.clear(); directory(base)
            val root = child(base, "imported")
            directory(root)
            val item = listRecovery().singleOrNull { it.name == name && it.key == key }
                ?: throw IOException("恢复项目已变化，请刷新后重试")
            val file = child(root, item.name)
            if (action == "restore") {
                require(item.kind == "old")
                val destName = safeEntryName(requireNotNull(target))
                require(listOf(".import-", ".staging-", ".old-").none { destName.startsWith(it) })
                val dest = child(root, destName)
                check(ops.node(dest) == null) { "目标已存在，不会覆盖" }
                validateTree(file)
                check(ops.rename(file, dest)) { "恢复失败，备份已保留" }
            } else {
                require(action == "delete")
                if (item.kind == "journal") {
                    val id = name.removePrefix(".import-")
                    if (runCatching { UUID.fromString(id).toString() == id }.getOrDefault(false)) {
                        removeTree(child(root, ".staging-$id"))
                        removeTree(child(root, ".old-$id"))
                    }
                }
                removeTree(file)
            }
        }
    fun recover(): List<String> = synchronized(SafeImporter::class.java) {
        guards.clear()
        directory(base)
        val root = child(base, "imported")
        if (ops.node(root) == null) return@synchronized emptyList()
        directory(root)
        val warnings = mutableListOf<String>()
        val files = root.listFiles() ?: throw IOException("无法枚举恢复目录")
        for (entry in files.filter { it.name.startsWith(".import-") }) {
            try {
                val journal = child(root, entry.name)
                require(ops.node(journal)?.directory == false && journal.length() <= 4096)
                val id = journal.name.removePrefix(".import-")
                require(UUID.fromString(id).toString() == id)
                val state = Properties().apply { journal.inputStream().use { load(it) } }
                val name = safeEntryName(state.getProperty("name") ?: throw IOException("缺少恢复目标"))
                val hadOld = state.getProperty("hadOld")
                require(hadOld == "true" || hadOld == "false")
                val dest = child(root, name)
                val old = child(root, ".old-$id")
                val stage = child(root, ".staging-$id")
                if (ops.node(dest) == null && ops.node(old) != null) {
                    validateTree(old)
                    check(ops.rename(old, dest)) { "旧副本恢复失败" }
                } else if (ops.node(dest) == null && hadOld == "true") {
                    throw IOException("旧副本位置无法确认")
                }
                if (ops.node(dest) != null) { directory(dest); validateTree(dest) }
                val oldClean = cleanup(old, warnings)
                val stageClean = cleanup(stage, warnings)
                if (oldClean && stageClean) check(ops.delete(journal))
            } catch (error: Exception) {
                val text = "UNKNOWN：导入恢复未完成（${entry.name}，${error.javaClass.simpleName}）"
                warnings.add(text); warning(text)
            }
        }
        for (entry in root.listFiles() ?: throw IOException("无法枚举恢复目录")) {
            if (entry.name.startsWith(".staging-") &&
                ops.node(File(root, ".import-${entry.name.removePrefix(".staging-")}")) == null) {
                val text = "UNKNOWN：临时目录无 journal，归属未确认，已保留（${entry.name}）"
                warnings.add(text); warning(text)
            }
            if (entry.name.startsWith(".old-") &&
                ops.node(File(root, ".import-${entry.name.removePrefix(".old-")}")) == null) {
                val text = "UNKNOWN：旧备份无 journal，已保留（${entry.name}）"
                warnings.add(text); warning(text)
            }
        }
        warnings
    }
    fun importTree(id: String, rawName: String): ImportResult = synchronized(SafeImporter::class.java) {
        val stats = ImportStats()
        val warnings = mutableListOf<String>()
        var staging: File? = null
        var backup: File? = null
        var journal: File? = null
        var installed = false
        var oldCopyState = "UNKNOWN"
        var originalTarget: File? = null
        var originalNode: ImportNode? = null
        try {
            val name = safeEntryName(rawName)
            require(listOf(".import-", ".staging-", ".old-").none { name.startsWith(it) }) { "目录名称为恢复流程保留" }
            warnings.addAll(recover())
            check(warnings.isEmpty()) { "请先处理未完成的导入恢复" }
            guards.clear()
            directory(base)
            val root = child(base, "imported")
            if (ops.node(root) == null) check(root.mkdir())
            directory(root)
            val dest = child(root, name)
            val oldNode = ops.node(dest)
            originalTarget = dest; originalNode = oldNode
            oldCopyState = if (oldNode == null) "NONE" else "PRESERVED"
            require(oldNode == null || oldNode.directory) { "目标不是目录" }
            if (oldNode != null) validateTree(dest)
            val transaction = UUID.randomUUID().toString()
            journal = child(root, ".import-$transaction")
            ops.openNew(journal).use { out ->
                Properties().apply { setProperty("name", name); setProperty("hadOld", "${oldNode != null}") }.store(out, null)
                out.flush()
                if (out is FileOutputStream) out.fd.sync()
            }
            staging = makeDirectory(root, ".staging-$transaction")
            copyTree(id, staging, stats, 0)
            directory(root); directory(staging)
            require(ops.node(child(root, name)) == oldNode) { "旧目标已被替换" }
            if (oldNode != null) {
                val old = child(root, ".old-$transaction")
                check(ops.node(old) == null && ops.rename(dest, old)) { "无法保存旧副本" }
                backup = old; oldCopyState = "BACKUP_RETAINED"
            }
            try {
                check(ops.node(child(root, name)) == null && ops.rename(staging, dest)) { "无法提交导入" }
                installed = true
            } catch (error: Exception) {
                if (backup != null) {
                    check(ops.node(child(root, name)) == null && ops.rename(backup, dest)) { "恢复失败，旧副本仍在恢复目录" }
                    backup = null; oldCopyState = "PRESERVED"
                }
                throw error
            }
            if (backup == null || cleanup(backup, warnings)) cleanup(journal, warnings)
            ImportResult(dest, stats, warnings)
        } catch (error: Exception) {
            if (oldCopyState == "PRESERVED" &&
                runCatching { ops.node(requireNotNull(originalTarget)) == originalNode }.getOrDefault(false) == false) {
                oldCopyState = "UNKNOWN"
            }
            throw ImportFailure(stats, error, oldCopyState, warnings)
        } finally {
            if (!installed) {
                val clean = staging == null || cleanup(staging, warnings)
                if (clean && backup == null && journal != null) cleanup(journal, warnings)
            }
        }
    }
    private fun copyTree(id: String, dest: File, stats: ImportStats, depth: Int) {
        stats.depth = maxOf(stats.depth, depth)
        if (depth > maxDepth) { stats.limitHit = true; throw IOException("目录过深") }
        directory(dest)
        val used = mutableSetOf<String>()
        val children = source.children(id, maxEntries - stats.entries + 1)
        if (children.size > maxEntries - stats.entries + 1) { stats.limitHit = true; throw IOException("目录枚举超限") }
        for (entry in children) {
            if (stats.entries >= maxEntries) { stats.limitHit = true; throw IOException("目录条目超限") }
            stats.entries++
            val base = safeEntryName(entry.name)
            var name = base
            var n = 2
            while (!used.add(name)) {
                val suffix = " ($n)"; n++
                var stem = base
                while ((stem + suffix).toByteArray(Charsets.UTF_8).size > 240) {
                    stem = stem.substring(0, stem.offsetByCodePoints(stem.length, -1))
                }
                name = stem + suffix
            }
            val target = child(dest, name)
            check(ops.node(target) == null) { "子目标已经存在" }
            if (entry.directory) {
                check(target.mkdir()); directory(target)
                copyTree(entry.id, target, stats, depth + 1)
            } else {
                if (stats.copiedFiles >= maxFiles) { stats.limitHit = true; throw IOException("文件数超限") }
                try {
                    source.open(entry.id).use { input ->
                        require(child(dest, name) == target)
                        ops.openNew(target).use { out ->
                            val buffer = ByteArray(8192)
                            while (true) {
                                val count = input.read(buffer, 0, minOf(buffer.size.toLong(), maxTotalBytes - stats.copiedBytes + 1).toInt())
                                if (count < 0) break
                                if (count.toLong() > maxTotalBytes - stats.copiedBytes) {
                                    stats.limitHit = true; throw IOException("导入总字节超过上限")
                                }
                                out.write(buffer, 0, count)
                                stats.copiedBytes += count
                            }
                        }
                    }
                    directory(dest)
                    require(ops.node(target)?.link == false) { "目标被替换" }
                    stats.copiedFiles++
                    progress(stats.copiedFiles)
                } catch (error: Exception) { stats.failedFiles++; throw error }
            }
        }
    }
}
