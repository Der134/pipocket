package com.pipocket.pipocket

import java.io.File
import java.io.IOException
import java.io.InputStream
import java.util.UUID

class PickedFileLimitException(message: String) : IOException(message)

data class PickedFile(val file: File, val name: String, val mime: String, val image: ByteArray?)
object SafePickedFile {
    const val MAX_FILE_BYTES = 64L * 1024
    const val MAX_IMAGE_BYTES = 6L * 1024 * 1024
    fun copy(dir: File, name: String, mime: String, declaredSize: Long?, maxBytes: Long = MAX_FILE_BYTES, open: () -> InputStream): PickedFile {
        val safe = SafeImporter.safeEntryName(name)
        require(safe.toByteArray(Charsets.UTF_8).size <= 200) { "文件名过长" }
        val image = mime.startsWith("image/")
        val limit = if (image) MAX_IMAGE_BYTES else maxBytes
        val error = if (image) "图片超过 6MB 上限" else "非图片附件超过 ${limit / 1024}KB 上限"
        if (declaredSize != null && declaredSize > limit) throw PickedFileLimitException(error)
        check(dir.isDirectory || dir.mkdirs())
        val root = dir.canonicalFile
        val dest = File(root, "${UUID.randomUUID()}_$safe").canonicalFile
        require(dest.parentFile == root)
        check(dest.createNewFile())
        try {
            open().use { input -> dest.outputStream().use { out ->
                val buffer = ByteArray(8192)
                var total = 0L
                while (true) {
                    val n = input.read(buffer, 0, minOf(buffer.size.toLong(), limit - total + 1).toInt())
                    if (n < 0) break
                    total += n
                    if (total > limit) throw PickedFileLimitException(error)
                    out.write(buffer, 0, n)
                }
            } }
            return PickedFile(dest, safe, mime, if (image) dest.readBytes() else null)
        } catch (error: Exception) { dest.delete(); throw error }
    }
}
