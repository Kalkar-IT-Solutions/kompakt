// From the `feedback` repo (kotlin/). The same in every app, only edited there. Flutter apps use it as well.
package de.kalkarit.feedback

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import androidx.annotation.RequiresApi
import java.io.IOException
import java.time.Instant

/** What the system says about how the app ended. Places in the code, no content. It knows since Android 11. */
internal object FeedbackExits {
    fun read(context: Context): List<Map<String, Any?>> = if (Build.VERSION.SDK_INT < 30) emptyList() else exits(context)

    @RequiresApi(30)
    private fun exits(context: Context): List<Map<String, Any?>> {
        val kinds = mapOf(ApplicationExitInfo.REASON_CRASH to "crash", ApplicationExitInfo.REASON_CRASH_NATIVE to "native crash",
            ApplicationExitInfo.REASON_ANR to "not responding", ApplicationExitInfo.REASON_LOW_MEMORY to "low memory")
        return context.getSystemService(ActivityManager::class.java).getHistoricalProcessExitReasons(null, 0, 16).filter { it.reason in kinds }.take(5).map { e ->
            buildMap {
                put("at", Instant.ofEpochMilli(e.timestamp).toString())
                put("kind", kinds[e.reason])
                if (e.pss > 0) put("memoryMB", e.pss / 1024)
                if (e.reason == ApplicationExitInfo.REASON_ANR) mainThread(e)?.let { put("main", it) }
            }
        }
    }

    /** Where the main thread stood when the app hung. */
    @RequiresApi(30)
    private fun mainThread(e: ApplicationExitInfo): String? = try {
        e.traceInputStream?.bufferedReader()?.useLines { all -> all.dropWhile { !it.startsWith("\"main\"") }.takeWhile { it.isNotBlank() }.take(60).joinToString("\n") }
            ?.ifEmpty { null }
    } catch (_: IOException) { null }

    /** Only the kind of an error and where it happened: its message may quote what somebody typed. */
    fun places(e: Throwable) =
        generateSequence(e) { it.cause }.take(3).joinToString("\n") { c -> (listOf(c.javaClass.name) + c.stackTrace.take(5)).joinToString("\n") }.take(1800)
}
