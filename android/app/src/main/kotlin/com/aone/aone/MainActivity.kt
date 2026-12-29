package com.aone.aone

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// AudioServiceActivity (from just_audio_background) is a FlutterActivity that keeps audio playing in the background.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        YtDlpChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)
        DownloadChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)
        PhoneSongsChannel.register(flutterEngine.dartExecutor.binaryMessenger, this)
    }
}
