// From the `feedback` repo (kotlin/). The same in every app, only edited there. Flutter apps use it as well.
package de.kalkarit.feedback

import android.Manifest
import android.app.Activity
import android.app.Application
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import androidx.annotation.RequiresApi

/**
 * Tells when somebody takes a screenshot of the app. Android says so since version 14, only to apps with
 * `DETECT_SCREEN_CAPTURE` in the manifest, and never hands over the picture.
 */
internal object FeedbackShots {
    private var isWatching = false

    fun isSupported(context: Context) =
        Build.VERSION.SDK_INT >= 34 && context.checkSelfPermission(Manifest.permission.DETECT_SCREEN_CAPTURE) == PackageManager.PERMISSION_GRANTED

    /** Call at the latest while the first activity starts. Only the first call counts. */
    fun watch(app: Application, taken: (Activity) -> Unit) {
        if (isWatching || Build.VERSION.SDK_INT < 34 || !isSupported(app)) return
        isWatching = true
        app.registerActivityLifecycleCallbacks(Watcher(taken))
    }

    @RequiresApi(34)
    private class Watcher(private val taken: (Activity) -> Unit) : Application.ActivityLifecycleCallbacks {
        private val calls = mutableMapOf<Activity, Activity.ScreenCaptureCallback>()

        /** Not onActivityStarted: in a FlutterFragmentActivity the engine, and with it [watch], only comes after that. */
        override fun onActivityPostStarted(a: Activity) {
            val call = Activity.ScreenCaptureCallback { taken(a) }
            calls[a] = call
            a.registerScreenCaptureCallback(a.mainExecutor, call)
        }

        override fun onActivityStopped(a: Activity) { calls.remove(a)?.let(a::unregisterScreenCaptureCallback) }
        override fun onActivityCreated(a: Activity, state: Bundle?) = Unit
        override fun onActivityStarted(a: Activity) = Unit
        override fun onActivityResumed(a: Activity) = Unit
        override fun onActivityPaused(a: Activity) = Unit
        override fun onActivitySaveInstanceState(a: Activity, state: Bundle) = Unit
        override fun onActivityDestroyed(a: Activity) = Unit
    }
}
