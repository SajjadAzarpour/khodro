package com.khodro.khodro

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Log
import androidx.annotation.Keep
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Host side of two channels:
 *
 *  - `khodro/links` — opens a URL in the device browser.
 *  - `khodro/prefs` — tiny key/value persistence (favorites, recency) over
 *    SharedPreferences.
 *
 * These exist instead of the `url_launcher` / `shared_preferences` plugins
 * because those plugins pin their own AGP versions in their buildscript
 * classpath, and those versions cannot be resolved against this project's
 * `local-maven-repo/` mirror (the build environment cannot download from
 * dl.google.com). A ~50 line channel avoids growing the Gradle dependency
 * graph for two Intents and five strings.
 */
@Keep
class MainActivity : FlutterActivity() {

    private val channelName = "khodro/links"
    private val prefsChannelName = "khodro/prefs"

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

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, prefsChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStringList" -> {
                        val key = call.argument<String>("key")
                        // Order matters (recency list), so the list is stored
                        // newline-joined rather than as a StringSet, which
                        // does not preserve order. Car ids are
                        // letters/digits/underscores, so \n is a safe separator.
                        val joined = key?.let { prefs().getString(it, null) }
                        result.success(
                            if (joined.isNullOrBlank()) emptyList()
                            else joined.split('\n').filter { it.isNotBlank() }
                        )
                    }
                    "setStringList" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<List<String>>("value")
                        if (key == null || value == null) {
                            result.error("bad_args", "key/value required", null)
                        } else {
                            prefs().edit()
                                .putString(key, value.joinToString("\n")).apply()
                            result.success(true)
                        }
                    }
                    "getString" -> {
                        val key = call.argument<String>("key")
                        result.success(key?.let { prefs().getString(it, null) })
                    }
                    "setString" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key == null || value == null) {
                            result.error("bad_args", "key/value required", null)
                        } else {
                            prefs().edit().putString(key, value).apply()
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        BazaarBilling.register(flutterEngine.dartExecutor.binaryMessenger, this)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        BazaarBilling.shutdown()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** App-scoped SharedPreferences backing the `khodro/prefs` channel. */
    private fun prefs() =
        getSharedPreferences("khodro_prefs", Context.MODE_PRIVATE)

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
