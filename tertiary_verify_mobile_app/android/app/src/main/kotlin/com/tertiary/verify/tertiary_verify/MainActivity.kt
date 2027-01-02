package com.tertiary.verify.tertiary_verify

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity: FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        VerificationShare.register(this, flutterEngine.dartExecutor.binaryMessenger)
        LocalDataChannel.register(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        ReportHistoryChannel.register(this, flutterEngine)
    }
}
