package io.github.basmulder03.dailygrid

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.basmulder03.dailygrid/share",
        ).setMethodCallHandler { call, result ->
            val text = call.arguments as? String
            if (call.method == "share" && text != null) {
                val send = Intent(Intent.ACTION_SEND)
                    .setType("text/plain")
                    .putExtra(Intent.EXTRA_TEXT, text)
                startActivity(Intent.createChooser(send, null))
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.basmulder03.dailygrid/link",
        ).setMethodCallHandler { call, result ->
            val url = call.arguments as? String
            if (call.method == "open" && url != null) {
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("no_browser", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
