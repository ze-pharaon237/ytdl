package com.zepharaon237.ytdownloader.ytdlp

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.yausername.ffmpeg.FFmpeg
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Bridge between Dart (lib/services/ytdlp_service.dart) and youtubedl-android.
 *
 * Kept generic on purpose: the yt-dlp options are chosen on the Dart side.
 * - `init`: unpacks Python and ffmpeg (a few seconds the first time).
 * - `execute`: runs yt-dlp with `options` (+ `url`); returns exitCode, out, err.
 *   With a `processId`, each output line is sent on the event channel, and the
 *   run can be stopped with `cancel`.
 * - `cancel`: stops the run of `processId`.
 * - `update`: installs the latest yt-dlp of `channel` (stable or nightly).
 *
 * yt-dlp calls block until the end: they run on a worker thread, and the
 * results go back to Flutter on the main thread.
 */
class YtDlpBridge(context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "ytdl/ytdlp"
        const val EVENT_CHANNEL = "ytdl/ytdlp/events"
        const val ERROR = "YTDLP"
        const val CANCELLED = "CANCELLED"
    }

    private val appContext = context.applicationContext
    private val methods = MethodChannel(messenger, METHOD_CHANNEL)
    private val events = EventChannel(messenger, EVENT_CHANNEL)
    private val worker = Executors.newCachedThreadPool()
    private val mainThread = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        worker.shutdown()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "init" -> runInBackground(result) { ensureInit(); null }
            "execute" -> runInBackground(result) {
                execute(
                    options = call.argument<List<String>>("options") ?: emptyList(),
                    url = call.argument<String>("url"),
                    processId = call.argument<String>("processId"),
                )
            }
            "cancel" -> result.success(YoutubeDL.destroyProcessById(call.argument<String>("processId")!!))
            "update" -> runInBackground(result) { update(call.argument<String>("channel")!!) }
            else -> result.notImplemented()
        }
    }

    private fun ensureInit() {
        // Both return at once when already done.
        YoutubeDL.init(appContext)
        FFmpeg.init(appContext)
    }

    private fun execute(options: List<String>, url: String?, processId: String?): Map<String, Any> {
        ensureInit()
        val request = YoutubeDLRequest(if (url == null) emptyList() else listOf(url))
        request.addCommands(options)
        val response = if (processId == null) {
            YoutubeDL.execute(request, null, false, null)
        } else {
            // stderr is merged into stdout so that warnings and errors come as lines too.
            YoutubeDL.execute(request, processId, true) { progress, eta, line ->
                send(mapOf("processId" to processId, "progress" to progress.toDouble(), "eta" to eta, "line" to line))
            }
        }
        return mapOf(
            "exitCode" to response.exitCode,
            "out" to response.out,
            "err" to response.err,
            "elapsedMs" to response.elapsedTime,
        )
    }

    private fun update(channel: String): String {
        ensureInit()
        val updateChannel = when (channel) {
            "stable" -> YoutubeDL.UpdateChannel.STABLE
            "nightly" -> YoutubeDL.UpdateChannel.NIGHTLY
            else -> throw IllegalArgumentException("Unknown yt-dlp channel: $channel")
        }
        return YoutubeDL.updateYoutubeDL(appContext, updateChannel)?.name ?: "UNKNOWN"
    }

    private fun send(event: Map<String, Any>) {
        mainThread.post { sink?.success(event) }
    }

    private fun runInBackground(result: MethodChannel.Result, task: () -> Any?) {
        worker.execute {
            try {
                val value = task()
                mainThread.post { result.success(value) }
            } catch (e: YoutubeDL.CanceledException) {
                mainThread.post { result.error(CANCELLED, "Cancelled", null) }
            } catch (e: Throwable) {
                val message = e.message ?: e.cause?.message ?: e.javaClass.simpleName
                mainThread.post { result.error(ERROR, message, e.stackTraceToString()) }
            }
        }
    }
}
