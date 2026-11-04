package com.pipocket.pipocket

import android.database.MatrixCursor
import android.os.CancellationSignal
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract.Document
import android.provider.DocumentsContract.Root
import android.provider.DocumentsProvider
import java.io.FileNotFoundException
import kotlin.concurrent.thread

/** Separate test APK provider, never included in the app APK. */
class ProbeDocumentsProvider : DocumentsProvider() {
    private val modes = listOf("dot", "parent", "duplicate", "slow", "readfail", "oversize", "symlink")
    override fun onCreate() = true
    override fun queryRoots(projection: Array<out String>?): MatrixCursor {
        val cursor = MatrixCursor(projection ?: arrayOf(Root.COLUMN_ROOT_ID, Root.COLUMN_DOCUMENT_ID,
            Root.COLUMN_TITLE, Root.COLUMN_FLAGS, Root.COLUMN_MIME_TYPES))
        for (mode in modes) cursor.newRow().apply {
            add(Root.COLUMN_ROOT_ID, mode); add(Root.COLUMN_DOCUMENT_ID, mode)
            add(Root.COLUMN_TITLE, "probe-3d2-$mode"); add(Root.COLUMN_FLAGS, Root.FLAG_LOCAL_ONLY or Root.FLAG_SUPPORTS_IS_CHILD)
            add(Root.COLUMN_MIME_TYPES, "*/*")
        }
        return cursor
    }
    private fun cursor(projection: Array<out String>?) = MatrixCursor(projection ?: arrayOf(
        Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME, Document.COLUMN_MIME_TYPE,
        Document.COLUMN_FLAGS, Document.COLUMN_SIZE))
    private fun row(c: MatrixCursor, id: String, name: String, dir: Boolean) {
        c.newRow().apply {
            add(Document.COLUMN_DOCUMENT_ID, id); add(Document.COLUMN_DISPLAY_NAME, name)
            add(Document.COLUMN_MIME_TYPE, if (dir) Document.MIME_TYPE_DIR else "text/plain")
            add(Document.COLUMN_FLAGS, 0); add(Document.COLUMN_SIZE, if (dir) 0 else 16)
        }
    }
    override fun queryDocument(documentId: String, projection: Array<out String>?) = cursor(projection).also {
        row(it, documentId, if (documentId in modes) "probe-3d2-$documentId" else "probe.txt", documentId in modes)
    }
    override fun queryChildDocuments(parentDocumentId: String, projection: Array<out String>?, sortOrder: String?) = cursor(projection).also {
        val name = when (parentDocumentId) { "dot" -> "."; "parent" -> ".."; else -> "probe.txt" }
        row(it, "$parentDocumentId/file", name, false)
        if (parentDocumentId == "duplicate") row(it, "$parentDocumentId/other", name, false)
    }
    override fun isChildDocument(parentDocumentId: String, documentId: String) = documentId.startsWith("$parentDocumentId/")
    override fun openDocument(documentId: String, mode: String, signal: CancellationSignal?): ParcelFileDescriptor {
        if (documentId.startsWith("readfail")) throw FileNotFoundException("probe injected read failure")
        val pipe = ParcelFileDescriptor.createReliablePipe()
        thread(name = "probe-provider") {
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(pipe[1]).use { out ->
                    if (documentId.startsWith("slow")) Thread.sleep(3000)
                    if (documentId.startsWith("oversize")) {
                        val chunk = ByteArray(64 * 1024)
                        repeat(8193) { out.write(chunk) }
                    } else out.write("probe source data".toByteArray())
                }
            } catch (e: Exception) { try { pipe[1].closeWithError(e.javaClass.simpleName) } catch (_: Exception) {} }
        }
        return pipe[0]
    }
}
