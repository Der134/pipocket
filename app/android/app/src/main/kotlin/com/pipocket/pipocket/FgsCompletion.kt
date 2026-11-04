package com.pipocket.pipocket

// Process-local completion registry. The platform adapter supplies the main-thread clock.
class FgsCompletion(private val schedule: (Long, () -> Unit) -> (() -> Unit)) {
    private data class Pending(val owner: Any, val start: Boolean,
        val done: (String?) -> Unit, var cancel: (() -> Unit)? = null)
    private var sequence = 0L
    private val pending = linkedMapOf<Long, Pending>()
    private val starting = mutableSetOf<Long>()
    @Synchronized fun begin(owner: Any, start: Boolean, done: (String?) -> Unit): Long {
        val id = ++sequence
        val request = Pending(owner, start, done)
        pending[id] = request
        if (start) starting.add(id)
        val cancel = schedule(2000) { finish(id, "UNKNOWN：前台服务完成确认超时") }
        if (pending[id] === request) request.cancel = cancel else cancel()
        return id
    }
    @Synchronized fun complete(id: Long, error: String? = null) {
        starting.remove(id)
        finish(id, error)
    }
    @Synchronized private fun finish(id: Long, error: String?) {
        val request = pending.remove(id) ?: return
        request.cancel?.invoke()
        request.done(error)
    }
    @Synchronized fun hasStarting(): Boolean = starting.isNotEmpty()
    @Synchronized fun destroyed() {
        for ((id, request) in pending.toMap()) {
            finish(id, if (request.start) "UNKNOWN：服务已销毁，启动未确认" else null)
        }
    }
    @Synchronized fun detach(owner: Any) {
        for ((id, request) in pending.toMap()) {
            if (request.owner === owner) finish(id, "UNKNOWN：Activity 已销毁")
        }
    }
}
