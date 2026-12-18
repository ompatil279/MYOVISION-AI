package ai.myovision.myovision

import android.content.Intent
import android.app.Activity
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var export: Pair<String, MethodChannel.Result>? = null

    @Deprecated("Flutter activity result bridge")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 8042) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.second.success(false)
            return
        }
        Thread {
            try {
                checkNotNull(contentResolver.openOutputStream(uri, "wt")).use {
                    it.write(pending.first.toByteArray(Charsets.UTF_8))
                }
                runOnUiThread { pending.second.success(true) }
            } catch (e: Exception) {
                runOnUiThread { pending.second.error("write", "Could not save report", null) }
            }
        }.start()
    }

    private var ready = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myovision/reports")
            .setMethodCallHandler { call, result ->
                if (call.method != "saveCsv") {
                    result.notImplemented()
                } else if (export != null) {
                    result.error("busy", "Already exporting", null)
                } else {
                    export = Pair(call.arguments as String, result)
                    try {
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "text/csv"
                            putExtra(Intent.EXTRA_TITLE, "MYOVISION-workout.csv")
                        }
                        startActivityForResult(intent, 8042)
                    } catch (e: Exception) {
                        export = null
                        result.error("picker", "No file picker", null)
                    }
                }
            }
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
