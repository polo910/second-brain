package com.secondbrain.second_brain

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

// FragmentActivity: required by local_auth (biometric prompt).
class MainActivity : FlutterFragmentActivity() {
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
    }
}
