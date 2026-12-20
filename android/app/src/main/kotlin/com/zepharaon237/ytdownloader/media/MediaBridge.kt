package com.zepharaon237.ytdownloader.media

import android.app.Activity
import android.content.ContentValues
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Bridge between Dart (lib/services/media_store_service.dart) and MediaStore:
 * the videos go to Movies/YT Downloader, where the gallery sees them, without
 * any "all files" access.
 * - `sdkInt`: Android API level (below 29 the storage permission is needed).
 * - `publish`: copies `path` (a file of the app cache) into the folder as
 *   `name`; returns uri, path and size of the new video.
 * - `delete`: deletes `uris`. Videos the app did not create (after a
 *   reinstall) need the user's yes: Android 11+ shows its own confirmation.
 */
class MediaBridge(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "ytdl/media"
        const val FOLDER = "YT Downloader"
        const val ERROR = "MEDIA"
        private const val DELETE_REQUEST = 4207
    }

    private val channel = MethodChannel(messenger, CHANNEL)
    private val worker = Executors.newSingleThreadExecutor()
    private val mainThread = Handler(Looper.getMainLooper())
    private val resolver get() = activity.applicationContext.contentResolver
    private var pendingDelete: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "sdkInt" -> result.success(Build.VERSION.SDK_INT)
            "publish" -> runInBackground(result) {
                publish(call.argument<String>("path")!!, call.argument<String>("name")!!)
            }
            "delete" -> delete(call.argument<List<String>>("uris") ?: emptyList(), result)
            else -> result.notImplemented()
        }
    }

    private fun publish(path: String, name: String): Map<String, Any> {
        val source = File(path)
        if (!source.isFile) throw IOException("Nothing to save at $path")
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return publishAsFile(source, name)

        val values = ContentValues().apply {
            put(MediaStore.Video.Media.DISPLAY_NAME, name)
            put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
            put(MediaStore.Video.Media.RELATIVE_PATH, "${Environment.DIRECTORY_MOVIES}/$FOLDER")
            // Hidden from the other apps until the copy is complete.
            put(MediaStore.Video.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(collection, values) ?: throw IOException("MediaStore refused the new video")
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException("Cannot write $uri")
            output.use { out -> source.inputStream().use { it.copyTo(out) } }
            values.clear()
            values.put(MediaStore.Video.Media.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Throwable) {
            resolver.delete(uri, null, null)
            throw e
        }
        return describe(uri, source.length())
    }

    /** Android 9 and below: no MediaStore folders, a plain file then a scan. */
    private fun publishAsFile(source: File, name: String): Map<String, Any> {
        @Suppress("DEPRECATION")
        val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), FOLDER)
        dir.mkdirs()
        val base = name.substringBeforeLast('.')
        val ext = name.substringAfterLast('.', "mp4")
        var target = File(dir, name)
        var i = 1
        while (target.exists()) target = File(dir, "$base (${i++}).$ext")
        source.copyTo(target)

        val latch = CountDownLatch(1)
        var uri: Uri? = null
        MediaScannerConnection.scanFile(activity.applicationContext, arrayOf(target.absolutePath), arrayOf("video/mp4")) { _, scanned ->
            uri = scanned
            latch.countDown()
        }
        latch.await(10, TimeUnit.SECONDS)
        return mapOf("uri" to (uri?.toString() ?: ""), "path" to target.absolutePath, "size" to target.length())
    }

    /** uri, file path and size of a saved video (MediaStore may have renamed it: "name (1).mp4"). */
    private fun describe(uri: Uri, fallbackSize: Long): Map<String, Any> {
        var path = ""
        var size = fallbackSize
        @Suppress("DEPRECATION")
        val columns = arrayOf(MediaStore.MediaColumns.DATA, MediaStore.MediaColumns.SIZE)
        resolver.query(uri, columns, null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                path = cursor.getString(0) ?: ""
                if (!cursor.isNull(1)) size = cursor.getLong(1)
            }
        }
        return mapOf("uri" to uri.toString(), "path" to path, "size" to size)
    }

    private fun delete(uris: List<String>, result: MethodChannel.Result) {
        worker.execute {
            val refused = mutableListOf<Uri>()
            for (text in uris) {
                val uri = Uri.parse(text)
                try {
                    resolver.delete(uri, null, null)
                } catch (e: SecurityException) {
                    refused.add(uri)
                } catch (e: Throwable) {
                    mainThread.post { result.error(ERROR, e.message ?: e.javaClass.simpleName, null) }
                    return@execute
                }
            }
            mainThread.post {
                if (refused.isEmpty()) {
                    result.success(true)
                } else if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                    result.success(false)
                } else {
                    askToDelete(refused, result)
                }
            }
        }
    }

    /** Android's own "Allow YT Downloader to delete these videos?" window. */
    private fun askToDelete(uris: List<Uri>, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        pendingDelete?.success(false)
        pendingDelete = result
        try {
            val request = MediaStore.createDeleteRequest(resolver, uris)
            activity.startIntentSenderForResult(request.intentSender, DELETE_REQUEST, null, 0, 0, 0)
        } catch (e: Throwable) {
            pendingDelete = null
            result.error(ERROR, e.message ?: e.javaClass.simpleName, null)
        }
    }

    /** To call from the activity's onActivityResult; true when it was the delete confirmation. */
    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != DELETE_REQUEST) return false
        pendingDelete?.success(resultCode == Activity.RESULT_OK)
        pendingDelete = null
        return true
    }

    private fun runInBackground(result: MethodChannel.Result, task: () -> Any?) {
        worker.execute {
            try {
                val value = task()
                mainThread.post { result.success(value) }
            } catch (e: Throwable) {
                val message = e.message ?: e.javaClass.simpleName
                mainThread.post { result.error(ERROR, message, e.stackTraceToString()) }
            }
        }
    }
}
