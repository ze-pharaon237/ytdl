package com.zepharaon237.ytdownloader

import android.content.Intent
import com.zepharaon237.ytdownloader.media.MediaBridge
import com.zepharaon237.ytdownloader.ytdlp.YtDlpBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var ytDlp: YtDlpBridge? = null
    private var media: MediaBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        ytDlp = YtDlpBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        media = MediaBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    @Deprecated("Needed for MediaStore.createDeleteRequest")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (media?.onActivityResult(requestCode, resultCode) == true) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        ytDlp?.dispose()
        ytDlp = null
        media?.dispose()
        media = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
