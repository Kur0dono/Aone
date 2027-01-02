package com.aone.aone

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.chaquo.python.PyObject
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Lets Dart call yt-dlp (src/main/python/aone.py) through the "aone/ytdlp" channel.
 * Python runs on background threads; every answer is a JSON string (version is plain text).
 */
object YtDlpChannel {
    private val pool = Executors.newFixedThreadPool(4) // searches and lookups can run side by side
    private val main = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger, context: Context) {
        val app = context.applicationContext
        // Load Python + yt-dlp now, so the first search doesn't pay the startup cost.
        pool.execute { runCatching { module(app).callAttr("warm") } }

        MethodChannel(messenger, "aone/ytdlp").setMethodCallHandler { call, result ->
            val args: Array<Any?> = when (call.method) {
                "version" -> emptyArray()
                "search" -> arrayOf(call.argument<String>("query"), call.argument<Int>("limit") ?: 10)
                "resolve" -> arrayOf(call.argument<String>("id"), call.argument<String>("format"))
                "related" -> arrayOf(call.argument<String>("id"), call.argument<Int>("limit") ?: 15)
                else -> return@setMethodCallHandler result.notImplemented()
            }
            pool.execute {
                try {
                    val out = module(app).callAttr(call.method, *args).toString()
                    main.post { result.success(out) }
                } catch (e: Exception) {
                    main.post { result.error("YTDLP", e.message, null) }
                }
            }
        }
    }

    @Synchronized
    internal fun module(context: Context): PyObject {
        if (!Python.isStarted()) Python.start(AndroidPlatform(context))
        return Python.getInstance().getModule("aone")
    }
}
