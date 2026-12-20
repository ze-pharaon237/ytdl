package com.zepharaon237.ytdownloader

import android.content.Intent
import com.zepharaon237.ytdownloader.media.MediaBridge
import com.zepharaon237.ytdownloader.ytdlp.YtDlpBridge
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.FlutterActivityLaunchConfigs.BackgroundMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Opened by "Share" from YouTube or TikTok: a transparent window where Flutter
 * only draws a bottom panel (Dart entry point `shareMain`), over the app that
 * shared. The main app does not open.
 *
 * Channel `ytdl/share`: `sharedText` gives the shared text, `close` ends the
 * activity; the activity calls `onShared` when another text is shared while open.
 */
class ShareActivity : FlutterActivity() {
    private var ytDlp: YtDlpBridge? = null
    private var media: MediaBridge? = null
    private var share: MethodChannel? = null

    override fun getDartEntrypointFunctionName(): String = "shareMain"

    override fun getBackgroundMode(): BackgroundMode = BackgroundMode.transparent

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        ytDlp = YtDlpBridge(applicationContext, messenger)
        media = MediaBridge(this, messenger)
        share = MethodChannel(messenger, "ytdl/share").also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "sharedText" -> result.success(intent?.getStringExtra(Intent.EXTRA_TEXT))
                    "close" -> {
                        result.success(null)
                        finish()
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        share?.invokeMethod("onShared", intent.getStringExtra(Intent.EXTRA_TEXT))
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        share?.setMethodCallHandler(null)
        share = null
        ytDlp?.dispose()
        ytDlp = null
        media?.dispose()
        media = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
