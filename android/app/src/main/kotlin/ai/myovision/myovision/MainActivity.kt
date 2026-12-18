package ai.myovision.myovision

import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var ready = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myovision/coach")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepare" -> {
                        if (speech != null) {
                            result.success(ready)
                        } else {
                            speech = TextToSpeech(applicationContext) { status ->
                                val engine = speech
                                val local = engine?.voices?.firstOrNull {
                                    it.locale.language == "en" && !it.isNetworkConnectionRequired &&
                                        "notInstalled" !in it.features.orEmpty()
                                }
                                ready = status == TextToSpeech.SUCCESS && engine != null &&
                                    local != null && engine.setVoice(local) == TextToSpeech.SUCCESS
                                result.success(ready)
                            }
                        }
                    }
                    "stop" -> { speech?.stop(); result.success(true) }
                    "say" -> result.success(ready && speech?.speak(
                        call.arguments as String, TextToSpeech.QUEUE_FLUSH, null, "cue"
                    ) == TextToSpeech.SUCCESS)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onPause() {
        speech?.stop()
        super.onPause()
    }

    override fun onDestroy() {
        speech?.shutdown()
        speech = null
        ready = false
        super.onDestroy()
    }
}
