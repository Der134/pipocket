package com.pipocket.pipocket

fun main() {
    val timers = mutableListOf<() -> Unit>()
    val gate = FgsCompletion { delay, action ->
        check(delay == 2000L)
        var live = true
        timers.add { if (live) action() }
        val cancel: () -> Unit = { live = false }; cancel
    }
    var passed = 0
    fun test(name: String, body: () -> Unit) { body(); passed++; println("PASS $name") }
    test("start_waits_for_service_completion_once") {
        val results = mutableListOf<String?>()
        val id = gate.begin(Any(), true, results::add)
        check(results.isEmpty()); gate.complete(id); gate.complete(id)
        timers.toList().forEach { it() }; check(results == listOf(null))
    }
    test("start_timeout_is_unknown_and_late_callback_is_ignored") {
        val results = mutableListOf<String?>(); val id = gate.begin(Any(), true, results::add)
        timers.toList().forEach { it() }; gate.complete(id)
        check(results.size == 1 && results.single()!!.contains("UNKNOWN"))
    }
    test("stop_waits_for_destroy") {
        val results = mutableListOf<String?>(); gate.begin(Any(), false, results::add)
        check(results.isEmpty()); gate.destroyed(); check(results == listOf(null))
    }
    test("stop_before_service_exists_can_complete_without_destroy") {
        val results = mutableListOf<String?>(); val id = gate.begin(Any(), false, results::add)
        check(!gate.hasStarting()); gate.complete(id); check(results == listOf(null))
    }
    test("stop_timeout_is_unknown") {
        val results = mutableListOf<String?>(); gate.begin(Any(), false, results::add)
        timers.toList().forEach { it() }
        check(results.size == 1 && results.single()!!.contains("UNKNOWN"))
    }
    test("timed_out_start_is_not_proof_of_absence") {
        val id = gate.begin(Any(), true) { check(it != null) }
        timers.toList().forEach { it() }; check(gate.hasStarting())
        gate.complete(id); check(!gate.hasStarting())
    }
    test("notification_denied_does_not_replace_service_ack") {
        val results = mutableListOf<String?>(); val id = gate.begin(Any(), true, results::add)
        // Notification visibility does not determine whether startForeground returned.
        check(results.isEmpty()); gate.complete(id); check(results == listOf(null))
    }
    test("activity_detach_and_repeated_requests_are_safe") {
        val owner = Any(); var calls = 0
        val first = gate.begin(owner, true) { check(it != null); calls++ }
        gate.begin(owner, false) { check(it != null); calls++ }
        gate.detach(owner); gate.detach(owner); gate.complete(first)
        check(calls == 2)
    }
    println("FGS_TESTS $passed/$passed")
}
