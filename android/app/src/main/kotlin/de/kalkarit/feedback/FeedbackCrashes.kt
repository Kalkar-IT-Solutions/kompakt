// From the `feedback` repo (dart/android/). The same in every Flutter app, only edited there.
package de.kalkarit.feedback

import android.app.Application
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Hands the reports of the system to feedback_crashes.dart, and word of a screenshot to feedback_screenshot.dart.
 * Call [start] in `configureFlutterEngine`.
 */
object FeedbackCrashes {
    private var watching = false
    private var shots: MethodChannel? = null

    fun start(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        watch(app)
        shots = MethodChannel(messenger, "feedback/screenshots").apply {
            setMethodCallHandler { _, result -> result.success(FeedbackShots.isSupported(app)) }
        }
        (app as? Application)?.let { FeedbackShots.watch(it) { shots?.invokeMethod("taken", null) } }
        MethodChannel(messenger, "feedback/crashes").setMethodCallHandler { _, result ->
            // The report about a hang can be large: not on the main thread.
            thread {
                val answer = runCatching { read(app) }
                Handler(Looper.getMainLooper()).post {
                    answer.fold(result::success) { result.error("crashes", it.javaClass.name, null) }
                }
            }
        }
    }

    private fun file(app: Context) = File(app.cacheDir, "feedback-crash.txt")

    private fun read(app: Context): List<Map<String, Any?>> {
        val exits = FeedbackExits.read(app)
        // The system knows that it crashed, only the app itself knew where.
        val f = file(app)
        val crash = exits.indexOfFirst { it["kind"] == "crash" }
        if (crash < 0 || !f.exists()) return exits
        val places = try { f.readText() } catch (_: IOException) { return exits }
        return exits.mapIndexed { i, e -> if (i == crash) e + ("places" to places) else e }
    }

    private fun watch(app: Context) {
        if (watching) return
        watching = true
        val before = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, e ->
            try {
                file(app).writeText(FeedbackExits.places(e))
            } catch (_: IOException) {
                // Then the report comes without the places.
            } finally { before?.uncaughtException(thread, e) }
        }
    }
}
