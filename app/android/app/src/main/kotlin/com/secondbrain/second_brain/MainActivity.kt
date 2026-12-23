package com.secondbrain.second_brain

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.TimeZone

// FragmentActivity: required by local_auth (biometric prompt).
class MainActivity : FlutterFragmentActivity() {
    // Text waiting for the place chosen on the system "save as" screen.
    private var saveContent: String? = null
    private var saveResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Device IANA time zone for the start-up check (spec 8.6).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "second_brain/timezone")
            .setMethodCallHandler { call, result ->
                if (call.method == "current") {
                    result.success(TimeZone.getDefault().id)
                } else {
                    result.notImplemented()
                }
            }
        // Export of local data to a file the user picks (local mode).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "second_brain/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "save") {
                    askWhereToSave(
                        call.argument<String>("name") ?: "second-brain.json",
                        call.argument<String>("content") ?: "",
                        result,
                    )
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun askWhereToSave(name: String, content: String, result: MethodChannel.Result) {
        if (saveResult != null) {
            result.error("busy", null, null)
            return
        }
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/json")
            .putExtra(Intent.EXTRA_TITLE, name)
        saveContent = content
        saveResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SAVE_REQUEST)
        } catch (e: ActivityNotFoundException) {
            saveContent = null
            saveResult = null
            result.error("unavailable", null, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = saveResult ?: return
        val content = saveContent ?: ""
        saveResult = null
        saveContent = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(false)
            return
        }
        try {
            val out = contentResolver.openOutputStream(uri, "wt") ?: throw IOException()
            out.use { it.write(content.toByteArray(Charsets.UTF_8)) }
            result.success(true)
        } catch (e: IOException) {
            result.error("write_failed", null, null)
        } catch (e: SecurityException) {
            result.error("write_failed", null, null)
        }
    }

    companion object {
        private const val SAVE_REQUEST = 4710
    }
}
