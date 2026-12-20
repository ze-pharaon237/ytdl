package com.zepharaon237.ytdownloader

import com.zepharaon237.ytdownloader.ytdlp.YtDlpBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var ytDlp: YtDlpBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ytDlp = YtDlpBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        ytDlp?.dispose()
        ytDlp = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
