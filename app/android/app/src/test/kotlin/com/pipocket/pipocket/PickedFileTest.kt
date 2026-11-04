package com.pipocket.pipocket

import java.io.IOException
import java.io.InputStream
import java.nio.file.Files

fun main() {
    val dir = Files.createTempDirectory("pipocket-picker-test-").toFile()
    var passed = 0
    fun test(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    try {
        test("large_text_is_bounded_and_reports_file_limit") {
            var read = 0
            val input = object : InputStream() { override fun read(): Int { read++; return 65 } }
            val error = runCatching { SafePickedFile.copy(dir, "large.txt", "text/plain", null) { input } }.exceptionOrNull()
            check(error is PickedFileLimitException && error.message!!.contains("64KB"))
            check(read <= 64 * 1024 + 1)
            check(dir.listFiles()!!.isEmpty())
        }
        test("declared_large_image_does_not_open_stream") {
            var opened = false
            check(runCatching { SafePickedFile.copy(dir, "large.png", "image/png", 7 * 1024 * 1024L) {
                opened = true; byteArrayOf().inputStream()
            } }.isFailure)
            check(!opened && dir.listFiles()!!.isEmpty())
        }
        test("unknown_size_image_is_bounded_and_partial_removed") {
            var count = 0L
            val input = object : InputStream() {
                override fun read() = if (count++ <= 7 * 1024 * 1024L) 0 else -1
            }
            check(runCatching { SafePickedFile.copy(dir, "unknown.png", "image/png", null) { input } }.isFailure)
            check(count < 7 * 1024 * 1024L && dir.listFiles()!!.isEmpty())
        }
        test("read_failure_removes_partial_file") {
            val input = object : InputStream() { override fun read(): Int = throw IOException("controlled") }
            check(runCatching { SafePickedFile.copy(dir, "failure.txt", "text/plain", null) { input } }.isFailure)
            check(dir.listFiles()!!.isEmpty())
        }
        test("slow_stream_copy_preserves_content") {
            val input = object : InputStream() {
                var i = 0
                override fun read(): Int { Thread.sleep(1); return if (i++ < 12) 65 else -1 }
            }
            val result = SafePickedFile.copy(dir, "slow.txt", "text/plain", null) { input }
            check(result.file.readText() == "A".repeat(12)); result.file.delete()
        }
        test("small_image_returns_exact_bytes") {
            val bytes = byteArrayOf(1, 2, 3)
            val result = SafePickedFile.copy(dir, "小图.png", "image/png", 3) { bytes.inputStream() }
            check(result.image!!.contentEquals(bytes)); result.file.delete()
        }
    } finally { dir.deleteRecursively() }
    println("PICKER_TESTS $passed/$passed")
}
