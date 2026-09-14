package com.khodro.khodro

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.annotation.Keep
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Host side of the `khodro/links` channel: opens a URL in the device browser.
 *
 * This exists instead of the `url_launcher` plugin because that plugin's
 * Android package pins its own AGP version in its buildscript classpath, and
 * that version cannot be resolved against this project's `local-maven-repo/`
 * mirror (the build environment cannot download from dl.google.com). A ~25 line
 * channel avoids growing the Gradle dependency graph for one Intent.
 */
@Keep
class MainActivity : FlutterActivity() {

    private val channelName = "khodro/links"

    @Keep
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        Log.d("KhodroLinks", "configureFlutterEngine called")

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                Log.d("KhodroLinks", "method=${call.method}")
                when (call.method) {
                    "openUrl" -> result.success(openUrl(call.argument<String>("url")))
                    else -> result.notImplemented()
                }
            }
    }

    /** Returns true when an activity accepted the Intent. */
    private fun openUrl(raw: String?): Boolean {
        Log.d("KhodroLinks", "openUrl called with: $raw")
        if (raw.isNullOrBlank()) {
            Log.w("KhodroLinks", "raw is null or blank")
            return false
        }

        val uri = try {
            Uri.parse(raw)
        } catch (e: Exception) {
            Log.e("KhodroLinks", "parse failed: ${e.message}")
            return false
        }
        if (uri.scheme != "http" && uri.scheme != "https") {
            Log.w("KhodroLinks", "bad scheme: ${uri.scheme}")
            return false
        }

        return try {
            val intent = Intent(Intent.ACTION_VIEW, uri)
            Log.d("KhodroLinks", "starting activity with $uri")
            startActivity(intent)
            Log.d("KhodroLinks", "activity started")
            true
        } catch (e: ActivityNotFoundException) {
            Log.e("KhodroLinks", "ActivityNotFound: ${e.message}")
            false
        } catch (e: Exception) {
            Log.e("KhodroLinks", "other exception: ${e.message}")
            false
        }
    }
}
