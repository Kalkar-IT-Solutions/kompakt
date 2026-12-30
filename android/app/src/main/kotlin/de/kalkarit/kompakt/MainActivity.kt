package de.kalkarit.kompakt

import de.kalkarit.feedback.FeedbackCrashes
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        FeedbackCrashes.start(this, flutterEngine.dartExecutor.binaryMessenger)
    }
}
