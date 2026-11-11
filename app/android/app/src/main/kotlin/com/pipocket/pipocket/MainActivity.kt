package com.pipocket.pipocket

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Base64
import android.util.Log
import android.widget.Toast
import android.system.Os
import android.system.OsConstants
import android.system.ErrnoException
import java.io.IOException
import java.io.FileOutputStream
import java.io.File
import java.security.MessageDigest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * PiPocket 主 Activity：提供四个 MethodChannel 供 Dart 侧调用。
 *
 * 1. pipocket/native — 获取原生路径信息（nativeLibraryDir、CPU 架构）
 *    为什么需要：Android 10+ 禁止 exec 数据目录文件，jniLibs 里的 lib*.so
 *    安装后解压到 nativeLibraryDir，这是唯一允许 exec 自带二进制的位置。
 *
 * 2. pipocket/engine_fg — 控制前台 Service 的启停
 *    为什么需要：HyperOS 3.0 后台策略激进，需要前台 Service 保活引擎进程。
 *
 * 3. pipocket/storage — App 专属外部目录 + 打开浏览器（上架合规版）
 *    为什么不再提供共享存储/「所有文件访问」：引擎是 App 的子进程、做裸文件系统 I/O，
 *    内容 URI 对它无效；而 MANAGE_EXTERNAL_STORAGE 是 Play 的上架阻断项。
 *    现在工作区固定在 App 专属外部目录（`/sdcard/Android/data/<pkg>/files`，无需权限），
 *    系统里的其他目录经 SAF 一次性拷贝导入（见 picker 通道）。
 *
 * 4. pipocket/picker — SAF 选文件 / 选目录导入 / 另存为
 *    为什么复制到私有目录：SAF 授权是 URI 级且可能失效，而引擎做裸文件 I/O；
 *    复制后拿到的真实路径 agent 的 read 工具也能直接读。
 */
class MainActivity : FlutterActivity() {
    private val fgOwner = Any()
    private val nativeChannel = "pipocket/native"
    private val fgChannel = "pipocket/engine_fg"
    private val storageChannel = "pipocket/storage"
    private val pickerChannel = "pipocket/picker"

    private var pendingPickResult: MethodChannel.Result? = null

    /** A8 方案 B（2026-10-10）：SAF 选目录导入的待回执。 */
    private var pendingDirImportResult: MethodChannel.Result? = null

    /** A8 残余（2026-10-10）：导入**进度回推**用的通道引用（同一 `pipocket/picker` 通道，双向使用）。 */
    private var pickerChannelRef: MethodChannel? = null

    /** 上架合规（2026-10-20）：导出文件「另存为」的待回执。 */
    private var pendingSaveResult: MethodChannel.Result? = null
    private var pendingSaveSource: String? = null
    companion object {
        private const val REQ_PICK_FILE = 4101
        private const val REQ_PICK_TREE = 4102
        private const val REQ_SAVE_FILE = 4103
        private const val REQ_NOTIFICATIONS = 4104

        /** 导入文件数上限：防超大目录把线程/磁盘拖死（超出即截断）。 */
        private const val IMPORT_MAX_FILES = 5000

        /** 进度回推节流：每拷贝这么多文件回推一次（避免高频跨线程调用）。 */
        private const val IMPORT_PROGRESS_EVERY = 25
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Channel 1：原生路径信息（已有功能，保持不变）
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, nativeChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> result.success(getNativeLibraryDir())
                    "is64BitArm" -> result.success(android.os.Build.SUPPORTED_ABIS.contains("arm64-v8a"))
                    "hashFile", "chmodFiles" -> {
                        Thread {
                            try {
                                val root = filesDir.parentFile!!.canonicalPath + "/"
                                fun privateFile(path: String): File {
                                    val file = File(path).canonicalFile
                                    require(file.path.startsWith(root)) { "Path outside this app" }
                                    return file
                                }
                                val value: Any = if (call.method == "hashFile") {
                                    val digest = MessageDigest.getInstance("SHA-256")
                                    privateFile(requireNotNull(call.argument<String>("path")))
                                        .inputStream().buffered().use { input ->
                                            val buffer = ByteArray(65536)
                                            while (true) {
                                                val count = input.read(buffer)
                                                if (count < 0) break
                                                digest.update(buffer, 0, count)
                                            }
                                        }
                                    digest.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
                                } else {
                                    val mode = requireNotNull(call.argument<Int>("mode"))
                                    require(mode == 493) { "Unsupported executable mode" }
                                    requireNotNull(call.argument<List<String>>("paths")).forEach {
                                        Os.chmod(privateFile(it).path, mode)
                                    }
                                    true
                                }
                                runOnUiThread { result.success(value) }
                            } catch (e: Exception) {
                                Log.e("PiPocketLinux", "Runtime file operation failed", e)
                                runOnUiThread { result.error("LINUX_FILES", e.toString(), null) }
                            }
                        }.start()
                    }
                    // ISSUE-030：返回键退后台（不销毁 Activity）。
                    // 为什么由 Dart 决定时机：只有 Dart 知道导航栈状态——对话框/二级页
                    // 的返回要先被它们消费，只有根页面无路可退时才调这里。
                    // 为什么不能让 Activity 自己 finish：Activity 销毁会连带销毁
                    // Flutter engine，Dart 会清理自己派生的 pi 子进程（ISSUE-027）。
                    "moveTaskToBack" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        // Channel 2：前台 Service 控制（Phase 11 新增）
        // 引擎启动时拉起前台 Service → 通知栏常驻 → 系统不杀进程
        // 引擎停止时关闭前台 Service → 通知消失 → 恢复正常后台策略
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fgChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startForeground" -> {
                        requestForeground(true, result)
                    }
                    "stopForeground" -> {
                        requestForeground(false, result)
                    }
                    // Play FGS 合规（v1.4.3）：Android 13+ 的常驻通知需要运行时授权，
                    // 否则通知不可见；Dart 侧据此决定是否弹系统权限框。
                    "notificationState" -> {
                        val granted = Build.VERSION.SDK_INT < 33 ||
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                            PackageManager.PERMISSION_GRANTED
                        result.success(
                            mapOf("sdkInt" to Build.VERSION.SDK_INT, "granted" to granted)
                        )
                    }
                    "requestNotificationPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED
                        ) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                REQ_NOTIFICATIONS
                            )
                        }
                        result.success(true)
                    }
                    // ISSUE-050：后台保活——ColorOS 实测切后台约 26 秒杀引擎，
                    // 未加电池白名单时前台 Service 不构成豁免。这两个方法让引擎页
                    // 能显示真实状态并一键拉起系统豁免对话框。
                    "isIgnoringBatteryOptimizations" ->
                        result.success(isIgnoringBatteryOptimizations())
                    "requestIgnoreBatteryOptimizations" ->
                        result.success(requestIgnoreBatteryOptimizations())
                    else -> result.notImplemented()
                }
            }

        // Channel 3：App 专属外部目录 + 打开浏览器（上架合规版：不再申请共享存储权限）
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // App 专属外部目录：`/sdcard/Android/data/<pkg>/files`，无需任何存储权限，
                    // 既做工作区根，也做导入落点（/imported）。
                    "appExternalFilesDir" ->
                        result.success(getExternalFilesDir(null)?.absolutePath ?: "")
                    // ISSUE-080：MCP OAuth「打开浏览器」——系统 ACTION_VIEW 拉起默认浏览器。
                    // 失败返回 false（Dart 侧降级为「已复制链接」提示），不抛异常。
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        result.success(if (url.isNullOrBlank()) false else openInBrowser(url))
                    }
                    else -> result.notImplemented()
                }
            }

        // Channel 4：SAF 选文件（ISSUE-028 附件）
        // 不引入 file_picker 插件，保持"自写 MethodChannel"的项目风格。
        // A8 残余（2026-10-10）：同一通道**双向使用** —— 导入进度由原生 `invokeMethod("importProgress", n)` 回推。
        val picker = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pickerChannel)
        pickerChannelRef = picker
        picker
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listImportRecovery", "resolveImportRecovery", "retryImportRecovery" -> {
                        Thread {
                            try {
                                val importer = recoveryImporter()
                                val response: Any = when (call.method) {
                                    "listImportRecovery" -> importer.listRecovery().map {
                                        mapOf("name" to it.name, "kind" to it.kind, "key" to it.key)
                                    }
                                    "retryImportRecovery" -> importer.recover()
                                    else -> {
                                        importer.resolveRecovery(requireNotNull(call.argument<String>("name")),
                                            requireNotNull(call.argument<String>("key")),
                                            requireNotNull(call.argument<String>("action")), call.argument<String>("target"))
                                        true
                                    }
                                }
                                runOnUiThread { result.success(response) }
                            } catch (_: Exception) {
                                runOnUiThread { result.error("RECOVERY_UNKNOWN", "恢复或清理未完成，现场已保留，请刷新后重试（UNKNOWN）", null) }
                            }
                        }.start()
                    }
                    "pickFile" -> {
                        pendingPickResult = result
                        try {
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "*/*"
                            }
                            startActivityForResult(intent, REQ_PICK_FILE)
                        } catch (e: Exception) {
                            pendingPickResult = null
                            result.success(null) // 无法拉起选择器（极少数 ROM）≠ 报错
                        }
                    }
                    // A8 方案 B（2026-10-10）：**SAF 选目录 → 递归拷贝进 App 专属工作区**。
                    // 为什么不是「直接拿 SAF 授权当工作区」：引擎是 App 的子进程、做裸文件系统 I/O，
                    // SAF 的内容 URI 对 open()/spawn 无效（dir_picker.dart:3-11）⇒ 只能把内容**拷成真实路径**。
                    // 好处：用户**不必授「所有文件访问」**（本方法只读 content URI、只写 App 专属外部目录）。
                    "pickDirectoryAndImport" -> {
                        pendingDirImportResult = result
                        try {
                            // 2026-10-10 实验结论（已回退）：曾试 `EXTRA_INITIAL_URI`（root URI 与文档 URI `primary:`
                            // 都试过）想让选择器"起点确定"，但本机 MIUI 的 DocumentsUI **不理会该 extra** ——
                            // 两种情况都停在同一处（根层级、按钮显示「无法使用此文件夹」）⇒ 无效果、无法验证，
                            // 按"只留能追溯的改动"原则**回退**，不留投机代码。详见证据 §29 / LESSONS L55。
                            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            }
                            startActivityForResult(intent, REQ_PICK_TREE)
                        } catch (e: Exception) {
                            pendingDirImportResult = null
                            result.success(null)
                        }
                    }
                    // 上架合规（2026-10-20）：导出文件「另存为」。
                    // 为什么需要：工作区/导出都在 App 专属目录，Android 11+ 文件管理器不易直达；
                    // 用 ACTION_CREATE_DOCUMENT 让用户选一个可访问的位置，原生把源文件拷过去。
                    "saveFile" -> {
                        val source = call.argument<String>("sourcePath")
                        val name = call.argument<String>("suggestedName")
                        val mime = call.argument<String>("mime") ?: "application/octet-stream"
                        if (source.isNullOrBlank() || !File(source).isFile) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        pendingSaveResult = result
                        pendingSaveSource = source
                        try {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = mime
                                putExtra(Intent.EXTRA_TITLE,
                                    name?.ifBlank { File(source).name } ?: File(source).name)
                            }
                            startActivityForResult(intent, REQ_SAVE_FILE)
                        } catch (e: Exception) {
                            pendingSaveResult = null
                            pendingSaveSource = null
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestForeground(start: Boolean, result: MethodChannel.Result) {
        val completion: FgsCompletion = EngineForegroundService.completions
        val request = completion.begin(fgOwner, start) { error ->
            try {
                if (error == null) result.success(true) else result.error("FGS_UNKNOWN", error, null)
            } catch (_: RuntimeException) { Log.w("PiPocketFGS", "UNKNOWN: result consumer detached") }
        }
        try {
            if (start) EngineForegroundService.start(this, request) else EngineForegroundService.stop(this, request)
        } catch (error: Exception) {
            EngineForegroundService.completions.complete(request,
                "UNKNOWN：服务请求未完成（${error.javaClass.simpleName}）")
        }
    }

    override fun onDestroy() {
        EngineForegroundService.completions.detach(fgOwner)
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        // 上架合规：导出文件「另存为」（后台线程拷贝，失败返回 false 由 Dart 提示）
        if (requestCode == REQ_SAVE_FILE) {
            val cb = pendingSaveResult
            val source = pendingSaveSource
            pendingSaveResult = null
            pendingSaveSource = null
            if (cb == null) return
            val uri = if (resultCode == RESULT_OK) data?.data else null
            if (uri == null || source == null) {
                cb.success(false) // 用户取消
                return
            }
            Thread {
                val ok = try {
                    contentResolver.openOutputStream(uri)?.use { out ->
                        File(source).inputStream().use { it.copyTo(out) }
                        true
                    } ?: false
                } catch (_: Exception) {
                    false
                }
                runOnUiThread { cb.success(ok) }
            }.start()
            return
        }
        // A8 方案 B：SAF 目录导入（后台线程拷贝，避免大目录卡 UI）
        if (requestCode == REQ_PICK_TREE) {
            val cb = pendingDirImportResult
            pendingDirImportResult = null
            if (cb == null) return
            val uri = if (resultCode == RESULT_OK) data?.data else null
            if (uri == null) {
                cb.success(null) // 用户取消
                return
            }
            Thread {
                try {
                    val dest = importTreeToAppDir(uri)
                    runOnUiThread { cb.success(dest) }
                } catch (e: Exception) {
                    val stats = (e as? ImportFailure)?.stats
                    runOnUiThread { cb.error("IMPORT_FAILED", (e as? ImportFailure)?.message ?: "导入失败，旧副本状态未确认（UNKNOWN）",
                        stats?.let { mapOf("copiedFiles" to it.copiedFiles, "copiedBytes" to it.copiedBytes,
                            "failedFiles" to it.failedFiles, "limitHit" to it.limitHit, "depth" to it.depth,
                            "oldCopyState" to (e as ImportFailure).oldCopyState,
                            "cleanupWarnings" to e.cleanupWarnings) }) }
                }
            }.start()
            return
        }
        if (requestCode != REQ_PICK_FILE) return
        val cb = pendingPickResult
        pendingPickResult = null
        if (cb == null) return
        val uri = if (resultCode == RESULT_OK) data?.data else null
        if (uri == null) {
            cb.success(null) // 用户取消：null 而不是报错
            return
        }
        Thread {
            try {
                val name = queryDisplayName(uri) ?: "file"
                val mime = contentResolver.getType(uri) ?: ""
                val size = contentResolver.query(uri, arrayOf(OpenableColumns.SIZE), null, null, null)?.use { c ->
                    if (c.moveToFirst() && !c.isNull(0)) c.getLong(0) else null
                }
                val picked = SafePickedFile.copy(File(filesDir, "uploads"), name, mime, size) {
                    contentResolver.openInputStream(uri) ?: throw IOException("无法读取文件")
                }
                val response = mutableMapOf<String, Any>("name" to picked.name,
                    "path" to picked.file.absolutePath, "mime" to picked.mime, "size" to picked.file.length())
                if (picked.image != null) response["base64"] = Base64.encodeToString(picked.image, Base64.NO_WRAP)
                runOnUiThread { cb.success(response) }
            } catch (e: Exception) {
                val message = when (e) {
                    is PickedFileLimitException -> e.message
                    is IllegalArgumentException -> "文件名无效或过长"
                    else -> "读取文件失败，请重试"
                }
                runOnUiThread { cb.error(if (e is PickedFileLimitException) "PICK_TOO_LARGE" else "PICK_FAILED", message, null) }
            }
        }.start()
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && c.moveToFirst()) c.getString(idx) else null
            }
        } catch (_: Exception) {
            null
        }
    }

    // ── A8 方案 B（2026-10-10）：SAF 选目录 → 递归拷贝进 App 专属工作区 ──────────────
    //
    // 为什么不直接把 SAF 授权当工作区：引擎是 App 的**子进程**、做裸文件系统 I/O，
    // 内容 URI 对 open()/spawn 无效（`lib/dir_picker.dart:3-11`）⇒ 只能拷贝成**真实路径**。
    // 为什么用 `DocumentsContract` 而不是 `DocumentFile`：后者要额外 androidx 依赖，
    // 本项目风格是「自写 MethodChannel、不加依赖」。
    // 权限边界：读内容 URI（SAF 授权）+ 写 App 专属外部目录 ⇒ **不需要「所有文件访问」**。

    private fun importTreeToAppDir(treeUri: Uri): String {
        contentResolver.takePersistableUriPermission(treeUri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val rootId = DocumentsContract.getTreeDocumentId(treeUri)
        val rootUri = DocumentsContract.buildDocumentUriUsingTree(treeUri, rootId)
        val name = queryDisplayName(rootUri) ?: throw IOException("无法读取目录名称")
        return copyTree(treeUri, rootId, name).directory.absolutePath
    }

    private fun copyTree(treeUri: Uri, rootId: String, name: String): ImportResult {
        val source = object : ImportSource {
            override fun children(id: String, limit: Int): List<ImportEntry> {
                val uri = DocumentsContract.buildChildDocumentsUriUsingTree(treeUri, id)
                val columns = arrayOf(DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                    DocumentsContract.Document.COLUMN_DISPLAY_NAME, DocumentsContract.Document.COLUMN_MIME_TYPE)
                return contentResolver.query(uri, columns, null, null, null)?.use { c ->
                    val result = mutableListOf<ImportEntry>()
                    while (result.size < limit && c.moveToNext()) {
                        result.add(ImportEntry(c.getString(0) ?: throw IOException("缺少文件标识"),
                            c.getString(1) ?: throw IOException("缺少文件名称"),
                            c.getString(2) == DocumentsContract.Document.MIME_TYPE_DIR))
                    }
                    result
                } ?: throw IOException("无法枚举目录")
            }
            override fun open(id: String) = contentResolver.openInputStream(
                DocumentsContract.buildDocumentUriUsingTree(treeUri, id)) ?: throw IOException("无法读取文件")
        }
        val ops = importFileOps()
        val base = (getExternalFilesDir(null) ?: filesDir).canonicalFile
        val importer = SafeImporter(base, source, ops,
            maxFiles = IMPORT_MAX_FILES, warning = { Log.w("PiPocketImport", it) }, progress = { done ->
                if (done % IMPORT_PROGRESS_EVERY == 0) runOnUiThread {
                    pickerChannelRef?.invokeMethod("importProgress", mapOf("copied" to done))
                }
            })
        val result = importer.importTree(rootId, name)
        check(result.directory.parentFile == File(base, "imported").canonicalFile)
        if (result.cleanupWarnings.isNotEmpty()) runOnUiThread {
            Toast.makeText(this, "导入已完成，旧备份或临时文件清理未完成（UNKNOWN）", Toast.LENGTH_LONG).show()
        }
        return result
    }

    private fun importFileOps() = object : ImportFileOps({ file ->
            try {
                val stat = Os.lstat(file.path)
                ImportNode("${stat.st_dev}:${stat.st_ino}", OsConstants.S_ISDIR(stat.st_mode),
                    OsConstants.S_ISLNK(stat.st_mode))
            } catch (e: ErrnoException) {
                if (e.errno == OsConstants.ENOENT) null else throw e
            }
        }) {
            override fun openNew(file: File) = FileOutputStream(Os.open(file.path,
                OsConstants.O_WRONLY or OsConstants.O_CREAT or OsConstants.O_EXCL or OsConstants.O_NOFOLLOW, 0x180))
        }
    private fun recoveryImporter(): SafeImporter = SafeImporter(getExternalFilesDir(null) ?: filesDir,
        object : ImportSource {
            override fun children(id: String, limit: Int) = emptyList<ImportEntry>()
            override fun open(id: String): java.io.InputStream = throw IOException("恢复流程不读取 SAF")
        }, importFileOps(), warning = { Log.w("PiPocketImport", it) })

    /** ISSUE-080：MCP OAuth「打开浏览器」——系统 ACTION_VIEW；拉不起返回 false（Dart 侧降级为复制链接）。 */
    private fun openInBrowser(url: String): Boolean {
        return try {
            startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(url))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (e: Exception) {
            false
        }
    }

    private fun getNativeLibraryDir(): String {
        return (applicationContext as Context).applicationInfo.nativeLibraryDir
    }

    /** ISSUE-050：是否已豁免电池优化（未豁免时 ColorOS 会快速杀掉后台进程）。 */
    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    /**
     * 打开系统「电池优化」列表页，由用户手动把本 App 设为不限制。
     *
     * 上架合规（2026-10-20）：不再使用 ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS ——
     * 它要求声明 REQUEST_IGNORE_BATTERY_OPTIMIZATIONS，属 Play 高风险权限。
     * 列表页不需要任何权限，保活能力（前台 Service）不受影响。
     */
    private fun requestIgnoreBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        return try {
            startActivity(
                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            )
            true
        } catch (e: Exception) {
            false
        }
    }
}
