package com.riderkhata.rider_khata

import android.content.Context
import android.media.AudioManager
import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.riderkhata/festive_audio",
        ).setMethodCallHandler { call, result ->
            if (call.method == "playSoftChime") {
                try {
                    val audio = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    if (audio != null && audio.ringerMode == AudioManager.RINGER_MODE_NORMAL) {
                        val mp = MediaPlayer.create(this, R.raw.duty_chime)
                        if (mp != null) {
                            mp.setVolume(0.22f, 0.22f)
                            mp.setOnCompletionListener { it.release() }
                            mp.start()
                        }
                    }
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
