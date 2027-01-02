package com.aone.aone

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.provider.Settings
import androidx.annotation.Keep
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Python calls this by name while a song downloads, so the release build must not rename it. */
@Keep
interface ProgressSink {
    fun onProgress(done: Long, total: Long)
}

/**
 * Lets Dart download songs with yt-dlp and see how full the phone is, through the "aone/downloads" channel.
 * While a song downloads, Dart gets "progress" calls with its id, bytes done and total bytes (0 = not known yet).
 */
object DownloadChannel {
    // Its own threads, so downloads never hold up a search. They run inside the app, so a download can stop
    // if the user leaves the app while no music is playing.
    private val pool = Executors.newFixedThreadPool(2)
    private val main = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger, context: Context) {
        val app = context.applicationContext
        val channel = MethodChannel(messenger, "aone/downloads")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "download" -> {
                    val id = call.argument<String>("id")!!
                    val dir = call.argument<String>("dir")!!
                    pool.execute {
                        try {
                            val out = YtDlpChannel.module(app).callAttr("download", id, dir, sink(channel, id)).toString()
                            main.post { result.success(out) }
                        } catch (e: Exception) {
                            main.post { result.error("YTDLP", e.message, null) }
                        }
                    }
                }
                "storage" -> {
                    val disk = StatFs(call.argument<String>("dir")!!)
                    result.success(mapOf("free" to disk.availableBytes, "total" to disk.totalBytes))
                }
                "openStorageSettings" -> {
                    // some phones have no storage page; open the main Settings app there
                    runCatching { open(app, Settings.ACTION_INTERNAL_STORAGE_SETTINGS) }
                        .onFailure { runCatching { open(app, Settings.ACTION_SETTINGS) } }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun open(context: Context, action: String) =
        context.startActivity(Intent(action).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

    // Sends the progress to Dart, at most 5 times a second. It can't be a lambda: Python couldn't call it.
    private fun sink(channel: MethodChannel, id: String) = object : ProgressSink {
        private var last = 0L

        override fun onProgress(done: Long, total: Long) {
            val now = System.currentTimeMillis()
            if (now - last < 200) return
            last = now
            main.post { channel.invokeMethod("progress", mapOf("id" to id, "done" to done, "total" to total)) }
        }
    }
}
