package com.aone.aone

import android.Manifest
import android.content.ContentUris
import android.content.Context
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Lets Dart query and scan local audio files through Android's MediaStore
 * using the "aone/phone_songs" channel (matching Aone-kotlin's PhoneSongs.kt).
 */
object PhoneSongsChannel {
    private val audioExtensions = setOf("mp3", "flac", "m4a", "aac", "ogg", "opus", "wav")
    private const val minDurationMs = 30_000L // skips ringtones and voice-note blips
    private val pool = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun register(messenger: BinaryMessenger, context: Context) {
        val app = context.applicationContext
        MethodChannel(messenger, "aone/phone_songs").setMethodCallHandler { call, result ->
            when (call.method) {
                "query" -> pool.execute {
                    try {
                        val songs = query(app)
                        main.post { result.success(songs) }
                    } catch (e: Exception) {
                        main.post { result.error("PHONE_SONGS", e.message, null) }
                    }
                }
                "scan" -> pool.execute {
                    try {
                        scanFiles(app)
                        val songs = query(app)
                        main.post { result.success(songs) }
                    } catch (e: Exception) {
                        main.post { result.error("PHONE_SONGS", e.message, null) }
                    }
                }
                "isGone" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.success(false)
                    } else {
                        result.success(isGone(path))
                    }
                }
                "artwork" -> pool.execute {
                    val uri = call.argument<String>("uri")
                    if (uri.isNullOrBlank()) {
                        main.post { result.success(null) }
                    } else {
                        val bytes = loadArtwork(app, uri)
                        main.post { result.success(bytes) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun permission(): String =
        if (Build.VERSION.SDK_INT >= 33) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun hasPermission(context: Context): Boolean =
        ContextCompat.checkSelfPermission(context, permission()) == PackageManager.PERMISSION_GRANTED

    private fun isAudioFile(name: String): Boolean =
        name.substringAfterLast('.', "").lowercase() in audioExtensions

    private fun codecFromMime(mime: String?): String? = when (mime?.lowercase()) {
        "audio/flac", "audio/x-flac" -> "FLAC"
        "audio/mpeg", "audio/mp3" -> "MP3"
        "audio/mp4", "audio/aac", "audio/x-m4a", "audio/mp4a-latm" -> "AAC"
        "audio/ogg", "audio/opus" -> "OPUS"
        "audio/wav", "audio/x-wav" -> "WAV"
        else -> null
    }

    private fun isGone(path: String): Boolean {
        val f = File(path)
        return !f.exists() && Environment.getExternalStorageState(f) == Environment.MEDIA_MOUNTED
    }

    private fun loadArtwork(context: Context, uriString: String): ByteArray? = runCatching {
        context.contentResolver.openInputStream(Uri.parse(uriString))?.use { it.readBytes() }
    }.getOrNull()

    private fun query(context: Context): List<Map<String, Any?>>? {
        if (!hasPermission(context)) return null
        val uri = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val cols = buildList {
            addAll(
                listOf(
                    MediaStore.Audio.Media._ID,
                    MediaStore.Audio.Media.TITLE,
                    MediaStore.Audio.Media.ARTIST,
                    MediaStore.Audio.Media.DURATION,
                    MediaStore.Audio.Media.SIZE,
                    MediaStore.Audio.Media.MIME_TYPE,
                    MediaStore.Audio.Media.DATA,
                    MediaStore.Audio.Media.ALBUM_ID,
                    MediaStore.Audio.Media.DATE_ADDED,
                )
            )
            if (Build.VERSION.SDK_INT >= 30) add(MediaStore.Audio.Media.BITRATE)
        }.toTypedArray()

        val out = ArrayList<Map<String, Any?>>()
        val cursor = context.contentResolver.query(
            uri,
            cols,
            "${MediaStore.Audio.Media.DURATION} >= ?",
            arrayOf(minDurationMs.toString()),
            null,
        ) ?: return null

        cursor.use { c ->
            val bitrateCol = c.getColumnIndex(MediaStore.Audio.Media.BITRATE)
            while (c.moveToNext()) {
                val path = c.getString(6) ?: continue
                if (!File(path).exists()) continue
                val id = c.getLong(0)
                val title = c.getString(1)?.takeIf { it.isNotBlank() } ?: File(path).nameWithoutExtension
                val artist = c.getString(2)?.takeIf { it.isNotBlank() && it != "<unknown>" } ?: "Unknown artist"
                val bitrateKbps = if (bitrateCol >= 0) {
                    (c.getLong(bitrateCol) / 1000).toInt().takeIf { it > 0 }
                } else {
                    null
                }
                val albumId = c.getLong(7)
                out += mapOf(
                    "id" to id,
                    "path" to path,
                    "contentUri" to ContentUris.withAppendedId(uri, id).toString(),
                    "title" to title,
                    "artist" to artist,
                    "durationMs" to c.getLong(3),
                    "sizeBytes" to c.getLong(4),
                    "codec" to codecFromMime(c.getString(5)),
                    "bitrateKbps" to bitrateKbps,
                    "artUri" to "content://media/external/audio/albumart/$albumId",
                    "addedAt" to c.getLong(8) * 1000L,
                )
            }
        }
        return out
    }

    private fun scanFiles(context: Context) {
        if (!hasPermission(context)) return
        val root = Environment.getExternalStorageDirectory()
        val folders = listOf("Music", "Download", "Telegram", "Android/media/org.telegram.messenger")
            .map { File(root, it) }
        val files = folders
            .filter { it.isDirectory }
            .flatMap { dir ->
                dir.walkTopDown()
                    .maxDepth(6)
                    .filter { it.isFile && isAudioFile(it.name) }
                    .toList()
            }
            .map { it.absolutePath }
        if (files.isEmpty()) return

        val latch = CountDownLatch(files.size)
        MediaScannerConnection.scanFile(context, files.toTypedArray(), null) { _, _ ->
            latch.countDown()
        }
        latch.await(30, TimeUnit.SECONDS)
    }
}
